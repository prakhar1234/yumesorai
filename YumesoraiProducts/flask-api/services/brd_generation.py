"""Generate a program BRD as parallel per-section LLM calls.

Why: one call writing the whole BRD produced ~7k-15k output tokens in a row,
and nothing could be shown until all of it was done. Here each of the 7
sections is its own call, so the total wait is roughly the slowest section
instead of the sum, and sections can be shown as they finish.

Cost: the program is sent as a cached system block (byte-identical for all 7
calls). The first call writes the cache; the other six start only once its
first token has streamed, so they read the cache instead of paying full price
again (a cache entry becomes readable only after the first response begins
streaming). Snippets are limited to 1-3 lines, which removes much of the
output that used to re-type the program's own code.
"""
from __future__ import annotations

import json
import logging
import re
import threading
import time
from concurrent.futures import ThreadPoolExecutor, as_completed
from typing import Iterator

logger = logging.getLogger(__name__)

# Canonical section order (also the order shown in the UI).
from services.user_errors import AnswerTruncated

SECTION_KEYS = [
    "purpose",
    "business_rules",
    "data_inputs_outputs",
    "processing_logic",
    "dependencies",
    "error_handling",
    "downstream_effects",
]

# Started first: usually the longest section, so it should not wait for others.
FIRST_SECTION = "business_rules"

SECTION_MAX_TOKENS = 16000
# How long to wait for the first call's first token before starting the rest
# anyway (they then simply miss the cache).
FIRST_TOKEN_TIMEOUT_S = 90

SECTION_DESCRIPTIONS = {
    "purpose": (
        "An array with one traceable item: the program summary, with code_references "
        "pointing to the key paragraphs that define the program's purpose (e.g. PROGRAM-ID, "
        "main SECTION, top-level PERFORM)."
    ),
    "business_rules": (
        "An array of traceable items, one per business rule (validations, thresholds, "
        "conditions, routing logic). Each must cite the exact COBOL paragraph and lines "
        "that implement the rule."
    ),
    "data_inputs_outputs": (
        "An object with \"inputs\" and \"outputs\" keys, each an array of traceable items "
        "describing a file, database table, queue, or copybook, with code_references to the "
        "relevant FD, SELECT, EXEC SQL, or COPY statements."
    ),
    "processing_logic": (
        "An array of traceable items describing each step of the main processing flow, "
        "from initialization through termination."
    ),
    "dependencies": (
        "An array of traceable items, one per external program, copybook, vendor module, "
        "CICS transaction, or DB2 table dependency."
    ),
    "error_handling": (
        "An array of traceable items, one per error-handling mechanism (abend handling, "
        "error flags, rollback, logging)."
    ),
    "downstream_effects": (
        "An array of traceable items, one per downstream system, process, or report "
        "affected by this program's output."
    ),
}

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
    + "".join(f"- \"{key}\": {desc}\n" for key, desc in SECTION_DESCRIPTIONS.items())
    + "\nThe source is shown with each line prefixed by its line number as 'Lnnn: '.\n\n"
    "Rules for code_references:\n"
    "- \"paragraph\": The COBOL paragraph or section name.\n"
    "- \"lines\": The line range taken from the 'Lnnn:' prefixes (e.g. \"129-131\"). "
    "Never count lines yourself and never use sequence numbers printed in columns 1-6 or 73-80.\n"
    "- \"snippet\": 1 to 3 consecutive source lines quoted verbatim, WITHOUT the 'Lnnn: ' "
    "prefix, preserving original indentation; the first line must be the first line of the "
    "range. Do not reflow, merge or abbreviate lines.\n"
    "- Every traceable item must have at least one code_reference.\n"
)


def build_system_blocks(numbered_program: str, file_path: str, repo_url: str) -> list[dict]:
    """System prompt shared by every section call; the program block is cached."""
    header = f"Repository: {repo_url}\n" if repo_url else ""
    return [
        {"type": "text", "text": SECTION_RULES},
        {
            "type": "text",
            "text": f"{header}File: {file_path}\n\n```cobol\n{numbered_program}\n```",
            "cache_control": {"type": "ephemeral"},
        },
    ]


def section_prompt(key: str) -> str:
    return (
        f'Write only the "{key}" section. Return ONLY a JSON object of the form '
        f'{{"{key}": ...}} with no other keys, no markdown fences and no commentary.'
    )


def parse_section(key: str, raw: str):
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


def _usage_summary(message) -> dict:
    usage = getattr(message, "usage", None)
    if usage is None:
        return {}
    fields = ("input_tokens", "output_tokens", "cache_creation_input_tokens", "cache_read_input_tokens")
    return {f: getattr(usage, f, None) for f in fields}


def generate_sections(client, model: str, system_blocks: list[dict]) -> Iterator[tuple[str, object, str | None, dict]]:
    """Run one LLM call per section; yield ``(key, value, error, stats)`` as each finishes.

    The first section's call starts alone; the other six start as soon as it
    streams its first token (so they can read the cache it wrote), or when it
    finishes or fails, or after FIRST_TOKEN_TIMEOUT_S at the latest.
    """
    first_token = threading.Event()

    def run(key: str, signal: threading.Event | None):
        started = time.monotonic()
        try:
            chunks: list[str] = []
            with client.messages.stream(
                model=model,
                max_tokens=SECTION_MAX_TOKENS,
                system=system_blocks,
                messages=[{"role": "user", "content": section_prompt(key)}],
            ) as stream:
                for text in stream.text_stream:
                    if signal is not None and not signal.is_set():
                        signal.set()
                    chunks.append(text)
                final = stream.get_final_message()
            stats = {"seconds": round(time.monotonic() - started, 2), **_usage_summary(final)}
            if getattr(final, "stop_reason", None) == "max_tokens":
                return key, None, AnswerTruncated("the section was cut off (max_tokens reached)"), stats
            return key, parse_section(key, "".join(chunks)), None, stats
        except Exception as e:  # each section succeeds or fails on its own (the route turns it into a safe message)
            return key, None, e, {"seconds": round(time.monotonic() - started, 2)}
        finally:
            if signal is not None:
                signal.set()  # never leave the other sections waiting

    with ThreadPoolExecutor(max_workers=len(SECTION_KEYS)) as pool:
        futures = [pool.submit(run, FIRST_SECTION, first_token)]
        first_token.wait(timeout=FIRST_TOKEN_TIMEOUT_S)
        futures += [pool.submit(run, key, None) for key in SECTION_KEYS if key != FIRST_SECTION]
        for future in as_completed(futures):
            key, value, error, stats = future.result()
            logger.info("BRD section %s: %s %s", key, f"failed: {error}" if error else "ok", stats)
            yield key, value, error, stats


def order_sections(sections: dict) -> dict:
    """Return sections in canonical order (unknown keys last)."""
    ordered = {k: sections[k] for k in SECTION_KEYS if k in sections}
    ordered.update({k: v for k, v in sections.items() if k not in ordered})
    return ordered
