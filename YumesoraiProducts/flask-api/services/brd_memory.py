"""Cross-chunk memory accumulator for chunked BRD generation.

Maintains a rolling summary of discoveries from previously-analyzed chunks
so each subsequent chunk has context about what came before. Memory is
budget-capped and compressed when it exceeds the token limit.
"""
from __future__ import annotations

import logging
from dataclasses import dataclass, field

logger = logging.getLogger(__name__)

# Conservative estimate: 1 token ~ 4 chars
CHARS_PER_TOKEN = 4


@dataclass
class ChunkMemory:
    """Accumulated knowledge from previously-analyzed chunks.

    Each field stores summary-level information (no raw code_references)
    to stay within the token budget.
    """
    program_purpose: str = ""
    discovered_data_items: list[str] = field(default_factory=list)
    discovered_business_rules: list[str] = field(default_factory=list)
    discovered_dependencies: list[str] = field(default_factory=list)
    processing_flow_summary: list[str] = field(default_factory=list)
    error_handling_patterns: list[str] = field(default_factory=list)
    paragraphs_seen: list[str] = field(default_factory=list)
    chunks_processed: int = 0
    _budget_tokens: int = 8_000

    def to_prompt_text(self) -> str:
        """Render memory as a text block for injection into the system prompt.

        Returns an empty string if no chunks have been processed yet.
        The output is capped at approximately _budget_tokens tokens.
        """
        if self.chunks_processed == 0:
            return ""

        parts = [
            f"=== MEMORY FROM {self.chunks_processed} PREVIOUS CHUNK(S) ===",
            "",
        ]

        if self.program_purpose:
            parts.append(f"Program Purpose: {self.program_purpose}")
            parts.append("")

        if self.discovered_data_items:
            parts.append("Data Items Discovered:")
            for item in self.discovered_data_items:
                parts.append(f"  - {item}")
            parts.append("")

        if self.discovered_business_rules:
            parts.append("Business Rules Discovered:")
            for rule in self.discovered_business_rules:
                parts.append(f"  - {rule}")
            parts.append("")

        if self.discovered_dependencies:
            parts.append("Dependencies Discovered:")
            for dep in self.discovered_dependencies:
                parts.append(f"  - {dep}")
            parts.append("")

        if self.processing_flow_summary:
            parts.append("Processing Flow So Far:")
            for step in self.processing_flow_summary:
                parts.append(f"  - {step}")
            parts.append("")

        if self.error_handling_patterns:
            parts.append("Error Handling Patterns:")
            for pat in self.error_handling_patterns:
                parts.append(f"  - {pat}")
            parts.append("")

        if self.paragraphs_seen:
            parts.append(f"Paragraphs Already Analyzed: {', '.join(self.paragraphs_seen[-30:])}")
            if len(self.paragraphs_seen) > 30:
                parts.append(f"  (+{len(self.paragraphs_seen) - 30} earlier paragraphs)")
            parts.append("")

        parts.append("=== END MEMORY ===")

        text = "\n".join(parts)

        # Truncate if over budget
        max_chars = self._budget_tokens * CHARS_PER_TOKEN
        if len(text) > max_chars:
            text = text[:max_chars - 50] + "\n... [memory truncated to fit budget] ..."

        return text

    def update_from_sections(self, sections: dict) -> None:
        """Extract summary info from a chunk's BRD sections into memory.

        Only stores statement text — no code_references — to keep memory compact.

        Args:
            sections: The BRD sections dict from one chunk's generation.
        """
        # Purpose (only set from chunk 0)
        if not self.program_purpose:
            purpose = sections.get("purpose", [])
            if isinstance(purpose, list) and purpose:
                stmt = purpose[0].get("statement", "") if isinstance(purpose[0], dict) else str(purpose[0])
                self.program_purpose = stmt[:300]
            elif isinstance(purpose, dict):
                self.program_purpose = purpose.get("statement", "")[:300]

        # Business rules
        for item in sections.get("business_rules", []):
            if isinstance(item, dict) and "statement" in item:
                self.discovered_business_rules.append(item["statement"][:200])

        # Data inputs/outputs
        data_io = sections.get("data_inputs_outputs", {})
        if isinstance(data_io, dict):
            for key in ("inputs", "outputs"):
                for item in data_io.get(key, []):
                    if isinstance(item, dict) and "statement" in item:
                        self.discovered_data_items.append(
                            f"[{key[:-1].upper()}] {item['statement'][:150]}"
                        )
        elif isinstance(data_io, list):
            for item in data_io:
                if isinstance(item, dict) and "statement" in item:
                    self.discovered_data_items.append(item["statement"][:150])

        # Dependencies
        for item in sections.get("dependencies", []):
            if isinstance(item, dict) and "statement" in item:
                self.discovered_dependencies.append(item["statement"][:150])

        # Processing logic
        for item in sections.get("processing_logic", []):
            if isinstance(item, dict) and "statement" in item:
                self.processing_flow_summary.append(item["statement"][:200])

        # Error handling
        for item in sections.get("error_handling", []):
            if isinstance(item, dict) and "statement" in item:
                self.error_handling_patterns.append(item["statement"][:150])

        # Track paragraphs from code references
        for section_key in ("business_rules", "processing_logic", "error_handling"):
            for item in sections.get(section_key, []):
                if isinstance(item, dict):
                    for ref in item.get("code_references", []):
                        para = ref.get("paragraph", "")
                        if para and para not in self.paragraphs_seen:
                            self.paragraphs_seen.append(para)

        self.chunks_processed += 1
        self._compress_if_needed()

    def _compress_if_needed(self) -> None:
        """Drop oldest entries if memory exceeds the token budget.

        Uses a priority-based compression strategy:
        1. First, trim paragraphs_seen to last 50
        2. Then, trim each discovery list to keep only the most recent entries
        3. If still over budget, progressively shorten remaining entries

        This ensures the most recent and relevant discoveries are preserved.
        """
        max_chars = self._budget_tokens * CHARS_PER_TOKEN

        # Phase 1: trim paragraphs
        if len(self.paragraphs_seen) > 50:
            self.paragraphs_seen = self.paragraphs_seen[-50:]

        if len(self.to_prompt_text()) <= max_chars:
            return

        # Phase 2: cap each list to recent entries
        caps = {
            "discovered_business_rules": 20,
            "discovered_data_items": 15,
            "processing_flow_summary": 15,
            "error_handling_patterns": 10,
            "discovered_dependencies": 10,
        }
        for attr, cap in caps.items():
            lst = getattr(self, attr)
            if len(lst) > cap:
                setattr(self, attr, lst[-cap:])

        if len(self.to_prompt_text()) <= max_chars:
            return

        # Phase 3: aggressive compression — halve all lists
        for attr in caps:
            lst = getattr(self, attr)
            if len(lst) > 5:
                setattr(self, attr, lst[-(len(lst) // 2):])

        # Phase 4: truncate individual entries
        if len(self.to_prompt_text()) > max_chars:
            for attr in caps:
                lst = getattr(self, attr)
                setattr(self, attr, [entry[:100] for entry in lst])

        logger.info(
            "Memory compressed to ~%d chars (budget: %d chars)",
            len(self.to_prompt_text()),
            max_chars,
        )


def build_chunked_system_blocks(
    numbered_chunk: str,
    file_path: str,
    repo_url: str,
    chunk: "Chunk",
    memory: ChunkMemory,
    base_system_prompt: str,
) -> str:
    """Build the system prompt for a chunked BRD generation call.

    Injects chunk position context and accumulated memory into the
    base system prompt.

    Args:
        numbered_chunk: The chunk content with original line numbers prefixed.
        file_path: Original file path.
        repo_url: Repository URL.
        chunk: The Chunk dataclass with position info.
        memory: The accumulated ChunkMemory.
        base_system_prompt: The original BRD system prompt.

    Returns:
        The augmented system prompt string.
    """
    # Chunk position context
    position_block = (
        f"\n\n--- CHUNK CONTEXT ---\n"
        f"This is chunk {chunk.index + 1} of {chunk.total_chunks}, "
        f"covering lines {chunk.start_line}-{chunk.end_line} of the original program.\n"
        f"Structural context: {chunk.structural_context}\n"
        f"File: {file_path}\n"
    )
    if repo_url:
        position_block += f"Repository: {repo_url}\n"
    position_block += (
        f"\nIMPORTANT: Use line numbers from the 'Lnnn:' prefixes in the source — "
        f"these are the original program line numbers. "
        f"Lines in this chunk range from L{chunk.start_line} to L{chunk.end_line}.\n"
        f"--- END CHUNK CONTEXT ---\n"
    )

    # Memory context
    memory_text = memory.to_prompt_text()
    memory_block = ""
    if memory_text:
        memory_block = f"\n\n{memory_text}\n"

    return base_system_prompt + position_block + memory_block
