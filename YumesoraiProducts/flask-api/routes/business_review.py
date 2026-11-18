"""Routes for the business review endpoint."""

import logging
from collections import namedtuple

from flask import Blueprint, jsonify, request

from config import Config
from services.business_review_ai import (
    CUT_OFF_STOP_REASONS, describe_ai_error, stream_text,
)
from services.llm_provider import get_provider, get_model_from_request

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


@business_review_bp.route("/api/business-review", methods=["POST"])
def business_review():
    """Analyze a COBOL code snippet and return a business logic summary.

    Expects JSON body:
        snippet (str): The COBOL code snippet to analyze.
        file_path (str, optional): The source file name for context.
        repo_url (str, optional): The repository URL for context.

    Returns:
        JSON with "summary", "truncated" and "stop_reason". A summary cut short
        (output limit, or the REVIEW_DEADLINE_S deadline) has truncated=true
        and a plain "notice". Errors are {"error": plain message}.
    """
    data = request.get_json(silent=True)
    if data is None:
        return jsonify({"error": "Request body must be valid JSON"}), 400

    snippet = data.get("snippet", "").strip()
    if not snippet:
        return jsonify({"error": "snippet is required"}), 400

    n_lines = len(snippet.splitlines())
    limit = REVIEW_SELECTION_LIMIT
    if n_lines > limit.lines or len(snippet) > limit.chars:
        size = (f"{n_lines:,} lines; the limit is {limit.lines:,}" if n_lines > limit.lines
                else f"{len(snippet):,} characters; the limit is {limit.chars:,}")
        return jsonify({
            "error": (f"This selection is too large to review at once ({size}). "
                      "Select fewer lines, or use the BRD to cover a whole program."),
            "code": "selection_too_large",
        }), 413

    file_path = data.get("file_path", "unknown")
    repo_url = data.get("repo_url", "")
    start_line = data.get("start_line", 1)

    # Prefix each line with its original line number so the LLM can reference them
    numbered_lines = []
    for i, line in enumerate(snippet.splitlines(), start=start_line):
        numbered_lines.append(f"L{i}: {line}")
    numbered_snippet = "\n".join(numbered_lines)

    user_prompt = f"File: {file_path}\n\n```cobol\n{numbered_snippet}\n```"
    if repo_url:
        user_prompt = f"Repository: {repo_url}\n{user_prompt}"

    try:
        provider = get_provider(Config, model_override=get_model_from_request())
    except Exception as e:
        logger.error("Business review provider error: %s", e, exc_info=True)
        message, status = describe_ai_error(e, too_large=TOO_LARGE_FOR_AI)
        return jsonify({"error": message}), status

    if not (hasattr(provider, "client") and hasattr(provider, "model")):
        # Non-Anthropic provider: unchanged behaviour.
        try:
            return jsonify({"summary": str(provider.analyze(SYSTEM_PROMPT, user_prompt))})
        except Exception as e:
            logger.error("Business review error: %s", e, exc_info=True)
            message, status = describe_ai_error(e, too_large=TOO_LARGE_FOR_AI)
            return jsonify({"error": message}), status

    result = stream_text(
        provider.client,
        deadline_s=REVIEW_DEADLINE_S,
        max_retries=REVIEW_MAX_RETRIES,
        model=provider.model,
        max_tokens=REVIEW_MAX_OUTPUT_TOKENS,
        system=SYSTEM_PROMPT,
        messages=[{"role": "user", "content": user_prompt}],
    )
    summary = result.text.strip()

    if result.error is not None:
        logger.error("Business review AI error: %s", result.error, exc_info=result.error)
        message, status = describe_ai_error(result.error, too_large=TOO_LARGE_FOR_AI)
        return jsonify({"error": message}), status

    if result.timed_out:
        logger.warning("Business review hit the %ss deadline (%d lines, %d chars returned)",
                       REVIEW_DEADLINE_S, n_lines, len(summary))
        if not summary:
            return jsonify({
                "error": (f"The AI took longer than {REVIEW_DEADLINE_S} s to answer, so the "
                          "review was stopped. Select fewer lines and try again."),
            }), 504
        return jsonify({
            "summary": summary,
            "truncated": True,
            "stop_reason": "deadline",
            "notice": (f"Summary cut off: the AI took longer than {REVIEW_DEADLINE_S} s. "
                       "Select fewer lines."),
        })

    if result.stop_reason in CUT_OFF_STOP_REASONS:
        logger.warning("Business review cut off by %s (%d lines)", result.stop_reason, n_lines)
        return jsonify({
            "summary": summary,
            "truncated": True,
            "stop_reason": result.stop_reason,
            "notice": CUT_OFF_NOTICE,
        })

    if result.stop_reason == "refusal" and not summary:
        return jsonify({"error": "The AI declined to review this selection."}), 422

    return jsonify({"summary": summary, "truncated": False, "stop_reason": result.stop_reason})
