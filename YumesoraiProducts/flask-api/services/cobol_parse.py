"""Parse the COBOL programs of a repository into one JSON model per program (no AI).

Steps:
1. Workspace: every program and copybook goes through ``cobol_precompile`` (layout, EXEC blocks
   lifted, COPY sentinels); BMS map sources become symbolic-map copybooks (``bms_maps``);
   copybooks that exist nowhere get an empty stub and are reported (IBM system copybooks such as
   DFHAID or SQLCA are marked as such).
2. ProLeap + the Yumesorai exporter (``cobol_parser/``, Java) parse the programs, in the E2B
   sandbox (``parse_repository``) or with a local Java for tests (``COBOL_EXPORT_JAR`` + ``JAVA``).
3. The model: data items as a tree (88-level conditions under their item), file declarations,
   sections/paragraphs/statements with original file and line, the lifted EXEC blocks attached
   where they were, copybooks used, generated and missing.
"""
from __future__ import annotations

import io
import json
import os
import posixpath
import re
import shutil
import subprocess
import tarfile
import tempfile
import time

from services.bms_maps import generate as generate_bms, is_bms
from services.cobol_precompile import precompile
from services.cobol_source_kind import source_kind

PARSER_VERSION = "proleap-4.0.0@d1bfe75+export-1"
SANDBOX_JAR = "/opt/yumesorai/cobol-export.jar"
# Copybooks that come with IBM products, never with an application repository
SYSTEM_COPYBOOKS = re.compile(r"^(DFH\w*|SQLCA|SQLDA|CMQ\w*|BAQ\w*|CEE\w*|CSQ\w*|DFS\w*|DSN\w*)$", re.IGNORECASE)
_LEVEL_COPY = re.compile(r"^\s*(0?[1-9]|[1-4][0-9]|66|77|88)\s+\S", re.MULTILINE)


def _name(path: str) -> str:
    return path.rsplit("/", 1)[-1].split(".")[0].upper()


def _is_data_copybook(text: str) -> bool:
    """A copybook holds data descriptions when its first code line starts with a level number."""
    for ln in text.splitlines():
        if not ln.strip():
            continue
        if len(ln) > 7 and (ln[:6].strip() == "" or ln[:6].isdigit()) and ln[6] in " -":
            body = ln[7:]                       # fixed format: code from column 8
        elif ln[:1] in "*/" or (len(ln) > 6 and ln[6] in "*/"):
            continue                            # a comment line (terminal or fixed)
        else:
            body = ln[1:] if ln[:1] == " " else ln  # terminal format: code from column 2
        return bool(_LEVEL_COPY.match(body))
    return True


def build_workspace(sources: list[dict], root: str) -> dict:
    """Write the pre-processed repository under ``root``; returns what was done per file."""
    programs, copybooks, maps, infos = [], {}, {}, {}
    for s in sources:
        kind = source_kind(s["content"])[0]
        if is_bms(s["content"]):
            mapset, text = generate_bms(s["content"])
            if mapset:
                maps[mapset.upper()] = {"from": s["path"], "text": text}
            continue
        if kind == "program":
            programs.append(s)
        elif kind != "empty":
            copybooks[s["path"]] = s
    names = {_name(p) for p in copybooks} | set(maps)
    for s in programs + list(copybooks.values()):
        is_prog = s in programs
        text = s["content"]
        if not is_prog and not _is_data_copybook(text):
            # Procedure copybook: EXEC blocks in it are statements
            text = "       PROCEDURE DIVISION.\n" + text
        fixed, info = precompile(text)
        if not is_prog and fixed.startswith("       PROCEDURE DIVISION."):
            fixed = fixed.split("\n", 1)[1]
            for b in info["exec_blocks"]:
                b["line"] -= 1
                b["end_line"] -= 1
        infos[s["path"]] = info
        target = os.path.join(root, "src", *s["path"].split("/"))
        os.makedirs(os.path.dirname(target), exist_ok=True)
        with open(target, "w", encoding="utf-8", newline="\n") as f:
            f.write(fixed)
    os.makedirs(os.path.join(root, "generated"), exist_ok=True)
    for mapset, m in maps.items():
        with open(os.path.join(root, "generated", mapset + ".cpy"), "w", encoding="utf-8", newline="\n") as f:
            f.write(m["text"])
    wanted = {c["name"] for i in infos.values() for c in i["copies"]}
    missing = sorted(n for n in wanted if n not in names)
    os.makedirs(os.path.join(root, "stubs"), exist_ok=True)
    for n in missing:
        open(os.path.join(root, "stubs", n + ".cpy"), "w").close()
    return {"programs": [p["path"] for p in programs], "infos": infos,
            "generated_maps": {k: v["from"] for k, v in maps.items()},
            "missing_copybooks": [{"name": n, "system": bool(SYSTEM_COPYBOOKS.match(n))} for n in missing]}


def _copybook_dirs(root: str) -> list[str]:
    dirs = [d for d, _, _ in os.walk(os.path.join(root, "src"))]
    return dirs + [os.path.join(root, "generated"), os.path.join(root, "stubs")]


def _manifest(root: str, programs: list[str], to_path=lambda p: p) -> str:
    dirs = ";".join(to_path(d) for d in _copybook_dirs(root))
    return "".join(f"{to_path(os.path.join(root, 'src', *p.split('/')))}\t{dirs}\n" for p in programs)


def _data_tree(entries: list[dict]) -> list[dict]:
    roots, stack = [], []  # stack of (level, node)
    for e in entries:
        node = {k: v for k, v in e.items() if v is not None}
        lvl = e.get("level") or ""
        n = int(lvl) if lvl.isdigit() else 0
        if n == 88:
            if stack:
                stack[-1][1].setdefault("conditions", []).append(node)
            else:
                roots.append(node)
            continue
        if n == 66:
            (stack[0][1] if stack else {"children": roots}).setdefault("renames", []).append(node)
            continue
        if n in (1, 77) or not stack:
            stack = [(n, node)]
            roots.append(node)
            continue
        while stack and stack[-1][0] >= n:
            stack.pop()
        if stack:
            stack[-1][1].setdefault("children", []).append(node)
        else:
            roots.append(node)
        stack.append((n, node))
    return roots


def _attach_exec(statements: list[dict], blocks: dict) -> None:
    for st in statements:
        key = (st.get("source"), st.get("line"))
        if st.get("type") == "Continue" and key in blocks:
            st["exec"] = blocks.pop(key)
        _attach_exec(st.get("children", []), blocks)


def assemble(ws: dict, exported: dict[str, dict]) -> list[dict]:
    """Program models from the workspace info and the exporter's JSON (keyed by file name)."""
    # Statements name their file as the exporter does: a program by its file name, a copybook by
    # the name used in COPY (upper case, no extension)
    programs = set(ws["programs"])
    by_name = {}
    for path, info in ws["infos"].items():
        source = path.rsplit("/", 1)[-1] if path in programs else _name(path)
        for b in info["exec_blocks"]:
            by_name.setdefault((source, b["line"]), b)
    out = []
    for path in ws["programs"]:
        info = ws["infos"][path]
        e = exported.get(path.rsplit("/", 1)[-1], {"ok": False, "error": "no result from the parser"})
        model = {"path": path, "ok": e.get("ok", False), "error": e.get("error"), "parser": PARSER_VERSION,
                 "program_id": e.get("program_id"), "layout": info["layout"], "directives": info["directives"],
                 "copies": info["copies"], "exec_blocks": info["exec_blocks"],
                 "pre_step_problems": info["problems"], "ms": e.get("ms"),
                 "error_at": ({"source": e.get("error_source"), "line": e.get("error_line")}
                              if e.get("error_line") else None)}
        if e.get("ok"):
            model["files"] = e.get("files", [])
            model["data"] = _data_tree(e.get("data", []))
            proc = e.get("procedure")
            if proc:
                blocks = dict(by_name)
                for p in proc.get("paragraphs", []):
                    _attach_exec(p.get("statements", []), blocks)
                for s in proc.get("sections", []):
                    for p in s.get("paragraphs", []):
                        _attach_exec(p.get("statements", []), blocks)
            model["procedure"] = proc
        out.append(model)
    return out


def _read_jsonl(text: str) -> dict[str, dict]:
    out = {}
    for line in text.splitlines():
        if line.startswith("{"):
            try:
                d = json.loads(line)
                out[d.get("file")] = d
            except ValueError:
                continue
    return out


def parse_local(sources: list[dict], jar: str, java: str = "java") -> tuple[list[dict], dict]:
    """Parse with a local Java (tests and the harness)."""
    root = tempfile.mkdtemp(prefix="cobolws_")
    try:
        ws = build_workspace(sources, root)
        manifest = os.path.join(root, "manifest.tsv")
        with open(manifest, "w", encoding="utf-8") as f:
            f.write(_manifest(root, ws["programs"]))
        t0 = time.perf_counter()
        proc = subprocess.run([java, "-Xss16m", "-jar", jar, manifest], capture_output=True, timeout=3600,
                              encoding="utf-8", errors="replace")
        exported = _read_jsonl(proc.stdout)
        ws["parse_seconds"] = round(time.perf_counter() - t0, 1)
        return assemble(ws, exported), ws
    finally:
        shutil.rmtree(root, ignore_errors=True)


def parse_repository(sources: list[dict]) -> tuple[list[dict], dict]:
    """Parse in the E2B sandbox (the exporter is part of the sandbox template)."""
    from services.sandbox import SandboxSession

    root = tempfile.mkdtemp(prefix="cobolws_")
    try:
        ws = build_workspace(sources, root)
        remote = "/home/user/cobol"
        to_remote = lambda p: posixpath.join(remote, *os.path.relpath(p, root).split(os.sep))  # noqa: E731
        buf = io.BytesIO()
        with tarfile.open(fileobj=buf, mode="w:gz") as tar:
            tar.add(root, arcname=".")
        with SandboxSession() as s:
            s.write({"/tmp/ws.tgz": buf.getvalue(),
                     f"{remote}/manifest.tsv": _manifest(root, ws["programs"], to_remote)})
            s.run(f"mkdir -p {remote} && tar -xzf /tmp/ws.tgz -C {remote}", timeout=120)
            t0 = time.perf_counter()
            code, out, err = s.run(f"java -Xss16m -jar {SANDBOX_JAR} {remote}/manifest.tsv", timeout=1800)
            ws["parse_seconds"] = round(time.perf_counter() - t0, 1)
        return assemble(ws, _read_jsonl(out)), ws
    finally:
        shutil.rmtree(root, ignore_errors=True)
