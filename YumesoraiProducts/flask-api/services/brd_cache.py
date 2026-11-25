"""Server-side disk cache for generated BRD documents."""
from __future__ import annotations

import json
import logging
import os
import threading
import time
from datetime import datetime, timezone

import requests

logger = logging.getLogger(__name__)

CACHE_DIR = os.path.join(os.path.dirname(__file__), "..", "data", "brd_cache")


def _cache_path(owner: str, repo: str, branch: str, program_id: str) -> str:
    """Build the cache file path for a given owner/repo/branch/program_id."""
    safe_name = f"{owner}__{repo}__{branch}__{program_id}.json"
    return os.path.join(CACHE_DIR, safe_name)


def get_cached_brd(
    owner: str, repo: str, branch: str, program_id: str
) -> dict | None:
    """Read and return the cached BRD JSON if it exists, else None."""
    path = _cache_path(owner, repo, branch, program_id)
    if not os.path.isfile(path):
        return None
    try:
        with open(path, "r", encoding="utf-8") as f:
            return json.load(f)
    except (json.JSONDecodeError, OSError) as e:
        logger.warning("Failed to read BRD cache file %s: %s", path, e)
        return None


def save_brd_cache(
    owner: str,
    repo: str,
    branch: str,
    program_id: str,
    commit_sha: str,
    file_path: str,
    brd_data: dict,
) -> None:
    """Write the BRD cache JSON file to disk."""
    os.makedirs(CACHE_DIR, exist_ok=True)
    path = _cache_path(owner, repo, branch, program_id)
    data = {
        "commit_sha": commit_sha,
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "file_path": file_path,
        "brd": brd_data,
    }
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False)
    logger.info(
        "Saved BRD cache for %s/%s@%s program=%s",
        owner, repo, branch, program_id,
    )


def delete_cached_brd(
    owner: str, repo: str, branch: str, program_id: str
) -> bool:
    """Delete the cached BRD file for a given program. Returns True if deleted."""
    path = _cache_path(owner, repo, branch, program_id)
    if os.path.isfile(path):
        try:
            os.remove(path)
            logger.info(
                "Deleted BRD cache for %s/%s@%s program=%s",
                owner, repo, branch, program_id,
            )
            return True
        except OSError as e:
            logger.warning("Failed to delete BRD cache file %s: %s", path, e)
            return False
    return False


# Freshness results per (owner, repo, branch, file, BRD commit) for a few minutes:
# opening a BRD checks freshness more than once, and GitHub allows 60 calls/hour.
_FRESHNESS_TTL_S = 300
_freshness_cache: dict[tuple, tuple[float, dict]] = {}
_freshness_lock = threading.Lock()


def _program_change_since(
    owner: str, repo: str, branch: str, file_path: str, brd_commit_sha: str
) -> dict:
    """Has ``file_path`` changed on ``branch`` since ``brd_commit_sha``?

    Asks GitHub for the latest commit that touched this file (one call). If it
    is the BRD's commit, or already contained in it (one compare call), the
    program is unchanged. Returns {"changed": bool, "sha", "date", "message"}
    for that latest commit. Raises on any GitHub error.
    """
    from services.github_files import _github_headers

    headers = _github_headers()
    api = f"https://api.github.com/repos/{owner}/{repo}"
    resp = requests.get(
        f"{api}/commits",
        params={"sha": branch, "path": file_path, "per_page": 1},
        headers=headers,
        timeout=15,
    )
    resp.raise_for_status()
    commits = resp.json()
    if not commits:
        raise LookupError(f"No commits found for {file_path} on {branch}")

    latest = commits[0]
    commit = latest.get("commit", {})
    info = {
        "sha": latest.get("sha", ""),
        "date": (commit.get("committer") or {}).get("date", ""),
        "message": (commit.get("message") or "").split("\n", 1)[0],
    }
    if info["sha"] == brd_commit_sha:
        return {**info, "changed": False}

    # Is the file's latest change already part of the BRD's commit?
    # compare/{file_commit}...{brd_commit}: "ahead"/"identical" means it is.
    cmp = requests.get(
        f"{api}/compare/{info['sha']}...{brd_commit_sha}", headers=headers, timeout=15
    )
    cmp.raise_for_status()
    status = cmp.json().get("status", "")
    return {**info, "changed": status not in ("ahead", "identical")}


def check_brd_freshness(
    owner: str, repo: str, branch: str, program_id: str, file_path: str = ""
) -> dict:
    """Check whether a cached BRD is out of date because **its program** changed.

    Only commits that touched this program's file count: a commit elsewhere in
    the repository does not make the BRD stale. If GitHub cannot be asked
    (offline, rate limit, unknown commit), the result is "unknown": no update
    is claimed, so no banner is shown for something that was not checked.

    Returns a dict with freshness info and timestamps; ``latest_commit_*``
    describe the latest commit that touched the program.
    """
    result = {
        "has_cached_brd": False,
        "is_fresh": False,
        "cached_commit_sha": "",
        "cached_generated_at": "",
        "latest_commit_sha": "",
        "latest_commit_date": "",
        "latest_commit_message": "",
        "updates_available": False,
        "freshness_unknown": False,
    }

    # Check if we have a cached BRD
    cached = get_cached_brd(owner, repo, branch, program_id)
    if not cached:
        return result

    result["has_cached_brd"] = True
    result["cached_commit_sha"] = cached.get("commit_sha", "")
    result["cached_generated_at"] = cached.get("generated_at", "")

    path = file_path or cached.get("file_path", "")
    brd_commit = result["cached_commit_sha"]
    if not path or not brd_commit or brd_commit == "unknown":
        result["freshness_unknown"] = True
        return result

    key = (owner, repo, branch, path, brd_commit)
    now = time.monotonic()
    with _freshness_lock:
        hit = _freshness_cache.get(key)
    if hit and now - hit[0] < _FRESHNESS_TTL_S:
        change = hit[1]
    else:
        try:
            change = _program_change_since(owner, repo, branch, path, brd_commit)
        except Exception as e:
            logger.warning(
                "Could not check BRD freshness for %s/%s@%s %s: %s",
                owner, repo, branch, path, e,
            )
            result["freshness_unknown"] = True
            return result
        with _freshness_lock:
            _freshness_cache[key] = (now, change)

    result["latest_commit_sha"] = change["sha"]
    result["latest_commit_date"] = change["date"]
    result["latest_commit_message"] = change["message"]
    result["is_fresh"] = not change["changed"]
    result["updates_available"] = change["changed"]
    return result
