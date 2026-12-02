"""Build and run generated programs, always in an isolated sandbox.

Nothing runs on the API server any more: Java, Python and COBOL programs are
built and run in an E2B sandbox (``services.sandbox``) with the internet off and
none of the server's environment variables. When no sandbox is configured, or
for a language the sandbox does not have (C#), the build reports
``environment_missing`` and callers show "Running code isn't available on this
server yet."
"""
from __future__ import annotations

from services.sandbox import BuildResult, RunResult, SandboxRunner, SandboxSession

__all__ = ["BuildResult", "RunResult", "SandboxSession", "get_runner"]

_SANDBOX_LANGS = {"java", "python", "cobol"}
_KNOWN_LANGS = _SANDBOX_LANGS | {"csharp"}


class UnavailableRunner:
    """A language the sandbox cannot build yet."""

    def __init__(self, lang: str):
        self.lang = lang

    def build(self, source_code: str, work_dir: str) -> BuildResult:
        return BuildResult(False, errors=f"{self.lang} is not available in the sandbox",
                           environment_missing=True)

    def run(self, work_dir: str, test_input: str) -> RunResult:
        return RunResult(False, stderr=f"{self.lang} is not available in the sandbox", exit_code=-1)

    def close(self) -> None:
        pass


def get_runner(target_lang: str, session: SandboxSession | None = None):
    """Runner for a language id. Runners given the same ``session`` share one sandbox;
    call ``close()`` when done. Raises ValueError for unknown languages."""
    if target_lang not in _KNOWN_LANGS:
        raise ValueError(f"No runner for language '{target_lang}'. Supported: {', '.join(sorted(_KNOWN_LANGS))}")
    if target_lang in _SANDBOX_LANGS:
        return SandboxRunner(target_lang, session)
    return UnavailableRunner(target_lang)
