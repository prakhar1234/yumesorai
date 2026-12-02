"""Decide from a file's content whether it is a COBOL program worth transforming.

Files are labelled "program" from their name or folder (e.g. any extensionless
file under a CICS/ or COB-PROG/ folder), so screen maps, data files and empty
files can carry that label. Transforming them costs a paid AI call and produces
nothing useful, so they are recognised here and skipped.

The same rules are used by the Transformer page (XformWorkspace.tsx,
`sourceKind`); keep the two in step.
"""
from __future__ import annotations

import re

_ID_DIVISION = re.compile(r"\b(?:IDENTIFICATION|ID)\s+DIVISION\b", re.IGNORECASE)
_PROCEDURE_DIVISION = re.compile(r"\bPROCEDURE\s+DIVISION\b", re.IGNORECASE)
_BMS_MACRO = re.compile(r"\b(?:DFHMSD|DFHMDI|DFHMDF)\b", re.IGNORECASE)

REASONS = {
    "empty": "Empty file",
    "screen_map": "Screen map (BMS), not a program",
    "not_cobol": "Not a COBOL program (no IDENTIFICATION and PROCEDURE DIVISION)",
}


def _without_comment_lines(content: str) -> str:
    # Fixed-format COBOL comments: '*' or '/' in column 7
    return "\n".join(line for line in content.splitlines()
                     if not (len(line) > 6 and line[6] in "*/"))


def source_kind(content: str) -> tuple[str, str]:
    """Return (kind, reason): kind is "program", "empty", "screen_map" or "not_cobol"."""
    if not content or not content.strip():
        return "empty", REASONS["empty"]
    code = _without_comment_lines(content)
    if _BMS_MACRO.search(code):
        return "screen_map", REASONS["screen_map"]
    if _ID_DIVISION.search(code) and _PROCEDURE_DIVISION.search(code):
        return "program", ""
    return "not_cobol", REASONS["not_cobol"]
