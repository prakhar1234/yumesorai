"""Load a repository's source files through the shared disk cache.

Used by every product (Business Review, Code Flux, Transformer and
Demystifier) so they all scan exactly the same set of files.
"""
from __future__ import annotations

import logging
from collections import Counter

from services.github_files import (
    _parse_github_url,
    fetch_repo_sources_with_manifest,
    get_latest_commit_info,
)
from services.source_cache import get_cached_sources, is_cache_fresh, save_sources_cache

logger = logging.getLogger(__name__)


def build_scan_summary(sources: list[dict], file_info: dict) -> dict:
    """Describe which repository files were scanned and why the rest were not.

    ``repo_total_files == scanned_files + excluded_files + failed_files``.
    """
    excluded = file_info.get("excluded", [])
    failed = file_info.get("failed_files", [])
    by_reason = Counter(item["reason"] for item in excluded)
    if failed:
        by_reason["Download failed"] += len(failed)
    return {
        "repo_total_files": file_info.get("repo_total_files", len(sources) + len(excluded) + len(failed)),
        "scanned_files": len(sources),
        "excluded_files": len(excluded),
        "failed_files": len(failed),
        "by_type": dict(Counter(s["type"] for s in sources)),
        "excluded_by_reason": dict(by_reason.most_common()),
        "excluded": excluded + [{"path": p, "reason": "Download failed"} for p in failed],
        "tree_truncated": file_info.get("tree_truncated", False),
    }


def get_repo_sources(repo_url: str, branch: str, force_refresh: bool = False) -> dict:
    """Return all scannable source files for ``repo_url``@``branch``.

    Serves from the disk cache when it matches the branch's latest commit,
    otherwise fetches every file (no size limit) and refreshes the cache.

    Returns:
        ``{sources, branch, commit_sha, commit_date, fetched_at, cached, scan_summary}``

    Raises:
        ValueError: if the URL cannot be parsed.
        Exception: if the files cannot be fetched from GitHub.
    """
    owner, repo, _url_branch = _parse_github_url(repo_url)

    if not force_refresh:
        cached = get_cached_sources(owner, repo, branch)
        if cached:
            cached_sha = cached.get("commit_sha", "")
            cached_commit_date = cached.get("commit_date", "")
            if is_cache_fresh(cached_sha, cached_commit_date, owner, repo, branch):
                logger.info("Serving cached sources for %s/%s@%s", owner, repo, branch)
                return {
                    "sources": cached["sources"],
                    "branch": branch,
                    "commit_sha": cached_sha,
                    "commit_date": cached_commit_date,
                    "fetched_at": cached.get("fetched_at", ""),
                    "cached": True,
                    "scan_summary": cached.get("scan_summary"),
                }

    sources, file_info = fetch_repo_sources_with_manifest(repo_url, branch=branch, max_chars=None)
    scan_summary = build_scan_summary(sources, file_info)

    # Get current commit info (SHA + timestamp)
    commit_sha = "unknown"
    commit_date = ""
    try:
        commit_info = get_latest_commit_info(owner, repo, branch)
        commit_sha = commit_info["sha"]
        commit_date = commit_info["date"]
    except Exception:
        pass

    try:
        save_sources_cache(
            owner, repo, branch, commit_sha, sources,
            commit_date=commit_date, scan_summary=scan_summary,
        )
    except Exception as e:
        logger.warning("Failed to save cache for %s/%s@%s: %s", owner, repo, branch, e)

    return {
        "sources": sources,
        "branch": branch,
        "commit_sha": commit_sha,
        "commit_date": commit_date,
        "fetched_at": "",
        "cached": False,
        "scan_summary": scan_summary,
    }
