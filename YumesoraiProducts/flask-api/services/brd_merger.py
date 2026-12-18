"""Merge per-chunk BRD fragments into a unified BRD document.

Combines BRD sections from multiple chunks with deduplication
strategies tailored to each section type.
"""
from __future__ import annotations

import logging
from collections import OrderedDict

logger = logging.getLogger(__name__)

# BRD section keys in canonical order
SECTION_KEYS = [
    "purpose",
    "business_rules",
    "data_inputs_outputs",
    "processing_logic",
    "dependencies",
    "error_handling",
    "downstream_effects",
]


def merge_brd_sections(
    chunk_sections_list: list[dict],
    section_keys: list[str] | None = None,
) -> dict:
    """Merge BRD sections from multiple chunks into one unified BRD.

    Args:
        chunk_sections_list: List of section dicts, one per chunk (in order).
        section_keys: Keys to merge. Defaults to SECTION_KEYS.

    Returns:
        A single merged sections dict.
    """
    if not chunk_sections_list:
        return {}

    if len(chunk_sections_list) == 1:
        return chunk_sections_list[0]

    keys = section_keys or SECTION_KEYS
    merged: dict = {}

    for key in keys:
        per_chunk = [cs.get(key) for cs in chunk_sections_list]
        if key == "purpose":
            merged[key] = _merge_purpose(per_chunk)
        elif key == "data_inputs_outputs":
            merged[key] = _merge_data_io(per_chunk)
        elif key == "processing_logic":
            merged[key] = _merge_ordered(per_chunk)
        elif key in ("business_rules", "error_handling", "downstream_effects", "dependencies"):
            merged[key] = _merge_and_dedup(per_chunk)
        else:
            merged[key] = _merge_and_dedup(per_chunk)

    return merged


def _merge_purpose(chunks_purpose: list) -> list:
    """Take chunk 0's purpose (it has PROGRAM-ID).

    If chunk 0 has no purpose, fall back to the first chunk that does.
    """
    for p in chunks_purpose:
        if p:
            if isinstance(p, list) and len(p) > 0:
                return p
            elif isinstance(p, dict):
                return [p]
    return []


def _merge_data_io(chunks_data: list) -> dict:
    """Merge data_inputs_outputs sections, deduplicating by COBOL data name.

    Each chunk may produce {"inputs": [...], "outputs": [...]}.
    """
    merged_inputs: list[dict] = []
    merged_outputs: list[dict] = []
    seen_input_names: set[str] = set()
    seen_output_names: set[str] = set()

    for data in chunks_data:
        if not data:
            continue

        if isinstance(data, dict):
            inputs = data.get("inputs", [])
            outputs = data.get("outputs", [])
        elif isinstance(data, list):
            # Some chunks may return a flat list; treat all as inputs
            inputs = data
            outputs = []
        else:
            continue

        for item in inputs:
            if not isinstance(item, dict):
                continue
            name = _extract_data_name(item)
            if name not in seen_input_names:
                seen_input_names.add(name)
                merged_inputs.append(item)

        for item in outputs:
            if not isinstance(item, dict):
                continue
            name = _extract_data_name(item)
            if name not in seen_output_names:
                seen_output_names.add(name)
                merged_outputs.append(item)

    return {"inputs": merged_inputs, "outputs": merged_outputs}


def _merge_ordered(chunks_items: list) -> list:
    """Concatenate items in chunk order without deduplication.

    Used for processing_logic where order matters and each chunk
    covers a different part of the flow.
    """
    result: list = []
    for items in chunks_items:
        if isinstance(items, list):
            result.extend(items)
        elif isinstance(items, dict) and "statement" in items:
            result.append(items)
    return result


def _merge_and_dedup(chunks_items: list, threshold: float = 0.85) -> list:
    """Concatenate items from all chunks and deduplicate by word overlap.

    Args:
        chunks_items: Per-chunk lists of traceable items.
        threshold: Minimum word overlap ratio to consider as duplicate.

    Returns:
        Deduplicated list of traceable items.
    """
    all_items: list[dict] = []
    for items in chunks_items:
        if isinstance(items, list):
            all_items.extend(items)
        elif isinstance(items, dict) and "statement" in items:
            all_items.append(items)

    return _deduplicate_traceable_items(all_items, threshold)


def _deduplicate_traceable_items(
    items: list[dict], threshold: float = 0.85
) -> list[dict]:
    """Remove near-duplicate traceable items based on word overlap.

    Keeps the first occurrence (earlier chunks have priority).

    Args:
        items: List of traceable item dicts with "statement" keys.
        threshold: Minimum Jaccard similarity to consider duplicate.

    Returns:
        Deduplicated list.
    """
    if not items:
        return []

    unique: list[dict] = []
    unique_word_sets: list[set[str]] = []

    for item in items:
        if not isinstance(item, dict):
            continue
        statement = item.get("statement", "")
        if not statement:
            continue

        words = set(statement.lower().split())
        if not words:
            unique.append(item)
            unique_word_sets.append(words)
            continue

        is_dup = False
        for existing_words in unique_word_sets:
            if not existing_words:
                continue
            intersection = words & existing_words
            union = words | existing_words
            similarity = len(intersection) / len(union) if union else 0
            if similarity >= threshold:
                is_dup = True
                break

        if not is_dup:
            unique.append(item)
            unique_word_sets.append(words)

    return unique


def _extract_data_name(item: dict) -> str:
    """Extract a COBOL data name from a traceable item for deduplication.

    Looks at the statement and code_references to find file/data names.
    """
    statement = item.get("statement", "")

    # Try to find a COBOL identifier (e.g., WS-RECORD, CUSTOMER-FILE)
    # from code_references first
    for ref in item.get("code_references", []):
        para = ref.get("paragraph", "")
        if para:
            return para.upper()

    # Fall back to first significant word in statement
    words = statement.split()
    for word in words:
        clean = word.strip(".,;:()").upper()
        if len(clean) > 3 and "-" in clean:
            return clean

    # Last resort: use a normalized version of the statement
    return statement[:80].strip().upper()
