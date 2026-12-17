"""Byte layout of COBOL data items (P2.2): size, offset and storage type of every item.

Input is the data tree of a parsed program (``services.cobol_parse``). The rules are IBM
Enterprise COBOL's, because the data files and messages being migrated come from IBM
mainframes:

- DISPLAY: one byte per character position (S only with SIGN SEPARATE; V and P take none);
- BINARY / COMP / COMP-4 / COMP-5: 2, 4 or 8 bytes for 1-4, 5-9 and 10-18 digits;
- PACKED-DECIMAL / COMP-3: digits // 2 + 1 bytes;
- COMP-1 / COMP-2: 4 / 8 bytes; INDEX: 4; POINTER: 4 (31-bit);
- NATIONAL (PIC N): 2 bytes per character; DBCS (PIC G): 2;
- groups: the sum of their items; REDEFINES shares the redefined item's offset;
  OCCURS repeats the item (the maximum for OCCURS ... DEPENDING ON);
- SYNC aligns binary (halfword for 1-4 digits, fullword for 5-18), floating-point, index and
  pointer items, with slack bytes before the item; a table with SYNC items gets slack bytes
  after each occurrence (flagged for review: compilers differ there);
- USAGE and SIGN on a group apply to its elementary items.

``DIALECTS`` holds the few rules where GnuCOBOL differs. No AI is used. ``probe_program`` writes a GnuCOBOL program that prints the real offset and
size of every item, so the rules can be checked against a compiler (see harness/layout_coverage.py).
"""
from __future__ import annotations

import re

LAYOUT_VERSION = "1"

_BINARY = {"COMP", "COMPUTATIONAL", "COMP-4", "COMPUTATIONAL-4", "BINARY"}
_NATIVE = {"COMP-5", "COMPUTATIONAL-5"}
_PACKED = {"COMP-3", "COMPUTATIONAL-3", "PACKED-DECIMAL"}
_FLOAT = {"COMP-1": 4, "COMPUTATIONAL-1": 4, "COMP-2": 8, "COMPUTATIONAL-2": 8}
_POINTERS = {"POINTER", "POINTER-32", "PROCEDURE-POINTER", "FUNCTION-POINTER"}

# Where compilers differ. "ibm" is the default (Enterprise COBOL, 31-bit); "gnucobol" is
# GnuCOBOL 3 on 64-bit Linux with -std=ibm, used to check the shared rules against a compiler.
DIALECTS = {
    "ibm": {"pointer_size": 4, "native_sizes": (2, 4, 8), "binary_sync": "ibm"},
    "gnucobol": {"pointer_size": 8, "native_sizes": (1, 2, 4, 8), "binary_sync": "size"},
}


class LayoutError(ValueError):
    pass


def _clause(text: str | None, *keywords: str) -> str:
    """Clause text without its keyword(s) ("PIC IS 9(4)" -> "9(4)")."""
    t = (text or "").strip()
    for k in keywords:
        t = re.sub(rf"^{k}\b\s*", "", t, flags=re.IGNORECASE)
    return re.sub(r"^IS\b\s*", "", t, flags=re.IGNORECASE).strip()


def _symbols(pic: str) -> list[str]:
    """PIC string as one symbol per character position ("S9(3)V99" -> S 9 9 9 V 9 9)."""
    out: list[str] = []
    s = pic.upper().replace(" ", "")
    i = 0
    while i < len(s):
        if s.startswith(("CR", "DB"), i):
            out.append(s[i:i + 2])
            i += 2
            continue
        c = s[i]
        if c == "(":
            j = s.find(")", i)
            if j < 0 or not out or not s[i + 1:j].isdigit():
                raise LayoutError(f"cannot read the repeat count in PIC {pic}")
            n = int(s[i + 1:j])
            if n < 1:
                raise LayoutError(f"repeat count 0 in PIC {pic}")
            out.extend([out[-1]] * (n - 1))
            i = j + 1
            continue
        out.append(c)
        i += 1
    return out


def _picture(pic: str) -> dict:
    """Category, digits, scale, sign and DISPLAY size of a PIC string."""
    syms = _symbols(pic)
    kinds = set(syms)
    digits = syms.count("9")
    p = syms.count("P")
    signed = "S" in kinds
    if kinds <= {"9", "S", "V", "P"}:
        if "V" in syms:
            after = syms[syms.index("V") + 1:]
            scale = sum(c in "9P" for c in after)
        elif p and syms[-1] == "P":
            scale = -p
        elif p:
            scale = digits + p
        else:
            scale = 0
        return {"category": "numeric", "digits": digits, "scale": scale, "signed": signed,
                "chars": digits}
    if kinds <= {"A"}:
        return {"category": "alphabetic", "chars": len(syms)}
    if kinds <= {"X"} or kinds <= {"X", "A", "9"}:
        return {"category": "alphanumeric", "chars": len(syms)}
    if kinds <= {"N"}:
        return {"category": "national", "chars": len(syms)}
    if kinds <= {"N", "B", "0", "/"}:
        return {"category": "national-edited", "chars": len(syms)}
    if kinds <= {"G"} or kinds <= {"G", "B"}:
        return {"category": "dbcs", "chars": len(syms)}
    if kinds & {"X", "A"}:
        return {"category": "alphanumeric-edited", "chars": len(syms)}
    # Numeric-edited: every symbol takes a byte (CR / DB take two) except V and P
    chars = sum(2 if c in ("CR", "DB") else 0 if c in ("V", "P") else 1 for c in syms)
    digits = sum(c in ("9", "Z", "*") for c in syms)
    scale = 0
    point = next((k for k, c in enumerate(syms) if c in (".", "V")), None)
    if point is not None:
        scale = sum(c in ("9", "Z", "*") for c in syms[point + 1:])
    return {"category": "numeric-edited", "chars": chars, "digits": digits, "scale": scale}


def _usage(text: str | None) -> str:
    u = _clause(text, "USAGE").upper()
    return re.sub(r"\s+", " ", u)


def _sign(text: str | None) -> dict:
    t = (text or "").upper()
    return {"sign_leading": "LEADING" in t, "sign_separate": "SEPARATE" in t}


def _occurs(text: str | None) -> dict | None:
    if not text:
        return None
    t = _clause(text, "OCCURS")
    m = re.match(r"(\d+)\s+TO\s+(\d+)", t, re.IGNORECASE) or re.match(r"(\d+)", t)
    if not m:
        raise LayoutError(f"cannot read OCCURS {text}")
    lo, hi = (int(m.group(1)), int(m.group(2))) if m.lastindex == 2 else (int(m.group(1)), int(m.group(1)))
    dep = re.search(r"DEPENDING\s+(?:ON\s+)?([\w-]+(?:\s+(?:OF|IN)\s+[\w-]+)*)", t, re.IGNORECASE)
    idx = re.search(r"INDEXED\s+(?:BY\s+)?((?:[\w-]+\s*)+)$", t, re.IGNORECASE)
    return {"min": lo, "max": hi, "depending_on": dep.group(1).upper() if dep else None,
            "indexed_by": idx.group(1).upper().split() if idx else []}


def _binary_size(digits: int, sizes: tuple) -> int:
    """2/4/8 bytes for 1-4/5-9/10-18 digits; with 1-byte binaries, 1-2 digits take one byte."""
    if len(sizes) == 4 and digits <= 2:
        return 1
    return 2 if digits <= 4 else 4 if digits <= 9 else 8


def _elementary(item: dict, usage: str, sign: dict, dialect: dict) -> dict:
    """Storage of an elementary item: encoding, size, alignment and type facts."""
    pic = _clause(item.get("pic"), "PICTURE", "PIC")
    if not pic:
        if usage in _FLOAT:
            return {"category": "numeric", "encoding": "float", "size": _FLOAT[usage], "align": _FLOAT[usage]}
        if usage == "INDEX":
            return {"category": "index", "encoding": "index", "size": 4, "align": 4}
        if usage in _POINTERS:
            ptr = dialect["pointer_size"]
            size = 8 if usage == "PROCEDURE-POINTER" else ptr
            return {"category": "pointer", "encoding": usage.lower(), "size": size, "align": min(size, ptr)}
        raise LayoutError("no PIC and no items: its copybook is probably missing")
    p = _picture(pic)
    out = {k: v for k, v in p.items() if k != "chars"}
    if usage in _BINARY or usage in _NATIVE:
        if p["category"] != "numeric":
            raise LayoutError(f"{usage} needs a numeric PIC, not {pic}")
        n = p["digits"]
        size = _binary_size(n, dialect["native_sizes"] if usage in _NATIVE else (2, 4, 8))
        # IBM aligns SYNC binaries on a halfword (1-4 digits) or a fullword (5-18 digits)
        align = size if dialect["binary_sync"] == "size" else 2 if size <= 2 else 4
        out.update(encoding="binary" if usage in _BINARY else "native-binary", size=size, align=align)
        return out
    if usage in _PACKED:
        out.update(encoding="packed", size=p["digits"] // 2 + 1, align=1)
        return out
    if usage in _FLOAT:
        out.update(encoding="float", size=_FLOAT[usage], align=_FLOAT[usage])
        return out
    if usage in ("NATIONAL",) or p["category"].startswith("national"):
        out.update(encoding="national", size=2 * p["chars"], align=1)
        return out
    if usage in ("DISPLAY-1",) or p["category"] == "dbcs":
        out.update(encoding="dbcs", size=2 * p["chars"], align=1)
        return out
    if usage not in ("", "DISPLAY"):
        raise LayoutError(f"USAGE {usage} is not supported yet")
    size = p["chars"]
    if p["category"] == "numeric" and p.get("signed"):
        out.update(sign_leading=sign["sign_leading"], sign_separate=sign["sign_separate"])
        size += sign["sign_separate"]
    out.update(encoding="display", size=size, align=1)
    return out


def _base_name(ref: str) -> str:
    return re.split(r"\s+(?:OF|IN)\s+", ref.strip(), flags=re.IGNORECASE)[0].upper()


class _Builder:
    def __init__(self, dialect: str):
        if dialect not in DIALECTS:
            raise ValueError(f"unknown dialect {dialect}")
        self.dialect = DIALECTS[dialect]
        self.problems: list[dict] = []

    def problem(self, item: dict, message: str) -> None:
        self.problems.append({"name": item.get("name"), "source": item.get("source"), "line": item.get("line"),
                              "problem": message})

    def node(self, item: dict, usage: str, sign: dict) -> dict:
        """Layout of one item (offsets relative to the item; the caller places it)."""
        own_usage = _usage(item.get("usage"))
        usage = own_usage or usage
        if item.get("sign"):
            sign = _sign(item["sign"])
        out = {"name": item.get("name"), "level": item.get("level"), "source": item.get("source"),
               "line": item.get("line")}
        for k in ("redefines", "sync"):
            if item.get(k):
                out[k] = _clause(item[k], "REDEFINES") if k == "redefines" else True
        try:
            occ = _occurs(item.get("occurs"))
        except LayoutError as e:
            self.problem(item, str(e))
            occ = None
        if occ:
            out["occurs"] = occ
        children = item.get("children") or []
        if children:
            out["category"] = "group"
            out["children"] = [self.node(c, usage, sign) for c in children]
            self.place(out)
        else:
            try:
                out.update(_elementary(item, usage, sign, self.dialect))
            except LayoutError as e:
                self.problem(item, str(e))
                out.update(category="unknown", size=None, align=1)
        if not item.get("sync"):
            out["align"] = 1
        return out

    def place(self, group: dict) -> None:
        """Offsets of a group's items (relative to the group) and the group's size."""
        cursor, end, align = 0, 0, 1
        by_name: dict[str, dict] = {}
        for c in group["children"]:
            if c.get("size") is None:
                group["size"] = None
                return
            if c.get("redefines"):
                target = by_name.get(_base_name(c["redefines"]))
                if target is None:
                    self.problem(c, f"REDEFINES target {c['redefines']} not found among the items before it")
                    c["offset"] = cursor
                else:
                    c["offset"] = target["offset"]
            else:
                a = c.get("align", 1)
                if a > 1 and cursor % a:
                    c["slack_before"] = a - cursor % a
                    cursor += c["slack_before"]
                c["offset"] = cursor
            span = c["size"] * (c["occurs"]["max"] if c.get("occurs") else 1)
            c_end = c["offset"] + span
            if not c.get("redefines"):
                cursor = c_end
                by_name[(c.get("name") or "").upper()] = c
            end = max(end, c_end)
            align = max(align, c.get("align", 1), c.get("group_align", 1))
        group["size"] = max(end, cursor)
        if align > 1:
            group["group_align"] = align
            if group.get("occurs"):
                # Slack bytes between occurrences keep the SYNC items aligned in every occurrence
                pad = -group["size"] % align
                if pad:
                    group["slack_after"] = pad
                    group["size"] += pad
                self.problem(group, "SYNC items inside a table: compilers differ in where they put slack "
                                    "bytes; check this table against the compiler listing")

    def record(self, item: dict) -> dict:
        before = len(self.problems)
        r = self.node(item, "", {"sign_leading": False, "sign_separate": False})
        r["offset"] = 0
        r["section"] = item.get("section")
        if item.get("fd"):
            r["fd"] = item["fd"]
        if r.get("size") is None:
            if len(self.problems) == before:
                self.problem(item, "record size unknown (an item inside it could not be measured)")
        elif r.get("category") == "group" and r["size"] == 0:
            self.problem(item, "group without items (a copybook may be missing)")
        _absolute(r, 0)
        renames = [self.renames(r, x) for x in item.get("renames", [])]
        if renames:
            r["renames"] = renames
        if _variable(r):
            r["variable"] = True
        return r

    def renames(self, record: dict, item: dict) -> dict:
        out = {"name": item.get("name"), "level": "66", "source": item.get("source"), "line": item.get("line")}
        m = re.match(r"RENAMES\s+(.+?)(?:\s+(?:THRU|THROUGH)\s+(.+))?$", item.get("renames") or "", re.IGNORECASE)
        found = {}
        for n in _walk(record):
            found.setdefault((n.get("name") or "").upper(), n)
        first = m and found.get(_base_name(m.group(1)))
        last = m and (found.get(_base_name(m.group(2))) if m.group(2) else first)
        if not first or not last or first.get("size") is None or last.get("size") is None:
            self.problem(item, f"cannot resolve {item.get('renames')}")
            out["size"] = None
            return out
        out.update(offset=first["abs_offset"], abs_offset=first["abs_offset"],
                   size=last["abs_offset"] + last["size"] * (last["occurs"]["max"] if last.get("occurs") else 1)
                   - first["abs_offset"], category="group" if m.group(2) or first.get("children") else
                   first.get("category"))
        return out


def _absolute(node: dict, base: int) -> None:
    """Offset from the start of the record (first occurrence of every table)."""
    if node.get("size") is None:
        return
    node["abs_offset"] = base + node.get("offset", 0)
    for c in node.get("children", []):
        _absolute(c, node["abs_offset"])


def _walk(node: dict):
    yield node
    for c in node.get("children", []):
        yield from _walk(c)


def _variable(node: dict) -> bool:
    return any((n.get("occurs") or {}).get("depending_on") for n in _walk(node))


def layout_items(items: list[dict], dialect: str = "ibm") -> tuple[list[dict], list[dict]]:
    """Records (01 and 77 items) with offsets and sizes, and the problems found."""
    b = _Builder(dialect)
    records = []
    for it in items:
        lvl = it.get("level")
        if lvl in ("88", "66", "78") or not it.get("name"):
            continue
        records.append(b.record(it))
    return records, b.problems


def layout_program(model: dict, dialect: str = "ibm") -> dict:
    """Layout of every record in a parsed program (``cobol_parse`` model)."""
    records, problems = layout_items(model.get("data") or [], dialect)
    return {"version": LAYOUT_VERSION, "dialect": dialect, "program_id": model.get("program_id"),
            "path": model.get("path"), "records": records, "problems": problems}


# --- GnuCOBOL probe: a program that prints the compiler's offsets and sizes -----------------

_PROBE_HEAD = """IDENTIFICATION DIVISION.
PROGRAM-ID. YSLAYPRB.
DATA DIVISION.
WORKING-STORAGE SECTION.
01 YSLAY-P USAGE POINTER.
01 YSLAY-PN REDEFINES YSLAY-P PIC 9(18) COMP-5.
01 YSLAY-BASE PIC 9(18) COMP-5.
01 YSLAY-OFF PIC S9(18) COMP-5.
01 YSLAY-LEN PIC 9(9) COMP-5.
"""


def _entries(item: dict, node: dict | None, out: list[str]) -> None:
    """Data description entries with the clauses that decide storage (VALUE and the rest dropped).

    An item the engine could not measure (its copybook is missing) is declared PIC X so the
    rest of the program still compiles; its record is not probed.
    """
    parts = [item.get("level") or "", item.get("name") or "FILLER"]
    for k in ("redefines", "pic", "usage", "sign", "sync", "justified", "occurs"):
        if item.get(k):
            parts.append(item[k])
    if node is not None and node.get("category") == "unknown" and not item.get("pic"):
        parts.append("PIC X")
    out.append(" ".join(parts) + ".")
    kids = (node or {}).get("children") or [None] * len(item.get("children", []))
    for c, n in zip(item.get("children", []), kids):
        _entries(c, n, out)
    for r in item.get("renames", []):
        out.append(f"66 {r['name']} {r['renames']}.")


def _paths(items: list[dict], parents: tuple = ()):
    """(name, qualifiers) of every named item; FILLER cannot qualify."""
    for it in items:
        name = (it.get("name") or "FILLER").upper()
        if name != "FILLER":
            yield name, parents
        yield from _paths(it.get("children", []), ((name,) + parents) if name != "FILLER" else parents)
        for r in it.get("renames", []):
            yield (r.get("name") or "").upper(), ()


def _subsequence(short: tuple, long: tuple) -> bool:
    it = iter(long)
    return all(q in it for q in short)


def probe_program(model: dict) -> tuple[str, list[dict]]:
    """A GnuCOBOL program (free format) printing "<n>|<offset>|<size>" for named items.

    Returns the source and the probes in order (n is the index), each with the engine's
    ``expected`` [offset, size] in the "gnucobol" dialect. Tables are measured at their first
    occurrence, with OCCURS DEPENDING ON objects set to their maximum first. Not probed: records
    the engine cannot measure, FILLER records, and items no reference can name uniquely.
    """
    data = [it for it in (model.get("data") or []) if it.get("level") not in ("88", "78") and it.get("name")]
    records, _ = layout_items(data, dialect="gnucobol")
    pairs = list(zip([it for it in data if it.get("level") != "66"], records))
    by_item = {id(it): rec for it, rec in pairs}
    lines: list[str] = []
    for it in data:
        _entries(it, by_item.get(id(it)), lines)
    paths = list(_paths(data))
    defined = {n for n, _ in paths}

    def unique(name: str, quals: tuple) -> bool:
        return sum(1 for n, q in paths if n == name and _subsequence(quals, q)) == 1

    probes: list[dict] = []
    proc: list[str] = []
    odo: dict[str, int] = {}

    def measure(ref: str, item: dict, node: dict, record: str) -> None:
        probes.append({"name": item.get("name"), "record": record, "level": item.get("level"),
                       "line": item.get("line"), "source": item.get("source"),
                       "expected": [node.get("abs_offset"), node.get("size")]})
        n = len(probes) - 1
        proc.append(f"SET YSLAY-P TO ADDRESS OF {ref}\nCOMPUTE YSLAY-OFF = YSLAY-PN - YSLAY-BASE\n"
                    f"MOVE LENGTH OF {ref} TO YSLAY-LEN\nDISPLAY \"{n}|\" YSLAY-OFF \"|\" YSLAY-LEN")

    def visit(item: dict, node: dict, quals: tuple, depth: int, record: str) -> None:
        occ = node.get("occurs")
        if occ and occ["depending_on"]:
            odo[occ["depending_on"]] = max(odo.get(occ["depending_on"], 0), occ["max"])
        depth += bool(occ)
        name = (item.get("name") or "FILLER").upper()
        if name == "FILLER":
            return
        if unique(name, quals):
            ref = " OF ".join((name,) + quals) + (" (" + " ".join(["1"] * depth) + ")" if depth else "")
            measure(ref, item, node, record)
        for c, n in zip(item.get("children", []), node.get("children", [])):
            visit(c, n, (name,) + quals, depth, record)

    for it, rec in pairs:
        name = it["name"].upper()
        if rec.get("size") is None or name == "FILLER" or not unique(name, ()):
            continue
        proc.append(f"SET YSLAY-P TO ADDRESS OF {name}\nMOVE YSLAY-PN TO YSLAY-BASE")
        visit(it, rec, (), 0, name)
        for r, rn in zip(it.get("renames", []), rec.get("renames", [])):
            if rn.get("size") is not None and unique(r["name"].upper(), ()):
                measure(r["name"], r, rn, name)
    # OCCURS DEPENDING ON objects the program does not define (CICS's EIBCALEN) are declared here
    extra = [f"01 {_base_name(k)} PIC S9(9) COMP-5." for k in odo if _base_name(k) not in defined]
    init = [f"MOVE {v} TO {k}" for k, v in odo.items()]
    src = (_PROBE_HEAD + "\n".join(lines + extra) + "\nPROCEDURE DIVISION.\n" + "\n".join(init + proc)
           + "\nSTOP RUN.\n")
    return src, probes
