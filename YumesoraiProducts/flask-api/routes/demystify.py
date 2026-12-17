"""Routes for the demystify endpoint."""

from flask import Blueprint, jsonify, request

import logging
import os

from services.llm_provider import get_provider, get_model_from_request
from services.prompt_builder import build_system_prompt, build_user_prompt
from services.storage import save_analysis, compute_content_hash, find_by_hash
from services.github_files import list_repo_files, MAX_SOURCE_CHARS, _parse_github_url
from services.repo_sources import get_repo_sources
from services.graph_merge import merge_graphs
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

        # Fetch every source file from GitHub (shared cache with the other
        # products). The LLM gets a size-limited selection later; static
        # analysis and coverage always see all files.
        sources = None
        scan_summary = None
        fetch_status = {"source": "url_only", "files_fetched": 0, "error": None}
        if input_type == "github":
            try:
                fetch_branch = branch or _parse_github_url(repo_url)[2] or "HEAD"
                repo_data = get_repo_sources(repo_url, fetch_branch)
                sources = repo_data["sources"]
                scan_summary = repo_data.get("scan_summary")
                fetch_status["source"] = "github_api"
                fetch_status["files_fetched"] = len(sources) if sources else 0
                fetch_status["branch"] = fetch_branch
                logger.info("Fetched %d source files from %s@%s", len(sources or []), repo_url, fetch_branch)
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
                if scan_summary:
                    result["scan_summary"] = scan_summary

                # Re-compute coverage for cached results
                if input_type == "github":
                    try:
                        list_kwargs = {"branch": branch} if branch else {}
                        repo_files = list_repo_files(repo_url, **list_kwargs)
                        coverage = compute_coverage(result, repo_files)
                        _annotate_coverage(coverage, scan_summary, fetch_status)
                        result["coverage"] = coverage
                    except Exception as e:
                        logger.warning("Auto-coverage failed for cached %s: %s", repo_url, e)

                return jsonify(result), 200

        # Decide analysis strategy
        result = None

        # The LLM prompt has a size budget; pick whole files for it and record
        # how much of the repository it actually saw.
        llm_sources = sources
        if sources and mode != "static":
            llm_sources = _select_llm_sources(sources, MAX_SOURCE_CHARS)
            fetch_status["llm_input"] = {
                "files_sent": len(llm_sources),
                "files_total": len(sources),
                "partial": len(llm_sources) < len(sources),
                "char_budget": MAX_SOURCE_CHARS,
            }

        if mode == "static":
            # Static analysis only — no LLM
            result = _static_analysis(sources, repo_url, fetch_status)
        elif mode == "llm":
            # LLM only — raise on failure
            result = _llm_analysis(repo_url, input_type, source_type, llm_sources)
        else:
            # Auto: try LLM first, fall back to static analysis
            try:
                result = _llm_analysis(repo_url, input_type, source_type, llm_sources)
                if sources and len(llm_sources) < len(sources):
                    # The LLM only saw part of the repository: merge in the
                    # static graph so every scanned file is represented.
                    result = _merge_with_static(result, sources, repo_url, fetch_status)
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
        if scan_summary:
            result["scan_summary"] = scan_summary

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
                _annotate_coverage(coverage, scan_summary, fetch_status)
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


# Order in which whole files are offered to the LLM when the repository is
# larger than the prompt budget: programs carry the business logic first.
_LLM_TYPE_PRIORITY = {"program": 0, "copybook": 1, "job": 2, "screen": 3}


def _select_llm_sources(sources, char_budget):
    """Pick whole files for the LLM prompt, programs first, within ``char_budget``.

    Files that do not fit are skipped (smaller ones later may still fit).
    Repository order is kept within each type.
    """
    ranked = sorted(
        enumerate(sources),
        key=lambda pair: (_LLM_TYPE_PRIORITY.get(pair[1].get("type"), 4), pair[0]),
    )
    selected, total = [], 0
    for _idx, src in ranked:
        size = len(src.get("content", ""))
        if total + size <= char_budget:
            selected.append(src)
            total += size
    if not selected and ranked:
        # Every file is larger than the budget: send the highest-priority one,
        # as the previous "first files until the limit" behaviour did.
        selected.append(ranked[0][1])
    return selected


def _annotate_coverage(coverage, scan_summary, fetch_status):
    """Add repository-level file counts and LLM input info to a coverage report."""
    if scan_summary:
        coverage["repo_total_files"] = scan_summary.get("repo_total_files")
        coverage["excluded_files"] = scan_summary.get("excluded_files", 0) + scan_summary.get("failed_files", 0)
        coverage["excluded_by_reason"] = scan_summary.get("excluded_by_reason", {})
    llm_input = fetch_status.get("llm_input")
    # Only describe LLM input when LLM output is actually part of the graph.
    if llm_input and fetch_status.get("analysis_mode") != "static":
        coverage["llm_input"] = {**llm_input, "analysis_mode": fetch_status.get("analysis_mode", "llm")}


def _merge_with_static(llm_result, sources, repo_url, fetch_status):
    """Merge an LLM graph (built from part of the repo) with the full static graph."""
    static_result = build_graph_from_sources(sources, repo_url)
    merged, merge_report = merge_graphs(llm_result, static_result)
    # Keep the static file-stem map so coverage can match renamed programs.
    if "_file_stem_map" in static_result:
        merged["_file_stem_map"] = static_result["_file_stem_map"]
    # Keep LLM metadata (e.g. summaries) underneath the merge marker.
    merged["metadata"] = {**(llm_result.get("metadata") or {}), **merged.get("metadata", {})}
    fetch_status["analysis_mode"] = "llm+static"
    fetch_status["merge"] = {k: v for k, v in merge_report.items() if k != "llm_only_node_ids"}
    return merged
