"""Harness (spec P5.1): COBOL arithmetic in the runtime library (P2.3 step 2) checked against GnuCOBOL.

Run from YumesoraiProducts/flask-api:
    python harness/arithmetic_check.py [--cases N] [--seed S] [--out <dir>]

Generates random arithmetic statements (seeded, so a run can be repeated): COMPUTE with random
expressions, the ADD / SUBTRACT / MULTIPLY / DIVIDE forms, DIVIDE ... REMAINDER and powers, over
display, packed and binary operands and receivers, with and without ROUNDED (every ROUNDED MODE)
and ON SIZE ERROR. In one E2B sandbox it builds the library with the Java standard's gates, runs
every statement through the library (arithmetic_check/Check.java) and through GnuCOBOL programs,
and compares the stored values and size errors. Writes a scorecard (JSON + Markdown). No AI.

GnuCOBOL groups: "ibm" (-std=ibm: binary limited by its bytes like TRUNC(BIN)); "std" (-std=default
with 2/4/8-byte binaries: binary cut to its PICTURE like IBM's default TRUNC(STD)). Both compute
intermediate results exactly: GnuCOBOL 3.1.2's IBM-style precision (-farithmetic-osvs, on with
-std=ibm) gives wrong results (e.g. (- (- 132.8)) - 62.623 = 37.377), so it is switched off. Where
IBM's documented precision changes a result, the difference is explained by arithmetic_model.py:
the library must equal the IBM model and GnuCOBOL the exact model.

How each statement form is written as an expression for the library (what the translator does):
ADD a b TO r -> r = (a + b) + r; ADD a b GIVING r -> a + b; SUBTRACT a b FROM r -> r - (a + b);
SUBTRACT a FROM b GIVING r -> b - a; MULTIPLY a BY r -> a * r; MULTIPLY a BY b GIVING r -> a * b;
DIVIDE a INTO r -> r / a; DIVIDE a BY b GIVING r -> a / b; DIVIDE ... REMAINDER uses
Arithmetic.divideWithRemainder.
"""
from __future__ import annotations

import argparse
import decimal
import json
import os
import random
import re
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import arithmetic_model as model  # noqa: E402
import runtime_check as rc  # noqa: E402  (shares the sandbox runner and the .env loading)

D = decimal.Decimal
HERE = os.path.dirname(os.path.abspath(__file__))
COMPILE = {
    "ibm": "cobc -x -free -std=ibm -fno-arithmetic-osvs",
    "std": "cobc -x -free -std=default -fbinary-size=2-4-8",
}
HEAD = """IDENTIFICATION DIVISION.
PROGRAM-ID. {name}.
DATA DIVISION.
WORKING-STORAGE SECTION.
01 YOUT PIC -9(20).9(9).
"""
USAGES = ["", " COMP-3", " COMP", " COMP-5"]
MODES = ["NEAREST-AWAY-FROM-ZERO", "AWAY-FROM-ZERO", "NEAREST-EVEN", "NEAREST-TOWARD-ZERO",
         "TOWARD-GREATER", "TOWARD-LESSER", "PROHIBITED", "TRUNCATION"]


class Field:
    """A numeric item: PICTURE, usage and how the library limits it."""

    def __init__(self, rng: random.Random, max_digits: int, max_scale: int, group: str, receiver: bool) -> None:
        self.digits = rng.randint(1, max_digits)
        self.scale = rng.randint(0, min(self.digits, max_scale))
        self.signed = rng.random() < 0.75
        self.usage = rng.choice(USAGES)
        if self.usage == " COMP-5" and self.digits < 3:
            self.digits = 3  # GnuCOBOL stores 1-2 digit COMP-5 in one byte; IBM never does
            self.scale = min(self.scale, 3)
        full = self.usage == " COMP-5" or (self.usage == " COMP" and group == "ibm")
        self.storage = "DECIMAL" if self.usage in ("", " COMP-3") else ("BINARY_FULL" if full else "BINARY_PICTURE")
        self.bytes = 0 if self.storage == "DECIMAL" else (2 if self.digits <= 4 else 4 if self.digits <= 9 else 8)
        self.receiver = receiver

    def clause(self) -> str:
        return f"PIC {rc.num_pic(self.digits, self.scale, self.signed)}{self.usage}"

    def value(self, rng: random.Random, nonzero: bool = False) -> D:
        while True:
            whole = "".join(rng.choice("0123456789") for _ in range(rng.randint(0, self.digits - self.scale))) or "0"
            frac = "".join(rng.choice("0123456789") for _ in range(self.scale))
            v = D(whole + ("." + frac if frac else ""))
            if rng.random() < 0.06 and not nonzero:
                v = D(0)
            if self.signed and rng.random() < 0.4:
                v = -v
            if v != 0 or not nonzero:
                return v

    def spec(self) -> str:
        return f"{self.digits},{self.scale},{str(self.signed).lower()}"


class Statement:
    """One case: declarations, COBOL statement and the library's view of it."""

    def __init__(self, cases: rc.Cases, rng: random.Random, group: str) -> None:
        self.cases, self.rng, self.group = cases, rng, group
        self.decl: list[str] = []
        self.proc: list[str] = []
        self.count = 0

    def operand(self, max_digits: int = 12, max_scale: int = 4, nonzero: bool = False) -> tuple[str, str]:
        """(COBOL text, library spec) of an item or a literal."""
        if self.rng.random() < 0.3:
            whole = str(self.rng.randint(0 if not nonzero else 1, 10 ** self.rng.randint(1, 4) - 1))
            frac = "".join(self.rng.choice("0123456789") for _ in range(self.rng.choice([0, 0, 1, 2, 3])))
            text = whole + ("." + frac if frac else "")
            if nonzero and D(text) == 0:
                text = "7"
            return text, f"L:{text}"
        f = Field(self.rng, max_digits, max_scale, self.group, False)
        name = f"A-#-{self.count}"
        self.count += 1
        v = f.value(self.rng, nonzero)
        self.decl.append(f"01 {name} {f.clause()}.")
        self.proc.append(f"MOVE {rc.lit(v)} TO {name}")
        return name, f"I:{f.spec()}:{rc.lit(v)}"

    def receiver(self, initial: bool = False) -> tuple[str, Field, str]:
        f = Field(self.rng, 18, 6, self.group, True)
        name = f"R-#-{self.count}"
        self.count += 1
        self.decl.append(f"01 {name} {f.clause()}.")
        v = f.value(self.rng)
        self.proc.append(f"MOVE {rc.lit(v)} TO {name}")
        return name, f, f"I:{f.spec()}:{rc.lit(v)}" if initial else ""

    def rounding(self) -> tuple[str, str]:
        x = self.rng.random()
        if x < 0.45:
            return "", "TRUNCATION"
        if x < 0.7:
            return " ROUNDED", "NEAREST_AWAY_FROM_ZERO"
        mode = self.rng.choice(MODES)
        return f" ROUNDED MODE {mode}", mode.replace("-", "_")

    def expression(self, ops: int, powers: bool) -> tuple[str, str]:
        if ops == 0:
            return self.operand()
        kind = self.rng.choices(["+", "-", "*", "/", "neg", "**"], [3, 3, 3, 2, 0.4, 2 if powers else 0])[0]
        if kind == "neg":
            text, spec = self.expression(ops - 1, powers)
            return f"(- {text})", f"( neg {spec} )"
        if kind == "**":
            base = self.operand(max_digits=3, max_scale=2)
            if self.rng.random() < 0.5:
                e = str(self.rng.randint(-2, 4))
                exp = (e, f"L:{e}")
            else:
                f = Field(self.rng, 1, 0, self.group, False)
                f.signed = False
                name = f"A-#-{self.count}"
                self.count += 1
                v = D(self.rng.randint(0, 4))
                self.decl.append(f"01 {name} {f.clause()}.")
                self.proc.append(f"MOVE {v} TO {name}")
                exp = (name, f"I:{f.spec()}:{v}")
            return f"({base[0]} ** {exp[0]})", f"( ** {base[1]} {exp[1]} )"
        left_ops = self.rng.randint(0, ops - 1)
        lt, ls = self.expression(left_ops, powers)
        if kind == "/" and self.rng.random() < 0.85:
            rt, rs = self.operand(nonzero=True)
        else:
            rt, rs = self.expression(ops - 1 - left_ops, powers)
        return f"({lt} {kind} {rt})", f"( {kind} {ls} {rs} )"

    def emit(self, kind: str, tsv: list[str], statement: str, handler: bool, show: list[str]) -> None:
        display = []
        for k, name in enumerate(show):
            display += [f"MOVE {name} TO YOUT",
                        f'DISPLAY "{"#|" if k == 0 else "|"}" YOUT' + (" WITH NO ADVANCING" if k < len(show) - 1 else "")]
        if handler:
            body = [statement, '  ON SIZE ERROR DISPLAY "#|S"', "  NOT ON SIZE ERROR"] + ["    " + d for d in display]
            body.append("END-" + statement.split()[0])
        else:
            body = [statement] + display
        self.cases.add(kind, self.group, [("Y" if handler else "N")] + tsv, self.decl, self.proc + body)


def compute_case(cases: rc.Cases, rng: random.Random, group: str, kind: str) -> None:
    s = Statement(cases, rng, group)
    handler = kind != "N"
    for _ in range(20):  # without a handler a division by zero would stop the program
        s = Statement(cases, rng, group)
        text, spec = s.expression(rng.randint(1, 4), powers=kind == "X")
        if handler or (" / " not in text and "**" not in text):
            break
    name, f, _ = s.receiver()
    rtext, rmode = s.rounding()
    s.emit(kind, [f"{f.spec()},{f.storage},{f.bytes},{rmode}", spec],
           f"COMPUTE {name}{rtext} = {text}", handler, [name])


def form_case(cases: rc.Cases, rng: random.Random, group: str) -> None:
    s = Statement(cases, rng, group)
    form = rng.choice(["ADD TO", "ADD GIVING", "SUBTRACT FROM", "SUBTRACT GIVING", "MULTIPLY BY",
                       "MULTIPLY GIVING", "DIVIDE INTO", "DIVIDE BY GIVING", "DIVIDE INTO GIVING"])
    a = s.operand(nonzero=form.startswith("DIVIDE INTO"))
    b = s.operand(nonzero=form == "DIVIDE BY GIVING")
    name, f, current = s.receiver(initial=True)
    rtext, rmode = s.rounding()
    stmt, spec = {
        "ADD TO": (f"ADD {a[0]} {b[0]} TO {name}{rtext}", f"( + ( + {a[1]} {b[1]} ) {current} )"),
        "ADD GIVING": (f"ADD {a[0]} {b[0]} GIVING {name}{rtext}", f"( + {a[1]} {b[1]} )"),
        "SUBTRACT FROM": (f"SUBTRACT {a[0]} {b[0]} FROM {name}{rtext}", f"( - {current} ( + {a[1]} {b[1]} ) )"),
        "SUBTRACT GIVING": (f"SUBTRACT {a[0]} FROM {b[0]} GIVING {name}{rtext}", f"( - {b[1]} {a[1]} )"),
        "MULTIPLY BY": (f"MULTIPLY {a[0]} BY {name}{rtext}", f"( * {a[1]} {current} )"),
        "MULTIPLY GIVING": (f"MULTIPLY {a[0]} BY {b[0]} GIVING {name}{rtext}", f"( * {a[1]} {b[1]} )"),
        "DIVIDE INTO": (f"DIVIDE {a[0]} INTO {name}{rtext}", f"( / {current} {a[1]} )"),
        "DIVIDE BY GIVING": (f"DIVIDE {a[0]} BY {b[0]} GIVING {name}{rtext}", f"( / {a[1]} {b[1]} )"),
        "DIVIDE INTO GIVING": (f"DIVIDE {a[0]} INTO {b[0]} GIVING {name}{rtext}", f"( / {b[1]} {a[1]} )"),
    }[form]
    s.emit("F", [f"{f.spec()},{f.storage},{f.bytes},{rmode}", spec], stmt, True, [name])
    cases.items[-1]["form"] = form


def remainder_case(cases: rc.Cases, rng: random.Random, group: str) -> None:
    s = Statement(cases, rng, group)
    a = s.operand(max_digits=12)
    b = s.operand(max_digits=6, nonzero=rng.random() < 0.95)
    q, fq, _ = s.receiver()
    r, fr, _ = s.receiver()
    rtext, rmode = s.rounding()
    s.emit("R", [f"{fq.spec()},{fq.storage},{fq.bytes},{rmode}", f"{fr.spec()},{fr.storage},{fr.bytes},TRUNCATION",
                 a[1], b[1]], f"DIVIDE {a[0]} BY {b[0]} GIVING {q}{rtext} REMAINDER {r}", True, [q, r])


def build_cases(rng: random.Random, n: int) -> rc.Cases:
    cases = rc.Cases()
    for group in COMPILE:
        for _ in range(n):
            compute_case(cases, rng, group, "C")
        for _ in range(n // 3):
            compute_case(cases, rng, group, "N")
        for _ in range(n // 2):
            form_case(cases, rng, group)
        for _ in range(n // 4):
            remainder_case(cases, rng, group)
        for _ in range(n // 4):
            compute_case(cases, rng, group, "X")
    return cases


def _value(text: str) -> D | str:
    text = text.strip()
    if text in ("S", "THROW") or text.startswith("ERROR"):
        return text
    return D(text)


NEGATIVE_LITERAL_EXPONENT = re.compile(r"\( \*\* [IL]:\S+ L:-\d")


def _gnucobol_defect(tsv: list[str], jv: list, gv: list, ibm: list, exact: list) -> str | None:
    """A GnuCOBOL 3.1.2 defect: the case is of a kind where GnuCOBOL was shown to be wrong, and the
    library equals the IBM model (negative exponents: checked against the model only) or both models
    (otherwise). Anything else stays a mismatch."""
    expression = " ".join(tsv[4:])
    if jv == ibm and NEGATIVE_LITERAL_EXPONENT.search(expression):
        # checked against the model only: GnuCOBOL cannot be used for these
        return "negative exponent: GnuCOBOL gives wrong values (19 ** -1 = -15.0125, (-4) ** -2 = 4294967296)"
    if not (jv == ibm == exact):
        return None
    if tsv[3].endswith(",PROHIBITED") and gv == ["S"]:
        return ("ROUNDED MODE PROHIBITED: GnuCOBOL raises a size error when the intermediate result has "
                "more decimal places than the receiver, even when they are zeros")
    return None


def compare(cases: rc.Cases, results: dict) -> dict:
    java = rc._lines(results.get("java.out", ""))
    gnu: dict[int, str] = {}
    for name, text in results.items():
        if name.startswith("programs/") and name.endswith(".out"):
            gnu.update(rc._lines(text))
    rows: dict[str, dict] = {}
    for c in cases.items:
        key = f"{c['kind']}/{c['group']}"
        row = rows.setdefault(key, {"cases": 0, "matched": 0, "ibm_precision": 0, "gnucobol_defect": 0, "missing": 0,
                                    "model_differs": 0, "examples": [], "defects": {}, "mismatches": []})
        row["cases"] += 1
        j, g = java.get(c["n"]), gnu.get(c["n"])
        if j is None or g is None:
            row["missing"] += 1
            continue
        jv = [_value(x) for x in j.split("|")]
        gv = [_value(x) for x in g.split("|")]
        ibm, exact = model.outcome(c["tsv"], True), model.outcome(c["tsv"], False)
        if jv != ibm:
            row["model_differs"] += 1  # the library does not follow the written-down rules
        if jv == gv and jv == ibm:
            row["matched"] += 1
        elif jv == ibm and gv == exact and ibm != exact:
            # IBM's intermediate precision alone changes the stored result
            row["ibm_precision"] += 1
            if len(row["examples"]) < 5:
                row["examples"].append({"case": c["tsv"], "java": j, "gnucobol": g})
        elif reason := _gnucobol_defect(c["tsv"], jv, gv, ibm, exact):
            row["gnucobol_defect"] += 1
            d = row["defects"].setdefault(reason, {"count": 0, "example": None})
            d["count"] += 1
            d["example"] = d["example"] or {"case": c["tsv"], "java": j, "gnucobol": g}
        elif len(row["mismatches"]) < 80:
            row["mismatches"].append({"case": c["tsv"],
                                      "cobol": [p for p in c["proc"] if not p.startswith(("DISPLAY", "  ", "END-"))
                                                and not p.startswith("MOVE R-") and "YOUT" not in p],
                                      "java": j, "gnucobol": g, "ibm_model": [str(x) for x in ibm],
                                      "exact_model": [str(x) for x in exact]})
    return rows


def _mismatches(r: dict) -> int:
    return r["cases"] - r["matched"] - r["ibm_precision"] - r["gnucobol_defect"] - r["missing"]


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--cases", type=int, default=600, help="COMPUTE cases per group (other kinds scale with it)")
    ap.add_argument("--seed", type=int, default=20261207)
    ap.add_argument("--out", default=os.path.join(rc.ROOT, "data", "harness"))
    args = ap.parse_args()
    started = time.perf_counter()
    cases = build_cases(random.Random(args.seed), args.cases)
    progs = rc.programs(cases, COMPILE, HEAD)
    print(f"{len(cases.items)} statements in {len(progs)} GnuCOBOL programs", flush=True)
    results = rc.run_sandbox(cases, progs, COMPILE, os.path.join(HERE, "arithmetic_check", "Check.java"))
    rows = compare(cases, results)
    compile_errors = {n: results.get(f"programs/{n}.err", "")[:600] for n in progs
                      if f"programs/{n}.out" not in results or "error" in results.get(f"programs/{n}.err", "")}
    build = {"rc": results.get("build.rc", "").strip(), "strict_rc": results.get("strict.rc", "").strip(),
             "java_time": results.get("java.time", "").strip().replace("\n", "; ")}
    for key, pattern, log in (("tests", r"Tests run: \d+, Failures: \d+, Errors: \d+, Skipped: \d+(?!,)", "build.log"),
                              ("mutation", r">> Generated \d+ mutations Killed \d+ \(\d+%\)", "strict.log"),
                              ("line_coverage", r">> Line Coverage[^\n]*", "strict.log")):
        build[key] = re.findall(pattern, results.get(log, ""))[-1:]
    total = {key: sum(r[name] for r in rows.values()) for key, name in
             (("cases", "cases"), ("matched", "matched"), ("ibm_precision", "ibm_precision"),
              ("gnucobol_defect", "gnucobol_defect"), ("not_compiled", "missing"),
              ("model_differs", "model_differs"))}
    total.update({"mismatches": sum(_mismatches(r) for r in rows.values()),
             "seconds": round(time.perf_counter() - started, 1), "seed": args.seed, "build": build})
    os.makedirs(args.out, exist_ok=True)
    with open(os.path.join(args.out, "arithmetic_check.json"), "w", encoding="utf-8") as fh:
        json.dump({"total": total, "rows": rows, "compile_errors": compile_errors}, fh, indent=1)
    md = ["# COBOL arithmetic: runtime library vs GnuCOBOL", "", f"Seed {args.seed}; {len(progs)} GnuCOBOL programs.", "",
          "| Check | Cases | Match | IBM precision (explained) | GnuCOBOL defect | Library differs from IBM model "
          "| Not compiled | Mismatch |", "|---|---|---|---|---|---|---|---|"]
    md += [f"| {k} | {r['cases']} | {r['matched']} | {r['ibm_precision']} | {r['gnucobol_defect']} | "
           f"{r['model_differs']} | {r['missing']} | {_mismatches(r)} |" for k, r in sorted(rows.items())]
    md += ["", f"**Total:** {total['matched']}/{total['cases']} match, {total['ibm_precision']} explained by IBM "
           f"precision, {total['gnucobol_defect']} GnuCOBOL defects, {total['mismatches']} mismatches ({total['seconds']} s).", "", f"Library build: {build}", "",
           "## IBM precision examples (library = IBM model, GnuCOBOL = exact model)", ""]
    md += [f"- {k}: `{m}`" for k, r in sorted(rows.items()) for m in r["examples"]] or ["None."]
    md += ["", "## GnuCOBOL defects (library = IBM model = exact model)", ""]
    md += [f"- {k}: {reason}: {d['count']} (e.g. `{d['example']}`)" for k, r in sorted(rows.items())
           for reason, d in r["defects"].items()] or ["None."]
    md += ["", "## Mismatches", ""]
    md += [f"- {k}: `{m}`" for k, r in sorted(rows.items()) for m in r["mismatches"]] or ["None."]
    md += ["", "## Programs with compile errors", ""] + ([f"- {n}: {e}" for n, e in compile_errors.items()] or ["None."])
    with open(os.path.join(args.out, "arithmetic_check.md"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(md) + "\n")
    for k, r in sorted(rows.items()):
        print(f"{k:12} {r['matched']:5}/{r['cases']:<5} ibm-precision {r['ibm_precision']} gnucobol-defect {r['gnucobol_defect']} "
              f"library-vs-model {r['model_differs']} not-compiled {r['missing']} mismatches {_mismatches(r)}")
    print(f"\nTOTAL {total['matched']}/{total['cases']} match; {total['ibm_precision']} IBM precision; "
          f"{total['gnucobol_defect']} GnuCOBOL defects; "
          f"{total['mismatches']} mismatches; build {build}; {total['seconds']} s")


if __name__ == "__main__":
    main()
