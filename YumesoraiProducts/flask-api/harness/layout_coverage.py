"""Harness (spec P5.1): data layout coverage, checked against GnuCOBOL.

Run from YumesoraiProducts/flask-api:
    python harness/layout_coverage.py [--out <dir>]                         # parse in the E2B sandbox
    COBOL_EXPORT_JAR=<jar> JAVA=<java> python harness/layout_coverage.py    # parse with a local Java

For every repository in data/source_cache: parse the programs (services/cobol_parse.py), lay out
every record (services/cobol_layout.py), then compile a probe program per parsed program with
GnuCOBOL in the sandbox and compare the compiler's offset and size of every named item with the
engine's (GnuCOBOL dialect: the IBM dialect differs only in DIALECTS). Writes a scorecard (JSON +
Markdown). No AI is used.
"""
from __future__ import annotations

import argparse
import io
import json
import os
import re
import sys
import tarfile
import time

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

from dotenv import load_dotenv  # noqa: E402

load_dotenv(os.path.join(os.path.dirname(__file__), "..", ".env"))  # E2B_API_KEY (git-ignored)

from services import cobol_layout, cobol_parse  # noqa: E402
from harness.parse_coverage import SKIP  # noqa: E402

COMPILE = "cobc -x -free -std=ibm -fcomplex-odo"


def _probe_name(repo: int, prog: int) -> str:
    return f"p{repo:02d}_{prog:03d}"


def run_probes(probes: dict[str, str]) -> dict[str, dict]:
    """Compile and run every probe in one sandbox: name -> {compiled, output, error}."""
    from services.sandbox import SandboxSession

    buf = io.BytesIO()
    with tarfile.open(fileobj=buf, mode="w:gz") as tar:
        for name, src in probes.items():
            data = src.encode("utf-8")
            info = tarfile.TarInfo(f"{name}.cbl")
            info.size = len(data)
            tar.addfile(info, io.BytesIO(data))
    script = ("cd /home/user/probes && tar -xzf /tmp/probes.tgz && for f in *.cbl; do n=${f%.cbl}; "
              f"if {COMPILE} -o $n $f 2> $n.err; then timeout 60 ./$n > $n.out 2>> $n.err; "
              "echo $? > $n.rc; fi; done; tar -czf /tmp/results.tgz *.out *.err *.rc 2>/dev/null; true")
    out: dict[str, dict] = {n: {"compiled": False, "output": "", "error": ""} for n in probes}
    with SandboxSession() as s:
        s.write({"/tmp/probes.tgz": buf.getvalue()})
        s.run("mkdir -p /home/user/probes", timeout=30)
        code, _, err = s.run(script, timeout=1500)
        data = s.read_bytes("/tmp/results.tgz")
    with tarfile.open(fileobj=io.BytesIO(data), mode="r:gz") as tar:
        for m in tar.getmembers():
            name, ext = m.name.rsplit(".", 1)
            if name not in out:
                continue
            text = tar.extractfile(m).read().decode("utf-8", "replace")
            if ext == "out":
                out[name]["output"] = text
            elif ext == "err":
                out[name]["error"] = text
            elif ext == "rc":
                out[name]["compiled"] = True
                out[name]["exit"] = int(text.strip() or "0")
    return out


def compare(model: dict, result: dict) -> dict:
    """Engine (GnuCOBOL dialect) against the compiler for one program."""
    _, probed = cobol_layout.probe_program(model)
    got = {}
    for line in result["output"].splitlines():
        m = re.fullmatch(r"\s*(\d+)\|\s*([+-]?\d+)\|\s*(\d+)\s*", line)
        if m:
            got[int(m.group(1))] = (int(m.group(2)), int(m.group(3)))
    row = {"items": len(probed), "measured": len(got), "matched": 0, "mismatches": []}
    for i, p in enumerate(probed):
        if i not in got:
            continue
        want = tuple(p["expected"])
        if got[i] == want:
            row["matched"] += 1
        else:
            row["mismatches"].append({"record": p["record"], "item": p["name"], "line": p.get("line"),
                                      "source": p.get("source"), "engine": list(want), "gnucobol": list(got[i])})
    return row


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(os.path.dirname(__file__), "..", "data", "harness"))
    args = ap.parse_args()
    jar, java = os.getenv("COBOL_EXPORT_JAR"), os.getenv("JAVA", "java")
    started = time.perf_counter()
    repos, probes, owners = [], {}, {}
    files = sorted(os.path.join(os.path.dirname(__file__), "..", "data", "source_cache", f)
                   for f in os.listdir(os.path.join(os.path.dirname(__file__), "..", "data", "source_cache"))
                   if f.endswith(".json"))
    for ri, f in enumerate(files):
        name = os.path.basename(f)[:-5]
        if any(s in name for s in SKIP):
            continue
        sources = json.load(open(f, encoding="utf-8"))["sources"]
        models, _ = cobol_parse.parse_local(sources, jar, java) if jar else cobol_parse.parse_repository(sources)
        ok = [m for m in models if m["ok"]]
        row = {"repository": name, "programs": len(ok), "records": 0, "items": 0, "problems": [], "checks": []}
        for pi, m in enumerate(ok):
            lay = cobol_layout.layout_program(m)
            row["records"] += len(lay["records"])
            row["items"] += sum(1 for r in lay["records"] for _ in cobol_layout._walk(r))
            row["problems"] += [dict(p, path=m["path"]) for p in lay["problems"]]
            pn = _probe_name(ri, pi)
            probes[pn], _ = cobol_layout.probe_program(m)
            owners[pn] = (len(repos), m)
        repos.append(row)
        print(f"{name[:48]:48} programs {row['programs']:3} records {row['records']:4} items {row['items']:5} "
              f"problems {len(row['problems'])}", flush=True)
    results = run_probes(probes)
    for pn, (ri, m) in owners.items():
        res = results[pn]
        check = {"path": m["path"], "compiled": res["compiled"]}
        if res["compiled"]:
            check.update(compare(m, res))
        else:
            errs = [ln for ln in res["error"].splitlines() if "error" in ln.lower()]
            check["error"] = "\n".join(errs[:3])[:500]
        repos[ri]["checks"].append(check)
    total = {"programs": sum(r["programs"] for r in repos), "records": sum(r["records"] for r in repos),
             "items": sum(r["items"] for r in repos), "problems": sum(len(r["problems"]) for r in repos),
             "compiled": sum(c["compiled"] for r in repos for c in r["checks"]),
             "checked_items": sum(c.get("measured", 0) for r in repos for c in r["checks"]),
             "matched": sum(c.get("matched", 0) for r in repos for c in r["checks"]),
             "seconds": round(time.perf_counter() - started, 1), "layout": cobol_layout.LAYOUT_VERSION}
    os.makedirs(args.out, exist_ok=True)
    with open(os.path.join(args.out, "layout_coverage.json"), "w", encoding="utf-8") as fh:
        json.dump({"total": total, "repositories": repos}, fh, indent=1)
    md = ["# Data layout coverage", "",
          "Engine `services/cobol_layout.py` (version " + total["layout"] + "), checked against GnuCOBOL "
          f"(`{COMPILE}`).", "",
          "| Repository | Programs | Records | Items | Probes compiled | Items checked | Matched | Problems |",
          "|---|---|---|---|---|---|---|---|"]
    for r in repos:
        cs = r["checks"]
        md.append(f"| {r['repository']} | {r['programs']} | {r['records']} | {r['items']} | "
                  f"{sum(c['compiled'] for c in cs)}/{len(cs)} | {sum(c.get('measured', 0) for c in cs)} | "
                  f"{sum(c.get('matched', 0) for c in cs)} | {len(r['problems'])} |")
    md += ["", f"**Total:** {total['records']} records, {total['items']} items in {total['programs']} programs; "
           f"{total['compiled']} probes compiled; {total['matched']}/{total['checked_items']} items match GnuCOBOL "
           f"({total['seconds']} s).", "", "## Mismatches", ""]
    mism = [(c["path"], x) for r in repos for c in r["checks"] for x in c.get("mismatches", [])]
    md += [f"- `{p}` {x}" for p, x in mism[:200]] or ["None."]
    md += ["", "## Probes that did not compile", ""]
    md += [f"- `{c['path']}`: {c['error']}" for r in repos for c in r["checks"] if not c["compiled"]] or ["None."]
    md += ["", "## Problems found by the engine", ""]
    md += [f"- `{p['path']}` {p['name']} ({p['source']} line {p['line']}): {p['problem']}"
           for r in repos for p in r["problems"]] or ["None."]
    with open(os.path.join(args.out, "layout_coverage.md"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(md) + "\n")
    print(f"\nTOTAL {total['records']} records, {total['items']} items; probes compiled "
          f"{total['compiled']}/{total['programs']}; matched {total['matched']}/{total['checked_items']}; "
          f"{total['problems']} problems; {total['seconds']} s")


if __name__ == "__main__":
    main()
