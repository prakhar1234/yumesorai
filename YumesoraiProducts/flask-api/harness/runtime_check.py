"""Harness (spec P5.1): the COBOL runtime library (P2.3) checked against GnuCOBOL.

Run from YumesoraiProducts/flask-api:
    python harness/runtime_check.py [--cases N] [--seed S] [--out <dir>]

Generates random cases (seeded, so a run can be repeated): zoned, packed and binary values moved
into random PICTUREs, numeric-edited PICTUREs (every one found in data/source_cache plus generated
ones), and alphanumeric MOVEs. In one E2B sandbox it builds the library with the Java standard's
gates (cobol_runtime/, offline), runs every case through the library (runtime_check/Check.java)
and through GnuCOBOL programs, and compares byte by byte and character by character. Writes a
scorecard (JSON + Markdown). No AI is used.

GnuCOBOL settings per group: "ibm" (-std=ibm: binary not cut to the PICTURE, like TRUNC(BIN));
"ebcdic" (-fsign=EBCDIC: the sign digit as the EBCDIC overpunch letter); "trunc" (-std=default with
2/4/8-byte binaries: cut to the PICTURE, like IBM's default TRUNC(STD)).
"""
from __future__ import annotations

import argparse
import decimal
import glob
import io
import json
import os
import random
import re
import sys
import tarfile
import time

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

from dotenv import load_dotenv  # noqa: E402

load_dotenv(os.path.join(os.path.dirname(__file__), "..", ".env"))  # E2B_API_KEY (git-ignored)

from services import cobol_layout  # noqa: E402

D = decimal.Decimal
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
COMPILE = {
    "ibm": "cobc -x -free -std=ibm",
    "ebcdic": "cobc -x -free -std=ibm -fsign=EBCDIC",
    "trunc": "cobc -x -free -std=default -fbinary-size=2-4-8",
}
CHUNK = 300
EDIT_SYMBOLS = re.compile(r"(?:[0-9ZB*$+\-,./V]|\(\d+\)|CR|DB)+")
SIGN_CLAUSE = {"TRAILING": "", "LEADING": " SIGN LEADING", "TRAILING_SEPARATE": " SIGN TRAILING SEPARATE",
               "LEADING_SEPARATE": " SIGN LEADING SEPARATE"}
ALNUM_EDITED = ["XXBXXBXX", "X(2)/X(2)/X(4)", "XXX00", "BXXX", "X0X0X", "X(3)BX(3)"]
HEAD = """IDENTIFICATION DIVISION.
PROGRAM-ID. {name}.
DATA DIVISION.
WORKING-STORAGE SECTION.
01 YSRC PIC S9(18)V9(9).
01 YOUT PIC -9(18).9(9).
01 YI PIC 9(4) COMP-5.
01 YB PIC 999.
"""


def num_pic(digits: int, scale: int, signed: bool) -> str:
    whole = digits - scale
    return ("S" if signed else "") + (f"9({whole})" if whole else "") + (f"V9({scale})" if scale else "")


def rand_value(rng: random.Random, int_digits: int, frac_digits: int) -> D:
    """Up to int_digits (<= 18) whole digits and frac_digits (<= 9) decimals; zero now and then."""
    if rng.random() < 0.08:
        return D(0)
    whole = "".join(rng.choice("0123456789") for _ in range(rng.randint(0, min(18, int_digits)))) or "0"
    frac = "".join(rng.choice("0123456789") for _ in range(rng.randint(0, min(9, frac_digits))))
    v = D(whole + ("." + frac if frac else ""))
    return -v if rng.random() < 0.4 else v


def lit(v: D) -> str:
    return format(v, "f")


class Cases:
    def __init__(self) -> None:
        self.items: list[dict] = []

    def add(self, kind: str, group: str, tsv: list, decl: list[str], proc: list[str], **info) -> None:
        n = len(self.items)
        decl = [d.replace("#", str(n)) for d in decl]
        proc = [p.replace("#", str(n)) for p in proc]
        self.items.append({"n": n, "kind": kind, "group": group, "tsv": [kind, str(n)] + [str(x) for x in tsv],
                           "decl": decl, "proc": proc, **info})


def bytes_case(cases: Cases, kind: str, group: str, tsv: list, clause: str, value: D, **info) -> None:
    cases.add(kind, group, tsv + [lit(value)], [f"01 G-#.", f"   05 F-# {clause}."],
              [f"MOVE {lit(value)} TO YSRC", "MOVE YSRC TO F-#", "MOVE F-# TO YOUT",
               'DISPLAY "#|" YOUT "|" WITH NO ADVANCING',
               "PERFORM VARYING YI FROM 1 BY 1 UNTIL YI > LENGTH OF G-#",
               "  COMPUTE YB = FUNCTION ORD(G-#(YI:1)) - 1", '  DISPLAY YB " " WITH NO ADVANCING',
               "END-PERFORM", 'DISPLAY " "'], value=lit(value), clause=clause, **info)


def corpus_edited_pictures() -> list[str]:
    """Every numeric-edited PICTURE in the cached repositories (as written)."""
    found = set()
    for f in glob.glob(os.path.join(ROOT, "data", "source_cache", "*.json")):
        for s in json.load(open(f, encoding="utf-8"))["sources"]:
            for m in re.finditer(r"\bPIC(?:TURE)?\s+(?:IS\s+)?(\S+?)\.?(?=\s|$)", s.get("content", ""), re.I):
                pic = m.group(1).upper().rstrip(".")
                if not EDIT_SYMBOLS.fullmatch(pic):
                    continue  # e.g. "Pic String" inside a literal
                try:
                    if cobol_layout._picture(pic)["category"] == "numeric-edited" and "P" not in pic:
                        found.add(pic)
                except cobol_layout.LayoutError:
                    continue
    return sorted(found)


def generated_pictures(rng: random.Random, count: int) -> list[str]:
    out = set()
    while len(out) < count:
        body = rng.choice(["float$", "float+", "float-", "Z", "*", "9"])
        prefix = suffix = ""
        if body.startswith("float"):
            ch = body[-1]
            run = ch * rng.randint(2, 5)
            if rng.random() < 0.5 and len(run) > 3:
                run = run[:2] + "," + run[2:]
            core = run + "9" * rng.randint(0, 2)
            if ch == "$":
                suffix = rng.choice(["", "", "CR", "DB", "-", "+"])
            else:
                prefix = rng.choice(["", "$"])
        else:
            sym = body
            core = (sym * rng.randint(1, 4) + ("," + sym * 3 if rng.random() < 0.3 else "") + "9" * rng.randint(0, 2)
                    if sym != "9" else "9" * rng.randint(1, 5))
            if sym != "*" or rng.random() < 0.5:
                prefix = rng.choice(["", "", "$", "+", "-"])
            if not prefix or prefix == "$":
                suffix = rng.choice(["", "", "CR", "DB", "-", "+"])
        frac = rng.choice(["", ".99", ".9", "V99", ".999"])
        # Z or * after the point only when every digit position is Z or * (COBOL rule); a floating
        # $ past the point is valid IBM COBOL but GnuCOBOL reads it as a trailing currency sign
        if body in ("Z", "*") and frac.startswith(".") and "9" not in core and rng.random() < 0.3:
            frac = "." + body * (len(frac) - 1)
        if body in ("float+", "float-") and frac.startswith(".") and "9" not in core and rng.random() < 0.3:
            frac = "." + body[-1] * (len(frac) - 1)
        if rng.random() < 0.15:
            core = core[:1] + "B" + core[1:] if len(core) > 2 and core[1] not in ",B" else core
        pic = prefix + core + frac + suffix
        if cobol_layout._picture(pic)["category"] == "numeric-edited":
            out.add(pic)
    return sorted(out)


def build_cases(rng: random.Random, n: int) -> tuple[Cases, list[str]]:
    cases = Cases()
    for group, enc in (("ibm", "ASCII_NATIVE"), ("ebcdic", "ASCII_OVERPUNCH")):
        for _ in range(n):
            d = rng.randint(1, 18)
            s = rng.randint(0, min(d, 9))
            signed = rng.random() < 0.7
            pos = rng.choice(list(SIGN_CLAUSE)) if signed else "TRAILING"
            v = rand_value(rng, d - s + 2, s + 2)
            clause = "PIC " + num_pic(d, s, signed) + (SIGN_CLAUSE[pos] if signed else "")
            bytes_case(cases, "Z", group, [d, s, str(signed).lower(), pos, enc], clause, v)
    for _ in range(n):
        d = rng.randint(1, 18)
        s = rng.randint(0, min(d, 9))
        signed = rng.random() < 0.7
        v = rand_value(rng, d - s + 2, s + 2)
        bytes_case(cases, "P", "ibm", [d, s, str(signed).lower()], "PIC " + num_pic(d, s, signed) + " COMP-3", v)
    for group, usage, order, trunc in (("ibm", "COMP", "BIG", "BIN"), ("ibm", "COMP-5", "LITTLE", "BIN"),
                                       ("trunc", "COMP", "BIG", "STD")):
        for _ in range(n):
            d = rng.randint(3, 18)
            s = rng.randint(0, min(d, 9))
            signed = rng.random() < 0.7
            size = 2 if d <= 4 else 4 if d <= 9 else 8
            v = rand_value(rng, min(18, d - s + 2), s + 2)
            bytes_case(cases, "B", group, [d, s, str(signed).lower(), size, order, trunc],
                       "PIC " + num_pic(d, s, signed) + " " + usage, v)
    corpus = corpus_edited_pictures()
    pictures = [(p, "corpus") for p in corpus] + [(p, "generated") for p in generated_pictures(rng, n // 2)]
    for pic, origin in pictures:
        info = cobol_layout._picture(pic)
        for _ in range(8):
            v = rand_value(rng, info["digits"] - info["scale"] + 1, info["scale"] + 1)
            cases.add("E", "ibm", [pic, lit(v)], [f"01 E-# PIC {pic}."],
                      [f"MOVE {lit(v)} TO YSRC", "MOVE YSRC TO E-#", 'DISPLAY "#|" E-# "|"'],
                      picture=pic, origin=origin, value=lit(v))
    letters = "ABCXYZ 0189"
    for _ in range(n // 2):
        text = "".join(rng.choice(letters) for _ in range(rng.randint(1, 12))).replace('"', "")
        length, just = rng.randint(1, 10), rng.random() < 0.4
        cases.add("MA", "ibm", [length, str(just).lower(), text],
                  [f"01 X-# PIC X({length})" + (" JUSTIFIED RIGHT" if just else "") + "."],
                  [f'MOVE "{text}" TO X-#', 'DISPLAY "#|" X-# "|"'], text=text)
        k = rng.randint(1, 9)
        v = rand_value(rng, k + 1, 0)
        cases.add("MN", "ibm", [k, length, str(just).lower(), lit(v)],
                  [f"01 S-# PIC S9({k}).", f"01 X-# PIC X({length})" + (" JUSTIFIED RIGHT" if just else "") + "."],
                  [f"MOVE {lit(v)} TO S-#", "MOVE S-# TO X-#", 'DISPLAY "#|" X-# "|"'], value=lit(v))
        d = rng.randint(1, 12)
        s = rng.randint(0, min(d, 4))
        signed = rng.random() < 0.5
        digits = "".join(rng.choice("0123456789") for _ in range(rng.randint(1, 12)))
        cases.add("AN", "ibm", [d, s, str(signed).lower(), digits],
                  [f"01 A-# PIC X({len(digits)}).", f"01 N-# PIC {num_pic(d, s, signed)}."],
                  [f'MOVE "{digits}" TO A-#', "MOVE A-# TO N-#", "MOVE N-# TO YOUT", 'DISPLAY "#|" YOUT "|"'],
                  text=digits)
        pic = rng.choice(ALNUM_EDITED)
        text = "".join(rng.choice("ABCDEFGH12") for _ in range(rng.randint(1, 10)))
        cases.add("AE", "ibm", [pic, text], [f"01 Y-# PIC {pic}."], [f'MOVE "{text}" TO Y-#', 'DISPLAY "#|" Y-# "|"'],
                  picture=pic, text=text)
    return cases, corpus


def programs(cases: Cases, compile_flags: dict[str, str] | None = None,
             head: str = HEAD) -> dict[str, tuple[str, str]]:
    """name -> (group, source); at most CHUNK cases per program."""
    out = {}
    for group in compile_flags or COMPILE:
        items = [c for c in cases.items if c["group"] == group]
        for k in range(0, len(items), CHUNK):
            part = items[k:k + CHUNK]
            name = f"{group}{k // CHUNK:02d}"
            src = (head.format(name=name.upper()) + "\n".join(d for c in part for d in c["decl"])
                   + "\nPROCEDURE DIVISION.\n" + "\n".join(p for c in part for p in c["proc"]) + "\nSTOP RUN.\n")
            out[name] = (group, src)
    return out


def _tar(files: dict[str, bytes]) -> bytes:
    buf = io.BytesIO()
    with tarfile.open(fileobj=buf, mode="w:gz") as tar:
        for name, data in files.items():
            info = tarfile.TarInfo(name)
            info.size = len(data)
            tar.addfile(info, io.BytesIO(data))
    return buf.getvalue()


def _project_files(check: str) -> dict[str, bytes]:
    files = {}
    for base, prefix in ((os.path.join(ROOT, "java_standard", "parent"), "java_standard/parent"),
                         (os.path.join(ROOT, "cobol_runtime"), "cobol_runtime")):
        for d, dirs, names in os.walk(base):
            dirs[:] = [x for x in dirs if x != "target"]
            for nm in names:
                full = os.path.join(d, nm)
                rel = os.path.relpath(full, base).replace(os.sep, "/")
                files[f"{prefix}/{rel}"] = open(full, "rb").read()
    files["Check.java"] = open(check, "rb").read()
    return files


def run_sandbox(cases: Cases, progs: dict[str, tuple[str, str]], compile_flags: dict[str, str] | None = None,
                check: str = os.path.join(HERE, "runtime_check", "Check.java")) -> dict:
    from services.sandbox import SandboxSession

    compile_flags = compile_flags or COMPILE
    files = _project_files(check)
    files["cases.tsv"] = "\n".join("\t".join(c["tsv"]) for c in cases.items).encode("utf-8")
    for name, (_, src) in progs.items():
        files[f"programs/{name}.cbl"] = src.encode("utf-8")
    compile_lines = " ; ".join(f"({compile_flags[g]} -o {n} {n}.cbl 2> {n}.err && ./{n} > {n}.out 2>> {n}.err)"
                               for n, (g, _) in progs.items())
    script = ("set +e; cd /home/user/rt/cobol_runtime && "
              "mvn -o -B -ntp verify > ../build.log 2>&1; echo $? > ../build.rc; "
              "mvn -o -B -ntp -Pstrict verify > ../strict.log 2>&1; echo $? > ../strict.rc; "
              "cd /home/user/rt && (time java -cp cobol_runtime/target/cobol-runtime-1.0.0.jar Check.java cases.tsv "
              "> java.out 2> java.err) 2> java.time; "
              f"cd /home/user/rt/programs && {compile_lines}; "
              "cd /home/user/rt && cp cobol_runtime/target/pit-reports/mutations.xml . 2>/dev/null; "
              "tar -czf /tmp/results.tgz build.log build.rc strict.log strict.rc java.out java.err java.time "
              "mutations.xml programs/*.out programs/*.err 2>/dev/null; true")
    out: dict[str, str] = {}
    with SandboxSession() as s:
        s.write({"/tmp/rt.tgz": _tar(files)})
        s.run("mkdir -p /home/user/rt && cd /home/user/rt && tar -xzf /tmp/rt.tgz", timeout=60)
        s.run(script, timeout=1700)
        data = s.read_bytes("/tmp/results.tgz")
    with tarfile.open(fileobj=io.BytesIO(data), mode="r:gz") as tar:
        for m in tar.getmembers():
            if m.isfile():
                out[m.name] = tar.extractfile(m).read().decode("utf-8", "replace")
    return out


def _lines(text: str) -> dict[int, str]:
    got = {}
    for line in text.splitlines():
        m = re.match(r"(\d+)\|(.*)$", line)
        if m:
            got[int(m.group(1))] = m.group(2)
    return got


def compare(cases: Cases, results: dict) -> dict:
    java = _lines(results.get("java.out", ""))
    gnu: dict[int, str] = {}
    for name, text in results.items():
        if name.startswith("programs/") and name.endswith(".out"):
            gnu.update(_lines(text))
    rows: dict[str, dict] = {}
    for c in cases.items:
        key = c["kind"] + ("/" + c["group"] if c["kind"] in "ZB" else "")
        if c["kind"] == "B":
            key += "/" + c["tsv"][-2] + "/" + c["tsv"][-3]
        row = rows.setdefault(key, {"cases": 0, "matched": 0, "missing": 0, "gnucobol_limit": 0,
                                    "gnucobol_differs": 0, "differences": {}, "mismatches": []})
        row["cases"] += 1
        j, g = java.get(c["n"]), gnu.get(c["n"])
        if j is None or g is None:
            row["missing"] += 1  # the case's GnuCOBOL program did not compile (listed separately)
            continue
        ok, detail = _same(c, j, g)
        if ok:
            row["matched"] += 1
        elif _beyond_64_bits(c):
            # GnuCOBOL cuts a binary to its PICTURE in 64-bit arithmetic: a value whose unscaled
            # form needs more than 63 bits comes out wrong there; COBOL keeps the low-order digits
            row["gnucobol_limit"] += 1
        elif reason := _known_difference(c, j, g):
            # the library follows the IBM / ISO rule where GnuCOBOL does something else (see below)
            row["gnucobol_differs"] += 1
            example = row["differences"].setdefault(reason, {"count": 0, "example": None})
            example["count"] += 1
            example["example"] = example["example"] or {"case": c["tsv"], "java": j, "gnucobol": g}
        elif len(row["mismatches"]) < 60:
            row["mismatches"].append({"case": c["tsv"], "clause": c.get("clause"), "java": j, "gnucobol": g,
                                      "detail": detail, "origin": c.get("origin")})
    return rows


def _beyond_64_bits(c: dict) -> bool:
    if c["kind"] != "B" or c["tsv"][-2] != "STD":
        return False
    scale = int(c["tsv"][3])
    unscaled = int(abs(D(c["value"])).scaleb(scale).to_integral_value(rounding=decimal.ROUND_DOWN))
    return unscaled >= 2 ** 63


SIGNS = set(" +-CRDB")


def _known_difference(c: dict, j: str, g: str) -> str | None:
    """Why an editing result differs from GnuCOBOL, when the library follows the IBM / ISO rule.

    Each rule only accepts differences at the positions that rule is about, so any other wrong
    character is still reported as a mismatch.
    """
    g = g.removesuffix("|")
    if c["kind"] != "E" or len(j) != len(g) or j.startswith("ERROR"):
        return None
    picture, value = c["tsv"][2], D(c["tsv"][3])
    diff = [(a, b) for a, b in zip(j, g) if a != b]
    zero = not any(ch in "123456789" for ch in j)
    if zero and value < 0 and all(a in " +" and b in "-CRDB" for a, b in diff):
        return "edited zero shown positive; GnuCOBOL keeps the minus on a fixed sign"
    shown_sign = SIGNS if value < 0 else set(" +")
    if zero and "*" in picture and "9" not in picture and all(a == "*" and b in shown_sign for a, b in diff):
        return "zero with all '*': the whole item is '*' (IBM); GnuCOBOL keeps the sign position"
    if (picture[-1] in "+-" and picture.count("$") >= 2 and g.count("$") > j.count("$")
            and all(a in SIGNS | {"$"} or b == "$" for a, b in diff)):
        return "floating '$' with a trailing sign: GnuCOBOL prints an extra '$' and drops the sign"
    whole = re.split(r"[.V]", picture)[0]
    int_digits = sum(whole.count(ch) for ch in "9Z*") + sum(max(whole.count(ch) - 1, 0) for ch in "$+-")
    if abs(value) >= 10 ** int_digits and all(a in " *" and b == "0" for a, b in diff):
        return "high-order digits cut off: GnuCOBOL decides zero suppression before cutting them"
    return None


def _same(c: dict, j: str, g: str) -> tuple[bool, str]:
    if j.startswith("ERROR"):
        return False, "library error"
    if c["kind"] in ("Z", "P", "B"):
        jp = j.split("|")
        value, raw = g.split("|", 1)
        gnu_hex = "".join(f"{int(x):02X}" for x in raw.split())
        if jp[0] != gnu_hex:
            return False, "bytes differ"
        if D(jp[1]) != D(value.strip()):
            return False, "value differs"
        if c["kind"] == "Z" and c["group"] == "ebcdic":
            as_text = bytes(int(x) for x in raw.split()).decode("latin-1")
            if jp[2] != as_text:
                return False, "EBCDIC bytes are not the EBCDIC form of GnuCOBOL's"
        return True, ""
    if c["kind"] == "AN":
        return D(j) == D(g.removesuffix("|").strip()), "value differs"
    return j + "|" == g, "text differs"


def _mismatches(r: dict) -> int:
    return r["cases"] - r["matched"] - r["gnucobol_limit"] - r["gnucobol_differs"] - r["missing"]


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--cases", type=int, default=600, help="cases per codec and group")
    ap.add_argument("--seed", type=int, default=20261204)
    ap.add_argument("--out", default=os.path.join(ROOT, "data", "harness"))
    args = ap.parse_args()
    started = time.perf_counter()
    rng = random.Random(args.seed)
    cases, corpus = build_cases(rng, args.cases)
    progs = programs(cases)
    print(f"{len(cases.items)} cases in {len(progs)} GnuCOBOL programs; {len(corpus)} edited PICTUREs from the corpus",
          flush=True)
    results = run_sandbox(cases, progs)
    rows = compare(cases, results)
    compile_errors = {n: results.get(f"programs/{n}.err", "")[:600] for n in progs
                      if f"programs/{n}.out" not in results or "error" in results.get(f"programs/{n}.err", "")}
    build = {"rc": results.get("build.rc", "").strip(), "strict_rc": results.get("strict.rc", "").strip(),
             "tests": re.findall(r"Tests run: \d+, Failures: \d+, Errors: \d+, Skipped: \d+(?!,)",
                                 results.get("build.log", ""))[-1:],
             "checkstyle": re.findall(r"You have \d+ Checkstyle violations?", results.get("build.log", ""))[-1:],
             "mutation": re.findall(r">> Generated \d+ mutations Killed \d+ \(\d+%\)", results.get("strict.log", ""))[-1:],
             "line_coverage": re.findall(r">> Line Coverage[^\n]*", results.get("strict.log", ""))[-1:],
             "java_time": results.get("java.time", "").strip().replace("\n", "; ")}
    total = {"cases": sum(r["cases"] for r in rows.values()), "matched": sum(r["matched"] for r in rows.values()),
             "gnucobol_limit": sum(r["gnucobol_limit"] for r in rows.values()),
             "gnucobol_differs": sum(r["gnucobol_differs"] for r in rows.values()),
             "not_compiled": sum(r["missing"] for r in rows.values()),
             "seconds": round(time.perf_counter() - started, 1), "seed": args.seed, "build": build,
             "corpus_pictures": len(corpus)}
    os.makedirs(args.out, exist_ok=True)
    with open(os.path.join(args.out, "runtime_check.json"), "w", encoding="utf-8") as fh:
        json.dump({"total": total, "rows": rows, "compile_errors": compile_errors}, fh, indent=1)
    md = ["# COBOL runtime library vs GnuCOBOL", "", f"Seed {args.seed}; {len(progs)} GnuCOBOL programs.", "",
          "| Check | Cases | Match | GnuCOBOL 64-bit limit | Known GnuCOBOL difference | Not compiled | Mismatch |",
          "|---|---|---|---|---|---|---|"]
    md += [f"| {k} | {r['cases']} | {r['matched']} | {r['gnucobol_limit']} | {r['gnucobol_differs']} | {r['missing']} "
           f"| {_mismatches(r)} |" for k, r in sorted(rows.items())]
    md += ["", f"**Total:** {total['matched']}/{total['cases']} match ({total['seconds']} s).", "",
           f"Library build: {build}", "", "## Known GnuCOBOL differences (library follows IBM / ISO)", ""]
    md += [f"- {k}: {reason}: {d['count']} (e.g. `{d['example']}`)" for k, r in sorted(rows.items())
           for reason, d in r["differences"].items()] or ["None."]
    md += ["", "## Mismatches", ""]
    md += [f"- {k}: `{m}`" for k, r in sorted(rows.items()) for m in r["mismatches"]] or ["None."]
    md += ["", "## Programs with compile errors", ""] + ([f"- {n}: {e}" for n, e in compile_errors.items()]
                                                          or ["None."])
    with open(os.path.join(args.out, "runtime_check.md"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(md) + "\n")
    for k, r in sorted(rows.items()):
        print(f"{k:22} {r['matched']:5}/{r['cases']:<5} gnucobol-limit {r['gnucobol_limit']} "
              f"gnucobol-differs {r['gnucobol_differs']} not-compiled {r['missing']} mismatches {_mismatches(r)}")
    print(f"\nTOTAL {total['matched']}/{total['cases']} match; build {build}; {total['seconds']} s")


if __name__ == "__main__":
    main()
