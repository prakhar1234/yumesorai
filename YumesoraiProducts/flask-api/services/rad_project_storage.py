"""JSON file-based storage for RAD projects."""
from __future__ import annotations

import json
import os
import re
import uuid
from datetime import datetime, timezone
from pathlib import Path
from typing import List, Optional

DATA_DIR = Path(__file__).resolve().parent.parent / "data" / "rad_projects"


def _ensure_dir():
    DATA_DIR.mkdir(parents=True, exist_ok=True)


def to_slug(name: str) -> str:
    """Convert a project name to a URL-friendly slug."""
    s = name.lower()
    s = re.sub(r'[^a-z0-9\s-]', '', s)
    s = re.sub(r'\s+', '-', s)
    s = re.sub(r'-+', '-', s)
    return s.strip('-')


def save_project(data: dict) -> str:
    """Create a new project. Returns the generated ID."""
    _ensure_dir()
    project_id = datetime.now(timezone.utc).strftime("%Y%m%d%H%M%S") + "-" + uuid.uuid4().hex[:6]
    now = datetime.now(timezone.utc).isoformat()
    record = {
        "id": project_id,
        "name": data.get("name", "Untitled"),
        "slug": to_slug(data.get("name", "Untitled")),
        "framework": data.get("framework", "ionic"),
        "themeId": data.get("themeId", "midnight"),
        "primaryColor": data.get("primaryColor", "#45c4b0"),
        "layoutId": data.get("layoutId"),
        "screens": data.get("screens", []),
        "created_at": now,
        "updated_at": now,
    }
    filepath = DATA_DIR / f"{project_id}.json"
    with open(filepath, "w") as f:
        json.dump(record, f, indent=2)
    return project_id


def get_project(project_id: str) -> Optional[dict]:
    """Retrieve a single project by ID. Returns None if not found."""
    filepath = DATA_DIR / f"{project_id}.json"
    if not filepath.is_file():
        return None
    with open(filepath) as f:
        return json.load(f)


def update_project(project_id: str, patch: dict) -> Optional[dict]:
    """Merge a patch into an existing project. Returns updated record or None."""
    record = get_project(project_id)
    if record is None:
        return None
    for key, value in patch.items():
        if key not in ("id", "created_at"):
            record[key] = value
    # Derive slug from name if name was updated
    if "name" in patch:
        record["slug"] = to_slug(patch["name"])
    record["updated_at"] = datetime.now(timezone.utc).isoformat()
    filepath = DATA_DIR / f"{project_id}.json"
    with open(filepath, "w") as f:
        json.dump(record, f, indent=2)
    return record


def list_projects() -> List[dict]:
    """List all projects (summary only, no screens). Sorted by updated_at desc."""
    _ensure_dir()
    summaries = []
    for filepath in DATA_DIR.glob("*.json"):
        try:
            with open(filepath) as f:
                record = json.load(f)
            summaries.append({
                "id": record["id"],
                "name": record.get("name", ""),
                "slug": record.get("slug", ""),
                "framework": record.get("framework", ""),
                "themeId": record.get("themeId", ""),
                "primaryColor": record.get("primaryColor", ""),
                "screenCount": len(record.get("screens", [])),
                "created_at": record.get("created_at", ""),
                "updated_at": record.get("updated_at", ""),
            })
        except (json.JSONDecodeError, KeyError):
            continue
    summaries.sort(key=lambda s: s.get("updated_at", ""), reverse=True)
    return summaries


def delete_project(project_id: str) -> bool:
    """Delete a project by ID. Returns True if deleted, False if not found."""
    filepath = DATA_DIR / f"{project_id}.json"
    if not filepath.is_file():
        return False
    os.remove(filepath)
    return True
