"""Transformer-specific failures, worded through services.user_errors.

user_errors.py is shared with Business Review and kept identical; the two
Transformer cases are added here.
"""
from __future__ import annotations

from services.user_errors import AnswerTruncated, user_error

# The build tool (JDK, .NET, Docker/GnuCOBOL) is not installed on this server.
RUNTIME_UNAVAILABLE = {
    "error": "Running code isn't available on this server yet.",
    "code": "runtime_unavailable",
    "retryable": False,
}


class UnusableAnswer(Exception):
    """The model answered, but not in the required format (classified as "rejected")."""

    status_code = 422


def answer_error(stop_reason: str | None, detail: str, action: str) -> tuple[dict, int]:
    """(payload, status) for an AI answer that could not be used.

    A cut-off answer (output limit reached) and any other unusable answer get
    different messages; the details are logged under the reference ID.
    """
    exc = AnswerTruncated(detail) if stop_reason == "max_tokens" else UnusableAnswer(detail)
    return user_error(exc, action)
