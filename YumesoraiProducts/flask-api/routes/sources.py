"""Flask route for fetching and caching repository source files."""
from __future__ import annotations

import logging

from flask import Blueprint, jsonify, request

from services.github_files import _parse_github_url, list_branches
from services.repo_sources import get_repo_sources
from services.source_cache import get_cache_metadata

logger = logging.getLogger(__name__)

sources_bp = Blueprint("sources", __name__)


@sources_bp.route("/api/branches", methods=["POST"])
def get_branches():
    """List branches for a GitHub repository."""
    body = request.get_json(silent=True) or {}
    repo_url = body.get("repo_url", "").strip()
    if not repo_url:
        return jsonify({"error": "repo_url is required"}), 400

    try:
        owner, repo, _url_branch = _parse_github_url(repo_url)
    except ValueError as e:
        return jsonify({"error": str(e)}), 400

    try:
        branches = list_branches(owner, repo)
    except Exception as e:
        logger.error("Failed to list branches for %s/%s: %s", owner, repo, e)
        return jsonify({"error": f"Failed to list branches: {e}"}), 502

    return jsonify({
        "branches": branches,
        "count": len(branches),
    })


@sources_bp.route("/api/sources/check-cache", methods=["POST"])
def check_cache():
    """Quick pre-flight check: does a local cache exist for this repo/branch?

    This is a fast disk-only check (no GitHub API call) so the frontend
    can show the right loading message and time estimate.
    """
    body = request.get_json(silent=True) or {}
    repo_url = body.get("repo_url", "").strip()
    if not repo_url:
        return jsonify({"error": "repo_url is required"}), 400

    branch = body.get("branch", "").strip() or "main"

    try:
        owner, repo, url_branch = _parse_github_url(repo_url)
    except ValueError as e:
        return jsonify({"error": str(e)}), 400

    if url_branch and branch == "main":
        branch = url_branch

    metadata = get_cache_metadata(owner, repo, branch)
    if metadata:
        return jsonify({"has_cache": True, **metadata})
    return jsonify({"has_cache": False})


@sources_bp.route("/api/sources", methods=["POST"])
def get_sources():
    """Fetch source files for a repository, with server-side caching."""
    body = request.get_json(silent=True) or {}
    repo_url = body.get("repo_url", "").strip()
    if not repo_url:
        return jsonify({"error": "repo_url is required"}), 400

    branch = body.get("branch", "").strip() or "main"

    try:
        owner, repo, url_branch = _parse_github_url(repo_url)
    except ValueError as e:
        return jsonify({"error": str(e)}), 400

    force_refresh = body.get("force_refresh", False)

    # URL-embedded branch takes precedence if no explicit branch was given
    if url_branch and branch == "main":
        branch = url_branch

    try:
        result = get_repo_sources(repo_url, branch, force_refresh=bool(force_refresh))
    except Exception as e:
        logger.error(
            "Failed to fetch sources for %s/%s@%s: %s", owner, repo, branch, e
        )
        return jsonify({"error": f"Failed to fetch sources: {e}"}), 502

    return jsonify({
        "sources": result["sources"],
        "branch": result["branch"],
        "commit_sha": result["commit_sha"],
        "commit_date": result["commit_date"],
        "fetched_at": result["fetched_at"],
        "cached": result["cached"],
        "file_count": len(result["sources"]),
        "scan_summary": result["scan_summary"],
    })
