"""Verify a Java result against the Yumesorai Java standard in a sandbox (streamed)."""

import json
import logging

from flask import Blueprint, Response, jsonify, request

from services.sandbox import (
    get_cached_report,
    sandbox_available,
    save_report,
    verify_cache_key,
    verify_java_project,
)
from services.transform_errors import RUNTIME_UNAVAILABLE
from services.user_errors import user_error

logger = logging.getLogger(__name__)

transform_verify_bp = Blueprint("transform_verify", __name__)

_MAX_SOURCE_CHARS = 2_000_000


@transform_verify_bp.route("/api/transform/verify", methods=["POST"])
def verify():
    """Format the project and run every gate of the standard in one sandbox build.

    Expects JSON body:
        modern_source (str): the standardized project (``// === FILE:`` separated).

    Streams ``application/x-ndjson``: status events, then one ``{"type": "result",
    "report": …}`` (or ``{"type": "error", …}``). The same code is verified once:
    later requests get the saved report without a sandbox.
    """
    data = request.get_json(silent=True)
    if data is None:
        return jsonify({"error": "Request body must be valid JSON"}), 400
    source = data.get("modern_source") or ""
    if not source.strip():
        return jsonify({"error": "modern_source is required"}), 400
    if len(source) > _MAX_SOURCE_CHARS:
        return jsonify({"error": "This project is too large to verify here."}), 413

    key = verify_cache_key(source)
    cached = get_cached_report(key)
    if cached is not None:
        def replay():
            yield json.dumps({"type": "result", "report": {**cached, "cached": True}}) + "\n"
        return Response(replay(), mimetype="application/x-ndjson")

    if not sandbox_available():
        return jsonify(RUNTIME_UNAVAILABLE), 503

    def generate():
        try:
            for event in verify_java_project(source):
                if event.get("type") == "result":
                    report = event["report"]
                    save_report(key, report)
                    # The checks ran on the formatted code, so the same report holds for it:
                    # applying the formatting needs no second sandbox run
                    if report.get("formatted_source"):
                        save_report(verify_cache_key(report["formatted_source"]),
                                    {**report, "formatted_source": None,
                                     "formatting": {**report["formatting"], "files_changed": 0}})
                    event = {"type": "result", "report": {**event["report"], "cached": False}}
                yield json.dumps(event, default=str) + "\n"
        except Exception as exc:  # noqa: BLE001 - reported to the user safely, details logged
            payload, _ = user_error(exc, "Verification")
            yield json.dumps({"type": "error", **payload}) + "\n"

    return Response(generate(), mimetype="application/x-ndjson",
                    headers={"X-Accel-Buffering": "no", "Cache-Control": "no-cache"})
