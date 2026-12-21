"""Routes for the program BRD (Business Requirements Document) endpoint."""

import json
import logging
import re
import threading
import time
from concurrent.futures import ThreadPoolExecutor, as_completed

from flask import Blueprint, Response, jsonify, request, stream_with_context

from config import Config
from services.brd_cache import (
    get_cached_brd, save_brd_cache, check_brd_freshness, delete_cached_brd,
    find_cached_chunk_brd, save_chunk_brd,
)
from services.brd_memory import ChunkMemory, build_chunked_system_blocks
from services.brd_merger import merge_brd_sections
from services.cobol_chunker import needs_chunking, chunk_program
from services.code_edits_cache import save_code_edits
from services.github_files import _parse_github_url
from services.llm_provider import get_provider, get_model_from_request

logger = logging.getLogger(__name__)

program_brd_bp = Blueprint("program_brd", __name__)

SECTION_KEYS = [
    "purpose",
    "business_rules",
    "data_inputs_outputs",
    "processing_logic",
    "dependencies",
    "error_handling",
    "downstream_effects",
]

SECTION_DESCRIPTIONS = {
    "purpose": (
        'An array with one traceable item: the program summary, with code_references '
        'pointing to the key paragraphs that define the program\'s purpose (e.g. PROGRAM-ID, '
        'main SECTION, top-level PERFORM).'
    ),
    "business_rules": (
        'An array of traceable items, one per business rule (validations, thresholds, '
        'conditions, routing logic). Each must cite the exact COBOL paragraph and lines '
        'that implement the rule.'
    ),
    "data_inputs_outputs": (
        'An object with "inputs" and "outputs" keys, each an array of traceable items '
        'describing a file, database table, queue, or copybook, with code_references to the '
        'relevant FD, SELECT, EXEC SQL, or COPY statements.'
    ),
    "processing_logic": (
        'An array of traceable items describing each step of the main processing flow, '
        'from initialization through termination.'
    ),
    "dependencies": (
        'An array of traceable items, one per external program, copybook, vendor module, '
        'CICS transaction, or DB2 table dependency.'
    ),
    "error_handling": (
        'An array of traceable items, one per error-handling mechanism (abend handling, '
        'error flags, rollback, logging).'
    ),
    "downstream_effects": (
        'An array of traceable items, one per downstream system, process, or report '
        'affected by this program\'s output.'
    ),
}

# Per-section system rules (shared prefix for all 7 calls; the program is cached)
SECTION_RULES = (
    "You are a senior COBOL business analyst writing one section of a Business "
    "Requirements Document (BRD) for the COBOL program below, with full code "
    "traceability. Every statement must be traceable back to the actual COBOL source.\n\n"
    "Each traceable item has this shape:\n"
    "{\n"
    '  "statement": "English description of the business logic",\n'
    '  "code_references": [\n'
    '    {"paragraph": "2100-VALIDATE-RECORD", "lines": "129-131", '
    '"snippet": "       2100-VALIDATE-RECORD.\\n           MOVE \'Y\' TO WS-VALID-FLAG"}\n'
    "  ]\n"
    "}\n\n"
    "The full BRD has these sections (you will be asked for exactly one of them; "
    "keep to its scope so sections do not repeat each other):\n"
    + "".join(f'- "{key}": {desc}\n' for key, desc in SECTION_DESCRIPTIONS.items())
    + "\nThe source is shown with each line prefixed by its line number as 'Lnnn: '.\n\n"
    "Rules for code_references:\n"
    '- "paragraph": The COBOL paragraph or section name.\n'
    '- "lines": The line range taken from the \'Lnnn:\' prefixes (e.g. "129-131"). '
    "Never count lines yourself and never use sequence numbers printed in columns 1-6 or 73-80.\n"
    '- "snippet": 1 to 3 consecutive source lines quoted verbatim, WITHOUT the \'Lnnn: \' '
    "prefix, preserving original indentation; the first line must be the first line of the "
    "range. Do not reflow, merge or abbreviate lines.\n"
    "- Every traceable item must have at least one code_reference.\n"
)

# Legacy full-program system prompt (for single-pass fallback)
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

SECTION_MAX_TOKENS = 16000
# Started first so prompt-cache is written before the other 6 read it
FIRST_SECTION = "business_rules"
# How long to wait for the first call's first token before starting the rest
FIRST_TOKEN_TIMEOUT_S = 90

# Maximum number of chunks we'll attempt (prevents runaway on enormous programs)
MAX_CHUNKS = 20


def _extract_program_id(file_path: str) -> tuple[str, str]:
    """Extract program_name and program_id from a file path."""
    program_name = file_path.split("/")[-1] if "/" in file_path else file_path
    program_id = program_name.replace(".cbl", "").replace(".CBL", "")
    return program_name, program_id


def _number_lines_offset(content: str, start_line: int) -> str:
    """Number lines starting from start_line so chunk lines map to original program.

    Prefixes each line with 'Lnnn: ' where nnn is the original line number.
    """
    numbered = []
    for i, line in enumerate(content.splitlines()):
        numbered.append(f"L{start_line + i}: {line}")
    return "\n".join(numbered)


def _section_prompt(key: str) -> str:
    """Build the user prompt asking the LLM for exactly one BRD section."""
    return (
        f'Write only the "{key}" section. Return ONLY a JSON object of the form '
        f'{{"{key}": ...}} with no other keys, no markdown fences and no commentary.'
    )


def _parse_section(key: str, raw: str):
    """Extract the section value from the model's JSON reply."""
    cleaned = re.sub(r"^```(?:json)?\s*", "", raw.strip())
    cleaned = re.sub(r"\s*```$", "", cleaned)
    data = json.loads(cleaned)
    if isinstance(data, dict) and key in data:
        return data[key]
    if isinstance(data, list):
        return data
    if key == "data_inputs_outputs" and isinstance(data, dict) and ("inputs" in data or "outputs" in data):
        return data
    raise ValueError(f'reply has no "{key}" section')


def _run_one_section(client, model, system_blocks, key, signal_event=None):
    """Run a single section LLM call. Returns (key, value, error).

    If signal_event is provided, sets it once the first token streams
    (so other sections know the prompt cache is warm).
    """
    started = time.monotonic()
    try:
        chunks: list[str] = []
        with client.messages.stream(
            model=model,
            max_tokens=SECTION_MAX_TOKENS,
            system=system_blocks,
            messages=[{"role": "user", "content": _section_prompt(key)}],
        ) as stream:
            for text in stream.text_stream:
                if signal_event is not None and not signal_event.is_set():
                    signal_event.set()
                chunks.append(text)
        elapsed = round(time.monotonic() - started, 2)
        value = _parse_section(key, "".join(chunks))
        logger.info("BRD section %s: ok (%.1fs)", key, elapsed)
        return key, value, None
    except Exception as e:
        elapsed = round(time.monotonic() - started, 2)
        logger.error("BRD section %s: failed (%.1fs): %s", key, elapsed, e)
        return key, None, str(e)
    finally:
        if signal_event is not None:
            signal_event.set()


def _build_system_blocks(numbered_program: str, file_path: str, repo_url: str,
                         extra_context: str = "") -> list[dict]:
    """Build system blocks for per-section calls. The program block uses prompt caching."""
    rules = SECTION_RULES
    if extra_context:
        rules = rules + "\n" + extra_context

    header = f"Repository: {repo_url}\n" if repo_url else ""
    return [
        {"type": "text", "text": rules},
        {
            "type": "text",
            "text": f"{header}File: {file_path}\n\n```cobol\n{numbered_program}\n```",
            "cache_control": {"type": "ephemeral"},
        },
    ]


def _generate_single_pass(provider, program_content, file_path, repo_url):
    """Run the original single-pass BRD generation (for small programs).

    Returns the parsed sections dict.
    """
    user_prompt = f"File: {file_path}\n\n```cobol\n{program_content}\n```"
    if repo_url:
        user_prompt = f"Repository: {repo_url}\n{user_prompt}"

    if hasattr(provider, "client") and hasattr(provider, "model"):
        collected = []
        with provider.client.messages.stream(
            model=provider.model,
            max_tokens=65536,
            system=SYSTEM_PROMPT,
            messages=[{"role": "user", "content": user_prompt}],
        ) as stream:
            for text in stream.text_stream:
                collected.append(text)
        raw = "".join(collected).strip()
    else:
        result = provider.analyze(SYSTEM_PROMPT, user_prompt)
        raw = str(result)

    cleaned = re.sub(r"^```(?:json)?\s*", "", raw)
    cleaned = re.sub(r"\s*```$", "", cleaned)
    return json.loads(cleaned)


def _generate_chunk_parallel(client, model, chunk, memory, file_path, repo_url, on_section=None):
    """Generate BRD sections for a single chunk using 7 parallel section calls.

    Args:
        client: Anthropic client.
        model: Model name.
        chunk: The Chunk dataclass.
        memory: ChunkMemory from previous chunks.
        file_path: Original file path.
        repo_url: Repository URL.
        on_section: Optional callback(key, value, error) called as each section finishes.

    Returns:
        Assembled sections dict for this chunk.
    """
    from services.brd_memory import build_chunked_system_blocks as _build_memory_context

    numbered_content = _number_lines_offset(chunk.content, chunk.start_line)

    # Build the memory/chunk context as extra text
    memory_text = memory.to_prompt_text()
    chunk_context = (
        f"\n--- CHUNK CONTEXT ---\n"
        f"This is chunk {chunk.index + 1} of {chunk.total_chunks}, "
        f"covering lines {chunk.start_line}-{chunk.end_line} of the original program.\n"
        f"Structural context: {chunk.structural_context}\n"
        f"IMPORTANT: Use line numbers from the 'Lnnn:' prefixes — "
        f"these are the original program line numbers. "
        f"Lines in this chunk range from L{chunk.start_line} to L{chunk.end_line}.\n"
        f"--- END CHUNK CONTEXT ---\n"
    )
    if memory_text:
        chunk_context = chunk_context + "\n" + memory_text

    system_blocks = _build_system_blocks(numbered_content, file_path, repo_url, chunk_context)

    first_token = threading.Event()
    sections = {}

    with ThreadPoolExecutor(max_workers=len(SECTION_KEYS)) as pool:
        # Start the first section alone (writes the prompt cache)
        futures = [pool.submit(_run_one_section, client, model, system_blocks,
                               FIRST_SECTION, first_token)]
        # Wait for first token or timeout, then start the rest
        first_token.wait(timeout=FIRST_TOKEN_TIMEOUT_S)
        futures += [
            pool.submit(_run_one_section, client, model, system_blocks, key, None)
            for key in SECTION_KEYS if key != FIRST_SECTION
        ]

        for future in as_completed(futures):
            key, value, error = future.result()
            if on_section:
                on_section(key, value, error)
            if value is not None:
                sections[key] = value

    return sections


def _sse_event(event: str, data: dict) -> str:
    """Format a Server-Sent Event."""
    return f"event: {event}\ndata: {json.dumps(data)}\n\n"


def _generate_chunked_sse(provider, program_content, file_path, repo_url,
                          owner, repo, program_id, program_name, commit_sha, branch):
    """Generator that yields SSE events for chunked BRD generation.

    Processes chunks sequentially (each needs memory from previous).
    Within each chunk, 7 sections run in parallel with per-section SSE events,
    so the user sees results within ~10-15s instead of waiting for the full chunk.
    """
    chunks = chunk_program(program_content)

    if len(chunks) > MAX_CHUNKS:
        yield _sse_event("error", {
            "error": f"Program requires {len(chunks)} chunks, exceeding maximum of {MAX_CHUNKS}. "
                     "Program may be too large for analysis."
        })
        return

    total_chunks = len(chunks)
    yield _sse_event("start", {
        "total": 7,
        "chunked": True,
        "total_chunks": total_chunks,
    })

    memory = ChunkMemory()
    chunk_sections_list: list[dict] = []

    # Check that we have an Anthropic provider for parallel section calls
    is_anthropic = hasattr(provider, "client") and hasattr(provider, "model")

    for chunk in chunks:
        yield _sse_event("chunk_start", {
            "chunk": chunk.index,
            "total_chunks": total_chunks,
            "lines": f"{chunk.start_line}-{chunk.end_line}",
            "context": chunk.structural_context,
        })

        # Check chunk cache for resumption
        cached_sections = None
        if owner and repo:
            cached_sections = find_cached_chunk_brd(
                owner, repo, file_path, program_content, chunk.index
            )

        if cached_sections:
            logger.info(
                "Using cached chunk %d for %s/%s file=%s",
                chunk.index, owner, repo, file_path,
            )
            sections = cached_sections
            # Emit cached sections as chunk_section events
            for i, (key, value) in enumerate(sections.items()):
                yield _sse_event("chunk_section", {
                    "key": key,
                    "chunk": chunk.index,
                    "completed": i + 1,
                    "total": len(sections),
                })
        elif is_anthropic:
            # --- Parallel 7-section generation (fast: ~30s to first result) ---
            import queue as _queue
            section_queue = _queue.Queue()

            def _on_section(key, value, error):
                section_queue.put((key, value, error))

            # Run in a background thread so we can yield SSE events as they arrive
            import threading as _threading
            sections = {}
            section_errors = {}

            def _worker():
                try:
                    result = _generate_chunk_parallel(
                        provider.client, provider.model, chunk, memory,
                        file_path, repo_url, on_section=_on_section,
                    )
                    # Put a sentinel
                    section_queue.put(None)
                except Exception as exc:
                    section_queue.put(("__fatal__", None, str(exc)))
                    section_queue.put(None)

            worker_thread = _threading.Thread(target=_worker, daemon=True)
            worker_thread.start()

            completed_count = 0
            while True:
                try:
                    item = section_queue.get(timeout=15)
                except _queue.Empty:
                    # Send keepalive while waiting
                    yield ": keep-alive\n\n"
                    continue

                if item is None:
                    break

                key, value, error = item
                if key == "__fatal__":
                    yield _sse_event("chunk_error", {
                        "chunk": chunk.index,
                        "error": f"Chunk {chunk.index + 1} failed: {error}",
                    })
                    break

                completed_count += 1
                if error:
                    section_errors[key] = error
                    yield _sse_event("chunk_section_error", {
                        "key": key,
                        "chunk": chunk.index,
                        "error": error,
                        "completed": completed_count,
                        "total": len(SECTION_KEYS),
                    })
                else:
                    sections[key] = value
                    yield _sse_event("chunk_section", {
                        "key": key,
                        "chunk": chunk.index,
                        "completed": completed_count,
                        "total": len(SECTION_KEYS),
                    })

            worker_thread.join(timeout=5)

            # Cache the chunk result
            if sections and owner and repo:
                save_chunk_brd(
                    owner, repo, file_path, program_content,
                    chunk.index, sections,
                )
        else:
            # Fallback: single-call generation for non-Anthropic providers
            try:
                numbered_content = _number_lines_offset(chunk.content, chunk.start_line)
                system_prompt = build_chunked_system_blocks(
                    numbered_content, file_path, repo_url, chunk, memory, SECTION_RULES
                )
                user_prompt = f"File: {file_path}\n\n```cobol\n{numbered_content}\n```"
                if repo_url:
                    user_prompt = f"Repository: {repo_url}\n{user_prompt}"
                result = provider.analyze(system_prompt, user_prompt)
                sections = result if isinstance(result, dict) else json.loads(str(result))
                if owner and repo:
                    save_chunk_brd(
                        owner, repo, file_path, program_content,
                        chunk.index, sections,
                    )
            except Exception as e:
                logger.error("Chunk %d generation error: %s", chunk.index, e, exc_info=True)
                yield _sse_event("chunk_error", {
                    "chunk": chunk.index,
                    "error": f"Chunk {chunk.index + 1} failed: {str(e)}",
                })
                sections = {}

        # Update memory with this chunk's discoveries
        memory.update_from_sections(sections)
        chunk_sections_list.append(sections)

        yield _sse_event("chunk_done", {
            "chunk": chunk.index,
            "chunks_completed": chunk.index + 1,
            "total_chunks": total_chunks,
        })

    # --- Merge phase ---
    yield _sse_event("merging", {"total_chunks": total_chunks})

    merged_sections = merge_brd_sections(chunk_sections_list)

    brd_data = {
        "program_id": program_id,
        "program_name": program_name,
        "sections": merged_sections,
        "chunked": True,
        "total_chunks": total_chunks,
    }

    # Save final merged BRD to cache
    generated_at = ""
    if owner and repo and commit_sha and branch:
        save_brd_cache(
            owner, repo, branch, program_id, commit_sha, file_path, brd_data
        )
        fresh = get_cached_brd(owner, repo, branch, program_id)
        if fresh:
            generated_at = fresh.get("generated_at", "")

    # Emit final sections as standard events (backward-compatible)
    section_keys = list(merged_sections.keys())
    for i, key in enumerate(section_keys):
        yield _sse_event("section", {
            "key": key,
            "value": merged_sections[key],
            "completed": i + 1,
            "total": len(section_keys),
        })

    yield _sse_event("done", {
        "brd": brd_data,
        "cached": False,
        "generated_at": generated_at,
    })


@program_brd_bp.route("/api/program-brd", methods=["POST"])
def program_brd():
    """Generate a full BRD for an entire COBOL program.

    Expects JSON body:
        program_content (str): The full COBOL source code.
        file_path (str, optional): The source file name for context.
        repo_url (str, optional): The repository URL for context.
        commit_sha (str, optional): Current commit SHA for cache freshness.
        branch (str, optional): Branch name for cache key.

    For small programs, returns JSON directly.
    For large programs requiring chunking, returns an SSE stream.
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

    # --- Check if chunking is needed ---
    if needs_chunking(program_content):
        logger.info(
            "Program %s requires chunking (%d lines)",
            program_id, program_content.count("\n") + 1,
        )
        try:
            provider = get_provider(Config, model_override=get_model_from_request())
        except Exception as e:
            logger.error("Provider init error: %s", e, exc_info=True)
            return jsonify({"error": f"BRD generation failed: {str(e)}"}), 500

        return Response(
            stream_with_context(_generate_chunked_sse(
                provider, program_content, file_path, repo_url,
                owner, repo, program_id, program_name, commit_sha, branch,
            )),
            mimetype="text/event-stream",
            headers={
                "Cache-Control": "no-cache",
                "X-Accel-Buffering": "no",
            },
        )

    # --- Single-pass generation (unchanged for small programs) ---
    try:
        provider = get_provider(Config, model_override=get_model_from_request())
        sections = _generate_single_pass(provider, program_content, file_path, repo_url)

        brd_data = {
            "program_id": program_id,
            "program_name": program_name,
            "sections": sections,
        }

        generated_at = ""
        if owner and repo and commit_sha and branch:
            save_brd_cache(
                owner, repo, branch, program_id, commit_sha, file_path, brd_data
            )
            fresh = get_cached_brd(owner, repo, branch, program_id)
            if fresh:
                generated_at = fresh.get("generated_at", "")

        return jsonify({
            "brd": brd_data,
            "cached": False,
            "generated_at": generated_at,
        })

    except json.JSONDecodeError as e:
        logger.error("BRD JSON parse error: %s", e)
        return jsonify({"error": f"Failed to parse BRD response as JSON: {str(e)}"}), 502

    except Exception as e:
        logger.error("Program BRD error: %s", e, exc_info=True)
        return jsonify({"error": f"BRD generation failed: {str(e)}"}), 500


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
