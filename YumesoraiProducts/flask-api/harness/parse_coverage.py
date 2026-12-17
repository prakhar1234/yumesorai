"""Harness (spec P5.1), first slice: parse coverage of the benchmark repositories.

Run from YumesoraiProducts/flask-api:
    python harness/parse_coverage.py [--out <dir>]                         # in the E2B sandbox
    COBOL_EXPORT_JAR=<jar> JAVA=<java> python harness/parse_coverage.py    # with a local Java

Reads every repository in data/source_cache, parses its programs (services/cobol_parse.py) and
writes a scorecard (JSON + Markdown): programs parsed, statements and data items found, EXEC
blocks by language, copybooks generated / stubbed / missing, failures with reasons, time.
A change to the parser or the pre-step should not lower these numbers.
"""
from __future__ import annotations

import argparse
import collections
import glob
import json
import os
import sys
import time

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

from services import cobol_parse  # noqa: E402

SKIP = ("fix-logo",)  # the same files as another cached branch of that repository


def count_statements(stmts: list[dict]) -> int:
    return sum(1 + count_statements(s.get("children", [])) for s in stmts)


def count_items(items: list[dict]) -> int:
    return sum(1 + len(i.get("conditions", [])) + count_items(i.get("children", [])) for i in items)


def score_repository(name: str, models: list[dict], ws: dict) -> dict:
    ok = [m for m in models if m["ok"]]
    stmts = data = 0
    for m in ok:
        proc = m.get("procedure") or {}
        paras = proc.get("paragraphs", []) + [p for s in proc.get("sections", []) for p in s.get("paragraphs", [])]
        stmts += sum(count_statements(p.get("statements", [])) for p in paras)
        data += count_items(m.get("data", []))
    blocks = collections.Counter(b["lang"] for m in models for b in m["exec_blocks"])
    attached = sum(1 for m in ok for b in m["exec_blocks"] if b["division"] == "procedure")
    return {
        "repository": name,
        "programs": len(models),
        "parsed": len(ok),
        "statements": stmts,
        "data_items": data,
        "exec_blocks": dict(blocks),
        "exec_blocks_in_procedure": attached,
        "generated_maps": len(ws["generated_maps"]),
        "missing_copybooks": ws["missing_copybooks"],
        "failures": [{"path": m["path"], "error": (m["error"] or "")[:200], "at": m.get("error_at")}
                     for m in models if not m["ok"]],
        "pre_step_problems": [p for m in models for p in m["pre_step_problems"]],
        "parse_seconds": ws.get("parse_seconds"),
    }


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(os.path.dirname(__file__), "..", "data", "harness"))
    args = ap.parse_args()
    jar, java = os.getenv("COBOL_EXPORT_JAR"), os.getenv("JAVA", "java")
    rows, started = [], time.perf_counter()
    for f in sorted(glob.glob(os.path.join(os.path.dirname(__file__), "..", "data", "source_cache", "*.json"))):
        name = os.path.basename(f)[:-5]
        if any(s in name for s in SKIP):
            continue
        sources = json.load(open(f, encoding="utf-8"))["sources"]
        models, ws = (cobol_parse.parse_local(sources, jar, java) if jar else cobol_parse.parse_repository(sources))
        row = score_repository(name, models, ws)
        rows.append(row)
        print(f"{name[:48]:48} {row['parsed']:3}/{row['programs']:<3} statements {row['statements']:6} "
              f"data {row['data_items']:6} exec {sum(row['exec_blocks'].values()):4} maps {row['generated_maps']:2} "
              f"missing {len(row['missing_copybooks']):2} ({row['parse_seconds']} s)", flush=True)
    total = {"programs": sum(r["programs"] for r in rows), "parsed": sum(r["parsed"] for r in rows),
             "statements": sum(r["statements"] for r in rows), "data_items": sum(r["data_items"] for r in rows),
             "seconds": round(time.perf_counter() - started, 1), "parser": cobol_parse.PARSER_VERSION}
    os.makedirs(args.out, exist_ok=True)
    with open(os.path.join(args.out, "parse_coverage.json"), "w", encoding="utf-8") as fh:
        json.dump({"total": total, "repositories": rows}, fh, indent=1)
    md = ["# Parse coverage", "", f"Parser: `{total['parser']}`", "",
          "| Repository | Parsed | Statements | Data items | EXEC blocks | Generated maps | Missing copybooks |",
          "|---|---|---|---|---|---|---|"]
    for r in rows:
        miss = ", ".join(m["name"] + (" (IBM)" if m["system"] else "") for m in r["missing_copybooks"]) or "-"
        md.append(f"| {r['repository']} | {r['parsed']}/{r['programs']} | {r['statements']} | {r['data_items']} | "
                  f"{sum(r['exec_blocks'].values())} | {r['generated_maps']} | {miss} |")
    md += ["", f"**Total:** {total['parsed']}/{total['programs']} programs parsed; {total['statements']} statements; "
           f"{total['data_items']} data items ({total['seconds']} s).", "", "## Failures", ""]
    md += [f"- `{f['path']}`" + (f" ({f['at']['source']} line {f['at']['line']})" if f.get("at") else "")
           + f": {f['error']}" for r in rows for f in r["failures"]] or ["None."]
    with open(os.path.join(args.out, "parse_coverage.md"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(md) + "\n")
    print(f"\nTOTAL {total['parsed']}/{total['programs']} programs parsed; {total['statements']} statements; "
          f"{total['data_items']} data items; {total['seconds']} s")


if __name__ == "__main__":
    main()
