'use client';

import { useMemo, useState } from 'react';
import {
  clearHistory,
  deleteReview,
  entryStatuses,
  firstLine,
  useReviewHistory,
  type ReviewHistoryEntry,
} from './reviewHistory';

const mono = { fontFamily: "'IBM Plex Mono', monospace" };

export type LeftPanelTab = 'files' | 'history';

const ROWS_PER_PAGE = 50;

// ---------------------------------------------------------------------------
// Files / History tab bar for the workspace's left panel
// (same segmented style as the connect screen's source tabs)
// ---------------------------------------------------------------------------
export function ReviewHistoryTabs({ historyKey, tab, onTabChange }: {
  historyKey: string;
  tab: LeftPanelTab;
  onTabChange: (tab: LeftPanelTab) => void;
}) {
  const { entries } = useReviewHistory(historyKey);
  return (
    <div className="flex gap-1 mx-2 mt-2 mb-1 bg-[#0c1018] rounded-md p-0.5 border border-[#1e2736]">
      {(['files', 'history'] as const).map(t => (
        <button
          key={t}
          onClick={() => onTabChange(t)}
          className={`flex-1 py-1 rounded text-[10.5px] transition-colors ${
            tab === t ? 'bg-[#182233] text-[#e6edf7]' : 'text-[#5b6577] hover:text-[#7a869a]'
          }`}
          style={mono}
        >
          {t === 'files' ? 'Files' : `History${entries.length ? ` (${entries.length})` : ''}`}
        </button>
      ))}
    </div>
  );
}

// Same output as toLocaleDateString/toLocaleTimeString with these options, but the
// formatters are built once (building one per call costs ~0.1 ms each, x2 per row).
let dateFmt: Intl.DateTimeFormat | null = null;
let timeFmt: Intl.DateTimeFormat | null = null;
function formatDate(iso: string): string {
  dateFmt ??= new Intl.DateTimeFormat(undefined, { month: 'short', day: 'numeric' });
  timeFmt ??= new Intl.DateTimeFormat(undefined, { hour: 'numeric', minute: '2-digit' });
  const d = new Date(iso);
  return `${dateFmt.format(d)}, ${timeFmt.format(d)}`;
}

// ---------------------------------------------------------------------------
// History list: past reviews for this repository + branch, newest first
// ---------------------------------------------------------------------------
export function ReviewHistoryPanel({ historyKey, fileContents, onOpen }: {
  historyKey: string;
  fileContents: Record<string, string>;
  onOpen: (entry: ReviewHistoryEntry) => void;
}) {
  const { entries, saveFailed } = useReviewHistory(historyKey);
  const [activeId, setActiveId] = useState<string | null>(null);
  const [confirmClear, setConfirmClear] = useState(false);
  // Draw the newest rows first; 200 rows at once cost ~35 ms per tab switch
  const [shown, setShown] = useState(ROWS_PER_PAGE);

  // Compare each drawn entry's lines with the code as it is now
  const visible = useMemo(() => entries.slice(0, shown), [entries, shown]);
  const statuses = useMemo(() => entryStatuses(visible, fileContents), [visible, fileContents]);

  return (
    <div className="flex-1 flex flex-col min-h-0">
      {entries.length > 0 && (
        <div className="flex items-center justify-between px-3 py-1.5 border-b border-[#1e2736]">
          <span className="text-[10px] text-[#5b6577]" style={mono}>
            {entries.length} review{entries.length !== 1 ? 's' : ''}
          </span>
          {confirmClear ? (
            <span className="flex items-center gap-1.5 text-[9px]" style={mono}>
              <span className="text-[#7a869a]">Clear all?</span>
              <button
                onClick={() => { clearHistory(historyKey); setConfirmClear(false); }}
                className="text-[#ef4444] hover:text-[#ef9a9a] transition-colors"
              >
                Clear
              </button>
              <button
                onClick={() => setConfirmClear(false)}
                className="text-[#5b6577] hover:text-[#9fb0c6] transition-colors"
              >
                Cancel
              </button>
            </span>
          ) : (
            <button
              onClick={() => setConfirmClear(true)}
              className="text-[9px] text-[#5b6577] hover:text-[#9fb0c6] border border-[#1e2736] hover:border-[#3a4250] px-1.5 py-0.5 rounded transition-colors"
              style={mono}
            >
              Clear all
            </button>
          )}
        </div>
      )}

      {saveFailed && (
        <p className="px-3 py-1.5 text-[9px] text-[#d29922] border-b border-[#1e2736] leading-relaxed" style={mono}>
          Browser storage is full: new reviews are kept for this session only.
        </p>
      )}

      <div className="flex-1 overflow-y-auto">
        {visible.map(entry => {
          const status = statuses.get(entry.id);
          const lines = `L${entry.startLine}${entry.endLine !== entry.startLine ? `-${entry.endLine}` : ''}`;
          return (
            <div
              key={entry.id}
              className={`group relative border-b border-[#1e2736] transition-colors ${
                activeId === entry.id ? 'bg-[#182233]' : 'hover:bg-[#111823]'
              }`}
            >
              <button
                onClick={() => { setActiveId(entry.id); onOpen(entry); }}
                className="block w-full text-left px-3 py-2 pr-6"
                title={entry.filePath}
              >
                <span className="flex items-center gap-1.5 min-w-0">
                  <span className="text-[11px] text-[#9fb0c6] truncate" style={mono}>
                    {entry.filePath.split('/').pop()}
                  </span>
                  <span
                    className="text-[9px] text-[#d29922] bg-[#d2992215] px-1 py-0.5 rounded shrink-0"
                    style={mono}
                  >
                    {lines}
                  </span>
                </span>
                <span className="flex items-center gap-1.5 mt-0.5">
                  <span className="text-[9px] text-[#5b6577]" style={mono}>{formatDate(entry.createdAt)}</span>
                  {status === 'outdated' && (
                    <span
                      className="text-[8.5px] text-[#d29922] border border-[#d2992240] px-1 rounded"
                      style={mono}
                      title="The code at these lines has changed since this review"
                    >
                      outdated
                    </span>
                  )}
                  {status === 'missing' && (
                    <span
                      className="text-[8.5px] text-[#5b6577] border border-[#1e2736] px-1 rounded"
                      style={mono}
                      title="This file is not in the loaded repository"
                    >
                      file not found
                    </span>
                  )}
                </span>
                <span className="block mt-1 text-[10px] text-[#7a869a] truncate">
                  {firstLine(entry.summary) || 'No summary'}
                </span>
              </button>
              <button
                onClick={() => deleteReview(historyKey, entry.id)}
                className="absolute top-1.5 right-1.5 opacity-0 group-hover:opacity-100 text-[#5b6577] hover:text-[#e6edf7] transition-all text-[14px] leading-none px-0.5"
                title="Delete from history"
                aria-label="Delete from history"
              >
                &times;
              </button>
            </div>
          );
        })}

        {entries.length > shown && (
          <button
            onClick={() => setShown(n => n + ROWS_PER_PAGE)}
            className="w-full py-2 text-[10px] text-[#5b6577] hover:text-[#9fb0c6] hover:bg-[#111823] transition-colors"
            style={mono}
          >
            Show older ({entries.length - shown})
          </button>
        )}

        {entries.length === 0 && (
          <div className="flex flex-col items-center justify-center h-full px-5 text-center">
            <span className="text-2xl mb-3 opacity-30">▤</span>
            <p className="text-[12px] text-[#5b6577] mb-2" style={mono}>
              No past reviews
            </p>
            <p className="text-[11px] text-[#3a4250] leading-relaxed">
              Reviews of this repository and branch are saved in this browser and listed here.
            </p>
          </div>
        )}
      </div>
    </div>
  );
}
