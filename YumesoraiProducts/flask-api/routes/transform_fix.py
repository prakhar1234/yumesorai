"""AI fix loop for a Java result that fails the standards check (streamed)."""

import json
import logging

from flask import Blueprint, Response, jsonify, request

from config import Config
from services.fix_loop import fix_cache_key, get_saved_fix, run_fix_loop, save_fix
from services.llm_provider import get_model_from_request, get_provider
from services.sandbox import sandbox_available
from services.transform_errors import RUNTIME_UNAVAILABLE
from services.user_errors import user_error

logger = logging.getLogger(__name__)

transform_fix_bp = Blueprint("transform_fix", __name__)

_MAX_SOURCE_CHARS = 2_000_000


@transform_fix_bp.route("/api/transform/fix", methods=["POST"])
def fix():
    """Fix the failing checks of a standardized Java project with AI, at most 3 rounds.

    Expects JSON body:
        modern_source (str): the standardized project (``// === FILE:`` separated).
        cobol_source (str):  the COBOL program it was migrated from.
        testing_mode (bool, optional): use the cheaper testing model.

    Streams ``application/x-ndjson``: status and round events, then one
    ``{"type": "result", "result": …}`` (or ``{"type": "error", …}``). The same code and
    model are fixed once: later requests get the saved result without AI calls.
    """
    data = request.get_json(silent=True)
    if data is None:
        return jsonify({"error": "Request body must be valid JSON"}), 400
    source = data.get("modern_source") or ""
    cobol = (data.get("cobol_source") or "").strip()
    if not source.strip() or not cobol:
        return jsonify({"error": "modern_source and cobol_source are required"}), 400
    if len(source) > _MAX_SOURCE_CHARS:
        return jsonify({"error": "This project is too large to fix here."}), 413

    provider = get_provider(Config, model_override=get_model_from_request())
    if not (hasattr(provider, "client") and hasattr(provider, "model")):
        return jsonify({"error": "Fixing with AI needs the Anthropic provider.", "code": "unsupported"}), 400
    model = provider.model

    key = fix_cache_key(source, model)
    saved = get_saved_fix(key)
    if saved is not None:
        def replay():
            yield json.dumps({"type": "result", "result": {**saved, "cached": True}}) + "\n"
        return Response(replay(), mimetype="application/x-ndjson")

    if not sandbox_available():
        return jsonify(RUNTIME_UNAVAILABLE), 503

    def generate():
        try:
            for event in run_fix_loop(source, cobol, client=provider.client, model=model):
                if event.get("type") == "result":
                    save_fix(key, event["result"])
                    event = {"type": "result", "result": {**event["result"], "cached": False}}
                yield json.dumps(event, default=str) + "\n"
        except Exception as exc:  # noqa: BLE001 - reported to the user safely, details logged
            payload, _ = user_error(exc, "AI fix")
            yield json.dumps({"type": "error", **payload}) + "\n"

    return Response(generate(), mimetype="application/x-ndjson",
                    headers={"X-Accel-Buffering": "no", "Cache-Control": "no-cache"})
