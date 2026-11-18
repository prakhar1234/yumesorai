"""AI calls for the Business Review routes (selection review and program BRD).

Used only by routes/business_review.py and routes/program_brd.py; the other
tools keep calling their providers directly.

Two things live here:
  * stream_text(): streams one Messages API call with a hard wall-clock
    deadline, so a slow answer ends the request cleanly (with whatever text
    has arrived) instead of hitting the proxy or gunicorn time limit.
  * describe_ai_error(): turns provider exceptions into plain messages for
    the user. The raw error is logged, never shown.
"""

import logging
import threading
from dataclasses import dataclass
from typing import Optional

import anthropic
import httpx

logger = logging.getLogger(__name__)

# Stop reasons meaning the answer was cut off by a size limit.
CUT_OFF_STOP_REASONS = ("max_tokens", "model_context_window_exceeded")

# (model id prefix, context window, output cap) in tokens. Asking for more
# output than a model's cap is rejected by the API, so the cap is per model.
# The 4.5 models' cap is 64,000 (65,536 is over it). Sonnet 4.5's 1M window
# needs a beta header we don't send, so it is 200K here.
_MODEL_LIMITS = (
    ("claude-haiku-4-5", 200_000, 64_000),
    ("claude-sonnet-4-5", 200_000, 64_000),
    ("claude-opus-4-5", 200_000, 64_000),
    ("claude-opus-4-1", 200_000, 32_000),
    ("claude-opus-4-2", 200_000, 32_000),     # claude-opus-4-20250514
    ("claude-sonnet-4-2", 200_000, 64_000),   # claude-sonnet-4-20250514
    ("claude-sonnet-4-6", 1_000_000, 128_000),
    ("claude-opus-4-6", 1_000_000, 128_000),
    ("claude-opus-4-7", 1_000_000, 128_000),
    ("claude-opus-4-8", 1_000_000, 128_000),
    ("claude-opus-5", 1_000_000, 128_000),
    ("claude-sonnet-5", 1_000_000, 128_000),
    ("claude-haiku-5", 1_000_000, 128_000),
    ("claude-fable-5", 1_000_000, 128_000),
)
_DEFAULT_LIMITS = (200_000, 64_000)


def model_limits(model: str) -> tuple[int, int]:
    """Return (context window, output cap) in tokens for a model id."""
    for prefix, context, output in _MODEL_LIMITS:
        if model.startswith(prefix):
            return context, output
    return _DEFAULT_LIMITS


@dataclass
class StreamResult:
    text: str
    # end_turn, max_tokens, model_context_window_exceeded, refusal, ...
    # None when the deadline passed or the call failed.
    stop_reason: Optional[str]
    timed_out: bool
    error: Optional[Exception]


def stream_text(client, *, deadline_s: float, max_retries: Optional[int] = None,
                **create_kwargs) -> StreamResult:
    """Run client.messages.stream(**create_kwargs) for at most deadline_s seconds.

    The stream is read on a helper thread and this call waits on it with a
    timeout, so the deadline holds even if the AI stalls between chunks or
    the SDK is retrying. When the deadline passes, the helper thread leaves
    the stream at its next event, which closes the connection and stops the
    generation; its HTTP read timeout bounds how long it can linger. That
    timeout is set past the deadline so the deadline always fires first.
    """
    options = {"timeout": httpx.Timeout(deadline_s + 15, connect=10.0)}
    if max_retries is not None:
        options["max_retries"] = max_retries
    client = client.with_options(**options)

    chunks: list[str] = []
    outcome: dict = {"stop_reason": None, "error": None}
    finished = threading.Event()
    cancelled = threading.Event()

    def run():
        try:
            with client.messages.stream(**create_kwargs) as stream:
                for event in stream:
                    if cancelled.is_set():
                        return
                    if event.type == "text":
                        chunks.append(event.text)
                outcome["stop_reason"] = stream.current_message_snapshot.stop_reason
        except Exception as e:  # reported to the caller via StreamResult.error
            outcome["error"] = e
        finally:
            finished.set()

    threading.Thread(target=run, name="business-review-ai", daemon=True).start()

    if not finished.wait(deadline_s):
        cancelled.set()
        return StreamResult("".join(list(chunks)), None, True, None)
    return StreamResult("".join(chunks), outcome["stop_reason"], False, outcome["error"])


def describe_ai_error(e: Exception, *, too_large: str) -> tuple[str, int]:
    """Return (plain message, HTTP status) for an error from the AI provider.

    too_large is the message to show when the input does not fit the model.
    """
    if isinstance(e, anthropic.APIStatusError):
        status = e.status_code
        detail = str(getattr(e, "message", "") or e).lower()
        if status == 413 or (status == 400 and "prompt is too long" in detail):
            return too_large, 413
        if status == 400 and "max_tokens" in detail:
            return ("The AI service rejected the request settings for this model. "
                    "Please contact support."), 502
        if status in (401, 403):
            return ("The AI service rejected the server's credentials. "
                    "Please contact support."), 502
        if status == 404:
            return ("The configured AI model is not available. "
                    "Please contact support."), 502
        if status == 429:
            return ("The AI service is busy right now (rate limit reached). "
                    "Wait a minute and try again."), 503
        if status >= 500:
            return ("The AI service is overloaded or temporarily unavailable. "
                    "Try again in a few minutes."), 503
        return ("The AI service could not process this request. "
                "Try again; if it keeps happening, contact support."), 502
    if isinstance(e, (anthropic.APITimeoutError, httpx.TimeoutException)):
        return "The AI service did not respond in time. Try again.", 504
    if isinstance(e, (anthropic.APIConnectionError, httpx.HTTPError)):
        return "Could not reach the AI service. Try again in a moment.", 503
    if isinstance(e, anthropic.APIError):
        # e.g. an error event in the middle of the stream (overloaded_error)
        return ("The AI service stopped with an error partway through. "
                "Try again in a few minutes."), 503
    if isinstance(e, ValueError) and "API_KEY" in str(e):
        return "The AI service is not configured on the server. Please contact support.", 503
    return "Something went wrong while talking to the AI service. Try again.", 500
