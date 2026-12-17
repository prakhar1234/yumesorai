"""Routes for the program BRD (Business Requirements Document) endpoint."""

import json
import logging
import queue
import threading

from flask import Blueprint, Response, jsonify, request, stream_with_context

from config import Config
from services.brd_generation import (
    SECTION_KEYS, SECTION_MAX_TOKENS, SECTION_RULES, build_system_blocks, generate_sections,
    order_sections,
)
from datetime import datetime, timezone

from services.brd_cache import check_brd_freshness, find_cached_brd, github_version, save_brd
from services.business_review_ai import describe_ai_error, model_limits
from services.github_files import _parse_github_url
from services.line_refs import number_lines, reanchor_brd_sections
from services.llm_provider import get_provider, get_model_from_request
from services.user_errors import combine_failures, user_error

logger = logging.getLogger(__name__)

program_brd_bp = Blueprint("program_brd", __name__)

# Size check before calling the AI. Every section call sends the whole
# numbered program, so it must fit the model's context window together with
# one section's output. Input is estimated at 4 characters per token.
CHARS_PER_TOKEN = 4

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
    "The source is shown with each line prefixed by its line number as 'Lnnn: '.\n\n"
    "Rules for code_references:\n"
    "- \"paragraph\": The COBOL paragraph or section name (e.g. \"2100-VALIDATE-RECORD\").\n"
    "- \"lines\": The line range taken from the 'Lnnn:' prefixes (e.g. \"129-136\"). "
    "Never count lines yourself and never use sequence numbers printed in columns 1-6 or 73-80.\n"
    "- \"snippet\": Quote the exact COBOL source lines verbatim, WITHOUT the 'Lnnn: ' prefix, "
    "preserving original indentation. Do not reflow or merge lines. "
    "Keep snippets concise (typically 3-10 lines). Use \"...\" on its own line to abbreviate long blocks.\n"
    "- Every traceable item must have at least one code_reference.\n\n"
    "Return ONLY the JSON object, no markdown fences, no commentary."
)


def _verify_line_references(brd: dict, program_content: str) -> dict:
    """Return a copy of ``brd`` whose code references point at the real lines.

    Each reference's ``lines`` is set from where its quoted snippet actually is
    in ``program_content``; references whose snippet cannot be found keep the
    model's numbers and get ``verified: False``. Never raises: on any error the
    BRD is returned unchanged.
    """
    try:
        sections, stats = reanchor_brd_sections(brd.get("sections", {}), program_content)
        return {**brd, "sections": sections, "line_check": stats}
    except Exception as e:  # pragma: no cover - defensive
        logger.warning("Line reference verification failed: %s", e)
        return brd


def _extract_program_id(file_path: str) -> tuple[str, str]:
    """Extract program_name and program_id from a file path."""
    program_name = file_path.split("/")[-1] if "/" in file_path else file_path
    program_id = program_name.replace(".cbl", "").replace(".CBL", "")
    return program_name, program_id


class _BrdRequest:
    """A parsed BRD request (shared by the JSON and the streaming routes)."""

    def __init__(self, data: dict):
        self.program_content = data.get("program_content", "")
        self.file_path = data.get("file_path", "unknown")
        self.repo_url = data.get("repo_url", "")
        self.commit_sha = data.get("commit_sha", "")
        self.branch = data.get("branch", "")
        # Set by the browser when the user changed this file in Business Review
        self.edited = data.get("edited")
        self.program_name, self.program_id = _extract_program_id(self.file_path)
        self.owner, self.repo = None, None
        if self.repo_url and self.branch:
            try:
                self.owner, self.repo, _ = _parse_github_url(self.repo_url)
            except ValueError:
                logger.warning("Could not parse repo_url for cache: %s", self.repo_url)

    @property
    def cacheable(self) -> bool:
        # The cache key is the analysed code itself, so no commit is needed
        return bool(self.owner and self.repo and self.branch)

    def github_code(self) -> tuple[str | None, str]:
        """(GitHub's content of this file, commit) from the source cache, or (None, "")."""
        gh = github_version(self.owner, self.repo, self.branch) if self.cacheable else None
        if not gh:
            return None, ""
        return gh[0].get(self.file_path), gh[1]

    @property
    def from_edits(self) -> bool:
        if isinstance(self.edited, bool):
            return self.edited
        github_content, _ = self.github_code()
        return github_content is not None and github_content != self.program_content


def _parse_brd_request():
    """Return (_BrdRequest, None) or (None, error_response)."""
    data = request.get_json(silent=True)
    if data is None:
        return None, (jsonify({"error": "Request body must be valid JSON"}), 400)
    # Keep the content exactly as shown in the code viewer: stripping leading
    # blank lines would shift every line number by that many lines.
    content = data.get("program_content", "")
    if not isinstance(content, str) or not content.strip():
        return None, (jsonify({"error": "program_content is required"}), 400)
    return _BrdRequest(data), None


def _cached_brd_response(req: _BrdRequest) -> dict | None:
    """The cached BRD for exactly this code, re-anchored, or None."""
    if not req.cacheable:
        return None
    cached = find_cached_brd(req.owner, req.repo, req.branch, req.file_path, req.program_content)
    if not cached:
        return None
    logger.info(
        "Serving cached BRD for %s/%s %s (%s)",
        req.owner, req.repo, req.file_path,
        "edited code" if cached.get("from_edits") else f"commit {cached.get('commit_sha', '')[:8]}",
    )
    # Re-anchor on every serve so BRDs cached before line verification
    # existed are corrected too (cheap and deterministic, no LLM call).
    return {
        "brd": _verify_line_references(cached["brd"], req.program_content),
        "cached": True,
        "generated_at": cached.get("generated_at", ""),
        "from_edits": bool(cached.get("from_edits")),
    }


def _section_events(req: _BrdRequest, provider):
    """Yield ("section", key, value) or ("section_error", key, message) as sections finish."""
    if hasattr(provider, "client") and hasattr(provider, "model"):
        # Anthropic provider: one call per section, run in parallel over a cached program prefix.
        blocks = build_system_blocks(number_lines(req.program_content), req.file_path, req.repo_url)
        for key, value, error, _stats in generate_sections(provider.client, provider.model, blocks):
            if error:
                yield "section_error", key, error
            else:
                fixed = _verify_line_references({"sections": {key: value}}, req.program_content)
                yield "section", key, fixed["sections"][key]
        return

    # Other providers: one call for the whole BRD (previous behaviour).
    user_prompt = f"File: {req.file_path}\n\n```cobol\n{number_lines(req.program_content)}\n```"
    if req.repo_url:
        user_prompt = f"Repository: {req.repo_url}\n{user_prompt}"
    result = provider.analyze(SYSTEM_PROMPT, user_prompt)
    sections = result if isinstance(result, dict) else json.loads(str(result))
    for key, value in order_sections(sections).items():
        fixed = _verify_line_references({"sections": {key: value}}, req.program_content)
        yield "section", key, fixed["sections"][key]


def _finish_brd(req: _BrdRequest, sections: dict, failed: dict) -> dict:
    """Assemble the BRD, verify line references, and cache it if every section succeeded."""
    brd_data = _verify_line_references({
        "program_id": req.program_id,
        "program_name": req.program_name,
        "sections": order_sections(sections),
    }, req.program_content)

    generated_at = ""
    from_edits = req.from_edits
    if req.cacheable and not failed:
        github_content, github_commit = req.github_code()
        # A commit is recorded only when the code is GitHub's own (it drives freshness)
        commit = github_commit if github_content == req.program_content else ""
        entry = save_brd(req.owner, req.repo, req.branch, req.file_path, req.program_content,
                         brd_data, commit, from_edits)
        generated_at = entry["generated_at"]

    return {"brd": brd_data, "cached": False, "generated_at": generated_at,
            "failed_sections": {k: p["error"] for k, p in failed.items()}, "from_edits": from_edits}


def _too_large_message(req: _BrdRequest) -> str:
    n_lines = len(req.program_content.split("\n"))
    return f"Program too large for one BRD ({n_lines:,} lines). {TOO_LARGE_ADVICE}"


def _too_large_payload(req: _BrdRequest, provider) -> dict | None:
    """A 413 payload when the program cannot fit the model, checked before any AI call."""
    if not (hasattr(provider, "client") and hasattr(provider, "model")):
        return None
    context_window, max_output = model_limits(provider.model)
    output = min(SECTION_MAX_TOKENS, max_output)
    program = number_lines(req.program_content)
    est_input = (len(SECTION_RULES) + len(program) + 500) / CHARS_PER_TOKEN
    if est_input + output <= context_window:
        return None
    n_lines = len(req.program_content.split("\n"))
    # Largest program that fits, at this program's characters per line
    fit = max(int((context_window - output) / (est_input / n_lines)) // 100 * 100, 100)
    logger.warning("BRD refused before the AI call: %d lines, ~%d input + %d output tokens "
                   "(model %s: %d context)", n_lines, est_input, output, provider.model, context_window)
    return {
        "error": (f"Program too large for one BRD ({n_lines:,} lines). The current AI "
                  f"model can write a BRD for programs up to about {fit:,} lines. "
                  f"{TOO_LARGE_ADVICE}"),
        "code": "program_too_large",
        "retryable": False,
        "ref": "",
    }


def _section_failure(key: str, error, req: _BrdRequest | None = None) -> dict:
    """Safe payload for a section that failed (the details go to the server log)."""
    exc = error if isinstance(error, BaseException) else RuntimeError(str(error))
    if req is not None:
        message, status = describe_ai_error(exc, too_large=_too_large_message(req))
        if status == 413:
            logger.warning("BRD section %s: program too large for the AI: %s", key, exc)
            return {"error": message, "code": "program_too_large", "retryable": False, "ref": ""}
    return user_error(exc, f"BRD section {key}")[0]


def _failure_payload(failed: dict) -> dict:
    """One safe message for a BRD where every section failed."""
    return combine_failures(list(failed.values()))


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
        JSON with a "brd" object, "cached" boolean, "generated_at" timestamp and
        "failed_sections" (section -> error) when some sections could not be generated.
    """
    req, error = _parse_brd_request()
    if error:
        return error

    cached = _cached_brd_response(req)
    if cached:
        return jsonify(cached)

    try:
        provider = get_provider(Config, model_override=get_model_from_request())
        too_large = _too_large_payload(req, provider)
        if too_large:
            return jsonify(too_large), 413
        sections, failed = {}, {}
        for kind, key, payload in _section_events(req, provider):
            if kind == "section":
                sections[key] = payload
            else:
                failed[key] = _section_failure(key, payload, req)
        if not sections:
            return jsonify(_failure_payload(failed)), 502
        return jsonify(_finish_brd(req, sections, failed))
    except Exception as e:
        payload, status = user_error(e, "BRD generation")
        return jsonify(payload), status


_SSE_HEADERS = {"Cache-Control": "no-cache", "X-Accel-Buffering": "no"}
_KEEPALIVE_S = 15


def _sse(event: str, data: dict) -> str:
    return f"event: {event}\ndata: {json.dumps(data, ensure_ascii=False)}\n\n"


@program_brd_bp.route("/api/program-brd/stream", methods=["POST"])
def program_brd_stream():
    """Same as /api/program-brd, but streams Server-Sent Events.

    Events: "section" {key, value, completed, total} as each section finishes,
    "section_error" {key, error, completed, total}, then "done" with the same
    payload as /api/program-brd, or "error" {error}. A cached BRD is a single "done".
    """
    req, error = _parse_brd_request()
    if error:
        return error

    cached = _cached_brd_response(req)
    if cached:
        return Response(_sse("done", cached), mimetype="text/event-stream", headers=_SSE_HEADERS)

    try:
        # Resolve the provider (it reads the request) before streaming starts.
        provider = get_provider(Config, model_override=get_model_from_request())
    except Exception as e:
        payload, status = user_error(e, "BRD generation")
        return jsonify(payload), status

    too_large = _too_large_payload(req, provider)
    if too_large:
        return jsonify(too_large), 413

    def section_stream():
        """Run generation in a background thread so keep-alives can be sent while waiting."""
        q: queue.Queue = queue.Queue()

        def worker():
            try:
                for item in _section_events(req, provider):
                    q.put(item)
            except Exception as exc:  # surfaced to the client as an "error" event
                q.put(("fatal", None, exc))
            finally:
                q.put(None)

        threading.Thread(target=worker, daemon=True).start()
        while True:
            try:
                item = q.get(timeout=_KEEPALIVE_S)
            except queue.Empty:
                yield ("keepalive", None, None)
                continue
            if item is None:
                return
            yield item

    def events():
        sections, failed = {}, {}
        # Sent at once so response headers go out immediately (the first section
        # can take a while), then a comment every _KEEPALIVE_S while waiting.
        yield _sse("start", {"total": len(SECTION_KEYS)})
        try:
            for kind, key, payload in section_stream():
                if kind == "keepalive":
                    yield ": keep-alive\n\n"
                    continue
                if kind == "fatal":
                    raise payload
                if kind == "section":
                    sections[key] = payload
                    # Line numbers are checked against the source now, so the
                    # partial view never shows the model's guesses as verified.
                    shown = _verify_line_references({"sections": {key: payload}},
                                                    req.program_content)["sections"].get(key, payload)
                    yield _sse("section", {"key": key, "value": shown,
                                           "completed": len(sections) + len(failed), "total": len(SECTION_KEYS)})
                else:
                    failed[key] = _section_failure(key, payload, req)
                    yield _sse("section_error", {"key": key, **failed[key],
                                                 "completed": len(sections) + len(failed), "total": len(SECTION_KEYS)})
            if not sections:
                yield _sse("error", _failure_payload(failed))
                return
            yield _sse("done", _finish_brd(req, sections, failed))
        except Exception as e:
            yield _sse("error", user_error(e, "BRD generation")[0])

    return Response(stream_with_context(events()), mimetype="text/event-stream", headers=_SSE_HEADERS)


@program_brd_bp.route("/api/program-brd/check-freshness", methods=["POST"])
def check_freshness():
    """Check if a cached BRD is stale because its program changed on GitHub.

    Expects JSON body:
        repo_url (str): The repository URL.
        branch (str): Branch name.
        file_path (str): The source file path.
        cache_only (bool, optional): Only report whether a cached BRD exists
            (and when it was generated), without asking GitHub.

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
        program_content = data.get("program_content")
        result = check_brd_freshness(
            owner, repo, branch, program_id, file_path=file_path,
            program_content=program_content if isinstance(program_content, str) else None,
            check_github=data.get("cache_only") is not True,
        )
        return jsonify(result)
    except Exception as e:
        payload, status = user_error(e, "BRD freshness check")
        return jsonify(payload), status


@program_brd_bp.route("/api/program-brd/save-code", methods=["POST"])
def save_code():
    """Kept so older web builds don't fail; it stores nothing.

    Business Review edits now apply to the user's session only. Writing them to a
    shared server folder (never read back, visible to every user) and deleting
    the cached BRD is what let edited code be served as the GitHub version.
    """
    data = request.get_json(silent=True)
    if data is None:
        return jsonify({"error": "Request body must be valid JSON"}), 400
    if not data.get("file_path") or data.get("content") is None:
        return jsonify({"error": "file_path and content are required"}), 400
    return jsonify({"saved": True, "stored": False,
                    "saved_at": datetime.now(timezone.utc).isoformat()})
