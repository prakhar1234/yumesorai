"""Routes for the demystify endpoint."""

from flask import Blueprint, jsonify, request

import logging
import os

from services.llm_provider import get_provider, get_model_from_request
from services.prompt_builder import build_system_prompt, build_user_prompt
from services.storage import save_analysis, compute_content_hash, find_by_hash
from services.github_files import list_repo_files, fetch_repo_sources
from services.coverage import compute_coverage
from services.cobol_graph_builder import build_graph_from_sources
from services.edge_validation import validate_graph
from config import Config

logger = logging.getLogger(__name__)

demystify_bp = Blueprint("demystify", __name__)


@demystify_bp.route("/api/demystify/check-hash", methods=["POST"])
def check_hash():
    """Check if a cached analysis exists for the given repo_url + content_hash."""
    data = request.get_json(silent=True)
    if not data:
        return jsonify({"error": "Request body required"}), 400
    repo_url = data.get("repo_url")
    content_hash = data.get("content_hash")
    if not repo_url or not content_hash:
        return jsonify({"error": "repo_url and content_hash required"}), 400

    cached = find_by_hash(repo_url, content_hash)
    if cached:
        return jsonify({
            "has_cache": True,
            "analysis_id": cached["id"],
            "created_at": cached.get("created_at"),
            "node_count": cached.get("node_count", 0),
            "edge_count": cached.get("edge_count", 0),
        })
    return jsonify({"has_cache": False})


@demystify_bp.route("/api/demystify", methods=["POST"])
def demystify():
    """Analyze a COBOL repository and return a knowledge graph.

    Expects JSON body:
        repo_url (str): URL or path to the repository.
        input_type (str): One of "github", "server", or "local".
        source_type (str, optional): Additional source type qualifier.
        mode (str, optional): "static" for regex-based analysis (no LLM),
                              "llm" for LLM-based analysis,
                              "auto" (default) tries LLM first, falls back to static.

    Returns:
        JSON with nodes, edges, domains, and metadata.
    """
    data = request.get_json(silent=True)
    if data is None:
        return jsonify({"error": "Request body must be valid JSON"}), 400

    repo_url = data.get("repo_url")
    if not repo_url:
        return jsonify({"error": "repo_url is required"}), 400

    input_type = data.get("input_type", "github")
    if input_type not in ("github", "server", "local"):
        return jsonify({"error": "input_type must be one of: github, server, local"}), 400

    source_type = data.get("source_type")
    mode = data.get("mode", "auto")
    branch = data.get("branch", "")

    try:
        # ── Local upload: sources provided inline ──
        if input_type == "local":
            inline_sources = data.get("sources")
            if not inline_sources or not isinstance(inline_sources, list):
                return jsonify({"error": "sources array is required for local input"}), 400

            # Convert to list-of-dicts format expected by analysis pipeline
            sources = []
            for s in inline_sources:
                if "path" not in s or "content" not in s:
                    continue
                path = s["path"]
                name = os.path.splitext(os.path.basename(path))[0].upper()
                ext = os.path.splitext(path)[1].lower()
                # Map extension to node type
                ext_type_map = {".cbl": "program", ".cob": "program", ".cpy": "copybook",
                                ".jcl": "job", ".bms": "screen", ".prc": "program",
                                ".cobol": "program", ".pli": "program"}
                sources.append({
                    "path": path,
                    "name": name,
                    "ext": ext,
                    "type": ext_type_map.get(ext, "program"),
                    "content": s["content"],
                })
            if not sources:
                return jsonify({"error": "No valid source files provided"}), 400

            fetch_status = {"source": "local_upload", "files_fetched": len(sources), "error": None}

            # Content-hash cache check
            content_hash = compute_content_hash(sources)
            cached = find_by_hash(repo_url, content_hash)
            if cached:
                logger.info("Cache hit for local upload %s (hash=%s)", repo_url, content_hash[:12])
                result = cached["result"]
                result["analysis_id"] = cached["id"]
                result["fetch_status"] = fetch_status
                result["cached"] = True
                return jsonify(result), 200

            # Run analysis
            result = None
            if mode == "static":
                result = _static_analysis(sources, repo_url, fetch_status)
            elif mode == "llm":
                result = _llm_analysis(repo_url, input_type, source_type, sources)
            else:
                try:
                    result = _llm_analysis(repo_url, input_type, source_type, sources)
                except Exception as e:
                    logger.warning("LLM failed for local upload, falling back to static: %s", e)
                    result = _static_analysis(sources, repo_url, fetch_status)
                    if result is None:
                        raise

            if result is None:
                return jsonify({"error": "No analyzable source files found"}), 400

            analysis_id = save_analysis(result, repo_url, input_type, content_hash=content_hash)
            result["analysis_id"] = analysis_id
            result["fetch_status"] = fetch_status

            try:
                source_map = result.pop("_source_map", None)
                if source_map:
                    result["validation"] = validate_graph(result, source_map)
            except Exception as e:
                logger.warning("Edge validation failed for local upload %s: %s", repo_url, e)

            return jsonify(result), 200

        # Fetch actual source files from GitHub when possible
        sources = None
        fetch_status = {"source": "url_only", "files_fetched": 0, "error": None}
        if input_type == "github":
            try:
                fetch_kwargs = {}
                if branch:
                    fetch_kwargs["branch"] = branch
                sources = fetch_repo_sources(repo_url, **fetch_kwargs)
                fetch_status["source"] = "github_api"
                fetch_status["files_fetched"] = len(sources) if sources else 0
                fetch_status["branch"] = branch or "HEAD"
                logger.info("Fetched %d source files from %s@%s", len(sources or []), repo_url, branch or "HEAD")
            except Exception as e:
                fetch_status["error"] = str(e)
                logger.warning("Source fetch failed for %s: %s", repo_url, e)

        # Content-hash cache check
        content_hash = None
        if sources:
            content_hash = compute_content_hash(sources)
            cached = find_by_hash(repo_url, content_hash)
            if cached:
                logger.info("Cache hit for %s (hash=%s)", repo_url, content_hash[:12])
                result = cached["result"]
                result["analysis_id"] = cached["id"]
                result["fetch_status"] = fetch_status
                result["cached"] = True

                # Re-compute coverage for cached results
                if input_type == "github":
                    try:
                        list_kwargs = {"branch": branch} if branch else {}
                        repo_files = list_repo_files(repo_url, **list_kwargs)
                        coverage = compute_coverage(result, repo_files)
                        result["coverage"] = coverage
                    except Exception as e:
                        logger.warning("Auto-coverage failed for cached %s: %s", repo_url, e)

                return jsonify(result), 200

        # Decide analysis strategy
        result = None

        if mode == "static":
            # Static analysis only — no LLM
            result = _static_analysis(sources, repo_url, fetch_status)
        elif mode == "llm":
            # LLM only — raise on failure
            result = _llm_analysis(repo_url, input_type, source_type, sources)
        else:
            # Auto: try LLM first, fall back to static analysis
            try:
                result = _llm_analysis(repo_url, input_type, source_type, sources)
            except Exception as e:
                logger.warning(
                    "LLM analysis failed, falling back to static analysis: %s", e
                )
                result = _static_analysis(sources, repo_url, fetch_status)
                if result is None:
                    raise  # re-raise LLM error if static also can't help

        if result is None:
            return jsonify({"error": "No source files found to analyze"}), 400

        analysis_id = save_analysis(result, repo_url, input_type, content_hash=content_hash)
        result["analysis_id"] = analysis_id
        result["fetch_status"] = fetch_status

        # Edge validation (non-blocking)
        try:
            source_map = result.pop("_source_map", None)
            if source_map:
                result["validation"] = validate_graph(result, source_map)
        except Exception as e:
            logger.warning("Edge validation failed for %s: %s", repo_url, e)

        # Attempt coverage calculation for GitHub repos (non-blocking)
        if input_type == "github":
            try:
                list_kwargs = {"branch": branch} if branch else {}
                repo_files = list_repo_files(repo_url, **list_kwargs)
                coverage = compute_coverage(result, repo_files)
                result["coverage"] = coverage
            except Exception as e:
                logger.warning("Auto-coverage failed for %s: %s", repo_url, e)

        return jsonify(result), 200
    except ValueError as e:
        return jsonify({"error": "Configuration error", "message": str(e)}), 400
    except Exception as e:
        return jsonify({"error": "Analysis failed", "message": str(e)}), 500


def _llm_analysis(repo_url, input_type, source_type, sources):
    """Run LLM-based analysis."""
    provider = get_provider(Config, model_override=get_model_from_request())
    system_prompt = build_system_prompt()
    user_prompt = build_user_prompt(repo_url, input_type, source_type, sources)
    return provider.analyze(system_prompt, user_prompt)


def _static_analysis(sources, repo_url, fetch_status):
    """Run static regex-based analysis on downloaded sources."""
    if not sources:
        return None
    result = build_graph_from_sources(sources, repo_url)
    fetch_status["analysis_mode"] = "static"
    return result
