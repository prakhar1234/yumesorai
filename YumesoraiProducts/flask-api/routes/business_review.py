"""Routes for the business review endpoint."""

import logging

from flask import Blueprint, jsonify, request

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


@business_review_bp.route("/api/business-review", methods=["POST"])
def business_review():
    """Analyze a COBOL code snippet and return a business logic summary.

    Expects JSON body:
        snippet (str): The COBOL code snippet to analyze.
        file_path (str, optional): The source file name for context.
        repo_url (str, optional): The repository URL for context.

    Returns:
        JSON with a "summary" field containing the business logic explanation.
    """
    data = request.get_json(silent=True)
    if data is None:
        return jsonify({"error": "Request body must be valid JSON"}), 400

    # Keep the snippet exactly as sent (no strip): leading blank lines and
    # indentation are part of the numbered lines.
    snippet = data.get("snippet", "")
    if not isinstance(snippet, str) or not snippet.strip():
        return jsonify({"error": "snippet is required"}), 400

    file_path = data.get("file_path", "unknown")
    repo_url = data.get("repo_url", "")
    try:
        start_line = max(1, int(data.get("start_line", 1)))
    except (TypeError, ValueError):
        return jsonify({"error": "start_line must be a positive integer"}), 400

    # Prefix each line with its original line number so the LLM can reference
    # them. Split on "\n" only, exactly like the code viewer, so numbers match.
    numbered_lines = []
    for i, line in enumerate(snippet.split("\n"), start=start_line):
        numbered_lines.append(f"L{i}: {line.rstrip(chr(13))}")
    numbered_snippet = "\n".join(numbered_lines)

    user_prompt = f"File: {file_path}\n\n```cobol\n{numbered_snippet}\n```"
    if repo_url:
        user_prompt = f"Repository: {repo_url}\n{user_prompt}"

    try:
        provider = get_provider(Config, model_override=get_model_from_request())
        # Use the provider's analyze method but we only need text, not JSON.
        # Call the underlying client directly for a simple text response.
        if hasattr(provider, "client") and hasattr(provider, "model"):
            # Anthropic provider
            collected = []
            with provider.client.messages.stream(
                model=provider.model,
                max_tokens=4096,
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
