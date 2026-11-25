"""Short, safe error messages for users.

A failure is classified (busy, unreachable, unavailable, rejected, truncated,
internal). The user gets one sentence, whether retrying can help, and a short
reference ID; the full exception is logged on the server under that ID. Raw
AI-provider responses, environment variable names and server file paths never
reach the browser.
"""
from __future__ import annotations

import logging
import secrets

logger = logging.getLogger(__name__)

# code -> (message, retryable, HTTP status for JSON responses)
_KINDS: dict[str, tuple[str, bool, int]] = {
    "busy": ("The AI service is busy right now. Please try again in a minute.", True, 503),
    "unreachable": ("Couldn't reach the AI service. Please try again.", True, 503),
    "unavailable": ("The AI service isn't available right now. Please contact support (ref {ref}).", False, 503),
    "rejected": ("The AI service couldn't process this request (ref {ref}).", False, 502),
    "truncated": ("The answer was too long and was cut off (ref {ref}).", False, 502),
    "internal": ("Something went wrong on our side (ref {ref}).", False, 500),
}

_UNREACHABLE_NAMES = {"APITimeoutError", "APIConnectionError", "Timeout", "ConnectTimeout",
                      "ReadTimeout", "ConnectionError"}
_UNAVAILABLE_NAMES = {"AuthenticationError", "PermissionDeniedError", "NotFoundError"}


class AnswerTruncated(Exception):
    """The model stopped because it reached its output limit."""


def classify(exc: BaseException) -> str:
    """Kind of failure, from the exception's type, HTTP status and (for two cases) text."""
    name = type(exc).__name__
    status = getattr(exc, "status_code", None)
    text = str(exc)
    if isinstance(exc, AnswerTruncated):
        return "truncated"
    if name in ("RateLimitError", "OverloadedError") or status in (429, 529):
        return "busy"
    if name in _UNREACHABLE_NAMES or isinstance(exc, (TimeoutError, ConnectionError)):
        return "unreachable"
    if isinstance(status, int) and status >= 500:
        return "busy"  # the provider had a temporary problem
    if name in _UNAVAILABLE_NAMES or status in (401, 403, 404):
        return "unavailable"
    if "API_KEY is not configured" in text or "credit balance" in text:
        return "unavailable"
    if isinstance(status, int) and 400 <= status < 500:
        return "rejected"
    return "internal"


def user_error(exc: BaseException, action: str, ref: str | None = None) -> tuple[dict, int]:
    """Return (JSON payload, HTTP status) for a failed ``action``, logging the details.

    The payload keeps the ``error`` field older web builds read, and adds
    ``code``, ``retryable`` and ``ref``.
    """
    kind = classify(exc)
    ref = ref or secrets.token_hex(3).upper()
    message, retryable, status = _KINDS[kind]
    logger.error("%s failed [ref %s, %s]: %s", action, ref, kind, exc,
                 exc_info=(type(exc), exc, exc.__traceback__))
    return {"error": message.format(ref=ref), "code": kind, "retryable": retryable, "ref": ref}, status


def combine_failures(payloads: list[dict]) -> dict:
    """One message for several failed parts: the shared reason once, or a general one."""
    if not payloads:
        return {"error": "Something went wrong on our side.", "code": "internal", "retryable": False, "ref": ""}
    codes = {p["code"] for p in payloads}
    if len(codes) == 1:
        return payloads[0]
    ref = payloads[0]["ref"]
    return {"error": f"The BRD could not be generated (ref {ref}).", "code": "internal",
            "retryable": any(p["retryable"] for p in payloads), "ref": ref}
