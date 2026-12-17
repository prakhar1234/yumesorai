"""Line numbering and line-reference verification for LLM output.

LLMs cannot count lines reliably: given an unnumbered 1,000-line program they
drift by hundreds of lines, and they may read fixed-format sequence numbers
(columns 73-80) as line numbers. The quoted code snippets, however, are
accurate. So every line reference is re-anchored to where its snippet really
is in the source, and marked ``verified: False`` when it cannot be found.

Lines are split on "\\n" only, exactly like the code viewer
(``content.split('\\n')``), so numbers always match what the user sees.
"""
from __future__ import annotations

import re

# "L123: " prefix as used in numbered prompts (the model may copy it into snippets)
_LINE_PREFIX = re.compile(r"^\s*L\d+:\s?")
# First number (and optional range end) in a "lines" value like "129-136", "L129-L136", "42"
_LINES_VALUE = re.compile(r"(\d+)(?:\s*[-–]\s*L?(\d+))?")
# COBOL paragraph / section header: optional numeric sequence area, a name, an
# optional SECTION keyword, a period, optional numeric identification area.
_PARAGRAPH = re.compile(
    r"^(?:\d{6})?\s*([A-Za-z0-9][A-Za-z0-9-]*)(?:\s+SECTION)?\s*\.\s*(?:\d{1,8})?\s*$",
    re.IGNORECASE,
)
# Words that look like headers but are statements ending in a period.
_NOT_PARAGRAPHS = {"EXIT", "GOBACK", "CONTINUE", "END-IF", "END-EVALUATE", "END-PERFORM",
                   "END-EXEC", "END-READ", "END-WRITE", "END-CALL", "END-STRING", "ELSE", "STOP"}

# How far (in lines) a multi-line snippet may spread, to allow "..." gaps.
_MAX_SNIPPET_SPAN = 200


def split_lines(content: str) -> list[str]:
    """Split source text the same way the code viewer does."""
    return content.split("\n")


def number_lines(content: str) -> str:
    """Prefix every line with its 1-based line number: ``L1: ...``."""
    return "\n".join(f"L{i}: {line}" for i, line in enumerate(split_lines(content), start=1))


def strip_line_prefixes(snippet: str) -> str:
    """Remove ``L123:`` prefixes the model may have copied into a snippet."""
    return "\n".join(_LINE_PREFIX.sub("", line) for line in snippet.split("\n"))


def _norm(text: str) -> str:
    return " ".join(text.split())


def _snippet_lines(snippet: str) -> list[str]:
    lines = []
    for line in strip_line_prefixes(snippet).split("\n"):
        n = _norm(line)
        if n and n not in ("...", "…"):
            lines.append(n)
    return lines


def _find_matches(src_norm: list[str], snip: list[str]) -> list[tuple[int, int]]:
    """All (start, end) 1-based line ranges where the snippet lines appear in order."""
    matches = []
    first = snip[0]
    for i, line in enumerate(src_norm):
        if not line or first not in line:
            continue
        j, end = 1, i
        k = i + 1
        limit = min(len(src_norm), i + _MAX_SNIPPET_SPAN)
        while j < len(snip) and k < limit:
            if snip[j] in src_norm[k]:
                end = k
                j += 1
            k += 1
        if j == len(snip):
            matches.append((i + 1, end + 1))
    return matches


def _paragraph_ranges(raw_lines: list[str]) -> dict[str, tuple[int, int]]:
    """Map paragraph/section name -> (first line, last line), 1-based."""
    headers: list[tuple[int, str]] = []
    for i, line in enumerate(raw_lines):
        if len(line) >= 7 and line[6] in ("*", "/"):
            continue  # fixed-format comment line
        line = line.rstrip("\r")
        body = "      " + line[6:] if line[:6].isdigit() else line
        # Paragraph names start in Area A (columns 8-11); deeper-indented
        # "NAME." lines are continuations of statements, not headers.
        if len(body) - len(body.lstrip()) > 10:
            continue
        m = _PARAGRAPH.match(line)
        if m and m.group(1).upper() not in _NOT_PARAGRAPHS:
            headers.append((i + 1, m.group(1).upper()))
    ranges: dict[str, tuple[int, int]] = {}
    for idx, (start, name) in enumerate(headers):
        end = headers[idx + 1][0] - 1 if idx + 1 < len(headers) else len(raw_lines)
        ranges.setdefault(name, (start, end))
    return ranges


def _claimed_start(lines_value) -> int | None:
    m = _LINES_VALUE.search(str(lines_value or ""))
    return int(m.group(1)) if m else None


def _format_range(start: int, end: int) -> str:
    return str(start) if start == end else f"{start}-{end}"


def reanchor_reference(ref: dict, src_norm: list[str], paragraphs: dict[str, tuple[int, int]]) -> dict:
    """Return a copy of ``ref`` with ``lines`` set from where its snippet really is.

    Adds ``verified``: True when the snippet was found in the source.
    """
    out = dict(ref)
    if isinstance(out.get("snippet"), str):
        out["snippet"] = strip_line_prefixes(out["snippet"])
    snip = _snippet_lines(out.get("snippet") or "")
    claimed = _claimed_start(out.get("lines"))
    matches = _find_matches(src_norm, snip) if snip else []

    if not matches:
        out["verified"] = False
        return out

    chosen = None
    if len(matches) == 1:
        chosen = matches[0]
    else:
        para = paragraphs.get(str(out.get("paragraph") or "").strip().upper())
        if para:
            inside = [m for m in matches if para[0] <= m[0] <= para[1]]
            if len(inside) == 1:
                chosen = inside[0]
            elif inside:
                matches = inside
        if chosen is None:
            # Still ambiguous: the snippet is at every candidate; take the one
            # nearest the model's own number (first one if it gave none).
            chosen = min(matches, key=lambda m: abs(m[0] - claimed)) if claimed else matches[0]

    out["lines"] = _format_range(*chosen)
    out["verified"] = True
    return out


def reanchor_brd_sections(sections, source: str):
    """Re-anchor every ``code_references`` entry found anywhere in ``sections``.

    Returns ``(new_sections, stats)`` where stats has ``verified``/``unverified`` counts.
    The input is not modified.
    """
    raw_lines = split_lines(source)
    src_norm = [_norm(line) for line in raw_lines]
    paragraphs = _paragraph_ranges(raw_lines)
    stats = {"verified": 0, "unverified": 0}

    def walk(value):
        if isinstance(value, dict):
            new = {}
            for key, item in value.items():
                if key == "code_references" and isinstance(item, list):
                    refs = []
                    for ref in item:
                        if isinstance(ref, dict):
                            fixed = reanchor_reference(ref, src_norm, paragraphs)
                            stats["verified" if fixed["verified"] else "unverified"] += 1
                            refs.append(fixed)
                        else:
                            refs.append(ref)
                    new[key] = refs
                else:
                    new[key] = walk(item)
            return new
        if isinstance(value, list):
            return [walk(item) for item in value]
        return value

    return walk(sections), stats
