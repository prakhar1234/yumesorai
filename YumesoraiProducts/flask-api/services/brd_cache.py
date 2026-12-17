"""Server-side disk cache for generated BRD documents.

BRDs are cached by **what was analysed**: repository, full file path and a
fingerprint of the exact code. Edited code therefore gets its own entry and
can never be stored or served as the GitHub version; same-named programs in
different folders never share an entry; and no request value (branch,
program name) ends up in a file name.
"""
from __future__ import annotations

import hashlib
import json
import logging
import os
import re
import threading
import time
from datetime import datetime, timezone

import requests

logger = logging.getLogger(__name__)

CACHE_DIR = os.path.join(os.path.dirname(__file__), "..", "data", "brd_cache")


_SAFE_PART = re.compile(r"^[A-Za-z0-9._-]+$")


def _safe(*parts: str) -> bool:
    """True when every part is safe inside a file name (no '/', '\\', '..')."""
    return all(p and _SAFE_PART.match(p) and p not in (".", "..") for p in parts)


def _cache_path(owner: str, repo: str, branch: str, program_id: str) -> str | None:
    """File name of a BRD cached before content keys (one per program name).

    Read-only now. None when a part could point outside the cache folder.
    """
    if not _safe(owner, repo, branch, program_id):
        return None
    return os.path.join(CACHE_DIR, f"{owner}__{repo}__{branch}__{program_id}.json")


def _read_json(path: str | None) -> dict | None:
    if not path or not os.path.isfile(path):
        return None
    try:
        with open(path, "r", encoding="utf-8") as f:
            return json.load(f)
    except (json.JSONDecodeError, OSError) as e:
        logger.warning("Failed to read BRD cache file %s: %s", path, e)
        return None


def _write_json(path: str, data: dict) -> None:
    """Write atomically, so a crash never leaves a half-written cache file."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = f"{path}.{os.getpid()}.{threading.get_ident()}.tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False)
    os.replace(tmp, path)


def get_cached_brd(
    owner: str, repo: str, branch: str, program_id: str
) -> dict | None:
    """Read a BRD cached before content keys (by program name), or None."""
    return _read_json(_cache_path(owner, repo, branch, program_id))


# --------------------------------------------------------------- content keys

CONTENT_DIR = os.path.join(CACHE_DIR, "by_content")


def _content_hash(content: str) -> str:
    return hashlib.sha256(content.encode("utf-8")).hexdigest()


def _content_path(owner: str, repo: str, file_path: str, content: str) -> str:
    """Cache file for exactly this code of this file in this repository."""
    key = hashlib.sha256(
        f"{owner}/{repo}/{file_path}\n{_content_hash(content)}".encode("utf-8")
    ).hexdigest()
    return os.path.join(CONTENT_DIR, f"{key}.json")


_sources_memo: dict[str, tuple[float, dict, str]] = {}
_sources_lock = threading.Lock()


def github_version(owner: str, repo: str, branch: str) -> tuple[dict, str] | None:
    """({path: content}, commit) of the repository as last fetched from GitHub.

    Read from the source cache written on connect, kept in memory until that
    file changes. None when unknown.
    """
    from services import source_cache

    if not _safe(owner, repo, branch):
        return None
    path = source_cache._cache_path(owner, repo, branch)
    try:
        mtime = os.path.getmtime(path)
    except OSError:
        return None
    with _sources_lock:
        hit = _sources_memo.get(path)
    if hit and hit[0] == mtime:
        return hit[1], hit[2]
    data = source_cache.get_cached_sources(owner, repo, branch)
    if not data:
        return None
    files = {s["path"]: s.get("content", "") for s in data.get("sources", []) if s.get("path")}
    commit = data.get("commit_sha", "")
    with _sources_lock:
        _sources_memo[path] = (mtime, files, commit)
    return files, commit


def _legacy_program_id(file_path: str) -> str:
    # Same rule the BRD routes used for the old cache names
    name = file_path.split("/")[-1]
    return name.replace(".cbl", "").replace(".CBL", "")


def find_cached_brd(
    owner: str, repo: str, branch: str, file_path: str, content: str | None = None
) -> dict | None:
    """The cached BRD for exactly ``content`` of ``file_path``, or None.

    ``content`` None means GitHub's version (from the source cache). A BRD
    cached before content keys is used only for GitHub's own code at the commit
    it was generated for; it is then copied to its content key (no AI call).
    """
    gh = github_version(owner, repo, branch)
    if content is None:
        if not gh or file_path not in gh[0]:
            return None
        content = gh[0][file_path]

    entry = _read_json(_content_path(owner, repo, file_path, content))
    if entry:
        return entry

    if not gh or gh[0].get(file_path) != content:
        return None
    legacy = get_cached_brd(owner, repo, branch, _legacy_program_id(file_path))
    if not legacy or legacy.get("file_path") != file_path or legacy.get("commit_sha") != gh[1]:
        return None
    entry = {**legacy, "from_edits": False, "content_sha256": _content_hash(content)}
    try:
        _write_json(_content_path(owner, repo, file_path, content), entry)
    except OSError as e:
        logger.warning("Could not copy legacy BRD cache for %s: %s", file_path, e)
    return entry


def save_brd(
    owner: str,
    repo: str,
    branch: str,
    file_path: str,
    content: str,
    brd_data: dict,
    commit_sha: str,
    from_edits: bool,
) -> dict:
    """Cache a BRD under the exact code it was generated from. Returns the entry.

    ``commit_sha`` is only recorded for GitHub's code (it drives the freshness
    check); a BRD of edited code has none.
    """
    entry = {
        "commit_sha": "" if from_edits else commit_sha,
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "file_path": file_path,
        "branch": branch,
        "content_sha256": _content_hash(content),
        "from_edits": from_edits,
        "brd": brd_data,
    }
    _write_json(_content_path(owner, repo, file_path, content), entry)
    logger.info(
        "Saved BRD cache for %s/%s %s (%s)",
        owner, repo, file_path, "edited code" if from_edits else f"commit {commit_sha[:8]}",
    )
    return entry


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
    owner: str, repo: str, branch: str, program_id: str, file_path: str = "",
    program_content: str | None = None, check_github: bool = True,
) -> dict:
    """Check whether a cached BRD is out of date because **its program** changed.

    Only commits that touched this program's file count: a commit elsewhere in
    the repository does not make the BRD stale. If GitHub cannot be asked
    (offline, rate limit, unknown commit), the result is "unknown": no update
    is claimed, so no banner is shown for something that was not checked.

    With ``check_github=False`` only the cache is read (no GitHub call): enough
    to know whether a cached BRD exists and when it was generated.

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

    # The cached BRD for the code being viewed (GitHub's version if not sent)
    if file_path:
        cached = find_cached_brd(owner, repo, branch, file_path, program_content)
    else:
        cached = get_cached_brd(owner, repo, branch, program_id)
    if not cached:
        return result

    result["has_cached_brd"] = True
    result["cached_commit_sha"] = cached.get("commit_sha", "")
    result["cached_generated_at"] = cached.get("generated_at", "")
    if not check_github:
        result["freshness_unknown"] = True  # not checked
        return result

    path = file_path or cached.get("file_path", "")
    brd_commit = result["cached_commit_sha"]
    # A BRD of edited code is not compared with GitHub
    if cached.get("from_edits") or not path or not brd_commit or brd_commit == "unknown":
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
