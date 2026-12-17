"""Server-side disk cache for fetched GitHub source files."""
from __future__ import annotations

import contextlib
import gzip
import json
import logging
import os
import tempfile
import time
from datetime import datetime, timezone

try:
    import fcntl  # Linux (the deployed server)
except ImportError:  # pragma: no cover - Windows development
    fcntl = None
    import msvcrt

logger = logging.getLogger(__name__)

CACHE_DIR = os.path.join(os.path.dirname(__file__), "..", "data", "source_cache")

# Bump when the set of scanned files changes (e.g. new file types), so caches
# written by an older scanner are refetched instead of served forever.
SCAN_VERSION = 2


# How long a request waits for another process's download of the same repo
# (kept under gunicorn's 300 s worker timeout).
DOWNLOAD_LOCK_WAIT_SEC = 240


class DownloadLockTimeout(Exception):
    pass


@contextlib.contextmanager
def download_lock(owner: str, repo: str, branch: str, wait_sec: float = DOWNLOAD_LOCK_WAIT_SEC):
    """One download per repo/branch at a time, across all server processes.

    Uses an OS file lock, so a killed worker releases it. Yields True if the
    caller had to wait for another download (the cache may now be fresh).
    """
    os.makedirs(CACHE_DIR, exist_ok=True)
    f = open(_cache_path(owner, repo, branch) + ".lock", "a+")
    deadline = time.monotonic() + wait_sec
    waited = False
    try:
        while True:
            try:
                if fcntl:
                    fcntl.flock(f.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
                else:
                    f.seek(0)
                    msvcrt.locking(f.fileno(), msvcrt.LK_NBLCK, 1)
                break
            except OSError:
                if time.monotonic() >= deadline:
                    raise DownloadLockTimeout(f"{owner}/{repo}@{branch} is still downloading")
                waited = True
                time.sleep(0.25)
        try:
            yield waited
        finally:
            if fcntl:
                fcntl.flock(f.fileno(), fcntl.LOCK_UN)
            else:
                f.seek(0)
                msvcrt.locking(f.fileno(), msvcrt.LK_UNLCK, 1)
    finally:
        f.close()


def _write_atomic(path: str, write) -> None:
    """Write via a temp file in the same folder, then rename: readers never see a partial file.

    ``write`` receives the temp file's path.
    """
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path), prefix=".tmp-")
    os.close(fd)
    try:
        os.chmod(tmp, 0o644)  # mkstemp creates 0600; keep the permissions a plain open() gave
        write(tmp)
        os.replace(tmp, path)
    except BaseException:
        with contextlib.suppress(OSError):
            os.remove(tmp)
        raise


def _cache_path(owner: str, repo: str, branch: str) -> str:
    """Build the cache file path for a given owner/repo/branch."""
    safe_name = f"{owner}__{repo}__{branch}.json"
    return os.path.join(CACHE_DIR, safe_name)


def get_cached_sources(owner: str, repo: str, branch: str) -> dict | None:
    """Read and return the cached JSON if it exists, else None."""
    path = _cache_path(owner, repo, branch)
    if not os.path.isfile(path):
        return None
    try:
        with open(path, "r", encoding="utf-8") as f:
            data = json.load(f)
    except (json.JSONDecodeError, OSError) as e:
        logger.warning("Failed to read cache file %s: %s", path, e)
        return None
    if data.get("scan_version") != SCAN_VERSION:
        logger.info("Ignoring source cache %s from an older scanner version", path)
        return None
    return data


def get_cache_metadata(owner: str, repo: str, branch: str) -> dict | None:
    """Check if cache exists and return metadata without loading full sources.

    Returns a small dict with commit_sha, commit_date, fetched_at,
    and file_count — or None if no cache file exists.
    """
    path = _cache_path(owner, repo, branch)
    if not os.path.isfile(path):
        return None
    try:
        with open(path, "r", encoding="utf-8") as f:
            data = json.load(f)
        if data.get("scan_version") != SCAN_VERSION:
            return None
        return {
            "commit_sha": data.get("commit_sha", ""),
            "commit_date": data.get("commit_date", ""),
            "fetched_at": data.get("fetched_at", ""),
            "file_count": len(data.get("sources", [])),
        }
    except (json.JSONDecodeError, OSError) as e:
        logger.warning("Failed to read cache metadata %s: %s", path, e)
        return None


def _meta_path(owner: str, repo: str, branch: str) -> str:
    return _cache_path(owner, repo, branch)[: -len(".json")] + ".meta.json"


def response_gz_path(owner: str, repo: str, branch: str) -> str:
    """Pre-gzipped /api/sources response for this cache (served without parsing)."""
    return _cache_path(owner, repo, branch)[: -len(".json")] + ".response.json.gz"


def _write_json_with_sources(f, head: dict, sources_json: str) -> None:
    """Write ``head`` as a JSON object with a pre-serialised "sources" list appended."""
    f.write(json.dumps(head, ensure_ascii=False)[:-1])
    f.write(', "sources": ')
    f.write(sources_json)
    f.write("}")


def _write_response_files(owner: str, repo: str, branch: str, meta: dict, sources_json: str) -> None:
    """Write the pre-gzipped cached response, then the small metadata file (last, so it never
    describes a response file that is not there)."""
    response_head = {
        "branch": branch,
        "cached": True,
        "commit_date": meta["commit_date"],
        "commit_sha": meta["commit_sha"],
        "fetched_at": meta["fetched_at"],
        "file_count": meta["file_count"],
        "scan_summary": meta.get("scan_summary"),
    }

    def write_gz(tmp: str) -> None:
        # Level 1: written once per download and read over the local link to Next; speed over size.
        with gzip.open(tmp, "wt", encoding="utf-8", compresslevel=1) as f:
            _write_json_with_sources(f, response_head, sources_json)

    _write_atomic(response_gz_path(owner, repo, branch), write_gz)

    def write_meta(tmp: str) -> None:
        with open(tmp, "w", encoding="utf-8") as f:
            json.dump(meta, f, ensure_ascii=False)

    _write_atomic(_meta_path(owner, repo, branch), write_meta)


def get_cache_meta_fast(owner: str, repo: str, branch: str) -> dict | None:
    """Metadata of a cache saved with its pre-gzipped response, read without loading the sources.

    Returns None for a cache saved before response files existed (or if they are missing).
    """
    meta_path = _meta_path(owner, repo, branch)
    if not (os.path.isfile(meta_path) and os.path.isfile(response_gz_path(owner, repo, branch))):
        return None
    try:
        with open(meta_path, "r", encoding="utf-8") as f:
            meta = json.load(f)
    except (json.JSONDecodeError, OSError) as e:
        logger.warning("Failed to read cache metadata %s: %s", meta_path, e)
        return None
    if meta.get("scan_version") != SCAN_VERSION:
        return None
    return meta


def add_response_files(owner: str, repo: str, branch: str, cached: dict) -> None:
    """Give a cache saved before response files existed its metadata and pre-gzipped response."""
    sources = cached.get("sources", [])
    meta = {
        "scan_version": cached.get("scan_version"),
        "commit_sha": cached.get("commit_sha", ""),
        "commit_date": cached.get("commit_date", ""),
        "fetched_at": cached.get("fetched_at", ""),
        "file_count": len(sources),
        "scan_summary": cached.get("scan_summary"),
    }
    _write_response_files(owner, repo, branch, meta, json.dumps(sources, ensure_ascii=False))


def save_sources_cache(
    owner: str,
    repo: str,
    branch: str,
    commit_sha: str,
    sources: list[dict],
    commit_date: str = "",
    scan_summary: dict | None = None,
) -> None:
    """Write the sources cache JSON file to disk, plus its metadata and pre-gzipped response."""
    os.makedirs(CACHE_DIR, exist_ok=True)
    path = _cache_path(owner, repo, branch)
    meta = {
        "scan_version": SCAN_VERSION,
        "commit_sha": commit_sha,
        "commit_date": commit_date,
        "fetched_at": datetime.now(timezone.utc).isoformat(),
        "file_count": len(sources),
        "scan_summary": scan_summary,
    }
    sources_json = json.dumps(sources, ensure_ascii=False)  # serialised once for both files

    def write(tmp: str) -> None:
        with open(tmp, "w", encoding="utf-8") as f:
            _write_json_with_sources(
                f,
                {
                    "scan_version": SCAN_VERSION,
                    "commit_sha": commit_sha,
                    "commit_date": commit_date,
                    "fetched_at": meta["fetched_at"],
                    "scan_summary": scan_summary,
                },
                sources_json,
            )

    _write_atomic(path, write)
    _write_response_files(owner, repo, branch, meta, sources_json)
    logger.info(
        "Saved source cache for %s/%s@%s (%d files)",
        owner, repo, branch, len(sources),
    )


def is_cache_fresh(
    cached_sha: str,
    cached_commit_date: str,
    owner: str,
    repo: str,
    branch: str,
) -> bool:
    """Check if the cache matches the latest commit on the branch.

    Compares both the commit SHA and the commit timestamp.  If the
    cached commit date equals the latest commit date on the branch
    (and the SHAs match), the cache is fresh and no re-fetch is needed.
    """
    from services.github_files import get_latest_commit_info

    try:
        latest = get_latest_commit_info(owner, repo, branch)
    except Exception as e:
        logger.warning(
            "Could not verify cache freshness for %s/%s@%s: %s",
            owner, repo, branch, e,
        )
        # If we can't reach GitHub, treat cache as stale
        return False

    latest_sha = latest["sha"]
    latest_date = latest["date"]

    # Primary: SHA match guarantees identical commit
    if latest_sha == cached_sha:
        return True

    # Fallback: timestamp match (covers edge cases like shallow clones
    # where the SHA might differ but the commit content is the same)
    if cached_commit_date and latest_date and cached_commit_date == latest_date:
        logger.info(
            "Cache SHA mismatch but commit dates match for %s/%s@%s "
            "(cached=%s, latest=%s, date=%s) — treating as fresh",
            owner, repo, branch, cached_sha[:8], latest_sha[:8], latest_date,
        )
        return True

    return False
