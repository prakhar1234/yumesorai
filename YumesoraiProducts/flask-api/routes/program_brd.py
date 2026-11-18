"""Routes for the program BRD (Business Requirements Document) endpoint."""

import json
import logging
import re

from flask import Blueprint, jsonify, request

from config import Config
from services.brd_cache import get_cached_brd, save_brd_cache, check_brd_freshness, delete_cached_brd
from services.code_edits_cache import save_code_edits
from services.github_files import _parse_github_url
from services.business_review_ai import (
    CUT_OFF_STOP_REASONS, describe_ai_error, model_limits, stream_text,
)
from services.llm_provider import get_provider, get_model_from_request

logger = logging.getLogger(__name__)

program_brd_bp = Blueprint("program_brd", __name__)

# Stop the AI call here so a slow BRD fails cleanly: under the BRD proxy's
# 300 s limit and gunicorn's 300 s worker timeout (Dockerfile.flask).
BRD_DEADLINE_S = 280
# Size check before calling the AI. Input is estimated at 4 characters per
# token; BRD output grows about 2,500 + 12.5 tokens per program line (fitted
# on 7 real BRDs, docs/business-review-scaling-plan.md section 1).
CHARS_PER_TOKEN = 4
BRD_OUTPUT_BASE_TOKENS = 2_500
BRD_OUTPUT_TOKENS_PER_LINE = 12.5

TOO_LARGE_ADVICE = "Review it in sections with the selection review instead."

SYSTEM_PROMPT = (
    "You are a senior COBOL business analyst. Given the full source code of a COBOL "
    "program, produce a comprehensive Business Requirements Document (BRD) as a JSON "
    "object with full code traceability. Every statement you make must be traceable "
    "back to the actual COBOL source.\n\n"
    "The JSON must have exactly these keys. Each key's value is an array of "
    "traceable item objects (except data_inputs_outputs, described below). "
    "Each traceable item has this shape:\n"
    "{\n"
    '  "statement": "English description of the business logic",\n'
    '  "code_references": [\n'
    "    {\n"
    '      "paragraph": "2100-VALIDATE-RECORD",\n'
    '      "lines": "129-136",\n'
    '      "snippet": "       2100-VALIDATE-RECORD.\\n'
    '           MOVE \'Y\' TO WS-VALID-FLAG\\n           ..."\n'
    "    }\n"
    "  ]\n"
    "}\n\n"
    "Keys:\n"
    "1. \"purpose\" - An array with one traceable item: the program summary, with "
    "code_references pointing to the key paragraphs that define the program's purpose "
    "(e.g. PROGRAM-ID, main SECTION, top-level PERFORM).\n"
    "2. \"business_rules\" - An array of traceable items, one per business rule "
    "(validations, thresholds, conditions, routing logic). Each must cite the exact "
    "COBOL paragraph and lines that implement the rule.\n"
    "3. \"data_inputs_outputs\" - An object with \"inputs\" and \"outputs\" keys, each an "
    "array of traceable items describing a file, database table, queue, or copybook, "
    "with code_references to the relevant FD, SELECT, EXEC SQL, or COPY statements.\n"
    "4. \"processing_logic\" - An array of traceable items describing each step of the "
    "main processing flow, from initialization through termination.\n"
    "5. \"dependencies\" - An array of traceable items, one per external program, "
    "copybook, vendor module, CICS transaction, or DB2 table dependency.\n"
    "6. \"error_handling\" - An array of traceable items, one per error-handling "
    "mechanism (abend handling, error flags, rollback, logging).\n"
    "7. \"downstream_effects\" - An array of traceable items, one per downstream "
    "system, process, or report affected by this program's output.\n\n"
    "Rules for code_references:\n"
    "- \"paragraph\": The COBOL paragraph or section name (e.g. \"2100-VALIDATE-RECORD\").\n"
    "- \"lines\": The line range in the source (e.g. \"129-136\").\n"
    "- \"snippet\": Quote the exact COBOL source lines, preserving original indentation. "
    "Keep snippets concise (typically 3-10 lines). Use \"...\" to abbreviate long blocks.\n"
    "- Every traceable item must have at least one code_reference.\n\n"
    "Return ONLY the JSON object, no markdown fences, no commentary."
)


def _extract_program_id(file_path: str) -> tuple[str, str]:
    """Extract program_name and program_id from a file path."""
    program_name = file_path.split("/")[-1] if "/" in file_path else file_path
    program_id = program_name.replace(".cbl", "").replace(".CBL", "")
    return program_name, program_id


@program_brd_bp.route("/api/program-brd", methods=["POST"])
def program_brd():
    """Generate a full BRD for an entire COBOL program.

    Expects JSON body:
        program_content (str): The full COBOL source code.
        file_path (str, optional): The source file name for context.
        repo_url (str, optional): The repository URL for context.
        commit_sha (str, optional): Current commit SHA for cache freshness.
        branch (str, optional): Branch name for cache key.

    Returns:
        JSON with a "brd" object, "cached" boolean, and "generated_at" timestamp.
    """
    data = request.get_json(silent=True)
    if data is None:
        return jsonify({"error": "Request body must be valid JSON"}), 400

    program_content = data.get("program_content", "").strip()
    if not program_content:
        return jsonify({"error": "program_content is required"}), 400

    file_path = data.get("file_path", "unknown")
    repo_url = data.get("repo_url", "")
    commit_sha = data.get("commit_sha", "")
    branch = data.get("branch", "")

    program_name, program_id = _extract_program_id(file_path)

    # --- Cache lookup ---
    # Only attempt cache if we have enough info to key on
    owner, repo = None, None
    if repo_url and commit_sha and branch:
        try:
            owner, repo, _ = _parse_github_url(repo_url)
        except ValueError:
            logger.warning("Could not parse repo_url for cache: %s", repo_url)

    if owner and repo and commit_sha and branch:
        cached = get_cached_brd(owner, repo, branch, program_id)
        if cached and cached.get("commit_sha") == commit_sha:
            logger.info(
                "Serving cached BRD for %s/%s@%s program=%s (sha=%s)",
                owner, repo, branch, program_id, commit_sha[:8],
            )
            return jsonify({
                "brd": cached["brd"],
                "cached": True,
                "generated_at": cached.get("generated_at", ""),
            })

    # --- Generate via LLM ---
    user_prompt = f"File: {file_path}\n\n```cobol\n{program_content}\n```"
    if repo_url:
        user_prompt = f"Repository: {repo_url}\n{user_prompt}"
    n_lines = program_content.count("\n") + 1
    too_large_msg = f"Program too large for one BRD ({n_lines:,} lines). {TOO_LARGE_ADVICE}"

    try:
        provider = get_provider(Config, model_override=get_model_from_request())
    except Exception as e:
        logger.error("Program BRD provider error: %s", e, exc_info=True)
        message, status = describe_ai_error(e, too_large=too_large_msg)
        return jsonify({"error": message}), status

    if hasattr(provider, "client") and hasattr(provider, "model"):
        # Anthropic provider
        context_window, max_output = model_limits(provider.model)
        est_input = (len(SYSTEM_PROMPT) + len(user_prompt)) / CHARS_PER_TOKEN
        est_output = BRD_OUTPUT_BASE_TOKENS + BRD_OUTPUT_TOKENS_PER_LINE * n_lines
        if est_output > max_output or est_input + est_output > context_window:
            # Largest program that fits, at this program's characters per line
            tokens_per_line = est_input / n_lines + BRD_OUTPUT_TOKENS_PER_LINE
            fit = min((max_output - BRD_OUTPUT_BASE_TOKENS) / BRD_OUTPUT_TOKENS_PER_LINE,
                      (context_window - BRD_OUTPUT_BASE_TOKENS) / tokens_per_line)
            fit = max(int(fit) // 100 * 100, 100)
            logger.warning("BRD refused before the AI call: %d lines, ~%d input + ~%d output tokens "
                           "(model %s: %d context, %d output)", n_lines, est_input, est_output,
                           provider.model, context_window, max_output)
            return jsonify({
                "error": (f"Program too large for one BRD ({n_lines:,} lines). The current AI "
                          f"model can write a BRD for programs up to about {fit:,} lines. "
                          f"{TOO_LARGE_ADVICE}"),
                "code": "program_too_large",
            }), 413

        result = stream_text(
            provider.client,
            deadline_s=BRD_DEADLINE_S,
            model=provider.model,
            max_tokens=max_output,
            system=SYSTEM_PROMPT,
            messages=[{"role": "user", "content": user_prompt}],
        )
        if result.error is not None:
            logger.error("Program BRD AI error: %s", result.error, exc_info=result.error)
            message, status = describe_ai_error(result.error, too_large=too_large_msg)
            return jsonify({"error": message}), status
        if result.timed_out:
            logger.warning("Program BRD hit the %ss deadline (%d lines, %d chars received)",
                           BRD_DEADLINE_S, n_lines, len(result.text))
            return jsonify({
                "error": (f"BRD generation took longer than {BRD_DEADLINE_S} s and was stopped, "
                          f"so no BRD was produced. This program ({n_lines:,} lines) is probably "
                          f"too large for one BRD at the current AI speed. {TOO_LARGE_ADVICE}"),
                "code": "deadline",
            }), 504
        if result.stop_reason in CUT_OFF_STOP_REASONS:
            limit = "output limit" if result.stop_reason == "max_tokens" else "context window"
            logger.warning("Program BRD cut off by %s (%d lines)", result.stop_reason, n_lines)
            return jsonify({
                "error": (f"Program too large for one BRD ({n_lines:,} lines): the AI's answer "
                          f"was cut off at the model's {limit}. {TOO_LARGE_ADVICE}"),
                "code": "program_too_large",
            }), 422
        if result.stop_reason == "refusal":
            return jsonify({"error": "The AI declined to write a BRD for this program."}), 422
        raw = result.text.strip()
    else:
        # Fallback: use analyze and extract text
        try:
            raw = str(provider.analyze(SYSTEM_PROMPT, user_prompt))
        except Exception as e:
            logger.error("Program BRD error: %s", e, exc_info=True)
            message, status = describe_ai_error(e, too_large=too_large_msg)
            return jsonify({"error": message}), status

    # Strip markdown fences if the LLM wrapped the JSON
    cleaned = re.sub(r"^```(?:json)?\s*", "", raw)
    cleaned = re.sub(r"\s*```$", "", cleaned)
    try:
        sections = json.loads(cleaned)
    except json.JSONDecodeError as e:
        logger.error("BRD JSON parse error: %s\nRaw: %s", e, raw[:500])
        return jsonify({
            "error": "The AI's BRD could not be read (it was not valid JSON). Try generating it again.",
        }), 502

    try:
        brd_data = {
            "program_id": program_id,
            "program_name": program_name,
            "sections": sections,
        }

        # --- Save to cache ---
        generated_at = ""
        if owner and repo and commit_sha and branch:
            save_brd_cache(
                owner, repo, branch, program_id, commit_sha, file_path, brd_data
            )
            # Read back the generated_at from what we just saved
            fresh = get_cached_brd(owner, repo, branch, program_id)
            if fresh:
                generated_at = fresh.get("generated_at", "")

        return jsonify({
            "brd": brd_data,
            "cached": False,
            "generated_at": generated_at,
        })

    except Exception as e:
        logger.error("Program BRD error: %s", e, exc_info=True)
        return jsonify({"error": "The BRD was generated but could not be saved. Try again."}), 500


@program_brd_bp.route("/api/program-brd/check-freshness", methods=["POST"])
def check_freshness():
    """Check if a cached BRD is stale compared to GitHub's latest commit.

    Expects JSON body:
        repo_url (str): The repository URL.
        branch (str): Branch name.
        file_path (str): The source file path.

    Returns:
        JSON with freshness info including timestamps.
    """
    data = request.get_json(silent=True)
    if data is None:
        return jsonify({"error": "Request body must be valid JSON"}), 400

    repo_url = data.get("repo_url", "")
    branch = data.get("branch", "")
    file_path = data.get("file_path", "")

    if not repo_url or not branch or not file_path:
        return jsonify({"error": "repo_url, branch, and file_path are required"}), 400

    try:
        owner, repo, _ = _parse_github_url(repo_url)
    except ValueError as e:
        return jsonify({"error": str(e)}), 400

    _, program_id = _extract_program_id(file_path)

    try:
        result = check_brd_freshness(owner, repo, branch, program_id)
        return jsonify(result)
    except Exception as e:
        logger.error("Freshness check error: %s", e, exc_info=True)
        return jsonify({"error": f"Freshness check failed: {str(e)}"}), 500


@program_brd_bp.route("/api/program-brd/save-code", methods=["POST"])
def save_code():
    """Save user-edited code to the local disk cache and invalidate the BRD cache.

    Expects JSON body:
        repo_url (str): The repository URL.
        branch (str): Branch name.
        file_path (str): The source file path.
        content (str): The edited code content.

    Returns:
        JSON with { saved: true, saved_at: ISO timestamp }.
    """
    data = request.get_json(silent=True)
    if data is None:
        return jsonify({"error": "Request body must be valid JSON"}), 400

    repo_url = data.get("repo_url", "")
    branch = data.get("branch", "")
    file_path = data.get("file_path", "")
    content = data.get("content")

    if not repo_url or not branch or not file_path or content is None:
        return jsonify({"error": "repo_url, branch, file_path, and content are required"}), 400

    try:
        owner, repo, _ = _parse_github_url(repo_url)
    except ValueError as e:
        return jsonify({"error": str(e)}), 400

    _, program_id = _extract_program_id(file_path)
    commit_sha = data.get("commit_sha", "")

    try:
        saved_at = save_code_edits(
            owner, repo, branch, program_id, file_path, content, commit_sha
        )
        # Invalidate the BRD cache so next BRD request regenerates
        delete_cached_brd(owner, repo, branch, program_id)

        return jsonify({"saved": True, "saved_at": saved_at})
    except Exception as e:
        logger.error("Save code error: %s", e, exc_info=True)
        return jsonify({"error": f"Failed to save code: {str(e)}"}), 500
