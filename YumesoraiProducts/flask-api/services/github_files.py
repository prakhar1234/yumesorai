"""Service for listing and fetching files from a GitHub repository."""
from __future__ import annotations

import base64
import logging
import os
import tarfile
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import PurePosixPath
from urllib.parse import quote, urlparse

import requests

# Module-level logger for general info messages
logger = logging.getLogger(__name__)

# Dedicated logger whose WARNING+ output is written to data/logs/github_fetch.log
gh_logger = logging.getLogger("github_fetch")

# Extensions we care about and their corresponding node types.
# Where an existing type fits, it is reused so the static parsers do real work:
# DCLGEN members are copybooks, JCL procedures are parsed like jobs, and DDL
# defines DB2 tables. The remaining mainframe artifacts get their own types.
COBOL_EXTENSIONS: dict[str, str] = {
    ".cbl": "program",
    ".cob": "program",
    ".cpy": "copybook",
    ".dcl": "copybook",     # DB2 DCLGEN (EXEC SQL INCLUDE)
    ".jcl": "job",
    ".prc": "job",          # JCL procedure
    ".proc": "job",         # JCL procedure
    ".bms": "screen",
    ".ddl": "table",        # DB2 table / index DDL
    ".ctl": "control",      # utility / DB2 control cards
    ".csd": "cics",         # CICS resource definitions
    ".dbd": "ims",          # IMS database definition
    ".psb": "ims",          # IMS program specification block
    ".asm": "assembler",    # assembler source
    ".mac": "macro",        # assembler macro
}

# Reasons reported for repository files that are intentionally not scanned.
_EXCLUDED_BY_EXT: dict[str, str] = {
    **{e: "Data file" for e in (".ps", ".dat", ".txt", ".csv", ".init", ".vsam", ".ebcdic")},
    **{e: "Documentation" for e in (".md", ".rst", ".pdf", ".doc", ".docx", ".html", ".htm")},
    **{e: "Image / diagram" for e in (".png", ".jpg", ".jpeg", ".gif", ".svg", ".bmp", ".drawio", ".vsdx")},
    **{e: "Script / tooling" for e in (".sh", ".bat", ".cmd", ".ps1", ".py", ".awk", ".template", ".yml", ".yaml", ".json", ".xml")},
    **{e: "Archive / binary" for e in (".zip", ".tar", ".gz", ".tgz", ".jar", ".war", ".exe", ".dll", ".so")},
    **{e: "Batch scheduler definition" for e in (".ca7", ".controlm")},
}
_REPO_META_NAMES = {"LICENSE", "NOTICE", ".GITIGNORE", ".GITATTRIBUTES", ".GITKEEP", "README", "LINKS", "CODEOWNERS"}


def classify_excluded_file(path: str, size: int | None) -> str:
    """Return a human-readable reason why a repository file is not scanned."""
    p = PurePosixPath(path)
    if p.name.upper() in _REPO_META_NAMES:
        return "Repository metadata"
    if size == 0:
        return "Empty file"
    reason = _EXCLUDED_BY_EXT.get(p.suffix.lower())
    if reason:
        return reason
    return "Unsupported file type"

# Name suffixes for extensionless files (common in AS/400 and mainframe repos)
_EXTENSIONLESS_SUFFIXES: dict[str, str] = {
    "-COB": "program",
    "-COBOL": "program",
    "-PGM": "program",
    "-MAINPROG": "program",
    "-SUBPROG": "program",
    "-MAP": "screen",
    "-DSPF": "screen",
    "-DCLGEN": "copybook",
    "-FORMAT": "screen",
}

# Directory names that indicate COBOL content (for extensionless files)
_COBOL_DIRS = {"COB-PROG", "CICS", "COBOL", "CBL", "JCL", "BMS"}


def _classify_extensionless(path: str) -> str | None:
    """Classify an extensionless file by name suffix or parent directory.

    Returns a node type string ("program", "copybook", "screen", "job")
    or None if the file doesn't look like COBOL.
    """
    p = PurePosixPath(path)
    name = p.name.upper()

    # Skip obvious non-source files
    if name in ("README", "LINKS", "LICENSE", ".GITIGNORE"):
        return None

    # Check name suffix patterns
    for suffix, node_type in _EXTENSIONLESS_SUFFIXES.items():
        if name.endswith(suffix):
            return node_type

    # Check if the file sits under a COBOL-related directory
    dir_parts = {part.upper() for part in p.parts[:-1]}
    if dir_parts & _COBOL_DIRS:
        # Files inside COBOL directories default to "program"
        return "program"

    return None

# Maximum total source size to send to the LLM (characters).
# Keeps the prompt within reasonable token limits.
MAX_SOURCE_CHARS = 300_000

# One-archive download guards. Past either limit the archive is abandoned and
# the per-file download is used instead (it only fetches the COBOL files).
ARCHIVE_MAX_BYTES = int(os.environ.get("SOURCE_ARCHIVE_MAX_MB", "400")) * 1024 * 1024  # compressed, as downloaded
ARCHIVE_MAX_KEPT_BYTES = int(os.environ.get("SOURCE_ARCHIVE_MAX_KEPT_MB", "1024")) * 1024 * 1024  # accepted files, unpacked

# .gitattributes settings that make an archive's file content differ from the
# raw file (git archive applies them; raw.githubusercontent.com does not).
_CONTENT_CHANGING_ATTRS = ("eol=crlf", "ident", "export-subst", "working-tree-encoding=")


class _ArchiveTooLarge(Exception):
    pass


class _CountingReader:
    """File-like wrapper that enforces ARCHIVE_MAX_BYTES on a streamed body."""

    def __init__(self, raw):
        self._raw = raw
        self.bytes_read = 0

    def read(self, n=-1):
        chunk = self._raw.read(n)
        self.bytes_read += len(chunk)
        if self.bytes_read > ARCHIVE_MAX_BYTES:
            raise _ArchiveTooLarge(f"archive larger than {ARCHIVE_MAX_BYTES // (1024 * 1024)} MB")
        return chunk


def _attrs_change_content(text: str) -> bool:
    for line in text.splitlines():
        parts = line.split()
        if not parts or parts[0].startswith("#"):
            continue
        for attr in parts[1:]:
            if attr.startswith(_CONTENT_CHANGING_ATTRS) or (attr.startswith("filter=") and attr != "filter=lfs"):
                return True
    return False


def _download_archive_files(owner: str, repo: str, commit_sha: str, wanted: set[str]) -> dict[str, str]:
    """Download the repository tarball for one commit and return {path: text} for the wanted paths.

    The archive is streamed and read in memory (never extracted to disk). Its top
    folder ("owner-repo-sha/") is stripped so paths match the Git Trees listing.
    Raises on any problem; the caller then falls back to the per-file download.
    """
    url = f"https://api.github.com/repos/{owner}/{repo}/tarball/{commit_sha}"
    t0 = time.monotonic()
    found: dict[str, str] = {}
    kept = 0
    with requests.get(url, headers=_github_headers(), stream=True, timeout=(15, 60)) as resp:
        resp.raise_for_status()
        if int(resp.headers.get("Content-Length") or 0) > ARCHIVE_MAX_BYTES:
            raise _ArchiveTooLarge(f"archive is {resp.headers['Content-Length']} bytes")
        reader = _CountingReader(resp.raw)
        with tarfile.open(fileobj=reader, mode="r|*", encoding="utf-8") as tar:
            for member in tar:
                if not member.isfile():
                    continue  # directories, symlinks, submodules: per-file download handles any we need
                rel = member.name.split("/", 1)[1] if "/" in member.name else ""
                is_attrs = PurePosixPath(rel).name == ".gitattributes"
                if rel not in wanted and not is_attrs:
                    continue
                data = tar.extractfile(member).read()
                if is_attrs:
                    if _attrs_change_content(data.decode("utf-8", errors="replace")):
                        raise ValueError(f"{rel} sets attributes that change file content in archives")
                    if rel not in wanted:
                        continue
                kept += len(data)
                if kept > ARCHIVE_MAX_KEPT_BYTES:
                    raise _ArchiveTooLarge(f"accepted files exceed {ARCHIVE_MAX_KEPT_BYTES // (1024 * 1024)} MB")
                # Same decoding as the raw download (served as text/plain; charset=utf-8)
                found[rel] = data.decode("utf-8", errors="replace")
    logger.info(
        "Archive download %s/%s@%s: %d of %d files, %.1f MB compressed, %.1f s",
        owner, repo, commit_sha[:12], len(found), len(wanted), reader.bytes_read / 1e6, time.monotonic() - t0,
    )
    return found


def _parse_github_url(repo_url: str) -> tuple[str, str, str | None]:
    """Extract (owner, repo, branch_or_none) from a GitHub URL.

    Accepts formats like:
        https://github.com/owner/repo
        https://github.com/owner/repo.git
        github.com/owner/repo/tree/main/...
        github.com/owner/repo/tree/feature-branch
    """
    url = repo_url.strip().rstrip("/")
    if url.endswith(".git"):
        url = url[:-4]
    parsed = urlparse(url if url.startswith("http") else f"https://{url}")
    parts = [p for p in parsed.path.strip("/").split("/") if p]
    if len(parts) < 2:
        gh_logger.error("URL parse failed | url=%s", repo_url)
        raise ValueError(f"Cannot parse owner/repo from URL: {repo_url}")

    branch = None
    if len(parts) >= 4 and parts[2] == "tree":
        branch = parts[3]

    return parts[0], parts[1], branch


def _github_headers() -> dict[str, str]:
    """Return common GitHub API headers, including auth token if set."""
    headers = {"Accept": "application/vnd.github.v3+json"}
    token = os.environ.get("GITHUB_TOKEN")
    if token:
        headers["Authorization"] = f"token {token}"
    return headers


def list_branches(owner: str, repo: str) -> list[dict]:
    """List branches for a GitHub repository.

    Returns a list of dicts with branch name and whether it's the default branch.
    """
    headers = _github_headers()
    branches: list[dict] = []
    page = 1

    # First, get the default branch name from the repo metadata
    repo_url = f"https://api.github.com/repos/{owner}/{repo}"
    default_branch = "main"
    try:
        resp = requests.get(repo_url, headers=headers, timeout=15)
        resp.raise_for_status()
        default_branch = resp.json().get("default_branch", "main")
    except Exception as e:
        gh_logger.warning(
            "Could not fetch default branch for %s/%s: %s", owner, repo, e
        )

    # Paginate through branches (GitHub returns 30 per page by default)
    while True:
        api_url = (
            f"https://api.github.com/repos/{owner}/{repo}/branches"
            f"?per_page=100&page={page}"
        )
        try:
            resp = requests.get(api_url, headers=headers, timeout=15)
            resp.raise_for_status()
        except requests.HTTPError as e:
            status = e.response.status_code if e.response is not None else "N/A"
            gh_logger.error(
                "Branch list failed | repo=%s/%s | status=%s",
                owner, repo, status,
            )
            raise
        except (requests.ConnectionError, requests.Timeout) as e:
            gh_logger.error(
                "Branch list error | repo=%s/%s | error=%s",
                owner, repo, e,
            )
            raise

        data = resp.json()
        if not data:
            break

        for b in data:
            branches.append({
                "name": b["name"],
                "default": b["name"] == default_branch,
            })

        # Stop if fewer than a full page (no more pages)
        if len(data) < 100:
            break
        page += 1

    # Sort: default branch first, then alphabetically
    branches.sort(key=lambda b: (not b["default"], b["name"]))
    return branches


def get_latest_commit_sha(owner: str, repo: str, branch: str = "main") -> str:
    """Get the latest commit SHA for a branch.

    Uses the GitHub Commits API to fetch the latest commit on the given branch.
    """
    headers = _github_headers()
    api_url = f"https://api.github.com/repos/{owner}/{repo}/commits/{branch}"

    try:
        resp = requests.get(api_url, headers=headers, timeout=15)
        resp.raise_for_status()
    except requests.HTTPError as e:
        status = e.response.status_code if e.response is not None else "N/A"
        gh_logger.error(
            "Commit SHA fetch failed | repo=%s/%s | branch=%s | status=%s",
            owner, repo, branch, status,
        )
        raise
    except (requests.ConnectionError, requests.Timeout) as e:
        gh_logger.error(
            "Commit SHA fetch error | repo=%s/%s | branch=%s | error=%s",
            owner, repo, branch, e,
        )
        raise

    return resp.json()["sha"]


def get_latest_commit_info(owner: str, repo: str, branch: str = "main") -> dict:
    """Get latest commit SHA, timestamp, and message for a branch.

    Uses the same GitHub Commits API as get_latest_commit_sha but returns
    richer metadata for freshness display.

    Returns:
        {"sha": str, "date": ISO string, "message": str}
    """
    headers = _github_headers()
    api_url = f"https://api.github.com/repos/{owner}/{repo}/commits/{branch}"

    try:
        resp = requests.get(api_url, headers=headers, timeout=15)
        resp.raise_for_status()
    except requests.HTTPError as e:
        status = e.response.status_code if e.response is not None else "N/A"
        gh_logger.error(
            "Commit info fetch failed | repo=%s/%s | branch=%s | status=%s",
            owner, repo, branch, status,
        )
        raise
    except (requests.ConnectionError, requests.Timeout) as e:
        gh_logger.error(
            "Commit info fetch error | repo=%s/%s | branch=%s | error=%s",
            owner, repo, branch, e,
        )
        raise

    data = resp.json()
    commit = data.get("commit", {})
    return {
        "sha": data["sha"],
        "date": commit.get("committer", {}).get("date", ""),
        "message": commit.get("message", ""),
    }


def list_repo_files(repo_url: str, branch: str = "HEAD") -> dict:
    """List COBOL-relevant files in a GitHub repository.

    Uses the Git Trees API with recursive=1 to get the full file tree,
    then filters to known COBOL extensions.

    Returns:
        {
            "files": [{"path": "src/ACCT0010.cbl", "name": "ACCT0010", "ext": ".cbl", "type": "program"}, ...],
            "total_files": N
        }
    """
    owner, repo, _url_branch = _parse_github_url(repo_url)
    headers = _github_headers()

    api_url = f"https://api.github.com/repos/{owner}/{repo}/git/trees/{branch}?recursive=1"
    try:
        resp = requests.get(api_url, headers=headers, timeout=30)
        resp.raise_for_status()
    except requests.ConnectionError as e:
        gh_logger.error(
            "Connection failed | repo=%s/%s | error=%s",
            owner, repo, e,
        )
        raise
    except requests.Timeout as e:
        gh_logger.error(
            "Request timed out | repo=%s/%s | url=%s | timeout=30s",
            owner, repo, api_url,
        )
        raise
    except requests.HTTPError as e:
        status = e.response.status_code if e.response is not None else "N/A"
        body = ""
        if e.response is not None:
            try:
                body = e.response.json().get("message", "")
            except Exception:
                body = e.response.text[:200]
        gh_logger.error(
            "GitHub API error | repo=%s/%s | status=%s | message=%s | url=%s",
            owner, repo, status, body, api_url,
        )
        raise

    tree_json = resp.json()
    tree = tree_json.get("tree", [])

    files = []
    excluded = []
    repo_total_files = 0
    for item in tree:
        if item.get("type") != "blob":
            continue
        repo_total_files += 1
        path = item["path"]
        p = PurePosixPath(path)
        ext = p.suffix.lower()

        if ext in COBOL_EXTENSIONS:
            name = p.stem.upper()
            files.append({
                "path": path,
                "name": name,
                "ext": ext,
                "type": COBOL_EXTENSIONS[ext],
            })
            continue
        if not ext:
            # Extensionless file — try to classify by name or directory
            node_type = _classify_extensionless(path)
            if node_type is not None:
                name = p.name.upper()
                files.append({
                    "path": path,
                    "name": name,
                    "ext": "",
                    "type": node_type,
                })
                continue
        excluded.append({"path": path, "reason": classify_excluded_file(path, item.get("size"))})

    return {
        "files": files,
        "total_files": len(files),
        # Every other file in the repository, with the reason it is not scanned.
        "excluded": excluded,
        "repo_total_files": repo_total_files,
        "tree_truncated": bool(tree_json.get("truncated", False)),
    }


_DOWNLOAD_WORKERS = 8
_thread_local = threading.local()


def _session() -> requests.Session:
    """One keep-alive session per worker thread (Session is not thread-safe)."""
    sess = getattr(_thread_local, "session", None)
    if sess is None:
        sess = requests.Session()
        _thread_local.session = sess
    return sess


def _download_file(owner: str, repo: str, branch: str, f: dict, raw_headers: dict) -> str | None:
    """Download one file's raw text. Returns None (and logs) on failure."""
    # raw.githubusercontent.com serves plain text, no base64 decoding needed
    encoded_path = quote(f["path"], safe="/")
    raw_url = f"https://raw.githubusercontent.com/{owner}/{repo}/{branch}/{encoded_path}"
    try:
        resp = _session().get(raw_url, headers=raw_headers, timeout=15)
        resp.raise_for_status()
        return resp.text
    except requests.HTTPError as e:
        status = e.response.status_code if e.response is not None else "N/A"
        gh_logger.error(
            "File download failed | repo=%s/%s | file=%s | status=%s | error=%s",
            owner, repo, f["path"], status, e,
        )
    except requests.Timeout:
        gh_logger.error(
            "File download timed out | repo=%s/%s | file=%s | timeout=15s",
            owner, repo, f["path"],
        )
    except requests.ConnectionError as e:
        gh_logger.error(
            "Connection lost during download | repo=%s/%s | file=%s | error=%s",
            owner, repo, f["path"], e,
        )
    except Exception as e:
        gh_logger.error(
            "Unexpected error downloading file | repo=%s/%s | file=%s | type=%s | error=%s",
            owner, repo, f["path"], type(e).__name__, e,
        )
    return None


def fetch_repo_sources_with_manifest(
    repo_url: str,
    branch: str = "HEAD",
    max_chars: int | None = MAX_SOURCE_CHARS,
    commit_sha: str | None = None,
) -> tuple[list[dict], dict]:
    """Download COBOL source files and return them with the repository manifest.

    Same as :func:`fetch_repo_sources`, but also returns the output of
    :func:`list_repo_files` (scanned + excluded files, repository total) plus
    ``failed_files`` (paths that could not be downloaded), so callers can
    report exactly which repository files were and were not scanned.

    A full download (max_chars=None) takes the content from one tarball of
    the branch's commit (``commit_sha`` if the caller already resolved it);
    any file the archive lacks, or any archive error, falls back to the
    per-file raw download, run in parallel. With a limit, files are
    downloaded sequentially until the limit is reached (unchanged).
    """
    owner, repo, _url_branch = _parse_github_url(repo_url)

    # 1. Get the file listing (list_repo_files already logs failures)
    file_info = list_repo_files(repo_url, branch=branch)
    files = file_info["files"]
    file_info["failed_files"] = []
    if not files:
        logger.info("No COBOL files found in %s/%s", owner, repo)
        return [], file_info

    logger.info("Downloading %d source files from %s/%s@%s", len(files), owner, repo, branch)

    # 2a. Full download: one archive of the resolved commit instead of one request per file
    archive: dict[str, str] = {}
    if max_chars is None:
        try:
            sha = commit_sha if commit_sha and commit_sha != "unknown" else get_latest_commit_sha(owner, repo, branch)
            archive = _download_archive_files(owner, repo, sha, {f["path"] for f in files})
        except Exception as e:
            archive = {}
            gh_logger.warning(
                "Archive download failed, using per-file download | repo=%s/%s | branch=%s | type=%s | error=%s",
                owner, repo, branch, type(e).__name__, e,
            )

    # 2b. Download the rest via raw.githubusercontent.com
    #    This avoids the GitHub API rate limit entirely (no auth needed,
    #    no per-file API call).  Auth header is still sent for private repos.
    raw_headers = {}
    token = os.environ.get("GITHUB_TOKEN")
    if token:
        raw_headers["Authorization"] = f"token {token}"

    sources: list[dict] = []
    failed_files: list[str] = []
    total_chars = 0

    def _record(f: dict, raw: str | None) -> None:
        nonlocal total_chars
        if raw is None:
            failed_files.append(f["path"])
            return
        total_chars += len(raw)
        sources.append({
            "path": f["path"],
            "name": f["name"],
            "ext": f["ext"],
            "type": f["type"],
            "content": raw,
        })

    if max_chars is None:
        # No size limit: files missing from the archive are downloaded in
        # parallel; the result keeps repository order.
        missing = [f for f in files if f["path"] not in archive]
        if missing:
            if archive:
                gh_logger.warning(
                    "Archive lacked %d of %d files, downloading them one by one | repo=%s/%s",
                    len(missing), len(files), owner, repo,
                )
            with ThreadPoolExecutor(max_workers=_DOWNLOAD_WORKERS) as pool:
                contents = list(pool.map(
                    lambda f: _download_file(owner, repo, branch, f, raw_headers), missing
                ))
            downloaded = {f["path"]: raw for f, raw in zip(missing, contents)}
        else:
            downloaded = {}
        for f in files:
            _record(f, archive.pop(f["path"]) if f["path"] in archive else downloaded[f["path"]])
    else:
        for f in files:
            if total_chars >= max_chars:
                logger.info(
                    "Reached %d-char source limit after %d/%d files",
                    max_chars, len(sources), len(files),
                )
                break
            _record(f, _download_file(owner, repo, branch, f, raw_headers))

    # Summary log
    if failed_files:
        gh_logger.warning(
            "Fetch summary | repo=%s/%s | fetched=%d | failed=%d | failed_files=%s",
            owner, repo, len(sources), len(failed_files), ", ".join(failed_files),
        )
    else:
        logger.info(
            "Fetched %d/%d files from %s/%s (%d chars total)",
            len(sources), len(files), owner, repo, total_chars,
        )

    file_info["failed_files"] = failed_files
    return sources, file_info


def fetch_repo_sources(
    repo_url: str,
    branch: str = "HEAD",
    max_chars: int | None = MAX_SOURCE_CHARS,
) -> list[dict]:
    """Download COBOL source files from a GitHub repository.

    Fetches the file tree, then downloads the raw content for each
    COBOL-relevant file.

    Args:
        repo_url: A GitHub repository URL (e.g. "github.com/org/repo").
        branch: The branch to fetch from (default "HEAD").
        max_chars: Maximum total characters to fetch. Set to None to
            fetch all files with no limit. Defaults to MAX_SOURCE_CHARS
            (for LLM prompt pipelines).

    Returns:
        A list of dicts, each with:
            path  – relative path inside the repo
            name  – uppercased stem (e.g. "ACCT0010")
            ext   – file extension (e.g. ".cbl")
            type  – node type ("program", "copybook", "job", "screen", ...)
            content – the raw source text of the file
    """
    sources, _file_info = fetch_repo_sources_with_manifest(repo_url, branch=branch, max_chars=max_chars)
    return sources
