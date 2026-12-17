"""Pre-step before parsing COBOL with ProLeap (no AI): what a mainframe precompiler and the
compiler's source reader do, so one parser handles every repository.

``precompile(text)`` returns ``(text, info)``:

1. **Layout**: "terminal" sources (indicator in column 1, code from column 2, no sequence area)
   become standard fixed format (shifted right by 6; a code line that would pass column 72 is
   split between words). Fixed sources get columns 73-80 (a comment by definition) blanked.
   ``CBL``/``PROCESS`` compiler-directive lines become blank comments and are reported.
2. **EXEC blocks**: every ``EXEC <lang> ... END-EXEC`` (SQL, CICS, DLI, ...) is lifted out and
   kept in ``info["exec_blocks"]`` with its lines; in the procedure division it becomes
   ``CONTINUE`` (valid wherever a statement is), in the data division nothing, except
   ``EXEC SQL INCLUDE x`` which becomes ``COPY x`` (that is what it means).
3. **Quoted copybook names**: ``COPY 'X'`` becomes ``COPY X``.
4. **Sentinels**: comment lines ``*YSRC COPY <name> AT <line>`` / ``*YSRC RESUME <line>`` around
   every COPY statement and ``*YSRC LINE <n>`` after a split line, so the exporter can map every
   position in the expanded text back to its file and original line.

Line numbers in ``info`` are 1-based lines of the original text.
"""
from __future__ import annotations

import re

_EXEC = re.compile(r"(?<![\w-])EXEC\s+([A-Z][A-Z0-9-]*)\b", re.IGNORECASE)
_END_EXEC = re.compile(r"(?<![\w-])END-EXEC\b", re.IGNORECASE)
# IBM Enterprise COBOL statements ProLeap's grammar lacks: lifted like EXEC blocks
_JSONXML = re.compile(r"(?<![\w-])(JSON|XML)\s+(PARSE|GENERATE)\b", re.IGNORECASE)
_END_JSONXML = re.compile(r"(?<![\w-])END-(JSON|XML)\b|\.(?=\s|$)", re.IGNORECASE)
_COPY = re.compile(r"(?<![\w-])COPY\s+(['\"]?)([A-Z0-9][\w-]*)\1", re.IGNORECASE)
_DECORATION = re.compile(r"^\*[\*\-=_ ]*$")
_PROC = re.compile(r"\bPROCEDURE\s+DIVISION\b", re.IGNORECASE)


def _layout(lines: list[str]) -> str:
    code = [ln for ln in lines if ln.strip() and ln[:1] not in "*/"]
    if not code:
        return "fixed"
    early = sum(1 for ln in code if 0 < len(ln) - len(ln.lstrip()) < 6 or
                (ln[:1] != " " and not ln[:6].strip().isdigit() and len(ln) > 6 and ln[6] not in " *-/D"))
    return "terminal" if early >= 0.2 * len(code) else "fixed"


def _is_comment(line: str) -> bool:
    return len(line) > 6 and line[6] in "*/"


def _strip_literals(code: str) -> str:
    """The code with string literals blanked (same length), to search for keywords safely."""
    return re.sub(r"'[^']*'|\"[^\"]*\"", lambda m: " " * len(m.group(0)), code)


def precompile(text: str) -> tuple[str, dict]:
    raw = text.replace("\t", "    ").splitlines()
    info = {"layout": _layout(raw), "directives": [], "exec_blocks": [], "copies": [], "lines_split": 0,
            "problems": []}

    # 1. Layout -> fixed format; orig[i] = original line number of output line i
    lines, orig, in_header = [], [], True
    for no, ln in enumerate(raw, 1):
        words = (ln[6:] if len(ln) > 6 and ln[:6].strip().isdigit() else ln).split()
        if in_header and words and words[0].upper() in ("CBL", "PROCESS"):
            info["directives"].append(" ".join(words))
            lines.append("      *")
            orig.append(no)
            continue
        if re.search(r"\b(IDENTIFICATION|ID)\s+DIVISION\b", ln.upper()):
            in_header = False
        if info["layout"] == "terminal":
            ind, body = (ln[:1] or " "), ln[1:].rstrip()
            if ind not in " *-/D":
                ind, body = " ", ln.rstrip()
            if ind == " " and _DECORATION.match(body.strip()):
                ind, body = "*", body.strip()  # a decorative comment line with '*' a column too far
            line = " " * 6 + ind + body
            if ind in "*/":
                lines.append(line[:72])
                orig.append(no)
                continue
            split = False
            while len(line) > 72:
                cut = line.rfind(" ", 12, 72)
                if cut <= 11 or line[:cut].count('"') % 2 or line[:cut].count("'") % 2:
                    info["problems"].append(f"line {no}: a literal passes column 72")
                    break
                lines.append(line[:cut].rstrip())
                orig.append(no)
                line = " " * 11 + line[cut:].lstrip()
                split = True
                info["lines_split"] += 1
            lines.append(line)
            orig.append(no)
            if split:
                lines.append(f"      *YSRC LINE {no + 1}")
                orig.append(0)
        else:
            lines.append(ln[:72].rstrip())
            orig.append(no)

    # 2. EXEC blocks
    proc_started = False
    i = 0
    while i < len(lines):
        ln = lines[i]
        if _is_comment(ln) or len(ln) <= 7:
            i += 1
            continue
        code = ln[7:]
        if _PROC.search(_strip_literals(code)):
            proc_started = True
        plain = _strip_literals(code)
        m_exec, m_jx = _EXEC.search(plain), _JSONXML.search(plain)
        m = min((x for x in (m_exec, m_jx) if x), key=lambda x: x.start(), default=None)
        if not m:
            i += 1
            continue
        start_col = 7 + m.start()
        statement_form = m is m_jx  # JSON/XML PARSE/GENERATE: ends at END-JSON/END-XML or the period
        end_re = _END_JSONXML if statement_form else _END_EXEC
        # Find the end on this or a following line
        j, end_col = i, None
        while j < len(lines):
            seg = lines[j][7:] if not _is_comment(lines[j]) else ""
            search_from = (start_col - 7 + len(m.group(0))) if j == i else 0
            e = end_re.search(_strip_literals(seg), search_from)
            if e:
                # A period ends the statement but is not part of it
                end_col = 7 + (e.start() if e.group(0) == "." else e.end())
                break
            j += 1
        if end_col is None:
            info["problems"].append(f"line {orig[i]}: EXEC without END-EXEC")
            break
        parts = [lines[i][start_col:]] if i == j else [lines[i][start_col:]] + \
            [lines[k][7:] for k in range(i + 1, j) if not _is_comment(lines[k])] + [lines[j][7:end_col]]
        if i == j:
            parts = [lines[i][start_col:end_col]]
        block_text = " ".join(" ".join(p.split()) for p in parts if p.strip())
        lang = m.group(1).upper()
        body_words = block_text.split()
        if statement_form:
            kind = m.group(2).upper()  # JSON PARSE -> lang JSON, kind PARSE
        else:
            kind = body_words[2].upper() if len(body_words) > 2 else ""
        include = re.match(r"EXEC\s+SQL\s+INCLUDE\s+([\w-]+)", block_text, re.IGNORECASE)
        if include and include.group(1).upper() not in ("SQLDA",):
            # EXEC SQL INCLUDE x means COPY x, in either division (it may hold paragraphs)
            replacement = f"COPY {include.group(1)}"
        elif proc_started:
            replacement = "CONTINUE"
        else:
            replacement = ""
        info["exec_blocks"].append({"lang": lang, "kind": kind, "text": block_text,
                                    "line": orig[i], "end_line": orig[j],
                                    "division": "procedure" if proc_started else "data",
                                    "replaced_by": replacement or None})
        rest = lines[j][end_col:]
        if replacement.startswith("COPY") and not rest.lstrip().startswith("."):
            rest = "." + rest
        if not replacement and rest.lstrip().startswith("."):
            rest = rest.lstrip()[1:]  # nothing left in the data division: no lone period either
        lines[i] = (lines[i][:start_col] + replacement + (rest if i == j else "")).rstrip()
        for k in range(i + 1, j + 1):
            lines[k] = "" if k < j else ((" " * 7 + " " * (end_col - 7)) + rest).rstrip()
        i = j + 1

    # 3 + 4. COPY statements: unquote names, add sentinels
    out = []
    i = 0
    while i < len(lines):
        ln = lines[i]
        # The COPY keyword must be outside literals; its name may itself be quoted
        keyword = re.search(r"(?<![\w-])COPY\s", _strip_literals(ln[7:]), re.IGNORECASE) if len(ln) > 7 else None
        m = _COPY.search(ln[7:], keyword.start()) if keyword and not _is_comment(ln) else None
        if m is None:
            out.append(ln)
            i += 1
            continue
        name = m.group(2).upper()
        ln = ln[:7] + ln[7:].replace(m.group(0), f"COPY {m.group(2)}", 1)
        # The statement ends at the first period outside literals and ==pseudo-text==
        j, end_found = i, False
        while j < len(lines):
            seg = (ln if j == i else lines[j])[7:]
            seg = re.sub(r"==.*?==", lambda x: " " * len(x.group(0)), _strip_literals(seg))
            if j == i:
                seg = seg[seg.upper().find("COPY"):]
            if re.search(r"\.(\s|$)", seg):
                end_found = True
                break
            j += 1
        if not end_found:
            j = i
        # COPY X without its period (IBM's compiler tolerates it): end the statement when nothing
        # follows the name on this line and the next code line does not continue it
        after = ln[7:][ln[7:].upper().find("COPY"):]
        after = after[re.search(r"COPY\s+\S+", after, re.IGNORECASE).end():] if re.search(r"COPY\s+\S+", after, re.IGNORECASE) else ""
        nxt = next((x[7:].strip() for x in lines[i + 1:] if len(x) > 7 and not _is_comment(x) and x[7:].strip()), "")
        if (j > i and not after.strip() and not nxt.startswith(".")
                and not re.match(r"(REPLACING|OF|IN|SUPPRESS)\b", nxt, re.IGNORECASE)):
            ln = ln.rstrip() + "."
            j = i
            info["problems"].append(f"line {orig[i]}: COPY {name} had no period; one was added")
        line_no = orig[i] if orig[i] else 0
        info["copies"].append({"name": name, "line": line_no})
        out.append(f"      *YSRC COPY {name} AT {line_no}")
        out.append(ln)
        out.extend(lines[i + 1:j + 1])
        resume = next((orig[k] for k in range(j + 1, len(orig)) if orig[k]), orig[j] + 1 if orig[j] else 0)
        out.append(f"      *YSRC RESUME {resume}")
        i = j + 1
    return "\n".join(out) + "\n", info


# ---------------------------------------------------------------------------
# Running a program on its own in the sandbox (GnuCOBOL)
# ---------------------------------------------------------------------------

_USING = re.compile(r"\bPROCEDURE\s+DIVISION\s+USING\b", re.IGNORECASE)
# What each lifted block needs; none of it exists outside the mainframe
_NEEDS = {"CICS": "CICS", "SQL": "DB2", "DLI": "IMS", "JSON": "IBM Enterprise COBOL", "XML": "IBM Enterprise COBOL"}


def _and(items: list[str]) -> str:
    return items[0] if len(items) == 1 else ", ".join(items[:-1]) + " and " + items[-1]


def for_gnucobol(text: str) -> tuple[str, str | None]:
    """The source ready for ``cobc -x`` (standard fixed format), and why the program can't run on
    its own in the sandbox, or None.

    A program can't run on its own when it uses EXEC CICS/SQL/DLI or IBM-only JSON/XML statements
    (the pre-step would replace them with CONTINUE, so it would run but do something else), or when
    it is a subprogram (``PROCEDURE DIVISION USING``: it needs a caller to pass the data).
    """
    source, info = precompile(text)
    reasons = []

    counts: dict[str, int] = {}
    needs: list[str] = []
    for block in info["exec_blocks"]:
        lang = block["lang"]
        label = f"{lang} {block['kind']}" if lang in ("JSON", "XML") else f"EXEC {lang}"
        counts[label] = counts.get(label, 0) + 1
        need = _NEEDS.get(lang, lang)
        if need not in needs:
            needs.append(need)
    if counts:
        listing = _and([f"{label} ({n})" for label, n in counts.items()])
        reasons.append(f"it uses {listing}. {'These need' if sum(counts.values()) > 1 else 'This needs'} "
                       f"{_and(needs)}, which exist{'s' if len(needs) == 1 else ''} only on the mainframe")

    code = " ".join(ln[7:72] for ln in source.splitlines() if len(ln) > 7 and not _is_comment(ln))
    if _USING.search(_strip_literals(code)):
        reasons.append("it is a subprogram (PROCEDURE DIVISION USING), so it runs only when another "
                       "program calls it with data")

    if not reasons:
        return source, None
    return source, "This program can't run on its own in the sandbox: " + "; and ".join(reasons) + "."
