"""AI fix loop for a Java result that fails the Yumesorai Java standard.

One round: send the AI only the files with findings (plus the project classes they
use, read-only), the findings with their details, and the COBOL program; take back
exact find-and-replace edits through a tool (no JSON in free text); check and apply
them; re-check the whole project in the sandbox. At most ``MAX_ROUNDS`` rounds; the
loop stops early when every check passes or a round does not improve anything, and
always returns the best version it reached.

Guards (enforced by code, not only asked for in the prompt):
- platform files (build files, the standard, ArchitectureTest) are never edited;
- no edit may add a suppression (@SuppressWarnings, NOPMD, CHECKSTYLE:OFF, @Disabled, ...)
  or remove a test;
- a test's expected value may change only with COBOL evidence, and every edit to a test
  assertion is flagged for review.
"""
from __future__ import annotations

import hashlib
import json
import logging
import os
import re
import time
from typing import Generator

from services.java_standard import BOOT4_NOTES, _root_package, join_files, split_files
from services.sandbox import (
    TESTS_DID_NOT_FINISH,
    get_cached_report,
    save_report,
    verify_cache_key,
    verify_java_project,
)

logger = logging.getLogger(__name__)

MAX_ROUNDS = 3
FIX_VERSION = "2"  # part of the saved-result key: bump when the prompt or the rules change
FIX_CACHE_DIR = os.path.join(os.path.dirname(__file__), "..", "data", "transform_cache", "fix")
MAX_OUTPUT_TOKENS = 16000
_CONTEXT_BUDGET_CHARS = 40_000  # read-only classes sent along with the files to fix
_MAX_FINDINGS_PER_GATE = 25

# List prices per million tokens (input, output, cache read), for the cost shown on the page
_PRICES = {"claude-sonnet-4-6": (3.0, 15.0, 0.30), "claude-haiku-4-5": (1.0, 5.0, 0.10),
           "claude-sonnet-5-5": (2.0, 10.0, 0.10), "claude-opus-5-5": (4.0, 20.0, 0.20)}

_SUPPRESSIONS = ["@SuppressWarnings", "@SuppressFBWarnings", "NOPMD", "CHECKSTYLE:OFF", "CHECKSTYLE.OFF",
                 "@Disabled", "@Ignore", "spotless:off", "@Generated"]
_ASSERTION = re.compile(r"\b(assert\w*|isEqualTo\w*|isEqualByComparingTo|expect\w*|andExpect|status\(\)\.is\w+)\b")

SUBMIT_FIXES_TOOL = {
    "name": "submit_fixes",
    "description": "Submit every edit for this round. Call it exactly once.",
    "input_schema": {
        "type": "object",
        "properties": {
            "edits": {
                "type": "array",
                "items": {
                    "type": "object",
                    "properties": {
                        "path": {"type": "string", "description": "Project-relative path of the file to change."},
                        "find": {"type": "string", "description": (
                            "Exact text now in the file, copied character for character, occurring exactly "
                            "once. Empty only when creating a new file.")},
                        "replace": {"type": "string", "description": "The text that replaces it."},
                        "reason": {"type": "string", "description": "One sentence: which finding this fixes and how."},
                        "changes_test_expectation": {"type": "boolean", "description": (
                            "True when this edit changes what a test expects (an expected value or status).")},
                        "cobol_evidence": {"type": "string", "description": (
                            "Required when changes_test_expectation is true: the COBOL lines that show the "
                            "correct value.")},
                    },
                    "required": ["path", "find", "replace", "reason", "changes_test_expectation"],
                },
            },
            "summary": {"type": "string", "description": "One or two sentences on what was fixed."},
        },
        "required": ["edits", "summary"],
    },
}

SYSTEM_PROMPT = (
    "You fix a generated Spring Boot 4.1 / Java 21 project (migrated from a COBOL program) so that it "
    "passes every check of the Yumesorai Java standard: compile with Error Prone, unit tests, ArchUnit "
    "rules, Google Java Style (Checkstyle), SpotBugs with Find Security Bugs, and PMD.\n\n"
    "Rules:\n"
    "1. Fix each finding at its cause and change as little as possible. Business logic must stay "
    "exactly as the COBOL program defines it.\n"
    "2. Never silence a check: no @SuppressWarnings, @SuppressFBWarnings, NOPMD, CHECKSTYLE:OFF, "
    "@Disabled or @Ignore. Never delete or weaken a test. Never edit pom.xml, yumesorai-java-parent/, "
    ".mvn/ or ArchitectureTest.java. Such edits are rejected. Never add code only to make a finding "
    "disappear (for example a log line or a dummy read that uses an unused variable): remove the "
    "unused code, or use the value where the COBOL logic needs it.\n"
    "3. A failing test means the code or the test is wrong: decide from the COBOL program. Change "
    "code when it disagrees with the COBOL. Change a test's expected value only when the test "
    "disagrees with the COBOL; then set changes_test_expectation to true and quote the COBOL lines "
    "in cobol_evidence.\n"
    "4. Libraries: only Spring Boot 4.1 starters (web MVC, data JPA, validation, batch, JDBC), Flyway, "
    "JUnit 5, AssertJ, Mockito; jakarta.* only, no Lombok. " + BOOT4_NOTES + "\n"
    "5. Google Java Style: 2-space indentation, lines of at most 100 characters, Javadoc summary "
    "sentences end with a period and paragraphs start with <p>; names in lowerCamelCase with at "
    "most one consecutive capital letter; in test method names an underscore may only separate "
    "letters from letters or digits from digits. PMD: logger arguments are plain variables or "
    "constants (compute values into a local variable first).\n"
    "6. Edits are exact find-and-replace pairs: copy `find` exactly from the file as shown (it "
    "must occur once), prefer several small edits, and keep imports consistent. To add a file, "
    "use an empty `find` and the whole file as `replace` (only under src/main/java or "
    "src/test/java).\n"
    "7. Call submit_fixes exactly once with every edit for this round."
)


def _is_platform(path: str) -> bool:
    return (path == "pom.xml" or path.startswith(("yumesorai-java-parent/", ".mvn/"))
            or path.endswith("/ArchitectureTest.java"))


def _score(report: dict) -> int:
    """Lower is better. The build stage reached counts first: failing the build rules, then
    compiling the main code, then compiling the tests; after that, the number of findings.
    (javac only reports test-code errors once the main code compiles, so moving from main to
    test errors is progress even when the count is the same.)"""
    gates = {g["id"]: g for g in report.get("gates", [])}
    if report.get("status") == "error":
        return 5_000_000
    if gates.get("enforcer", {}).get("status") == "failed":
        return 4_000_000
    comp = gates.get("compile", {})
    if comp.get("status") == "failed":
        main = [f for f in comp.get("findings", []) if not f.get("file", "").startswith("src/test/")]
        return (3_000_000 if main else 2_000_000) + comp.get("count", 0)
    return sum(g["count"] for g in report.get("gates", []) if g["status"] == "failed")


def _signature(report: dict) -> set:
    """The findings of a report, to tell 'the same problems again' from 'new problems'."""
    return {(g["id"], f.get("file"), f.get("rule"), f.get("message")) for g in report.get("gates", [])
            if g["status"] == "failed" for f in g["findings"]}


def _flagged_paths(report: dict, files: dict[str, str]) -> list[str]:
    """Files named by the findings: their own file, and project files named in their text
    (ArchUnit violations and stack traces say "(OrderController.java:42)")."""
    java = [p for p in files if p.endswith(".java") and not _is_platform(p)]
    found = []

    def add(name: str, exact: str = "") -> None:
        for p in java:
            if (p == exact or p.endswith("/" + name)) and p not in found:
                found.append(p)

    for g in report.get("gates", []):
        if g["status"] != "failed":
            continue
        for f in g["findings"]:
            if f.get("rule") == TESTS_DID_NOT_FINISH:
                # No file is named: point at the tests that start the whole application,
                # or at every test class when none does
                tests = [p for p in java if p.startswith("src/test/")]
                for p in [p for p in tests if "@SpringBootTest" in files[p]] or tests:
                    add(p.rsplit("/", 1)[-1], p)
                continue
            add((f.get("file") or "").split("/")[-1], f.get("file") or "")
            for name in re.findall(r"\((\w+\.java):\d+\)", (f.get("message") or "") + (f.get("detail") or "")):
                add(name)
    return found


def _context_paths(flagged: list[str], files: dict[str, str]) -> list[str]:
    """Project classes the flagged files use (read-only context), within a size budget."""
    by_class = {p.rsplit("/", 1)[-1][:-5]: p for p in files
                if p.endswith(".java") and not _is_platform(p) and p not in flagged}
    used = []
    for p in flagged:
        for name in re.findall(r"\b([A-Z]\w+)\b", files[p]):
            if name in by_class and by_class[name] not in used:
                used.append(by_class[name])
    budget, out = _CONTEXT_BUDGET_CHARS, []
    for p in used:
        if len(files[p]) <= budget:
            out.append(p)
            budget -= len(files[p])
    return out


def _findings_text(report: dict) -> str:
    lines = []
    for g in report.get("gates", []):
        if g["status"] != "failed":
            continue
        lines.append(f"### {g['label']}: {g['count']} issue(s)")
        for f in g["findings"][:_MAX_FINDINGS_PER_GATE]:
            where = f"{f['file']}:{f['line']}" if f.get("line") else f["file"]
            lines.append(f"- {where} [{f['rule']}] {f['message']}")
            if f.get("detail"):
                lines.append("  " + f["detail"].replace("\n", "\n  "))
    return "\n".join(lines)


def _user_content(cobol: str, base_package: str, report: dict, files: dict[str, str],
                  flagged: list[str], context: list[str], feedback: str) -> list[dict]:
    fix = "\n\n".join(f"// === FILE: {p} ===\n{files[p]}" for p in flagged)
    ctx = "\n\n".join(f"// === FILE: {p} ===\n{files[p]}" for p in context) or "(none)"
    round_text = (
        f"Base package: {base_package}\n\n"
        f"## Findings\n{_findings_text(report)}\n\n"
        + (f"## Notes from the previous round\n{feedback}\n\n" if feedback else "")
        + f"## Files to fix\n{fix}\n\n"
        f"## Other project classes they use (read-only, for reference)\n{ctx}\n\n"
        "Fix every finding above, then call submit_fixes."
    )
    return [
        # The COBOL program is the same in every round: cached after the first request
        {"type": "text", "text": f"## The COBOL program\n```cobol\n{cobol}\n```",
         "cache_control": {"type": "ephemeral"}},
        {"type": "text", "text": round_text},
    ]


def _loose_match(text: str, find: str) -> tuple[int, int] | None:
    """Where `find` occurs in `text` if spaces and indentation are ignored, when that place
    is unique; None otherwise. Models often copy code with slightly different whitespace."""
    tokens = find.split()
    if not tokens:
        return None
    pattern = r"\s+".join(re.escape(t) for t in tokens)
    matches = list(re.finditer(pattern, text))
    return (matches[0].start(), matches[0].end()) if len(matches) == 1 else None


def apply_edits(files: dict[str, str], edits: list[dict]) -> tuple[dict[str, str], list[dict], list[dict]]:
    """(new files, applied edits, rejected edits with reasons). Pure: testable without AI."""
    new = dict(files)
    applied, rejected = [], []
    for e in edits:
        path = (e.get("path") or "").strip().replace("\\", "/").removeprefix("./")
        find, replace = e.get("find") or "", e.get("replace") or ""
        reason = None
        if not path or ".." in path.split("/") or path.startswith("/") or ":" in path:
            reason = "invalid path"
        elif _is_platform(path):
            reason = "platform files are not edited"
        elif any(replace.count(s) > find.count(s) for s in _SUPPRESSIONS):
            reason = "adds a suppression"
        elif replace.count("@Test") < find.count("@Test"):
            reason = "removes a test"
        elif e.get("changes_test_expectation") and not (e.get("cobol_evidence") or "").strip():
            reason = "changes a test expectation without COBOL evidence"
        elif path not in new:
            if find or not re.fullmatch(r"src/(main|test)/java/[\w/]+\.java", path):
                reason = "file not found"
        elif not find:
            # An empty find on an existing file replaces the whole file: the same guards
            # apply against everything the file had
            old = new[path]
            if any(replace.count(s) > old.count(s) for s in _SUPPRESSIONS):
                reason = "adds a suppression"
            elif replace.count("@Test") < old.count("@Test"):
                reason = "removes a test"
            else:
                find = old
        elif new[path].count(find) != 1:
            span = _loose_match(new[path], find)
            if span is None:
                reason = f"text to replace found {new[path].count(find)} times (must be exactly once)"
            else:
                find = new[path][span[0]:span[1]]
        if reason:
            rejected.append({**e, "path": path, "rejected": reason})
            continue
        new[path] = replace if path not in new else new[path].replace(find, replace, 1)
        is_test = path.startswith("src/test/")
        review = bool(e.get("changes_test_expectation")) or (is_test and bool(_ASSERTION.search(find)))
        applied.append({"path": path, "reason": e.get("reason", ""), "review": review,
                        "changes_test_expectation": bool(e.get("changes_test_expectation")),
                        "cobol_evidence": e.get("cobol_evidence") or ""})
    return new, applied, rejected


def _usage_cost(model: str, usage) -> dict:
    inp = getattr(usage, "input_tokens", 0) or 0
    out = getattr(usage, "output_tokens", 0) or 0
    cread = getattr(usage, "cache_read_input_tokens", 0) or 0
    cwrite = getattr(usage, "cache_creation_input_tokens", 0) or 0
    price = next((v for k, v in _PRICES.items() if model.startswith(k)), None)
    cost = None
    if price:
        cost = (inp * price[0] + cwrite * price[0] * 1.25 + cread * price[2] + out * price[1]) / 1e6
    return {"input": inp, "output": out, "cache_read": cread, "cache_write": cwrite, "cost": cost}


def ask_for_fixes(client, model: str, content: list[dict]) -> tuple[dict | None, dict, str | None]:
    """(tool input or None, usage, stop reason). The tool is offered with tool_choice auto,
    which every current model accepts; a reply without the tool call is an unusable answer."""
    system = [{"type": "text", "text": SYSTEM_PROMPT, "cache_control": {"type": "ephemeral"}}]
    with client.messages.stream(model=model, max_tokens=MAX_OUTPUT_TOKENS, system=system,
                                tools=[SUBMIT_FIXES_TOOL], tool_choice={"type": "auto"},
                                messages=[{"role": "user", "content": content}]) as stream:
        message = stream.get_final_message()
    call = next((b for b in message.content if getattr(b, "type", "") == "tool_use"
                 and b.name == "submit_fixes"), None)
    data = call.input if call is not None else None
    if isinstance(data, str):
        try:
            data = json.loads(data)
        except ValueError:
            data = None
    if not isinstance(data, dict) or not isinstance(data.get("edits"), list):
        data = None
    return data, _usage_cost(model, message.usage), message.stop_reason


def fix_cache_key(source: str, model: str) -> str:
    return hashlib.sha256(f"{FIX_VERSION}|{model}|{source}".encode("utf-8")).hexdigest()


def get_saved_fix(key: str) -> dict | None:
    path = os.path.join(FIX_CACHE_DIR, f"{key}.json")
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return None


def save_fix(key: str, result: dict) -> None:
    os.makedirs(FIX_CACHE_DIR, exist_ok=True)
    tmp = os.path.join(FIX_CACHE_DIR, f".{key}.tmp")
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(result, f)
    os.replace(tmp, os.path.join(FIX_CACHE_DIR, f"{key}.json"))


def _check(source: str) -> Generator[dict, None, dict]:
    """Run the standards check (or reuse a saved report); pass its progress on."""
    key = verify_cache_key(source)
    report = get_cached_report(key)
    if report is not None:
        return report
    report = None
    for event in verify_java_project(source):
        if event.get("type") == "result":
            report = event["report"]
        elif event.get("type") == "error":
            raise RuntimeError(event.get("message") or "standards check failed")
        else:
            yield {"type": "status", "step": "checking", "message": event.get("message", "")}
    save_report(key, report)
    if report.get("formatted_source"):
        save_report(verify_cache_key(report["formatted_source"]),
                    {**report, "formatted_source": None,
                     "formatting": {**report["formatting"], "files_changed": 0}})
    return report


def run_fix_loop(source: str, cobol: str, *, client, model: str,
                 max_rounds: int = MAX_ROUNDS) -> Generator[dict, None, None]:
    """Yields status/round events, then {"type": "result", ...}."""
    started = time.perf_counter()
    yield {"type": "status", "step": "checking", "message": "Checking the current code..."}
    report = yield from _check(source)
    if report.get("formatted_source"):
        source = report["formatted_source"]  # the checks ran on the formatted code
    best = {"score": _score(report), "source": source, "report": report, "round": 0}
    current = dict(best)
    changes, rounds, usage_total = [], [], {"input": 0, "output": 0, "cache_read": 0, "cache_write": 0, "cost": 0.0}
    feedback, stop = "", None
    base_package = _root_package(split_files(source)) or ""

    for n in range(1, max_rounds + 1):
        if current["report"].get("status") == "passed":
            stop = "passed"
            break
        files = dict(split_files(current["source"]))
        flagged = _flagged_paths(current["report"], files)
        if not flagged:
            stop = "build_error" if current["report"].get("build_error") else "nothing_to_fix"
            break
        context = _context_paths(flagged, files)
        yield {"type": "status", "step": "asking", "round": n,
               "message": f"Round {n}: asking the AI to fix {len(flagged)} file(s)..."}
        content = _user_content(cobol, base_package, current["report"], files, flagged, context, feedback)
        answer = None
        for attempt in (1, 2):  # one retry: a dropped connection mid-answer is usually transient
            try:
                answer = ask_for_fixes(client, model, content)
                break
            except Exception as exc:  # noqa: BLE001 - reported below; the best version is kept
                logger.warning("Fix loop AI call failed in round %d (attempt %d): %s", n, attempt, exc)
        if answer is None:
            stop = "ai_error"
            break
        data, usage, stop_reason = answer
        for k in ("input", "output", "cache_read", "cache_write"):
            usage_total[k] += usage[k]
        # The cost stays unknown once a model without a listed price is used
        usage_total["cost"] = None if usage["cost"] is None or usage_total["cost"] is None \
            else usage_total["cost"] + usage["cost"]
        if data is None:
            stop = "unusable_answer" if stop_reason != "max_tokens" else "answer_too_long"
            rounds.append({"round": n, "applied": 0, "rejected": 0, "stop_reason": stop_reason})
            break
        new_files, applied, rejected = apply_edits(files, data["edits"])
        rounds.append({"round": n, "applied": len(applied), "rejected": len(rejected),
                       "summary": (data.get("summary") or "")[:500],
                       "rejected_edits": [{"path": r["path"], "why": r["rejected"]} for r in rejected][:20]})
        yield {"type": "round", "round": n, "applied": len(applied), "rejected": len(rejected),
               "summary": (data.get("summary") or "")[:300]}
        feedback = "\n".join(f"- edit to {r['path']} was rejected: {r['rejected']}" for r in rejected[:20])
        if not applied:
            # Nothing could be applied: one more try with the reasons, unless this was the last round
            if n == max_rounds:
                stop = "no_valid_edits"
                break
            continue
        order = [p for p, _ in split_files(current["source"])] + [p for p in new_files if p not in files]
        candidate = join_files([(p, new_files[p]) for p in order])
        yield {"type": "status", "step": "checking", "round": n, "message": f"Round {n}: re-checking in the sandbox..."}
        new_report = None
        for attempt in (1, 2):  # one retry: sandbox errors are usually transient
            try:
                new_report = yield from _check(candidate)
                break
            except Exception as exc:  # noqa: BLE001 - reported below; the best version is kept
                logger.warning("Fix loop re-check failed in round %d (attempt %d): %s", n, attempt, exc)
        if new_report is None:
            rounds[-1]["build_error"] = "The sandbox check could not finish"
            stop = "check_failed"
            break
        if new_report.get("formatted_source"):
            candidate = new_report["formatted_source"]
        changes += [{**a, "round": n} for a in applied]
        new_score = _score(new_report)
        rounds[-1]["failing_after"] = {g["id"]: g["count"] for g in new_report.get("gates", [])
                                       if g["status"] == "failed"}
        if new_report.get("build_error"):
            rounds[-1]["build_error"] = new_report["build_error"]
        # The same findings again: nothing more to gain
        if new_score == current["score"] and _signature(new_report) == _signature(current["report"]):
            stop = "no_progress"
            break
        # Worse (e.g. 13 good edits and one compile error): undo the round, tell the AI what its
        # edits broke, and try again from the best version within the round limit
        if new_score > current["score"]:
            broke = _findings_text({"gates": [g for g in new_report.get("gates", []) if g["status"] == "failed"]})
            feedback = (feedback + "\n" if feedback else "") + (
                "Your previous edits were undone because they caused these problems; fix the findings "
                "again without causing them:\n" + broke[:3000])
            rounds[-1]["undone"] = True
            changes = [c for c in changes if c["round"] != n]
            continue
        # Better, or the same number of *different* findings (e.g. the next layer of errors)
        current = {"score": new_score, "source": candidate, "report": new_report, "round": n}
        if new_score < best["score"]:
            best = dict(current)
    else:
        stop = "passed" if current["report"].get("status") == "passed" else "max_rounds"
    if current["report"].get("status") == "passed":
        stop = "passed"

    yield {"type": "result", "result": {
        "status": best["report"].get("status"),
        "stop": stop,
        "rounds": rounds,
        "ai_calls": len(rounds),
        "usage": usage_total,
        "best_round": best["round"],
        "source": best["source"] if best["round"] else None,
        "report": best["report"],
        "changes": [c for c in changes if c["round"] <= best["round"]],
        "seconds": round(time.perf_counter() - started, 1),
        "model": model,
    }}
