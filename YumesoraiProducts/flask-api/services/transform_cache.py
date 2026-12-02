"""Server-side disk cache for generated transformation results.

Results are keyed on what was actually transformed: repository, full file path,
the program's code, target language, target database and AI model. So:
- a program that did not change is reused across commits (no AI call);
- a program that changed always gets a new result;
- same-named programs in different folders, different databases and
  Testing-mode (cheaper model) results never share an entry;
- no request value is used in a file name (the file name is a hash).
"""
from __future__ import annotations

import hashlib
import json
import logging
import os
import re
import tempfile
from datetime import datetime, timezone

logger = logging.getLogger(__name__)

CACHE_DIR = os.path.join(os.path.dirname(__file__), "..", "data", "transform_cache")

# Results saved before content keys: <owner>__<repo>__<branch>__<program>__<lang>.json
_SAFE_PART = re.compile(r"^[A-Za-z0-9._-]+$")


def _content_dir() -> str:
    return os.path.join(CACHE_DIR, "by_content")


def content_key(owner: str, repo: str, file_path: str, program_content: str,
                target_lang: str, target_db: str, model_id: str,
                result_version: str | None = None) -> str:
    """Stable key for one transformation input.

    ``result_version`` names the standard/prompt a result was made under; when it
    changes, old results are no longer served. Without it, keys stay as before.
    """
    fields = {
        "repo": f"{owner}/{repo}".lower(),
        "path": file_path,
        "code": hashlib.sha256(program_content.encode("utf-8")).hexdigest(),
        "lang": target_lang,
        "db": target_db,
        "model": model_id,
    }
    if result_version:
        fields["version"] = result_version
    payload = json.dumps(fields, sort_keys=True)
    return hashlib.sha256(payload.encode("utf-8")).hexdigest()


def get_cached_transform(key: str) -> dict | None:
    """Return the cached result for a content key, or None."""
    path = os.path.join(_content_dir(), f"{key}.json")
    if not os.path.isfile(path):
        return None
    try:
        with open(path, "r", encoding="utf-8") as f:
            return json.load(f)
    except (json.JSONDecodeError, OSError) as e:
        logger.warning("Failed to read transform cache file %s: %s", path, e)
        return None


def save_transform_cache(key: str, record: dict) -> dict:
    """Write a result under its content key (atomically). Returns the stored record."""
    os.makedirs(_content_dir(), exist_ok=True)
    data = dict(record)
    data.setdefault("generated_at", datetime.now(timezone.utc).isoformat())
    fd, tmp = tempfile.mkstemp(dir=_content_dir(), suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump(data, f, ensure_ascii=False)
        os.replace(tmp, os.path.join(_content_dir(), f"{key}.json"))
    except Exception:
        try:
            os.remove(tmp)
        except OSError:
            pass
        raise
    logger.info("Saved transform cache %s… for %s (%s/%s)", key[:12],
                data.get("file_path"), data.get("target_lang"), data.get("target_db"))
    return data


def find_legacy_transform(owner: str, repo: str, branch: str, program_id: str,
                          target_lang: str, target_db: str, program_content: str) -> dict | None:
    """A result saved before content keys, if it was made from exactly this code.

    Only used for the default (production) model: older entries did not record
    the model. Any branch is accepted because the code must match exactly (some
    entries were saved under a different branch name than the code came from).
    Unsafe names are never turned into file paths.
    """
    parts = (owner, repo, program_id, target_lang)
    if not all(p and _SAFE_PART.match(p) and p not in (".", "..") for p in parts):
        return None
    if not os.path.isdir(CACHE_DIR):
        return None
    prefix, suffix = f"{owner}__{repo}__", f"__{program_id}__{target_lang}.json"
    names = sorted(n for n in os.listdir(CACHE_DIR) if n.startswith(prefix) and n.endswith(suffix))
    # The requested branch first, then any other branch
    names.sort(key=lambda n: n != f"{prefix}{branch}{suffix}")
    for name in names:
        try:
            with open(os.path.join(CACHE_DIR, name), "r", encoding="utf-8") as f:
                data = json.load(f)
        except (json.JSONDecodeError, OSError):
            continue
        if (data.get("cobol_source") or "").strip() != program_content.strip():
            continue
        if (data.get("target_db") or "postgresql") != target_db:
            continue
        return data
    return None
