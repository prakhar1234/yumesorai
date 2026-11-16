"""Routes for the business review endpoint."""

import json
import logging

from flask import Blueprint, Response, jsonify, request, stream_with_context

from config import Config
from services.llm_provider import get_provider, get_model_from_request

logger = logging.getLogger(__name__)

business_review_bp = Blueprint("business_review", __name__)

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

REVIEW_MAX_TOKENS = 4096


def _build_review_prompt():
    """Validate the request and build the user prompt.

    Returns (user_prompt, None) or (None, error_response).
    """
    data = request.get_json(silent=True)
    if data is None:
        return None, (jsonify({"error": "Request body must be valid JSON"}), 400)

    # Keep the snippet exactly as sent (no strip): leading blank lines and
    # indentation are part of the numbered lines.
    snippet = data.get("snippet", "")
    if not isinstance(snippet, str) or not snippet.strip():
        return None, (jsonify({"error": "snippet is required"}), 400)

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
    return user_prompt, None


@business_review_bp.route("/api/business-review", methods=["POST"])
def business_review():
    """Analyze a COBOL code snippet and return a business logic summary.

    Expects JSON body:
        snippet (str): The COBOL code snippet to analyze.
        file_path (str, optional): The source file name for context.
        repo_url (str, optional): The repository URL for context.
        start_line (int, optional): Line number of the snippet's first line.

    Returns:
        JSON with a "summary" field containing the business logic explanation.
    """
    user_prompt, error = _build_review_prompt()
    if error:
        return error

    try:
        provider = get_provider(Config, model_override=get_model_from_request())
        # Use the provider's analyze method but we only need text, not JSON.
        # Call the underlying client directly for a simple text response.
        if hasattr(provider, "client") and hasattr(provider, "model"):
            # Anthropic provider
            collected = []
            with provider.client.messages.stream(
                model=provider.model,
                max_tokens=REVIEW_MAX_TOKENS,
                system=SYSTEM_PROMPT,
                messages=[{"role": "user", "content": user_prompt}],
            ) as stream:
                for text in stream.text_stream:
                    collected.append(text)
            summary = "".join(collected).strip()
        else:
            # Fallback: use analyze and extract text
            result = provider.analyze(SYSTEM_PROMPT, user_prompt)
            summary = str(result)

        return jsonify({"summary": summary})

    except Exception as e:
        logger.error("Business review error: %s", e, exc_info=True)
        return jsonify({"error": f"Analysis failed: {str(e)}"}), 500


def _sse(event: str, data: dict) -> str:
    return f"event: {event}\ndata: {json.dumps(data, ensure_ascii=False)}\n\n"


@business_review_bp.route("/api/business-review/stream", methods=["POST"])
def business_review_stream():
    """Same as /api/business-review, but streams the summary as it is written.

    Server-Sent Events: "delta" {text} for each chunk, then "done" {summary},
    or "error" {error}. The UI shows the text while the model is still writing,
    instead of a spinner until the whole answer is finished.
    """
    user_prompt, error = _build_review_prompt()
    if error:
        return error

    try:
        # Resolve the provider (it reads the request) before streaming starts.
        provider = get_provider(Config, model_override=get_model_from_request())
    except Exception as e:
        logger.error("Business review error: %s", e, exc_info=True)
        return jsonify({"error": f"Analysis failed: {str(e)}"}), 500

    def events():
        # Sent at once so the response headers go out before the model's first token.
        yield _sse("start", {})
        try:
            if hasattr(provider, "client") and hasattr(provider, "model"):
                collected = []
                with provider.client.messages.stream(
                    model=provider.model,
                    max_tokens=REVIEW_MAX_TOKENS,
                    system=SYSTEM_PROMPT,
                    messages=[{"role": "user", "content": user_prompt}],
                ) as stream:
                    for text in stream.text_stream:
                        collected.append(text)
                        yield _sse("delta", {"text": text})
                summary = "".join(collected).strip()
            else:
                summary = str(provider.analyze(SYSTEM_PROMPT, user_prompt))
                yield _sse("delta", {"text": summary})
            yield _sse("done", {"summary": summary})
        except Exception as e:
            logger.error("Business review stream error: %s", e, exc_info=True)
            yield _sse("error", {"error": f"Analysis failed: {str(e)}"})

    return Response(
        stream_with_context(events()),
        mimetype="text/event-stream",
        headers={"Cache-Control": "no-cache", "X-Accel-Buffering": "no"},
    )
