'use client';

import { useMemo, useState } from 'react';

/** Matches `scan_summary` returned by POST /api/demystifier/sources. */
export interface ScanSummaryData {
  repo_total_files: number;
  scanned_files: number;
  excluded_files: number;
  failed_files: number;
  by_type?: Record<string, number>;
  excluded_by_reason: Record<string, number>;
  excluded: { path: string; reason: string }[];
  tree_truncated?: boolean;
}

const mono = { fontFamily: "'IBM Plex Mono', monospace" };

/**
 * "N of M repository files scanned", expandable to list every file that was
 * not scanned, grouped by reason — so file counts reconcile with the repo.
 */
export function ScanSummary({ summary }: { summary?: ScanSummaryData | null }) {
  const [open, setOpen] = useState(false);

  const groups = useMemo(() => {
    if (!summary) return [];
    const byReason = new Map<string, string[]>();
    for (const item of summary.excluded || []) {
      const list = byReason.get(item.reason) ?? [];
      list.push(item.path);
      byReason.set(item.reason, list);
    }
    return Array.from(byReason.entries()).sort((a, b) => b[1].length - a[1].length);
  }, [summary]);

  if (!summary || typeof summary.repo_total_files !== 'number') return null;

  const notScanned = summary.repo_total_files - summary.scanned_files;

  return (
    <div className="mt-1.5" style={mono}>
      <button
        type="button"
        onClick={() => setOpen(o => !o)}
        disabled={notScanned <= 0}
        className="flex items-start gap-1 text-[9px] leading-[1.5] text-[#7a869a] hover:text-[#9fb0c6] disabled:hover:text-[#7a869a] transition-colors text-left"
        title="Repository files scanned vs. total files in the repository"
      >
        {notScanned > 0 && <span className="text-[#5b6577]">{open ? '▾' : '▸'}</span>}
        <span>
          <span className="text-[#45c4b0]">{summary.scanned_files}</span> of {summary.repo_total_files} repo files scanned
          {notScanned > 0 && <span className="text-[#5b6577]"> · {notScanned} not scanned</span>}
        </span>
      </button>
      {summary.tree_truncated && (
        <p className="text-[9px] text-[#d29922] mt-0.5">GitHub truncated the file listing; some files may be missing.</p>
      )}
      {open && notScanned > 0 && (
        <div className="mt-1.5 max-h-56 overflow-y-auto border border-[#1e2736] rounded bg-[#0a0e14] p-1.5 space-y-1.5">
          {groups.map(([reason, paths]) => (
            <details key={reason}>
              <summary className="cursor-pointer text-[9px] text-[#9fb0c6] select-none">
                {reason} <span className="text-[#5b6577]">({paths.length})</span>
              </summary>
              <ul className="mt-0.5 pl-2.5 space-y-0.5">
                {paths.map(p => (
                  <li key={p} className="text-[9px] text-[#5b6577] truncate" title={p}>{p}</li>
                ))}
              </ul>
            </details>
          ))}
        </div>
      )}
    </div>
  );
}
