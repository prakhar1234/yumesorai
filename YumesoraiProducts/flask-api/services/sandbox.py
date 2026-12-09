"""Run generated code in an isolated E2B sandbox, never on the API server.

Every sandbox starts from the ``yumesorai-verify`` template (see
``sandbox_template/build_template.py``): JDK 21, Maven 3.9.16, GnuCOBOL, Python 3
and the Java standard's libraries already downloaded. Sandboxes run with the
internet switched off and see only the environment variables passed here, never
the server's (so no AI or database keys).

Two uses:
- ``verify_java_project``: format the project we deliver and run every gate of
  the Yumesorai Java standard in one build, then report each gate's findings;
- ``SandboxRunner``: build and run single programs for the verification loop,
  Run COBOL and the benchmark.
"""
from __future__ import annotations

import hashlib
import io
import json
import logging
import os
import posixpath
import re
import tarfile
import time
import xml.etree.ElementTree as ET
from dataclasses import dataclass
from typing import Generator

from services.cobol_precompile import for_gnucobol
from services.java_standard import STANDARD_VERSION, join_files, split_files

logger = logging.getLogger(__name__)

TEMPLATE = os.getenv("E2B_TEMPLATE", "yumesorai-verify")
# Bump when the template's tools change: part of the verification cache key
TEMPLATE_VERSION = "2"
PROJECT_DIR = "/home/user/project"
RUNS_DIR = "/home/user/runs"
_ENV = {"JAVA_HOME": "/opt/jdk", "MAVEN_OPTS": "-Xmx1g"}
_MVN = "mvn -o -B -ntp"
# A test that runs longer than 60 s fails (JUnit), and the whole test run is stopped after 10 minutes
_TEST_LIMITS = "-Djunit.jupiter.execution.timeout.default=60s -Dsurefire.timeout=300"
TESTS_DID_NOT_FINISH = "TestsDidNotFinish"
SBOM_GOAL = "org.cyclonedx:cyclonedx-maven-plugin:makeBom@sbom"
# Longer than the worst case of one check: format 300 + build 900 + SBOM 180 + collect 60 s
SANDBOX_SECONDS = 1800
VERIFY_CACHE_DIR = os.path.join(os.path.dirname(__file__), "..", "data", "transform_cache", "verify")


def sandbox_available() -> bool:
    """True when an E2B key is configured and the SDK is installed."""
    if not os.getenv("E2B_API_KEY"):
        return False
    try:
        import e2b  # noqa: F401
    except ImportError:
        return False
    return True


class SandboxSession:
    """One sandbox, created on first use and killed on close()."""

    def __init__(self, timeout_s: int = SANDBOX_SECONDS):
        self._timeout_s = timeout_s
        self._sbx = None
        self.started_s: float | None = None

    @property
    def sandbox(self):
        if self._sbx is None:
            from e2b import Sandbox

            start = time.perf_counter()
            self._sbx = Sandbox.create(
                template=TEMPLATE,
                timeout=self._timeout_s,
                allow_internet_access=False,
                api_key=os.getenv("E2B_API_KEY"),
            )
            self.started_s = time.perf_counter() - start
            logger.info("Sandbox %s started in %.1f s", self._sbx.sandbox_id, self.started_s)
        return self._sbx

    def run(self, cmd: str, *, timeout: float, cwd: str | None = None) -> tuple[int, str, str]:
        """(exit code, stdout, stderr). A non-zero exit is returned, not raised;
        a command that runs too long returns 124 (like ``timeout``)."""
        from e2b import CommandExitException, TimeoutException

        try:
            r = self.sandbox.commands.run(cmd, timeout=timeout, cwd=cwd, envs=_ENV)
            return r.exit_code, r.stdout, r.stderr
        except CommandExitException as exc:
            return exc.exit_code, exc.stdout or "", exc.stderr or ""
        except TimeoutException:
            return 124, "", f"timed out after {int(timeout)} s"

    def write(self, files: dict[str, str | bytes]) -> None:
        self.sandbox.files.write_files([{"path": p, "data": d} for p, d in files.items()])

    def read_bytes(self, path: str) -> bytes:
        return bytes(self.sandbox.files.read(path, format="bytes"))

    def close(self) -> None:
        if self._sbx is not None:
            try:
                self._sbx.kill()
            except Exception:  # noqa: BLE001 - best effort; the sandbox also times out on its own
                logger.warning("Could not kill sandbox %s", getattr(self._sbx, "sandbox_id", "?"))
            self._sbx = None

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        self.close()
        return False


# ---------------------------------------------------------------------------
# Verifying the delivered Java project
# ---------------------------------------------------------------------------

GATES = [
    ("enforcer", "Build rules (Enforcer)"),
    ("compile", "Compiles (javac + Error Prone errors)"),
    ("error_prone", "Error Prone warnings"),
    ("tests", "Unit tests"),
    ("architecture", "Architecture rules (ArchUnit)"),
    ("checkstyle", "Google Java Style (Checkstyle)"),
    ("spotbugs", "Bugs and security (SpotBugs + Find Security Bugs)"),
    ("pmd", "Code quality (PMD)"),
    ("sbom", "Software bill of materials (CycloneDX)"),
]
_MAX_FINDINGS = 50
_EXEC_HEADER = re.compile(r"^\[INFO\] --- ([\w.\-]+):[\w.\-]+:([\w\-]+) \(([^)]*)\) @ ", re.MULTILINE)
_FAILED_GOAL = re.compile(r"Failed to execute goal [\w.\-]+:([\w.\-]+):[\w.\-]+:([\w\-]+)")
_COMPILER_LINE = re.compile(r"^\[(ERROR|WARNING)\] (?:/?[A-Za-z]:)?[^\n]*?/(src/[^\n:]+\.java):\[(\d+),\d+\] (.*)$",
                            re.MULTILINE)


# Bump when the report's content changes, so saved reports are rebuilt
REPORT_FORMAT = "4"


def verify_cache_key(source: str) -> str:
    payload = f"{STANDARD_VERSION}|{TEMPLATE_VERSION}|{REPORT_FORMAT}|{source}"
    return hashlib.sha256(payload.encode("utf-8")).hexdigest()


def get_cached_report(key: str) -> dict | None:
    path = os.path.join(VERIFY_CACHE_DIR, f"{key}.json")
    if not os.path.isfile(path):
        return None
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return None


def save_report(key: str, report: dict) -> None:
    os.makedirs(VERIFY_CACHE_DIR, exist_ok=True)
    tmp = os.path.join(VERIFY_CACHE_DIR, f".{key}.tmp")
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(report, f)
    os.replace(tmp, os.path.join(VERIFY_CACHE_DIR, f"{key}.json"))


def _rel(path: str) -> str:
    path = path.replace("\\", "/")
    i = path.find("src/")
    return path[i:] if i >= 0 else path.rsplit("/", 1)[-1]


def _finding(file: str, line, rule: str, message: str) -> dict:
    return {"file": _rel(file or ""), "line": int(line) if str(line or "").isdigit() else None,
            "rule": rule, "message": " ".join((message or "").split())[:300]}


def _unique(found: list[dict]) -> list[dict]:
    """Maven prints compiler messages twice (summary and detail)."""
    seen: dict[tuple, dict] = {}
    out = []
    for f in found:
        key = (f["file"], f["line"], f["rule"], f["message"])
        if key not in seen:
            seen[key] = f
            out.append(f)
        elif f.get("detail") and not seen[key].get("detail"):
            seen[key]["detail"] = f["detail"]  # the repeated copy may carry the detail lines
    return out


def _sections(log: str) -> dict[str, str]:
    """Log text per plugin execution, e.g. 'maven-compiler-plugin:compile'."""
    heads = list(_EXEC_HEADER.finditer(log))
    out: dict[str, str] = {}
    for i, m in enumerate(heads):
        end = heads[i + 1].start() if i + 1 < len(heads) else len(log)
        out[f"{m.group(1)}:{m.group(2)}"] = out.get(f"{m.group(1)}:{m.group(2)}", "") + log[m.end():end]
    return out


def _xml(data: bytes | None):
    if not data:
        return None
    try:
        return ET.fromstring(data)
    except ET.ParseError:
        return None


def _checkstyle(data):
    root = _xml(data)
    if root is None:
        return None
    found = []
    for f in root.iter("file"):
        for e in f.iter("error"):
            if e.get("severity") in ("warning", "error"):
                rule = (e.get("source") or "").rsplit(".", 1)[-1].removesuffix("Check")
                found.append(_finding(f.get("name"), e.get("line"), rule, e.get("message")))
    return found


def _spotbugs(data):
    root = _xml(data)
    if root is None:
        return None
    found = []
    for b in root.iter("BugInstance"):
        line = b.find("SourceLine")
        src = line.get("sourcepath") if line is not None else ""
        msg = (b.findtext("LongMessage") or b.findtext("ShortMessage") or b.get("type"))
        found.append(_finding("src/main/java/" + src if src else "", line.get("start") if line is not None else None,
                              b.get("type"), msg))
    return found


def _pmd(data):
    root = _xml(data)
    if root is None:
        return None, 0
    found, advisory = [], 0
    for f in root.iter():
        if not f.tag.endswith("file"):
            continue
        for v in f:
            if not v.tag.endswith("violation"):
                continue
            if int(v.get("priority", "5")) <= 2:
                found.append(_finding(f.get("name"), v.get("beginline"), v.get("rule"), v.text))
            else:
                advisory += 1
    return found, advisory


_DETAIL_LIMIT = 4000


def _failure_detail(trace: str, case) -> str:
    """The parts of a test failure that explain it: the first lines of the trace, the root
    cause, exception lines the application logged during the test, and as many located lines
    and intermediate 'Caused by' lines as still fit.

    Spring wraps one error in many layers, each a long 'Caused by' line; the last one is the
    root cause. It is always kept (the AI fix and the reader need it), and the outer layers
    are the first to go when the detail is too long."""
    def clip(ln: str, n: int = 800) -> str:
        return ln.rstrip()[:n]

    lines = [ln for ln in trace.strip().splitlines() if not ln.lstrip().startswith("at ")]
    head = [clip(ln) for ln in lines[:3]]
    # ArchUnit lists each violation with the class and file: "... in (OrderController.java:42)"
    located = [clip(ln) for ln in lines[3:] if re.search(r"\(\w+\.java:\d+\)", ln)][:15]
    causes = [ln for ln in lines[3:] if ln.lstrip().startswith("Caused by")]
    root = [clip(causes[-1], 1600)] if causes else []
    inner = [clip(ln) for ln in causes[:-1]]
    logged: list[str] = []
    for tag in ("system-out", "system-err"):
        out = case.findtext(tag) or ""
        found = [clip(ln) for ln in out.splitlines() if re.search(r"(Exception|Error)[:\s]|Caused by", ln)]
        if found:
            logged += [f"[{tag}]"] + found[-6:]

    room = _DETAIL_LIMIT - len("\n".join(head + root + logged))
    kept_located: list[str] = []
    for ln in located:
        if len(ln) + 1 > room:
            break
        kept_located.append(ln)
        room -= len(ln) + 1
    kept_inner: list[str] = []
    for ln in reversed(inner):  # the layers nearest the root explain the most
        if len(ln) + 1 > room:
            break
        kept_inner.insert(0, ln)
        room -= len(ln) + 1
    return "\n".join(head + kept_located + kept_inner + root + logged)[:_DETAIL_LIMIT]


def _surefire(reports: dict[str, bytes]):
    tests = {"run": 0, "failed": []}
    arch = {"run": 0, "failed": []}
    for path, data in reports.items():
        root = _xml(data)
        if root is None:
            continue
        for case in root.iter("testcase"):
            target = arch if (case.get("classname") or "").endswith("ArchitectureTest") else tests
            target["run"] += 1
            bad = case.find("failure")
            if bad is None:
                bad = case.find("error")
            if bad is not None:
                cls = (case.get("classname") or "").rsplit(".", 1)[-1]
                found = _finding(f"{cls}.java", None, case.get("name"),
                                 bad.get("message") or (bad.text or "")[:300])
                found["detail"] = _failure_detail(bad.text or "", case)
                target["failed"].append(found)
    return tests, arch


def _coverage(data) -> float | None:
    root = _xml(data)
    if root is None:
        return None
    for c in root.findall("counter"):
        if c.get("type") == "LINE":
            missed, covered = int(c.get("missed", 0)), int(c.get("covered", 0))
            return round(100 * covered / (missed + covered), 1) if missed + covered else None
    return None


def build_report(exit_code: int, log: str, outputs: dict[str, bytes], sbom_error: str | None = None) -> dict:
    """Per-gate report from one report-mode build (pure: testable without a sandbox)."""
    sections = _sections(log)
    failed = _FAILED_GOAL.search(log) if exit_code != 0 else None
    stop = None
    if exit_code == 124:
        stop = "timeout"  # the build did not finish in time (e.g. a test that never ends)
    elif failed:
        plugin, goal = failed.group(1), failed.group(2)
        stop = "enforcer" if "enforcer" in plugin else "compile" if "compiler" in plugin else f"{plugin}:{goal}"

    # Maven 3.9 prints short plugin names in execution headers: "--- compiler:3.15.0:compile (…) @ …"
    compile_log = sections.get("compiler:compile", "") + sections.get("compiler:testCompile", "")
    if stop == "compile":
        compile_log = log
    def compiler_finding(m, default_rule):
        # Error Prone and javac lint messages start with their check name: "[SelfAssignment] …"
        tagged = re.match(r"\[(\w+)\]\s*(.*)", m.group(4))
        rule, message = (tagged.group(1), tagged.group(2)) if tagged else (default_rule, m.group(4))
        return _finding(m.group(2), m.group(3), rule, message)

    errors = []
    for m in _COMPILER_LINE.finditer(compile_log):
        if m.group(1) != "ERROR":
            continue
        found = compiler_finding(m, "compile")
        following = compile_log[m.end():m.end() + 600].splitlines()[1:4]
        context = [ln.strip() for ln in following if ln.strip().startswith(("symbol", "location", "required", "found", "reason"))]
        if context:
            found["detail"] = "\n".join(context)
        errors.append(found)
    warnings = [compiler_finding(m, "javac") for m in _COMPILER_LINE.finditer(compile_log) if m.group(1) == "WARNING"]
    errors, warnings = _unique(errors), _unique(warnings)
    if stop == "compile" and not errors:
        errors = [_finding("", None, "compile", line.removeprefix("[ERROR] "))
                  for line in log.splitlines() if line.startswith("[ERROR]") and line.strip() != "[ERROR]"][:10]

    test_reports = {p: d for p, d in outputs.items() if "surefire-reports/TEST-" in p}
    tests, arch = _surefire(test_reports)
    pmd_found, pmd_advisory = _pmd(outputs.get("target/pmd.xml"))
    sbom = outputs.get("target/classes/META-INF/sbom/application.cdx.json")
    try:
        sbom_components = len(json.loads(sbom).get("components", [])) if sbom else None
    except ValueError:
        sbom_components = None

    results = {
        "enforcer": [_finding("pom.xml", None, "enforcer", line.removeprefix("[ERROR] "))
                     for line in log.splitlines() if "Rule " in line and "failed" in line] if stop == "enforcer" else [],
        "compile": errors,
        "error_prone": warnings,
        # No test report at all means the tests did not run (every project has ArchitectureTest)
        "tests": tests["failed"] if test_reports else (
            # The test run was stopped at its time limit: say so, so it can be fixed
            [_finding("", None, TESTS_DID_NOT_FINISH,
                      "The tests did not finish within 5 minutes, so no test results exist. A test "
                      "probably waits for a database or network service, which the sandbox does not "
                      "have (for example @SpringBootTest against the real datasource).")]
            if re.search(r"There was a timeout (or other error )?in the fork", log) else None),
        "architecture": arch["failed"] if test_reports else None,
        "checkstyle": _checkstyle(outputs.get("target/checkstyle-result.xml")),
        "spotbugs": _spotbugs(outputs.get("target/spotbugsXml.xml")),
        "pmd": pmd_found,
        "sbom": ([_finding("pom.xml", None, "cyclonedx", sbom_error)] if sbom_error
                 else [] if sbom_components is not None else None),
    }
    order = [g for g, _ in GATES]
    gates = []
    for i, (gate, label) in enumerate(GATES):
        found = results[gate]
        if gate == stop:
            status = "failed"
        elif stop in order and i > order.index(stop):
            status = "not_run"          # the build stopped before this check
        elif found is None:
            status = "not_run"          # no report (e.g. a plugin outside the gates broke the build)
        else:
            status = "failed" if found else "passed"
        entry = {"id": gate, "label": label, "status": status, "count": len(found or []),
                 "findings": (found or [])[:_MAX_FINDINGS]}
        if gate == "tests":
            entry["run"] = tests["run"]
        if gate == "architecture":
            entry["run"] = arch["run"]
        if gate == "pmd":
            entry["advisory"] = pmd_advisory
        if gate == "sbom":
            entry["components"] = sbom_components
        gates.append(entry)

    if stop is not None and stop not in order:
        overall = "error"
    else:
        overall = "passed" if all(g["status"] == "passed" for g in gates) else "failed"
    return {"status": overall, "gates": gates,
            "coverage_line_pct": _coverage(outputs.get("target/site/jacoco/jacoco.xml")),
            "build_error": None if stop is None or stop in order else
            ("The build did not finish in time" if stop == "timeout" else stop)}


def _collect(session: SandboxSession) -> dict[str, bytes]:
    """Reports and formatted sources, fetched in one archive."""
    session.run("tar -czf /tmp/out.tgz --ignore-failed-read src target/checkstyle-result.xml target/spotbugsXml.xml "
                "target/pmd.xml target/surefire-reports target/site/jacoco/jacoco.xml "
                "target/classes/META-INF/sbom/application.cdx.json 2>/dev/null; true",
                timeout=60, cwd=PROJECT_DIR)
    data = session.read_bytes("/tmp/out.tgz")
    out: dict[str, bytes] = {}
    with tarfile.open(fileobj=io.BytesIO(data), mode="r:gz") as tar:
        for member in tar.getmembers():
            if member.isfile():
                f = tar.extractfile(member)
                if f is not None:
                    out[member.name.lstrip("./")] = f.read()
    return out


def verify_java_project(source: str) -> Generator[dict, None, None]:
    """Format and check a standardized project in a sandbox. Yields progress events,
    then {"type": "result", "report": …}."""
    files = split_files(source)
    pom = dict(files).get("pom.xml", "")
    if "yumesorai-java-parent" not in pom:
        yield {"type": "error", "message": "This result was not built on the Yumesorai Java standard."}
        return

    started = time.perf_counter()
    with SandboxSession() as session:
        yield {"type": "status", "step": "starting", "message": "Starting an isolated sandbox..."}
        session.write({posixpath.join(PROJECT_DIR, p): b + "\n" for p, b in files})
        yield {"type": "status", "step": "formatting", "message": "Formatting with google-java-format...",
               "sandbox_start_s": round(session.started_s or 0, 1)}
        fmt_code, fmt_out, fmt_err = session.run(f"{_MVN} -q spotless:apply", timeout=300, cwd=PROJECT_DIR)
        skip_format = "" if fmt_code == 0 else " -Dspotless.check.skip=true"

        yield {"type": "status", "step": "building", "message": "Building and running every check..."}
        build_start = time.perf_counter()
        code, out, err = session.run(
            f"{_MVN} -Dyumesorai.gates.failOnFindings=false -Dmaven.test.failure.ignore=true{skip_format} "
            f"{_TEST_LIMITS} verify",
            timeout=900, cwd=PROJECT_DIR)
        build_s = time.perf_counter() - build_start

        # The SBOM goal refuses offline mode: run it on its own. It only needs the libraries
        # already in the sandbox (the template's Maven mirror fails fast for anything else).
        sbom_error = None
        if not _FAILED_GOAL.search(out + err):
            s_code, s_out, s_err = session.run(f"mvn -B -ntp -q {SBOM_GOAL}", timeout=180, cwd=PROJECT_DIR)
            if s_code != 0:
                sbom_error = (s_err or s_out).strip()[-500:] or "The SBOM could not be created"

        yield {"type": "status", "step": "collecting", "message": "Collecting the results..."}
        outputs = _collect(session)
        sandbox_start_s = session.started_s

    report = build_report(code, out + "\n" + err, outputs, sbom_error=sbom_error)

    # Formatted sources replace the originals (same order); other files are unchanged
    formatted, changed = [], 0
    for path, body in files:
        new = outputs.get(path)
        if path.endswith(".java") and new is not None:
            text = new.decode("utf-8").rstrip("\n")
            changed += text != body.rstrip("\n")
            formatted.append((path, text))
        else:
            formatted.append((path, body))
    report.update({
        "standard": STANDARD_VERSION,
        "formatting": {"applied": fmt_code == 0, "files_changed": changed,
                       "error": None if fmt_code == 0 else "The code could not be parsed for formatting"},
        "formatted_source": join_files(formatted) if changed else None,
        "timing_s": {"sandbox_start": round(sandbox_start_s or 0, 1), "build": round(build_s, 1),
                     "total": round(time.perf_counter() - started, 1)},
    })
    yield {"type": "result", "report": report}


# ---------------------------------------------------------------------------
# Single-program runners (verification loop, Run COBOL, benchmark)
# ---------------------------------------------------------------------------

@dataclass
class BuildResult:
    success: bool
    output: str = ""
    errors: str = ""
    # The build tool or runtime is not available on this server (not a code problem)
    environment_missing: bool = False
    # The program can't run on its own in the sandbox (``errors`` says why); nothing was compiled
    cannot_run: bool = False


@dataclass
class RunResult:
    success: bool
    stdout: str = ""
    stderr: str = ""
    exit_code: int = 0
    # Time measured inside the sandbox (excludes network round trips)
    elapsed_ms: float | None = None


_TIMED = "s=$(date +%s%N); {cmd} < stdin.txt; c=$?; e=$(date +%s%N); echo $(( (e - s) / 1000 )) > elapsed_us; exit $c"


class SandboxRunner:
    """Build and run one program in a sandbox. Sandboxes can be shared via ``session``."""

    def __init__(self, lang: str, session: SandboxSession | None = None):
        self.lang = lang
        self._own = session is None
        self._session = session or SandboxSession()
        self._main: dict[str, str] = {}

    def _dir(self, work_dir: str) -> str:
        return posixpath.join(RUNS_DIR, self.lang, os.path.basename(os.path.normpath(work_dir)))

    def build(self, source_code: str, work_dir: str) -> BuildResult:
        if not sandbox_available():
            return BuildResult(False, errors="sandbox not configured", environment_missing=True)
        d = self._dir(work_dir)
        if self.lang == "java":
            m = re.search(r"public\s+(?:final\s+)?class\s+(\w+)", source_code)
            if not m:
                return BuildResult(False, errors="Could not find a public class declaration in the source")
            name, cmd = m.group(1), f"javac -d . {m.group(1)}.java"
            self._main[d] = name
        elif self.lang == "python":
            name, cmd = "program", "python3 -m py_compile program.py"
        elif self.lang == "cobol":
            # Terminal-layout sources become standard fixed format, as for the parser (X8)
            source_code, why_not = for_gnucobol(source_code)
            if why_not:
                return BuildResult(False, errors=why_not, cannot_run=True)
            name, cmd = "program", "cobc -x -o program program.cob"
        else:
            return BuildResult(False, errors=f"{self.lang} is not available", environment_missing=True)
        file = {"java": f"{name}.java", "python": "program.py", "cobol": "program.cob"}[self.lang]
        self._session.write({posixpath.join(d, file): source_code})
        code, out, err = self._session.run(cmd, timeout=120, cwd=d)
        if code != 0:
            return BuildResult(False, errors=(err + out).strip())
        return BuildResult(True, output=f"Built {file}")

    def run(self, work_dir: str, test_input: str) -> RunResult:
        d = self._dir(work_dir)
        cmd = {"java": f"java -cp . {self._main.get(d, 'Main')}", "python": "python3 program.py",
               "cobol": "./program"}[self.lang]
        self._session.write({posixpath.join(d, "stdin.txt"): test_input})
        code, out, err = self._session.run(_TIMED.format(cmd=cmd), timeout=90, cwd=d)
        elapsed = None
        try:
            elapsed = int(self._session.read_bytes(posixpath.join(d, "elapsed_us")).decode().strip()) / 1000
        except Exception:  # noqa: BLE001 - timing is optional
            pass
        if code == 124 or "timed out" in err.lower():
            return RunResult(False, stdout=out, stderr="Execution timed out", exit_code=code)
        return RunResult(success=code == 0, stdout=out, stderr=err, exit_code=code, elapsed_ms=elapsed)

    def close(self) -> None:
        if self._own:
            self._session.close()
