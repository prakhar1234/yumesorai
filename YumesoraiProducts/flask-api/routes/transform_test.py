"""Test endpoint for the Maven transform loop using cached CardDemo COBOL."""

import json
import logging

from flask import Blueprint, Response, jsonify, request, stream_with_context

from services.agent_loop import run_transform_loop
from services.source_cache import get_cached_sources

logger = logging.getLogger(__name__)

transform_test_bp = Blueprint("transform_test", __name__)

DEFAULT_OWNER = "aws-samples"
DEFAULT_REPO = "aws-mainframe-modernization-carddemo"
DEFAULT_BRANCH = "main"
DEFAULT_FILE = "app/cbl/CBACT02C.cbl"


@transform_test_bp.route("/api/transform/test-maven", methods=["POST"])
def test_maven():
    """Run the Maven transform loop against a cached CardDemo COBOL program.

    Expects JSON body (all optional):
        file_path (str):        COBOL file path within the repo.
                                Default "app/cbl/CBACT02C.cbl".
        target_db (str):        Target database. Default "postgresql".
        max_iterations (int):   Max fix attempts. Default 5, max 10.

    Returns:
        Streams ``application/x-ndjson`` — one JSON object per line.
        The final object always has ``type: "result"``.
    """
    data = request.get_json(silent=True) or {}

    file_path = (data.get("file_path") or DEFAULT_FILE).strip()
    target_db = data.get("target_db", "postgresql")
    max_iterations = min(int(data.get("max_iterations", 5)), 10)

    # Load the cached source repository
    cache = get_cached_sources(DEFAULT_OWNER, DEFAULT_REPO, DEFAULT_BRANCH)
    if cache is None:
        return jsonify({
            "error": f"Source cache not found for {DEFAULT_OWNER}/{DEFAULT_REPO}/{DEFAULT_BRANCH}. "
                     "Fetch sources first via /api/sources/fetch."
        }), 404

    # Find the requested file in the sources list
    sources = cache.get("sources", [])
    match = None
    for src in sources:
        if src.get("path") == file_path:
            match = src
            break

    if match is None:
        available = [s.get("path") for s in sources if s.get("path", "").endswith(".cbl")]
        return jsonify({
            "error": f"File '{file_path}' not found in cached sources.",
            "available_cobol_files": available[:20],
        }), 404

    program_content = match.get("content", "")
    if not program_content:
        return jsonify({"error": f"File '{file_path}' has no content in cache."}), 400

    logger.info(
        "test-maven: file=%s, target_db=%s, max_iterations=%d, content_len=%d",
        file_path, target_db, max_iterations, len(program_content),
    )

    def generate():
        for event in run_transform_loop(
            cobol_source=program_content,
            target_lang="java",
            target_db=target_db,
            test_input="",
            expected_output="",
            file_path=file_path,
            max_iterations=max_iterations,
        ):
            yield json.dumps(event, default=str) + "\n"

    return Response(
        stream_with_context(generate()),
        mimetype="application/x-ndjson",
        headers={"X-Accel-Buffering": "no", "Cache-Control": "no-cache"},
    )
