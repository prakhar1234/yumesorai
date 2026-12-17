"""Routes for the business review endpoint."""

import json
import logging
from collections import namedtuple

from flask import Blueprint, Response, jsonify, request, stream_with_context

from config import Config
from services.business_review_ai import (
    CUT_OFF_STOP_REASONS, describe_ai_error, iter_stream_text,
)
from services.llm_provider import get_provider, get_model_from_request
from services.user_errors import user_error

logger = logging.getLogger(__name__)

business_review_bp = Blueprint("business_review", __name__)

SelectionLimit = namedtuple("SelectionLimit", "lines chars")
# Largest selection one review accepts. A 2,000-line selection was measured to
# fit the summary's output limit; whole programs belong in the BRD.
REVIEW_SELECTION_LIMIT = SelectionLimit(lines=2000, chars=150_000)
REVIEW_MAX_OUTPUT_TOKENS = 4096
# Return what has arrived by then; under the 120 s limit of the review proxy
# (src/app/api/demystifier/business-review/route.ts).
REVIEW_DEADLINE_S = 110
REVIEW_MAX_RETRIES = 1

CUT_OFF_NOTICE = "Summary cut off: select fewer lines."
TOO_LARGE_FOR_AI = (
    "This selection is too large for the AI to read in one go. "
    "Select fewer lines, or use the BRD to cover a whole program."
)

SYSTEM_PROMPT = (
    "You are a COBOL business analyst. Given a snippet of COBOL source code "
    "(with line numbers shown as 'Lnnn:'), explain the business logic in "
    "plain English. Focus on: what business operation this performs, what data "
    "it processes, what rules or validations it enforces, and what downstream "
    "effects it has. Be concise but thorough.\n\n"
    "IMPORTANT: When you mention specific code locations, include line "
    "references using the format PARAGRAPH-NAME:startLine-endLine "
    "(e.g. 2000-READ-ROOT-SEG-FILE:42-43). Always use the original line "
    "numbers shown in the snippet. This helps the reader navigate back to "
    "the source code."
)

ReviewPrompt = namedtuple("ReviewPrompt", "text n_lines")


def _build_review_prompt():
    """Validate the request and build the user prompt.

    Returns (ReviewPrompt, None) or (None, error_response).
    """
    data = request.get_json(silent=True)
    if data is None:
        return None, (jsonify({"error": "Request body must be valid JSON"}), 400)

    # Keep the snippet exactly as sent (no strip): leading blank lines and
    # indentation are part of the numbered lines.
    snippet = data.get("snippet", "")
    if not isinstance(snippet, str) or not snippet.strip():
        return None, (jsonify({"error": "snippet is required"}), 400)

    n_lines = len(snippet.splitlines())
    limit = REVIEW_SELECTION_LIMIT
    if n_lines > limit.lines or len(snippet) > limit.chars:
        size = (f"{n_lines:,} lines; the limit is {limit.lines:,}" if n_lines > limit.lines
                else f"{len(snippet):,} characters; the limit is {limit.chars:,}")
        return None, (jsonify({
            "error": (f"This selection is too large to review at once ({size}). "
                      "Select fewer lines, or use the BRD to cover a whole program."),
            "code": "selection_too_large",
            "retryable": False,
        }), 413)

    file_path = data.get("file_path", "unknown")
    repo_url = data.get("repo_url", "")
    try:
        start_line = max(1, int(data.get("start_line", 1)))
    except (TypeError, ValueError):
        return None, (jsonify({"error": "start_line must be a positive integer"}), 400)

    # Prefix each line with its original line number so the LLM can reference
    # them. Split on "\n" only, exactly like the code viewer, so numbers match.
    numbered_lines = []
    for i, line in enumerate(snippet.split("\n"), start=start_line):
        numbered_lines.append(f"L{i}: {line.rstrip(chr(13))}")
    numbered_snippet = "\n".join(numbered_lines)

    user_prompt = f"File: {file_path}\n\n```cobol\n{numbered_snippet}\n```"
    if repo_url:
        user_prompt = f"Repository: {repo_url}\n{user_prompt}"
    return ReviewPrompt(user_prompt, n_lines), None


def _ai_error(e: Exception) -> tuple[dict, int]:
    """Safe (payload, status) for an AI failure; an input too large says so plainly."""
    message, status = describe_ai_error(e, too_large=TOO_LARGE_FOR_AI)
    if status == 413:
        logger.warning("Business review input too large for the AI: %s", e)
        return {"error": message, "code": "selection_too_large", "retryable": False, "ref": ""}, 413
    return user_error(e, "Business review")


def _review_outcome(result, n_lines: int) -> tuple[dict, int]:
    """(payload, status) for a finished StreamResult.

    A summary cut short (output limit, or the REVIEW_DEADLINE_S deadline) has
    truncated=true and a plain "notice".
    """
    summary = result.text.strip()

    if result.error is not None:
        return _ai_error(result.error)

    if result.timed_out:
        logger.warning("Business review hit the %ss deadline (%d lines, %d chars returned)",
                       REVIEW_DEADLINE_S, n_lines, len(summary))
        if not summary:
            return {
                "error": (f"The AI took longer than {REVIEW_DEADLINE_S} s to answer, so the "
                          "review was stopped. Select fewer lines and try again."),
                "code": "deadline",
                "retryable": True,
            }, 504
        return {
            "summary": summary,
            "truncated": True,
            "stop_reason": "deadline",
            "notice": (f"Summary cut off: the AI took longer than {REVIEW_DEADLINE_S} s. "
                       "Select fewer lines."),
        }, 200

    if result.stop_reason in CUT_OFF_STOP_REASONS:
        logger.warning("Business review cut off by %s (%d lines)", result.stop_reason, n_lines)
        return {
            "summary": summary,
            "truncated": True,
            "stop_reason": result.stop_reason,
            "notice": CUT_OFF_NOTICE,
        }, 200

    if result.stop_reason == "refusal" and not summary:
        return {"error": "The AI declined to review this selection.", "code": "refusal",
                "retryable": False}, 422

    return {"summary": summary, "truncated": False, "stop_reason": result.stop_reason}, 200


def _is_anthropic(provider) -> bool:
    return hasattr(provider, "client") and hasattr(provider, "model")


def _stream_review(provider, prompt: ReviewPrompt):
    """iter_stream_text for one review, with the review's limits."""
    return iter_stream_text(
        provider.client,
        deadline_s=REVIEW_DEADLINE_S,
        max_retries=REVIEW_MAX_RETRIES,
        model=provider.model,
        max_tokens=REVIEW_MAX_OUTPUT_TOKENS,
        system=SYSTEM_PROMPT,
        messages=[{"role": "user", "content": prompt.text}],
    )


@business_review_bp.route("/api/business-review", methods=["POST"])
def business_review():
    """Analyze a COBOL code snippet and return a business logic summary.

    Expects JSON body:
        snippet (str): The COBOL code snippet to analyze.
        file_path (str, optional): The source file name for context.
        repo_url (str, optional): The repository URL for context.
        start_line (int, optional): Line number of the snippet's first line.

    Returns:
        JSON with "summary", "truncated" and "stop_reason". A summary cut short
        (output limit, or the REVIEW_DEADLINE_S deadline) has truncated=true
        and a plain "notice". Errors are {"error", "code", "retryable", "ref"}.
    """
    prompt, error = _build_review_prompt()
    if error:
        return error

    try:
        provider = get_provider(Config, model_override=get_model_from_request())
        if not _is_anthropic(provider):
            # Non-Anthropic provider: unchanged behaviour.
            return jsonify({"summary": str(provider.analyze(SYSTEM_PROMPT, prompt.text))})
    except Exception as e:
        payload, status = _ai_error(e)
        return jsonify(payload), status

    result = None
    for kind, value in _stream_review(provider, prompt):
        if kind == "result":
            result = value
    payload, status = _review_outcome(result, prompt.n_lines)
    return jsonify(payload), status


def _sse(event: str, data: dict) -> str:
    return f"event: {event}\ndata: {json.dumps(data, ensure_ascii=False)}\n\n"


@business_review_bp.route("/api/business-review/stream", methods=["POST"])
def business_review_stream():
    """Same as /api/business-review, but streams the summary as it is written.

    Server-Sent Events: "delta" {text} for each chunk, then "done" with the same
    payload as /api/business-review, or "error" {error, code, retryable, ref}.
    The UI shows the text while the model is still writing, instead of a
    spinner until the whole answer is finished.
    """
    prompt, error = _build_review_prompt()
    if error:
        return error

    try:
        # Resolve the provider (it reads the request) before streaming starts.
        provider = get_provider(Config, model_override=get_model_from_request())
    except Exception as e:
        payload, status = _ai_error(e)
        return jsonify(payload), status

    def events():
        # Sent at once so the response headers go out before the model's first token.
        yield _sse("start", {})
        try:
            if not _is_anthropic(provider):
                summary = str(provider.analyze(SYSTEM_PROMPT, prompt.text))
                yield _sse("delta", {"text": summary})
                yield _sse("done", {"summary": summary})
                return
            for kind, value in _stream_review(provider, prompt):
                if kind == "text":
                    yield _sse("delta", {"text": value})
                    continue
                payload, status = _review_outcome(value, prompt.n_lines)
                yield _sse("done" if status == 200 else "error", payload)
        except Exception as e:
            yield _sse("error", _ai_error(e)[0])

    return Response(
        stream_with_context(events()),
        mimetype="text/event-stream",
        headers={"Cache-Control": "no-cache", "X-Accel-Buffering": "no"},
    )
