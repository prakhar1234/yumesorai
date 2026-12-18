"""COBOL-structure-aware program splitting for chunked BRD generation.

Splits large COBOL programs at structural boundaries (divisions, sections,
paragraphs) into chunks that fit within the LLM context window, while
preserving original line numbers for traceability.
"""
from __future__ import annotations

import re
from dataclasses import dataclass

# Characters per COBOL line (avg ~92 chars including line numbers + indentation)
CHARS_PER_LINE = 92
# Tokens per character (conservative estimate for COBOL text)
CHARS_PER_TOKEN = 4

# Structural boundary patterns (ordered by priority: division > section > paragraph)
_DIVISION_RE = re.compile(
    r"^\s{0,6}\s+(\w[\w-]*)\s+DIVISION\b", re.IGNORECASE
)
_SECTION_RE = re.compile(
    r"^\s{0,6}\s+(\w[\w-]*)\s+SECTION\b", re.IGNORECASE
)
# Paragraph: a name starting in area A (cols 8-11), ending with a period
_PARAGRAPH_RE = re.compile(
    r"^.{6}\s{1,4}(\w[\w-]+)\.\s*$", re.IGNORECASE
)

# Priority levels for boundary types
BOUNDARY_DIVISION = 3
BOUNDARY_SECTION = 2
BOUNDARY_PARAGRAPH = 1


@dataclass
class StructuralBoundary:
    """A detected structural boundary in COBOL source."""
    line_number: int      # 1-based
    level: int            # BOUNDARY_DIVISION, BOUNDARY_SECTION, or BOUNDARY_PARAGRAPH
    name: str             # e.g. "PROCEDURE", "2100-VALIDATE-RECORD"


@dataclass
class Chunk:
    """A chunk of COBOL source ready for BRD generation."""
    index: int            # 0-based chunk index
    start_line: int       # 1-based inclusive start line in the original program
    end_line: int         # 1-based inclusive end line in the original program
    content: str          # The chunk's source text
    structural_context: str  # Description of what this chunk covers
    total_chunks: int     # Total number of chunks


def find_structural_boundaries(source: str) -> list[StructuralBoundary]:
    """Find all DIVISION, SECTION, and paragraph boundaries in COBOL source.

    Returns a sorted list of StructuralBoundary objects.
    """
    boundaries: list[StructuralBoundary] = []
    for i, line in enumerate(source.splitlines(), start=1):
        if _DIVISION_RE.match(line):
            m = _DIVISION_RE.match(line)
            boundaries.append(StructuralBoundary(i, BOUNDARY_DIVISION, m.group(1)))
        elif _SECTION_RE.match(line):
            m = _SECTION_RE.match(line)
            boundaries.append(StructuralBoundary(i, BOUNDARY_SECTION, m.group(1)))
        elif _PARAGRAPH_RE.match(line):
            m = _PARAGRAPH_RE.match(line)
            boundaries.append(StructuralBoundary(i, BOUNDARY_PARAGRAPH, m.group(1)))
    return boundaries


def _lines_to_tokens(num_lines: int) -> int:
    """Estimate token count for a given number of COBOL lines."""
    return (num_lines * CHARS_PER_LINE) // CHARS_PER_TOKEN


def _tokens_to_lines(num_tokens: int) -> int:
    """Convert token budget to approximate COBOL lines."""
    return (num_tokens * CHARS_PER_TOKEN) // CHARS_PER_LINE


def needs_chunking(
    source: str,
    context_window: int = 200_000,
    max_output: int = 16_000,
) -> bool:
    """Check if a COBOL program is too large for single-pass BRD generation.

    Args:
        source: The full COBOL source code.
        context_window: Model context window in tokens.
        max_output: Maximum output tokens per section.

    Returns:
        True if the program needs chunking.
    """
    num_lines = source.count("\n") + 1
    # Budget: context_window - output - system prompt - overhead
    system_budget = 2_500
    memory_budget = 8_000
    overhead = 500
    available_tokens = context_window - max_output - system_budget - memory_budget - overhead
    max_lines = _tokens_to_lines(available_tokens)
    return num_lines > max_lines


def chunk_program(
    source: str,
    context_window: int = 200_000,
    max_output: int = 16_000,
    memory_budget_tokens: int = 8_000,
) -> list[Chunk]:
    """Split a COBOL program into chunks at structural boundaries.

    The algorithm greedily accumulates lines and breaks at the highest
    structural level (division > section > paragraph) that keeps the
    chunk within the token budget.

    IDENTIFICATION and ENVIRONMENT divisions always stay in chunk 0.

    Args:
        source: The full COBOL source code.
        context_window: Model context window in tokens.
        max_output: Maximum output tokens per section.
        memory_budget_tokens: Token budget for cross-chunk memory.

    Returns:
        A list of Chunk objects covering the entire program.
    """
    lines = source.splitlines()
    total_lines = len(lines)

    if total_lines == 0:
        return [Chunk(
            index=0, start_line=1, end_line=1,
            content="", structural_context="Empty program",
            total_chunks=1,
        )]

    # Calculate max lines per chunk
    system_budget = 2_500
    overhead = 500
    available_tokens = context_window - max_output - system_budget - memory_budget_tokens - overhead
    max_lines_per_chunk = _tokens_to_lines(available_tokens)

    # If the program fits in one chunk, return it as-is
    if total_lines <= max_lines_per_chunk:
        return [Chunk(
            index=0, start_line=1, end_line=total_lines,
            content=source, structural_context="Complete program",
            total_chunks=1,
        )]

    boundaries = find_structural_boundaries(source)
    # Build a lookup: line_number -> boundary
    boundary_map: dict[int, StructuralBoundary] = {b.line_number: b for b in boundaries}

    # Find the end of IDENTIFICATION + ENVIRONMENT divisions (always in chunk 0)
    data_division_start = None
    procedure_division_start = None
    for b in boundaries:
        if b.level == BOUNDARY_DIVISION:
            name_upper = b.name.upper()
            if name_upper == "DATA" and data_division_start is None:
                data_division_start = b.line_number
            elif name_upper == "PROCEDURE" and procedure_division_start is None:
                procedure_division_start = b.line_number

    chunks: list[Chunk] = []
    chunk_start = 1  # 1-based
    current_context_parts: list[str] = []

    while chunk_start <= total_lines:
        chunk_end_max = min(chunk_start + max_lines_per_chunk - 1, total_lines)

        # If the remaining lines fit, take them all
        if chunk_end_max >= total_lines:
            chunk_content = "\n".join(lines[chunk_start - 1 : total_lines])
            context = _describe_chunk_context(
                chunk_start, total_lines, boundaries, current_context_parts
            )
            chunks.append(Chunk(
                index=len(chunks),
                start_line=chunk_start,
                end_line=total_lines,
                content=chunk_content,
                structural_context=context,
                total_chunks=0,  # Will be set after loop
            ))
            break

        # Find the best boundary to break at, working backward from chunk_end_max
        best_break = None
        best_level = 0

        # Search backward through the chunk for boundaries
        for line_num in range(chunk_end_max, chunk_start, -1):
            if line_num in boundary_map:
                b = boundary_map[line_num]
                # Break BEFORE the boundary line (so it starts the next chunk)
                if b.level > best_level:
                    best_break = line_num
                    best_level = b.level
                    # If we found a division boundary, that's the best we can get
                    if best_level == BOUNDARY_DIVISION:
                        break

        if best_break is None:
            # No structural boundary found — just break at max
            actual_end = chunk_end_max
        else:
            # Break right before the boundary
            actual_end = best_break - 1

        # Ensure we make progress (at least 1 line per chunk)
        if actual_end < chunk_start:
            actual_end = chunk_end_max

        chunk_content = "\n".join(lines[chunk_start - 1 : actual_end])
        context = _describe_chunk_context(
            chunk_start, actual_end, boundaries, current_context_parts
        )
        chunks.append(Chunk(
            index=len(chunks),
            start_line=chunk_start,
            end_line=actual_end,
            content=chunk_content,
            structural_context=context,
            total_chunks=0,
        ))

        # Track structural context for the next chunk
        for b in boundaries:
            if chunk_start <= b.line_number <= actual_end:
                current_context_parts.append(f"{b.name} ({_level_name(b.level)})")

        chunk_start = actual_end + 1

    # Set total_chunks on all chunks
    total = len(chunks)
    for c in chunks:
        c.total_chunks = total

    return chunks


def _describe_chunk_context(
    start_line: int,
    end_line: int,
    boundaries: list[StructuralBoundary],
    prior_context: list[str],
) -> str:
    """Generate a human-readable description of what a chunk covers."""
    contained = [
        b for b in boundaries if start_line <= b.line_number <= end_line
    ]

    divisions = [b.name for b in contained if b.level == BOUNDARY_DIVISION]
    sections = [b.name for b in contained if b.level == BOUNDARY_SECTION]
    paragraphs = [b.name for b in contained if b.level == BOUNDARY_PARAGRAPH]

    parts = []
    if divisions:
        parts.append(f"Divisions: {', '.join(divisions)}")
    if sections:
        parts.append(f"Sections: {', '.join(sections[:5])}")
        if len(sections) > 5:
            parts.append(f"(+{len(sections) - 5} more sections)")
    if paragraphs:
        parts.append(f"Paragraphs: {', '.join(paragraphs[:5])}")
        if len(paragraphs) > 5:
            parts.append(f"(+{len(paragraphs) - 5} more paragraphs)")

    if not parts:
        parts.append(f"Lines {start_line}-{end_line}")

    return "; ".join(parts)


def _level_name(level: int) -> str:
    """Convert a boundary level to a human-readable name."""
    return {
        BOUNDARY_DIVISION: "division",
        BOUNDARY_SECTION: "section",
        BOUNDARY_PARAGRAPH: "paragraph",
    }.get(level, "unknown")
