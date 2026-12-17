'use client';

import { useState, useCallback, useRef, useEffect, useLayoutEffect, useMemo, memo } from 'react';
import { renderReviewMarkdown, reviewMarkdownToPlainText } from './reviewMarkdown';
import type { BrdExportInfo } from './BrdModal';
import { leaveWithConfirmation, setLeaveGuard, UnsavedEditsDialog, type UnsavedEdits } from './unsavedEdits';
import { BrdModal, BrdData } from './BrdModal';
import { SelectionCard, DragLoupe, type SelectionPopup } from './SelectionMagnifier';
import { codeFileType, countLines, highlightLines, lineColours, splitLines } from './cobolHighlight';
import { BrdCrossRefPanel } from './BrdCrossRefPanel';
import { readSSE } from './sse';
import { useTestingMode } from './TestingModeContext';
import { ScanSummary, type ScanSummaryData } from './ScanSummary';
import { ReviewHistoryPanel, ReviewHistoryTabs, type LeftPanelTab } from './ReviewHistoryPanel';
import { historyKeyFor, linesOf, useReviewHistorySync, type ReviewHistoryEntry } from './reviewHistory';

// ---------------------------------------------------------------------------
// Types (shared by ReviewCard and ReviewWorkspace)
// ---------------------------------------------------------------------------
interface ReviewEntry {
  id: number;
  snippet: string;
  filePath: string;
  summary: string;
  timestamp: Date;
  startLine: number;
  endLine: number;
  historyId?: string; // set when the card was opened from the History tab
}

// The server flags a summary it had to cut short (output limit or deadline)
// with a plain notice; keep it visible at the end of the summary.
function summaryWithNotice(data: { summary?: unknown; notice?: unknown }): string {
  const summary = typeof data.summary === 'string' && data.summary ? data.summary : 'No summary returned.';
  return typeof data.notice === 'string' && data.notice ? `${summary}\n\n⚠ ${data.notice}` : summary;
}

// ---------------------------------------------------------------------------
// Streaming requests. Output is shown as it is generated; if the analysis
// service does not have the streaming routes yet (404), the original JSON
// endpoints are used instead.
// ---------------------------------------------------------------------------
/** A failure explained for the user; `retryable` says whether trying again can help. */
class RequestError extends Error {
  retryable: boolean;
  ref: string;

  constructor(message: string, retryable = false, ref = '') {
    super(message);
    this.name = 'RequestError';
    this.retryable = retryable;
    this.ref = ref;
  }
}

const NETWORK_MESSAGE = "Can't reach Yumesorai — check your connection and try again.";

/** Any thrown value as a RequestError (fetch/stream network failures are TypeErrors). */
function toRequestError(e: unknown): RequestError {
  if (e instanceof RequestError) return e;
  if (e instanceof TypeError) return new RequestError(NETWORK_MESSAGE, true);
  return new RequestError('Something went wrong. Please try again.', true);
}

async function postJson(url: string, body: unknown): Promise<Response> {
  try {
    return await fetch(url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(body),
    });
  } catch {
    throw new RequestError(NETWORK_MESSAGE, true);
  }
}

async function responseError(resp: Response, fallback: string): Promise<RequestError> {
  const err = await resp.json().catch(() => null) as
    { error?: string; code?: string; retryable?: boolean; ref?: string } | null;
  // Explained by the server (short message, whether retrying helps, reference ID)
  if (err && typeof err.code === 'string' && err.error) {
    return new RequestError(err.error, err.retryable === true, err.ref ?? '');
  }
  // Never show raw server text for server-side failures
  if (resp.status === 504) return new RequestError('The analysis service took too long to respond. Please try again.', true);
  if (resp.status >= 500) return new RequestError("Couldn't reach the analysis service. Please try again.", true);
  return new RequestError(err?.error || fallback, false);
}

/** RequestError from a Server-Sent Events "error" event. */
function eventError(data: Record<string, unknown>, fallback: string): RequestError {
  return new RequestError(
    typeof data.error === 'string' ? data.error : fallback,
    data.retryable === true,
    typeof data.ref === 'string' ? data.ref : '',
  );
}

/** Request a business review; `onText` receives the text written so far. Resolves with the final summary. */
async function fetchReviewSummary(
  body: Record<string, unknown>,
  onText: (text: string) => void,
): Promise<string> {
  const resp = await postJson('/api/demystifier/business-review/stream', body);
  if (resp.status === 404) {
    const legacy = await postJson('/api/demystifier/business-review', body);
    if (!legacy.ok) throw await responseError(legacy, 'Analysis failed');
    const data = await legacy.json();
    return summaryWithNotice(data);
  }
  if (!resp.ok) throw await responseError(resp, 'Analysis failed');

  const result: { text: string; summary: string | null } = { text: '', summary: null };
  await readSSE(resp, (event, data) => {
    if (event === 'delta' && typeof data.text === 'string') {
      result.text += data.text;
      onText(result.text);
    } else if (event === 'done') {
      result.summary = summaryWithNotice({ ...data, summary: typeof data.summary === 'string' ? data.summary : result.text });
    } else if (event === 'error') {
      throw eventError(data, 'The review could not be completed.');
    }
  });
  if (result.summary === null) {
    throw new RequestError('The connection closed before the review finished. Please try again.', true);
  }
  return result.summary;
}

/** BRD sections in display order (matches the server). */
const BRD_SECTION_ORDER = [
  'purpose', 'business_rules', 'data_inputs_outputs', 'processing_logic',
  'dependencies', 'error_handling', 'downstream_effects',
];

function orderBrdSections(sections: Record<string, unknown>): Record<string, unknown> {
  const ordered: Record<string, unknown> = {};
  for (const key of BRD_SECTION_ORDER) if (key in sections) ordered[key] = sections[key];
  for (const key of Object.keys(sections)) if (!(key in ordered)) ordered[key] = sections[key];
  return ordered;
}

interface BrdResponse {
  brd?: BrdData;
  cached?: boolean;
  generated_at?: string;
  failed_sections?: Record<string, string>;
  /** True when the BRD describes code edited in this session, not GitHub's. */
  from_edits?: boolean;
}

interface BrdProgress {
  key: string;
  value?: unknown;
  error?: string;
  completed: number;
  total: number;
}

/** Request a program BRD; `onProgress` is called as each section finishes (or fails). */
async function fetchProgramBrd(
  body: Record<string, unknown>,
  onProgress: (progress: BrdProgress) => void,
): Promise<BrdResponse> {
  const resp = await postJson('/api/demystifier/program-brd/stream', body);
  if (resp.status === 404) {
    const legacy = await postJson('/api/demystifier/program-brd', body);
    if (!legacy.ok) throw await responseError(legacy, 'BRD generation failed');
    return legacy.json();
  }
  if (!resp.ok) throw await responseError(resp, 'BRD generation failed');

  const result: { done: BrdResponse | null } = { done: null };
  await readSSE(resp, (event, data) => {
    if (event === 'section' || event === 'section_error') {
      onProgress({
        key: String(data.key),
        value: event === 'section' ? data.value : undefined,
        error: event === 'section_error' ? String(data.error ?? 'failed') : undefined,
        completed: Number(data.completed) || 0,
        total: Number(data.total) || BRD_SECTION_ORDER.length,
      });
    } else if (event === 'done') {
      result.done = data as BrdResponse;
    } else if (event === 'error') {
      throw eventError(data, 'The BRD could not be generated.');
    }
  });
  if (!result.done) {
    throw new RequestError('The connection closed before the BRD finished. Please try again.', true);
  }
  return result.done;
}

/** An error with optional Retry and Dismiss buttons. */
function ErrorNotice({ title, message, onRetry, retryDisabled = false, onDismiss, compact = false }: {
  title?: string;
  message: string;
  onRetry?: () => void;
  retryDisabled?: boolean;
  onDismiss?: () => void;
  compact?: boolean;
}) {
  return (
    <div
      role="alert"
      className={`bg-[#ef444420] border border-[#ef4444] rounded-md ${compact ? 'p-2' : 'p-2.5'}`}
      style={{ fontFamily: "'IBM Plex Mono', monospace" }}
    >
      {title && <p className="text-[11px] text-[#ef4444] font-semibold mb-1">{title}</p>}
      <p className={`${compact ? 'text-[10px]' : 'text-[11px]'} text-[#ef9a9a] leading-relaxed`}>{message}</p>
      {(onRetry || onDismiss) && (
        <div className="flex items-center gap-2 mt-2">
          {onRetry && (
            <button
              onClick={onRetry}
              disabled={retryDisabled}
              className="text-[10px] px-2 py-0.5 rounded border border-[#ef4444] text-[#ef4444] hover:bg-[#ef444420] transition-colors disabled:opacity-50 disabled:cursor-not-allowed"
            >
              Retry
            </button>
          )}
          {onDismiss && (
            <button onClick={onDismiss} className="text-[10px] px-1.5 py-0.5 text-[#9fb0c6] hover:text-[#e6edf7] transition-colors">
              Dismiss
            </button>
          )}
        </div>
      )}
    </div>
  );
}

/** Text that is still being written; stays scrolled to the newest line. */
function StreamingText({ text, className }: { text: string; className: string }) {
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const el = ref.current;
    if (el) el.scrollTop = el.scrollHeight;
  }, [text]);
  return (
    <div ref={ref} className={`break-words overflow-y-auto ${className}`} aria-busy="true">
      {renderReviewMarkdown(text)}
      <span className="inline-block w-1.5 h-3 ml-0.5 align-middle bg-[#45c4b0] animate-pulse" />
    </div>
  );
}

const BRD_SECTION_LABELS: Record<string, string> = {
  purpose: 'Purpose',
  business_rules: 'Business rules',
  data_inputs_outputs: 'Data inputs/outputs',
  processing_logic: 'Processing logic',
  dependencies: 'Dependencies',
  error_handling: 'Error handling',
  downstream_effects: 'Downstream effects',
};

// ---------------------------------------------------------------------------
// Parse summary text for line references and render as clickable chips
// Matches patterns like: 1000-READ-ACCOUNT:123-456, MAIN-PARA:42, lines 10-20, line 42
// ---------------------------------------------------------------------------

/** What a review's line references are checked against: the file it was made from. */
interface RefContext {
  lines: string[];
  /** Paragraph and section names declared in the file (upper case). */
  labels: Set<string>;
}

/** Paragraph/section labels: a name ending in '.' in Area A (fixed format) or at column 1 (free format). */
function buildRefContext(content: string): RefContext {
  const lines = splitLines(content);
  const labels = new Set<string>();
  const label = /^([A-Z0-9][A-Z0-9-]*)(?:\s+SECTION)?\s*\.\s*$/i;
  for (const line of lines) {
    if (line.length > 6 && (line[6] === '*' || line[6] === '/')) continue; // comment line
    const fixed = line.length > 7 ? /^ {0,3}(\S.*)$/.exec(line.slice(7).trimEnd()) : null;
    const m = (/^\S/.test(line) && label.exec(line.trimEnd())) || (fixed && label.exec(fixed[1]));
    if (m && /[A-Z]/i.test(m[1])) labels.add(m[1].toUpperCase());
  }
  return { lines, labels };
}

function escapeRegExp(text: string): string {
  return text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

/**
 * A reference is linked only when its lines exist in the reviewed file and, for NAME:lines,
 * NAME is a paragraph/section of that file or appears on those lines. Without the file
 * (not loaded) only the line numbers' form is checked.
 */
function isRealRef(name: string | null, start: number, end: number, ctx: RefContext | undefined): boolean {
  if (start < 1 || end < start) return false;
  if (!ctx) return true;
  if (end > ctx.lines.length) return false;
  if (!name) return true;
  if (ctx.labels.has(name.toUpperCase())) return true;
  const word = new RegExp(`(^|[^A-Za-z0-9_-])${escapeRegExp(name)}(?![A-Za-z0-9_-])`, 'i');
  for (let n = start; n <= Math.min(end, start + 500); n++) {
    if (word.test(ctx.lines[n - 1])) return true;
  }
  return false;
}

// NAME:start[-end] (names may start with digits; a letter is checked below) | line N / lines N-M
// as whole words. Group 1 is the character before the reference (kept as text).
const REF_PATTERN = /(^|[^A-Za-z0-9_-])(?:([A-Za-z0-9][A-Za-z0-9_-]*):(\d+)(?:\s*[-–]\s*(\d+))?(?![\d:])|(lines?\s+(\d+)(?:\s*[-–]\s*(\d+))?)(?!\d))/gi;

function renderSummaryWithRefs(
  text: string,
  onNavigate: ((start: number, end: number) => void) | undefined,
  refContext?: RefContext,
): JSX.Element {
  if (!onNavigate) return <>{text}</>;

  const refPattern = new RegExp(REF_PATTERN.source, 'gi');
  const parts: JSX.Element[] = [];
  let lastIndex = 0;
  let match: RegExpExecArray | null;

  while ((match = refPattern.exec(text)) !== null) {
    const refIndex = match.index + match[1].length;
    const name = match[2] ?? null;
    if (name !== null && !/[A-Za-z]/.test(name)) continue; // e.g. a time like 10:30
    const startLine = parseInt(name !== null ? match[3] : match[6], 10);
    const endText = name !== null ? match[4] : match[7];
    const endLine = endText ? parseInt(endText, 10) : startLine;
    if (!isRealRef(name, startLine, endLine, refContext)) continue;
    const label = text.slice(refIndex, match.index + match[0].length);

    // Add text before this reference
    if (refIndex > lastIndex) {
      parts.push(<span key={`t${lastIndex}`}>{text.slice(lastIndex, refIndex)}</span>);
    }

    parts.push(
      <button
        key={`r${refIndex}`}
        onClick={() => onNavigate(startLine, endLine)}
        className="inline-flex items-center text-[10px] rounded px-1 py-0.5 mx-0.5 transition-colors"
        style={{
          fontFamily: "'IBM Plex Mono', monospace",
          color: '#d29922',
          backgroundColor: '#d2992215',
          border: '1px solid #d2992230',
        }}
        title={`Jump to line${endLine !== startLine ? 's' : ''} ${startLine}${endLine !== startLine ? `-${endLine}` : ''}`}
      >
        {label}
      </button>
    );

    lastIndex = match.index + match[0].length;
  }

  // Add remaining text
  if (lastIndex < text.length) {
    parts.push(<span key={`t${lastIndex}`}>{text.slice(lastIndex)}</span>);
  }

  return <>{parts}</>;
}

// ---------------------------------------------------------------------------
// Review Card (expandable + downloadable)
// ---------------------------------------------------------------------------
function ReviewCard({ review, onDismiss, onHighlightLines, refContext, onRegenerate, regenerating = false, liveText = '', defaultExpanded = false }: {
  review: ReviewEntry;
  onDismiss?: (id: number) => void;
  onHighlightLines?: (startLine: number, endLine: number) => void;
  /** The reviewed file, to link only real line references. */
  refContext?: RefContext;
  onRegenerate?: (review: ReviewEntry) => void;
  /** This review is being regenerated; further clicks are ignored. */
  regenerating?: boolean;
  /** Text of the new version written so far. */
  liveText?: string;
  defaultExpanded?: boolean;
}) {
  const [expanded, setExpanded] = useState(defaultExpanded);

  const handleDownload = useCallback(() => {
    const text = [
      `Business Review`,
      `File: ${review.filePath}`,
      `Date: ${review.timestamp.toLocaleString()}`,
      ``,
      `--- Selected Code ---`,
      review.snippet,
      ``,
      `--- Business Logic ---`,
      reviewMarkdownToPlainText(review.summary),
    ].join('\n');
    const blob = new Blob([text], { type: 'text/plain;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `review_${review.filePath.split('/').pop()?.replace(/\./g, '_') || 'snippet'}_${review.id}.txt`;
    document.body.appendChild(a);
    a.click();
    document.body.removeChild(a);
    URL.revokeObjectURL(url);
  }, [review]);

  return (
    <div className="px-3 py-3 border-b border-[#1e2736]">
      {/* Header */}
      <div className="flex items-center gap-2 mb-2">
        <button
          onClick={() => setExpanded(!expanded)}
          className="text-[10px] text-[#5b6577] hover:text-[#9fb0c6] transition-colors"
        >
          {expanded ? '▾' : '▸'}
        </button>
        <span className="text-[10px] text-[#5b6577] truncate" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
          {review.filePath.split('/').pop()}
        </span>
        {review.startLine > 0 && onHighlightLines && (
          <button
            onClick={() => onHighlightLines(review.startLine, review.endLine)}
            className="text-[9px] text-[#d29922] hover:text-[#e6b84d] bg-[#d2992215] px-1.5 py-0.5 rounded transition-colors"
            style={{ fontFamily: "'IBM Plex Mono', monospace" }}
            title="Jump to lines"
          >
            L{review.startLine}{review.endLine !== review.startLine ? `-${review.endLine}` : ''}
          </button>
        )}
        <span className="text-[9px] text-[#3a4250]">
          {review.timestamp.toLocaleTimeString()}
        </span>
        <div className="ml-auto flex items-center gap-1.5 shrink-0">
          {onRegenerate && (
            <button
              onClick={() => onRegenerate(review)}
              disabled={regenerating}
              className="text-[9px] text-[#5b6577] hover:text-[#45c4b0] transition-colors px-1 disabled:text-[#45c4b0] disabled:cursor-wait"
              title={regenerating ? 'Regenerating…' : 'Regenerate review'}
            >
              <svg className={regenerating ? 'animate-spin' : undefined} width="11" height="11" viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round">
                <path d="M2 8a6 6 0 0 1 10.3-4.2M14 2v4h-4M14 8a6 6 0 0 1-10.3 4.2M2 14v-4h4" />
              </svg>
            </button>
          )}
          <button
            onClick={handleDownload}
            className="text-[9px] text-[#5b6577] hover:text-[#9fb0c6] transition-colors px-1"
            title="Download review"
          >
            <svg width="11" height="11" viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round">
              <path d="M8 2v8m0 0l-3-3m3 3l3-3M3 12h10" />
            </svg>
          </button>
          {onDismiss && (
            <button
              onClick={() => onDismiss(review.id)}
              className="text-[#5b6577] hover:text-[#e6edf7] transition-colors text-[14px] leading-none px-0.5"
            >
              &times;
            </button>
          )}
        </div>
      </div>

      {/* Snippet */}
      <div className="bg-[#111823] border border-[#232c3c] rounded-md p-2 mb-2">
        <pre
          className={`text-[10px] text-[#7a869a] whitespace-pre ${expanded ? 'max-h-none overflow-x-auto' : 'max-h-12 overflow-hidden'}`}
          style={{ fontFamily: "'IBM Plex Mono', monospace" }}
        >
          {expanded ? review.snippet : review.snippet.slice(0, 150)}{!expanded && review.snippet.length > 150 ? '...' : ''}
        </pre>
      </div>

      {/* Summary */}
      <div className="bg-[#0a0e14] border border-[#1e2736] rounded-md p-2.5">
        <span
          className="text-[10px] text-[#45c4b0] uppercase tracking-wider block mb-1.5"
          style={{ fontFamily: "'IBM Plex Mono', monospace" }}
        >
          {regenerating ? 'Regenerating…' : 'Business Logic'}
        </span>
        {regenerating ? (
          liveText ? (
            <StreamingText text={liveText} className="text-[11px] text-[#c9d4e3] leading-relaxed max-h-60" />
          ) : (
            <div className="text-[11px] text-[#5b6577] flex items-center gap-2">
              <span className="w-3 h-3 border-2 border-[#45c4b0] border-t-transparent rounded-full animate-spin" />
              Analyzing…
            </div>
          )
        ) : (
          <div className={`relative text-[11px] text-[#dbe4f0] leading-relaxed break-words ${expanded ? '' : 'max-h-[4.75rem] overflow-hidden'}`}>
            {renderReviewMarkdown(review.summary, (t, k) => <span key={k}>{renderSummaryWithRefs(t, onHighlightLines, refContext)}</span>)}
            {!expanded && review.summary.length > 200 && (
              <div className="pointer-events-none absolute inset-x-0 bottom-0 h-6 bg-gradient-to-t from-[#0a0e14] to-transparent" />
            )}
          </div>
        )}
      </div>

      {/* Expand toggle */}
      {(!expanded && (review.snippet.length > 150 || review.summary.length > 200)) && (
        <button
          onClick={() => setExpanded(true)}
          className="mt-1.5 text-[9px] text-[#5b6577] hover:text-[#9fb0c6] transition-colors"
          style={{ fontFamily: "'IBM Plex Mono', monospace" }}
        >
          Show more
        </button>
      )}
      {expanded && (
        <button
          onClick={() => setExpanded(false)}
          className="mt-1.5 text-[9px] text-[#5b6577] hover:text-[#9fb0c6] transition-colors"
          style={{ fontFamily: "'IBM Plex Mono', monospace" }}
        >
          Show less
        </button>
      )}
    </div>
  );
}

// ---------------------------------------------------------------------------
// Types
// ---------------------------------------------------------------------------
interface FileEntry {
  name: string;
  path: string;
  loc: number;
  type: 'cbl' | 'cpy' | 'jcl' | 'bms' | 'other';
}

interface FolderEntry {
  name: string;
  children: FileEntry[];
}

interface SourceFile {
  path: string;
  name: string;
  ext: string;
  type: string;
  content: string;
}

// ---------------------------------------------------------------------------
// Map the scanner's file type to the tree's display type. Only COBOL programs
// map to 'cbl' (they get the BRD action); new mainframe artifacts such as DDL,
// CSD or IMS definitions are 'other' instead of being mistaken for programs.
// ---------------------------------------------------------------------------
function fileTypeFor(src: SourceFile): FileEntry['type'] {
  switch (src.type) {
    case 'program': return 'cbl';
    case 'copybook': return 'cpy';
    case 'job': return 'jcl';
    case 'screen': return 'bms';
    default: return 'other';
  }
}

// ---------------------------------------------------------------------------
// Build file tree from source files
// ---------------------------------------------------------------------------
function buildFileTree(sources: SourceFile[]): FolderEntry[] {
  const folders = new Map<string, FileEntry[]>();

  for (const src of sources) {
    const dir = folderOf(src.path);

    if (!folders.has(dir)) {
      folders.set(dir, []);
    }

    const fileType = fileTypeFor(src);

    folders.get(dir)!.push({
      name: src.path.split('/').pop() || src.name,
      path: src.path,
      loc: countLines(src.content),
      type: fileType,
    });
  }

  return Array.from(folders.entries())
    .sort(([a], [b]) => a.localeCompare(b))
    .map(([name, children]) => ({
      name,
      children: children.sort((a, b) => a.name.localeCompare(b.name)),
    }));
}

function folderOf(path: string): string {
  const lastSlash = path.lastIndexOf('/');
  return lastSlash >= 0 ? path.substring(0, lastSlash) : '.';
}

// ---------------------------------------------------------------------------
// File tree (memoised: a click redraws only the folders and rows it changes)
// ---------------------------------------------------------------------------
const FileTreeRow = memo(function FileTreeRow({ file, selected, brdActive, edited, draft, onSelect, onBrd }: {
  file: FileEntry;
  selected: boolean;
  brdActive: boolean;
  edited: boolean;
  draft: boolean;
  onSelect: (path: string) => void;
  onBrd: (path: string) => void;
}) {
  return (
    <div className="group flex items-center">
      <button
        onClick={() => onSelect(file.path)}
        className={`flex items-center justify-between flex-1 min-w-0 pl-7 pr-1 py-1 text-left transition-colors ${
          selected
            ? 'bg-[#182233] text-[#e6edf7]'
            : 'text-[#9fb0c6] hover:bg-[#111823]'
        }`}
      >
        <span
          className="text-[11px] truncate"
          style={{ fontFamily: "'IBM Plex Mono', monospace" }}
        >
          {file.name}
          {edited && (
            <span className="ml-1.5 text-[9px] text-[#d29922]" title="Edited in this session (not on GitHub)">edited</span>
          )}
          {draft && (
            <span className="ml-1.5 text-[9px] text-[#58b0ff]" title="Unapplied changes: open the file to Apply edits or Discard">draft</span>
          )}
        </span>
        <span
          className="text-[9px] text-[#5b6577] ml-2 shrink-0"
          style={{ fontFamily: "'IBM Plex Mono', monospace" }}
        >
          {file.loc.toLocaleString()}
        </span>
      </button>
      {file.type === 'cbl' && (
        <button
          onClick={(e) => {
            e.stopPropagation();
            onBrd(file.path);
          }}
          className={`text-[9px] px-1.5 pr-2 py-1 transition-all shrink-0 ${
            brdActive
              ? 'opacity-100 text-[#0a0e14] bg-[#45c4b0] rounded-sm'
              : 'opacity-0 group-hover:opacity-100 text-[#45c4b0] hover:text-[#3aad9c]'
          }`}
          style={{ fontFamily: "'IBM Plex Mono', monospace" }}
          title={brdActive ? 'Close BRD panel' : 'Generate Business Requirements Document'}
        >
          BRD
        </button>
      )}
    </div>
  );
});

// selectedPath / brdActivePath are passed only to the folder that contains them (else ''), and
// editedPaths / draftPaths hold only this folder's paths (newline-joined), so other folders keep
// equal props and skip redrawing.
const FileTreeFolder = memo(function FileTreeFolder({
  folder, expanded, selectedPath, brdActivePath, editedPaths, draftPaths, onToggle, onSelect, onBrd,
}: {
  folder: FolderEntry;
  expanded: boolean;
  selectedPath: string;
  brdActivePath: string;
  editedPaths: string;
  draftPaths: string;
  onToggle: (name: string) => void;
  onSelect: (path: string) => void;
  onBrd: (path: string) => void;
}) {
  const edited = useMemo(() => new Set(editedPaths.split('\n')), [editedPaths]);
  const drafts = useMemo(() => new Set(draftPaths.split('\n')), [draftPaths]);
  return (
    <div>
      <button
        onClick={() => onToggle(folder.name)}
        className="flex items-center gap-1.5 w-full px-3 py-1 text-left hover:bg-[#111823] transition-colors"
      >
        <span className="text-[10px] text-[#5b6577]">
          {expanded ? '▾' : '▸'}
        </span>
        <span
          className="text-[11px] text-[#7a869a]"
          style={{ fontFamily: "'IBM Plex Mono', monospace" }}
        >
          {folder.name}/
        </span>
      </button>
      {expanded && folder.children.map(file => (
        <FileTreeRow
          key={file.path}
          file={file}
          selected={selectedPath === file.path}
          brdActive={brdActivePath === file.path}
          edited={edited.has(file.path)}
          draft={drafts.has(file.path)}
          onSelect={onSelect}
          onBrd={onBrd}
        />
      ))}
    </div>
  );
});

// ---------------------------------------------------------------------------
// Syntax highlighting: cobolHighlight.tsx (colours whole files, see lineHighlights)
// ---------------------------------------------------------------------------

interface ReviewWorkspaceProps {
  repoUrl: string;
  initialSources: SourceFile[];
  initialCached: boolean;
  commitSha: string;
  commitDate: string;
  branch: string;
  scanSummary?: ScanSummaryData | null;
  onDisconnect: () => void;
}

// ---------------------------------------------------------------------------
// Component
// ---------------------------------------------------------------------------
export function ReviewWorkspace({ repoUrl, initialSources, initialCached, commitSha, commitDate, branch, scanSummary, onDisconnect }: ReviewWorkspaceProps) {
  const { testingMode } = useTestingMode();
  // Derived data from pre-fetched sources
  const fileTree = useMemo(() => buildFileTree(initialSources), [initialSources]);
  const initialFileContents = useMemo(() => {
    const map: Record<string, string> = {};
    for (const src of initialSources) {
      map[src.path] = src.content;
    }
    return map;
  }, [initialSources]);
  const [fileContents, setFileContents] = useState<Record<string, string>>(initialFileContents);
  // The commit the workspace's code comes from; moves forward after "Fetch & Regenerate".
  const [currentCommitSha, setCurrentCommitSha] = useState(commitSha);
  // Its date, and whether the code came from the local copy (also updated by "Fetch & Regenerate")
  const [currentCommitDate, setCurrentCommitDate] = useState(commitDate);
  const [sourcesFromCache, setSourcesFromCache] = useState(initialCached);
  // Code as last fetched from GitHub, so files saved in Edit mode can be told apart.
  const fetchedContents = useRef<Record<string, string>>(initialFileContents);

  // Default to first file
  const firstFile = fileTree[0]?.children[0]?.path || '';
  const [selectedFile, setSelectedFile] = useState<string>(firstFile);
  // Folders start closed: drawing every row of a large repository at once freezes the page.
  const [expandedFolders, setExpandedFolders] = useState<Set<string>>(() => new Set());
  const [selectedText, setSelectedText] = useState('');
  const [selectedLineRange, setSelectedLineRange] = useState<{ start: number; end: number } | null>(null);
  // Latest selection, readable from async handlers (e.g. when a review finishes)
  const selectedLineRangeRef = useRef<{ start: number; end: number } | null>(null);
  useEffect(() => { selectedLineRangeRef.current = selectedLineRange; }, [selectedLineRange]);
  // Where the current selection is (drives the magnified selection card)
  const [reviewButtonPos, setReviewButtonPos] = useState<SelectionPopup | null>(null);
  const [reviews, setReviews] = useState<ReviewEntry[]>([]);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const codeRef = useRef<HTMLPreElement>(null);
  const editorScrollRef = useRef<HTMLDivElement>(null);
  const nextId = useRef(1);

  // BRD state
  const [brdModalOpen, setBrdModalOpen] = useState(false);
  const [brdLoading, setBrdLoading] = useState(false);
  const [brdLoadingStage, setBrdLoadingStage] = useState('');
  const [brdLoadingDetail, setBrdLoadingDetail] = useState('');
  const [brdError, setBrdError] = useState<string | null>(null);
  const [brdErrorRetryable, setBrdErrorRetryable] = useState(false);
  const [brdData, setBrdData] = useState<BrdData | null>(null);
  const [brdFilePath, setBrdFilePath] = useState('');
  const [brdCached, setBrdCached] = useState(false);
  const [brdFromEdits, setBrdFromEdits] = useState(false);

  const [brdGeneratedAt, setBrdGeneratedAt] = useState<string>('');
  // When the shown BRD finished in this browser (exports use it if the server recorded no time)
  const [brdCompletedAt, setBrdCompletedAt] = useState<string>('');
  // Progress while BRD sections stream in, and sections that could not be generated
  const [brdProgress, setBrdProgress] = useState<{ completed: number; total: number } | null>(null);
  const [brdFailedSections, setBrdFailedSections] = useState<string[]>([]);
  // Identifies the latest BRD request so a superseded one cannot overwrite it
  const brdRequestId = useRef(0);

  // Review text shown while it is being written (updated at most once per frame)
  const [streamingText, setStreamingText] = useState('');
  const streamFrame = useRef<number | null>(null);
  const pendingStreamText = useRef('');
  const showStreamingText = useCallback((text: string) => {
    pendingStreamText.current = text;
    if (streamFrame.current === null) {
      streamFrame.current = requestAnimationFrame(() => {
        streamFrame.current = null;
        setStreamingText(pendingStreamText.current);
      });
    }
  }, []);
  const clearStreamingText = useCallback(() => {
    if (streamFrame.current !== null) cancelAnimationFrame(streamFrame.current);
    streamFrame.current = null;
    pendingStreamText.current = '';
    setStreamingText('');
  }, []);
  useEffect(() => () => {
    if (streamFrame.current !== null) cancelAnimationFrame(streamFrame.current);
  }, []);

  // Reviews being regenerated: id -> text of the new version so far. The ref
  // is the guard (updated synchronously, so a second click is always ignored).
  const [regenerating, setRegenerating] = useState<Record<number, string>>({});
  const regeneratingIds = useRef<Set<number>>(new Set());
  const regenPending = useRef<Record<number, string>>({});
  const regenFrame = useRef<number | null>(null);
  const showRegenText = useCallback((id: number, text: string) => {
    regenPending.current[id] = text;
    if (regenFrame.current === null) {
      regenFrame.current = requestAnimationFrame(() => {
        regenFrame.current = null;
        const pending = regenPending.current;
        regenPending.current = {};
        setRegenerating(prev => {
          const next = { ...prev };
          for (const [key, value] of Object.entries(pending)) {
            if (Number(key) in next) next[Number(key)] = value;
          }
          return next;
        });
      });
    }
  }, []);
  useEffect(() => () => {
    if (regenFrame.current !== null) cancelAnimationFrame(regenFrame.current);
  }, []);

  // Freshness check state
  const [brdUpdateAvailable, setBrdUpdateAvailable] = useState(false);
  const [brdLatestCommitInfo, setBrdLatestCommitInfo] = useState<{ sha: string; date: string; message: string } | null>(null);
  // "Fetch & Regenerate": fetching the latest code, and the outcome message if it did not regenerate
  const [brdFetching, setBrdFetching] = useState(false);
  const [brdFetchMessage, setBrdFetchMessage] = useState<{ kind: 'error' | 'info'; text: string } | null>(null);

  // Edit mode state
  const [editMode, setEditMode] = useState(false);
  const [editedContent, setEditedContent] = useState<Record<string, string>>({});
  const [saveConfirmation, setSaveConfirmation] = useState(false);

  // Search state
  const [searchOpen, setSearchOpen] = useState(false);
  const [searchQuery, setSearchQuery] = useState('');
  const [searchMatchIndex, setSearchMatchIndex] = useState(0);
  const searchInputRef = useRef<HTMLInputElement>(null);

  // Cross-reference state
  const [rightPanelMode, setRightPanelMode] = useState<'reviews' | 'brd'>('reviews');
  const [highlightedLines, setHighlightedLines] = useState<{ start: number; end: number } | null>(null);
  const [activeLineRange, setActiveLineRange] = useState<string | null>(null);
  const lineRefs = useRef<Map<number, HTMLDivElement>>(new Map());
  const brdNavSwitchRef = useRef(false);

  // History tab: past reviews kept in this browser (see reviewHistory.ts)
  const [leftTab, setLeftTab] = useState<LeftPanelTab>('files');
  const [expandedReviewId, setExpandedReviewId] = useState<number | null>(null);
  const historyKey = historyKeyFor(repoUrl, branch);
  const historyIdOf = useReviewHistorySync(historyKey, reviews, fileContents);

  const toggleFolder = useCallback((name: string) => {
    setExpandedFolders(prev => {
      const next = new Set(prev);
      if (next.has(name)) next.delete(name);
      else next.add(name);
      return next;
    });
  }, []);

  const clearSelectionState = useCallback(() => {
    setSelectedText('');
    setSelectedLineRange(null);
    setReviewButtonPos(null);
  }, []);

  // Read the current text selection and turn it into a code line range.
  // Works wherever the mouse is released (the selection may run past the code
  // and is trimmed to it); a line counts only when part of its code (not its
  // line-number gutter) is selected, so a triple-click selects exactly 1 line.
  const readSelection = useCallback(() => {
    const pre = codeRef.current;
    const container = pre?.parentElement;
    const selection = window.getSelection();
    if (!pre || !container || !selection || selection.rangeCount === 0 || selection.isCollapsed) {
      clearSelectionState();
      return;
    }
    const range = selection.getRangeAt(0);
    if (!range.intersectsNode(pre)) {
      clearSelectionState();
      return;
    }

    // The part of the selection inside one line's code span
    const codeRangeIn = (lineEl: Element): Range | null => {
      const code = lineEl.lastElementChild;
      if (!code) return null;
      const r = document.createRange();
      r.selectNodeContents(code);
      if (range.compareBoundaryPoints(Range.START_TO_START, r) > 0) r.setStart(range.startContainer, range.startOffset);
      if (range.compareBoundaryPoints(Range.END_TO_END, r) < 0) r.setEnd(range.endContainer, range.endOffset);
      return r.collapsed ? null : r;
    };

    const hit = Array.from(pre.querySelectorAll<HTMLElement>('[data-line]')).filter(el => range.intersectsNode(el));
    let first = 0;
    let last = hit.length - 1;
    while (first <= last && !codeRangeIn(hit[first])) first++;
    while (last >= first && !codeRangeIn(hit[last])) last--;
    if (first > last) {
      clearSelectionState();
      return;
    }
    const lines = hit.slice(first, last + 1);
    const text = lines.map(el => codeRangeIn(el)?.toString() ?? '').join('\n');
    if (!text.trim()) {
      clearSelectionState();
      return;
    }
    const startLine = Number(lines[0].dataset.line);
    const endLine = Number(lines[lines.length - 1].dataset.line);

    // Where the mouse was released: end of a downward selection, start of an
    // upward one. The magnified card is placed next to it.
    const backward =
      selection.focusNode === range.startContainer && selection.focusOffset === range.startOffset;
    const firstRange = codeRangeIn(lines[0]);
    const lastRange = codeRangeIn(lines[lines.length - 1]);
    const edgeRange = backward ? firstRange : lastRange;
    const edgeRects = edgeRange?.getClientRects();
    const box = container.getBoundingClientRect();
    const edgeRect = edgeRects && edgeRects.length > 0
      ? (backward ? edgeRects[0] : edgeRects[edgeRects.length - 1])
      : (backward ? lines[0] : lines[lines.length - 1]).getBoundingClientRect();
    const x = (backward ? edgeRect.left : edgeRect.right) - box.left + container.scrollLeft;
    const selTop = lines[0].getBoundingClientRect().top - box.top + container.scrollTop;
    const selBottom = lines[lines.length - 1].getBoundingClientRect().bottom - box.top + container.scrollTop;

    // Selected columns on the first and last line (to highlight exactly what is selected)
    const colOf = (lineEl: Element, node: Node, offset: number) => {
      const r = document.createRange();
      r.selectNodeContents(lineEl.lastElementChild as Node);
      r.setEnd(node, offset);
      return r.toString().length;
    };
    const startCol = firstRange ? colOf(lines[0], firstRange.startContainer, firstRange.startOffset) : 0;
    const endCol = lastRange ? colOf(lines[lines.length - 1], lastRange.endContainer, lastRange.endOffset) : 0;

    setSelectedText(text);
    setSelectedLineRange({ start: startLine, end: endLine });
    setReviewButtonPos({ selTop, selBottom, x, startCol, endCol });
  }, [clearSelectionState]);

  // Re-read the selection whenever a mouse button or a selection key is
  // released anywhere on the page (drags often end outside the code area).
  useEffect(() => {
    const isReviewAction = (target: EventTarget | null) =>
      target instanceof Element && target.closest('[data-review-action]') !== null;
    const onMouseUp = (e: MouseEvent) => {
      if (isReviewAction(e.target)) return; // pressing a Review button keeps the selection
      requestAnimationFrame(readSelection); // let the browser finish the selection first
    };
    const onKeyUp = (e: KeyboardEvent) => {
      if (e.shiftKey || ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'a')) {
        requestAnimationFrame(readSelection);
      }
    };
    // Starting a new selection in the code hides the previous magnified card.
    const onMouseDown = (e: MouseEvent) => {
      if (e.button === 0 && codeRef.current?.contains(e.target as Node)) setReviewButtonPos(null);
    };
    document.addEventListener('mouseup', onMouseUp);
    document.addEventListener('keyup', onKeyUp);
    document.addEventListener('mousedown', onMouseDown);
    return () => {
      document.removeEventListener('mouseup', onMouseUp);
      document.removeEventListener('keyup', onKeyUp);
      document.removeEventListener('mousedown', onMouseDown);
    };
  }, [readSelection]);

  // Ctrl+F / Cmd+F to open search
  useEffect(() => {
    const handleKeyDown = (e: KeyboardEvent) => {
      if ((e.metaKey || e.ctrlKey) && e.key === 'f') {
        e.preventDefault();
        setSearchOpen(true);
        setTimeout(() => searchInputRef.current?.focus(), 0);
      }
      if (e.key === 'Escape' && searchOpen) {
        setSearchOpen(false);
        setSearchQuery('');
        setSearchMatchIndex(0);
      }
    };
    document.addEventListener('keydown', handleKeyDown);
    return () => document.removeEventListener('keydown', handleKeyDown);
  }, [searchOpen]);

  // Go to lines in a file (review and BRD links): switch to that file without
  // clearing the highlight, then scroll once its lines have rendered.
  const [pendingScroll, setPendingScroll] = useState<{ file: string; line: number } | null>(null);
  const goToLines = useCallback((filePath: string, start: number, end: number) => {
    const file = filePath || selectedFile;
    if (file !== selectedFile) {
      brdNavSwitchRef.current = true;
      setSelectedFile(file);
    }
    setHighlightedLines({ start, end });
    setPendingScroll({ file, line: start });
  }, [selectedFile]);

  useEffect(() => {
    if (!pendingScroll || pendingScroll.file !== selectedFile) return;
    const el = lineRefs.current.get(pendingScroll.line);
    if (el) el.scrollIntoView({ behavior: 'smooth', block: 'center' });
    setPendingScroll(null);
  }, [pendingScroll, selectedFile]);

  // Navigate to lines from a BRD cross-reference chip
  const handleNavigateToLines = useCallback((linesStr: string) => {
    const match = linesStr.match(/^(\d+)(?:\s*-\s*(\d+))?$/);
    if (!match) return;
    const start = parseInt(match[1], 10);
    const end = match[2] ? parseInt(match[2], 10) : start;

    // In the BRD's file (switching to it if viewing a different one)
    goToLines(brdFilePath ?? '', start, end);
    setActiveLineRange(linesStr);

    // Auto-clear after 8 seconds
    const timerId = setTimeout(() => {
      setHighlightedLines(prev => {
        // Only clear if it's still the same highlight
        if (prev && prev.start === start && prev.end === end) {
          setActiveLineRange(null);
          return null;
        }
        return prev;
      });
    }, 8000);

    return () => clearTimeout(timerId);
  }, [brdFilePath, goToLines]);

  // Clear highlights when selected file changes, and reopen the editor if that file has a draft
  // (skip both if the switch was triggered by a line-reference link, which shows the code)
  useEffect(() => {
    if (brdNavSwitchRef.current) {
      brdNavSwitchRef.current = false;
      setEditMode(false);
      return;
    }
    setHighlightedLines(null);
    setActiveLineRange(null);
    setEditMode(hasDraftRef.current(selectedFile));
  }, [selectedFile]);

  // Overlay review cards (stacked on the editor)
  const [overlayReviews, setOverlayReviews] = useState<ReviewEntry[]>([]);
  // Review progress and results float over the code only while the BRD panel hides the
  // review list; otherwise they appear once, in the side panel, and nothing covers the code.
  const reviewListVisible = rightPanelMode === 'reviews';
  const reviewListVisibleRef = useRef(reviewListVisible);
  reviewListVisibleRef.current = reviewListVisible;
  useEffect(() => {
    if (reviewListVisible) setOverlayReviews([]); // now in the list
  }, [reviewListVisible]);

  const dismissOverlayReview = useCallback((id: number) => {
    setOverlayReviews(prev => prev.filter(r => r.id !== id));
  }, []);

  // The last failed review or regenerate, so Retry can run it again
  type FailedAction =
    | { kind: 'review'; snippet: string; filePath: string; startLine: number; endLine: number }
    | { kind: 'regenerate'; review: ReviewEntry };
  const [failure, setFailure] = useState<{ message: string; retryable: boolean; action: FailedAction } | null>(null);
  const reportReviewError = useCallback((e: unknown, action: FailedAction) => {
    const err = toRequestError(e);
    setError(err.message);
    setFailure({ message: err.message, retryable: err.retryable, action });
  }, []);
  const dismissError = useCallback(() => {
    setError(null);
    setFailure(null);
  }, []);

  const handleReview = useCallback(async () => {
    if (!selectedText) return;

    // The selection only decides WHICH lines are reviewed; the text is taken
    // from the file itself. selection.toString() drops blank lines and the
    // first line's indentation, which shifted every later line number.
    if (!selectedLineRange) {
      setError('Select code inside the editor to review it.');
      setReviewButtonPos(null);
      return;
    }
    const startLine = selectedLineRange.start;
    const endLine = selectedLineRange.end;
    const fileLines = splitLines(fileContents[selectedFile] ?? '');
    const snippet = fileLines.slice(startLine - 1, endLine).join('\n');
    if (!snippet.trim()) return;

    setLoading(true);
    setError(null);
    setReviewButtonPos(null);

    // Highlight the selected lines immediately
    setHighlightedLines({ start: startLine, end: endLine });

    clearStreamingText();
    try {
      const summary = await fetchReviewSummary({
        snippet,
        file_path: selectedFile,
        repo_url: repoUrl,
        start_line: startLine,
        ...(testingMode && { testing_mode: true }),
      }, showStreamingText);
      const data = { summary };

      const entry: ReviewEntry = {
        id: nextId.current++,
        snippet,
        filePath: selectedFile,
        summary: data.summary || 'No summary returned.',
        timestamp: new Date(),
        startLine,
        endLine,
      };

      // Add to both the overlay stack and the side panel history
      if (!reviewListVisibleRef.current) setOverlayReviews(prev => [entry, ...prev]);
      setReviews(prev => [entry, ...prev]);

      // Clear the reviewed selection, but keep a newer one the user made while
      // this review was running so it can be reviewed next.
      const current = selectedLineRangeRef.current;
      const selectedOtherLines = current !== null && (current.start !== startLine || current.end !== endLine);
      if (!selectedOtherLines) {
        setSelectedText('');
        setSelectedLineRange(null);
        setReviewButtonPos(null);
        window.getSelection()?.removeAllRanges();
      }
    } catch (e) {
      reportReviewError(e, { kind: 'review', snippet, filePath: selectedFile, startLine, endLine });
    } finally {
      setLoading(false);
      clearStreamingText();
    }
  }, [selectedText, selectedFile, repoUrl, selectedLineRange, fileContents, testingMode, clearStreamingText, showStreamingText, reportReviewError]);

  const handleRegenerate = useCallback(async (oldReview: ReviewEntry) => {
    // One regeneration per review: repeated clicks don't start (and pay for) another
    if (regeneratingIds.current.has(oldReview.id)) return;
    regeneratingIds.current.add(oldReview.id);
    setRegenerating(prev => ({ ...prev, [oldReview.id]: '' }));
    setError(null);

    setHighlightedLines({ start: oldReview.startLine, end: oldReview.endLine });

    try {
      const summary = await fetchReviewSummary({
        snippet: oldReview.snippet,
        file_path: oldReview.filePath,
        repo_url: repoUrl,
        start_line: oldReview.startLine,
        ...(testingMode && { testing_mode: true }),
      }, text => showRegenText(oldReview.id, text));
      const data = { summary };

      const updated: ReviewEntry = {
        ...oldReview,
        summary: data.summary || 'No summary returned.',
        timestamp: new Date(),
      };

      setReviews(prev => prev.map(r => r.id === oldReview.id ? updated : r));
      setOverlayReviews(prev => prev.map(r => r.id === oldReview.id ? updated : r));
    } catch (e) {
      reportReviewError(e, { kind: 'regenerate', review: oldReview });
    } finally {
      regeneratingIds.current.delete(oldReview.id);
      delete regenPending.current[oldReview.id];
      setRegenerating(prev => {
        const next = { ...prev };
        delete next[oldReview.id];
        return next;
      });
    }
  }, [repoUrl, testingMode, showRegenText, reportReviewError]);

  // Run a failed new review again (same lines and code; the selection may be gone)
  const retryReview = useCallback(async (action: Extract<FailedAction, { kind: 'review' }>) => {
    setLoading(true);
    setError(null);
    setFailure(null);
    setHighlightedLines({ start: action.startLine, end: action.endLine });
    clearStreamingText();
    try {
      const summary = await fetchReviewSummary({
        snippet: action.snippet,
        file_path: action.filePath,
        repo_url: repoUrl,
        start_line: action.startLine,
        ...(testingMode && { testing_mode: true }),
      }, showStreamingText);
      const entry: ReviewEntry = {
        id: nextId.current++,
        snippet: action.snippet,
        filePath: action.filePath,
        summary: summary || 'No summary returned.',
        timestamp: new Date(),
        startLine: action.startLine,
        endLine: action.endLine,
      };
      if (!reviewListVisibleRef.current) setOverlayReviews(prev => [entry, ...prev]);
      setReviews(prev => [entry, ...prev]);
    } catch (e) {
      reportReviewError(e, action);
    } finally {
      setLoading(false);
      clearStreamingText();
    }
  }, [repoUrl, testingMode, clearStreamingText, showStreamingText, reportReviewError]);

  const canRetry = !!failure && failure.retryable && failure.message === error;
  const handleRetry = useCallback(() => {
    if (!failure) return;
    const { action } = failure;
    setError(null);
    setFailure(null);
    if (action.kind === 'review') retryReview(action);
    else handleRegenerate(action.review);
  }, [failure, retryReview, handleRegenerate]);


  /**
   * Show the BRD for `filePath` (cached or newly generated). `regenerate` passes
   * code and a commit that are not in state yet (just fetched) and skips the
   * cached-BRD pre-check.
   */
  const generateBrd = useCallback(async (
    filePath: string,
    regenerate?: { content: string; commitSha: string },
  ) => {
    const programContent = regenerate?.content ?? fileContents[filePath];
    const programCommit = regenerate?.commitSha ?? currentCommitSha;
    if (!programContent) return;
    // Edited in this session (differs from the code last fetched from GitHub)?
    const edited = filePath in fetchedContents.current && programContent !== fetchedContents.current[filePath];

    // Switch to BRD panel and ensure the file is selected
    setSelectedFile(filePath);
    setBrdFilePath(filePath);
    setBrdData(null);
    setBrdError(null);
    setBrdCached(false);
    setBrdFromEdits(false);
    setBrdProgress(null);
    setBrdFailedSections([]);
    const requestId = ++brdRequestId.current;
    const isCurrent = () => brdRequestId.current === requestId;
    setBrdLoading(true);
    setBrdLoadingStage(regenerate ? 'Regenerating BRD from the latest code...' : 'Checking for cached BRD...');
    setBrdLoadingDetail(regenerate ? 'Sections appear here as each one is ready' : '');
    setRightPanelMode('brd');
    setHighlightedLines(null);
    setActiveLineRange(null);

    try {
      // Pre-check: does a cached BRD exist for this file? (Not when regenerating.)
      // Cache only: GitHub is asked once, after the BRD is shown.
      let hasCachedBrd = false;
      let cachedGeneratedAt = '';
      if (!regenerate) try {
        const checkResp = await fetch('/api/demystifier/program-brd/check-freshness', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ repo_url: repoUrl, branch, file_path: filePath, program_content: programContent, cache_only: true }),
        });
        if (checkResp.ok) {
          const checkData = await checkResp.json();
          hasCachedBrd = checkData.has_cached_brd === true;
          cachedGeneratedAt = checkData.cached_generated_at || '';
        }
      } catch {
        // Pre-check failure is non-fatal
      }

      if (regenerate) {
        // Stage message already set above
      } else if (hasCachedBrd) {
        const genDate = cachedGeneratedAt
          ? new Date(cachedGeneratedAt).toLocaleDateString(undefined, { month: 'short', day: 'numeric' })
            + ', ' + new Date(cachedGeneratedAt).toLocaleTimeString(undefined, { hour: 'numeric', minute: '2-digit' })
          : '';
        setBrdLoadingStage('Cache found — loading BRD...');
        setBrdLoadingDetail(
          (genDate ? `Generated ${genDate}` : 'Cached BRD available') + ' · ~1-2s'
        );
      } else {
        setBrdLoadingStage('No cached BRD — generating via AI...');
        setBrdLoadingDetail('Sections appear here as each one is ready');
      }
      if (!isCurrent()) return;

      const programName = filePath.split('/').pop() || filePath;
      const programId = programName.replace('.cbl', '').replace('.CBL', '');
      const data = await fetchProgramBrd({
        program_content: programContent,
        file_path: filePath,
        repo_url: repoUrl,
        commit_sha: programCommit,
        branch,
        edited,
        ...(testingMode && { testing_mode: true }),
      }, progress => {
        if (!isCurrent()) return;
        setBrdProgress({ completed: progress.completed, total: progress.total });
        if (progress.error !== undefined) {
          setBrdFailedSections(prev => [...prev, progress.key]);
          return;
        }
        // Show each section as soon as it arrives
        setBrdData(prev => ({
          program_id: prev?.program_id ?? programId,
          program_name: prev?.program_name ?? programName,
          sections: orderBrdSections({ ...(prev?.sections ?? {}), [progress.key]: progress.value }),
        }));
      });
      if (!isCurrent()) return;

      if (data.brd) {
        setBrdFailedSections(Object.keys(data.failed_sections ?? {}));
        setBrdData(data.brd);
        setBrdCached(data.cached ?? false);
        setBrdFromEdits(data.from_edits ?? edited);
        setBrdGeneratedAt(data.generated_at ?? '');
        setBrdCompletedAt(new Date().toISOString());
        setBrdUpdateAvailable(false);
        setBrdLatestCommitInfo(null);

        // Auto-check freshness when serving GitHub's code from cache
        if (data.cached && !(data.from_edits ?? edited)) {
          fetch('/api/demystifier/program-brd/check-freshness', {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ repo_url: repoUrl, branch, file_path: filePath, program_content: programContent }),
          })
            .then(r => r.ok ? r.json() : null)
            .then(freshness => {
              if (freshness && freshness.updates_available) {
                setBrdUpdateAvailable(true);
                setBrdLatestCommitInfo({
                  sha: freshness.latest_commit_sha,
                  date: freshness.latest_commit_date,
                  message: freshness.latest_commit_message,
                });
              }
            })
            .catch(() => { /* freshness check is best-effort */ });
        }
      } else {
        setBrdError('No BRD data returned from API');
      }
    } catch (e) {
      if (isCurrent()) {
        const err = toRequestError(e);
        setBrdError(err.message);
        setBrdErrorRetryable(err.retryable);
      }
    } finally {
      if (isCurrent()) {
        setBrdLoading(false);
        setBrdProgress(null);
      }
    }
  }, [repoUrl, currentCommitSha, branch, fileContents, testingMode]);

  // BRD button: opens the BRD, or closes the panel if this file's BRD is already open
  const handleGenerateBrd = useCallback(async (filePath: string) => {
    if (rightPanelMode === 'brd' && brdFilePath === filePath) {
      setRightPanelMode('reviews');
      setHighlightedLines(null);
      setActiveLineRange(null);
      return;
    }
    setBrdFetchMessage(null);
    await generateBrd(filePath);
  }, [rightPanelMode, brdFilePath, generateBrd]);

  // Close BRD panel and return to reviews
  const handleCloseBrdPanel = useCallback(() => {
    setRightPanelMode('reviews');
    setHighlightedLines(null);
    setActiveLineRange(null);
  }, []);

  // Open full BRD modal from the cross-ref panel
  const handleOpenFullBrd = useCallback(() => {
    setBrdModalOpen(true);
  }, []);

  // "Fetch & Regenerate": fetch the latest code from GitHub, move the workspace
  // to it, then regenerate this program's BRD from it. The current BRD stays
  // visible until the new one starts; on failure it stays and the banner remains.
  // Open a past review from the History tab: show it expanded in the side
  // panel, switch to its file and highlight its lines.
  const handleOpenHistoryEntry = useCallback((h: ReviewHistoryEntry) => {
    const id = nextId.current++;
    const content = fileContents[h.filePath];
    const snippet = h.snippet
      ?? (content !== undefined ? linesOf(content, h.startLine, h.endLine) : '(code not stored)');
    setReviews(prev => [
      { id, historyId: h.id, snippet, filePath: h.filePath, summary: h.summary,
        timestamp: new Date(h.createdAt), startLine: h.startLine, endLine: h.endLine },
      ...prev.filter(r => historyIdOf(r) !== h.id),
    ]);
    setExpandedReviewId(id);
    setRightPanelMode('reviews');
    if (content === undefined) return;
    setActiveLineRange(null);
    goToLines(h.filePath, h.startLine, h.endLine);
  }, [fileContents, historyIdOf, goToLines]);

  const handleFetchAndRegenerate = useCallback(async () => {
    const filePath = brdFilePath;
    if (!filePath || brdFetching) return;
    setBrdFetching(true);
    setBrdFetchMessage(null);
    try {
      const resp = await postJson('/api/demystifier/sources', { repo_url: repoUrl, branch });
      if (!resp.ok) throw await responseError(resp, 'Could not fetch the latest code');
      const data = await resp.json();
      const sources: { path: string; content: string }[] = data.sources || [];
      const latestCommit: string = data.commit_sha || '';
      if (sources.length === 0 || !latestCommit || latestCommit === 'unknown') {
        throw new Error('GitHub did not return the latest code. Please try again.');
      }

      if (latestCommit === currentCommitSha) {
        // Nothing newer on GitHub: keep the current BRD, spend nothing.
        setBrdUpdateAvailable(false);
        setBrdLatestCommitInfo(null);
        setBrdFetchMessage({ kind: 'info', text: 'Already up to date: GitHub has no newer code for this repository.' });
        return;
      }

      // Take GitHub's version of every file, except files saved in Edit mode.
      const merged = { ...fileContents };
      for (const src of sources) {
        const savedEdit = src.path in fileContents && fileContents[src.path] !== fetchedContents.current[src.path];
        if (!savedEdit) merged[src.path] = src.content;
        fetchedContents.current[src.path] = src.content;
      }
      const content = merged[filePath];
      if (!content) throw new Error(`${filePath} is no longer in the repository.`);

      setFileContents(merged);
      setCurrentCommitSha(latestCommit);
      setCurrentCommitDate(typeof data.commit_date === 'string' ? data.commit_date : '');
      setSourcesFromCache(data.cached === true);
      setBrdUpdateAvailable(false);
      setBrdLatestCommitInfo(null);
      setBrdFetching(false);
      await generateBrd(filePath, { content, commitSha: latestCommit });
    } catch (e) {
      setBrdFetchMessage({ kind: 'error', text: e instanceof Error ? e.message : 'Could not fetch the latest code' });
    } finally {
      setBrdFetching(false);
    }
  }, [brdFilePath, brdFetching, repoUrl, branch, currentCommitSha, fileContents, generateBrd]);

  // Apply edits to this session only. Nothing is stored on the server: edits
  // there were shared by every user and never read back, and BRDs of edited
  // code are cached separately (by content), so they can't pass as GitHub's.
  const handleSaveCode = useCallback(() => {
    if (!selectedFile || editedContent[selectedFile] === undefined) return;
    setFileContents(prev => ({ ...prev, [selectedFile]: editedContent[selectedFile] }));
    setEditMode(false);
    setSaveConfirmation(true);
    setTimeout(() => setSaveConfirmation(false), 3000);
  }, [selectedFile, editedContent]);

  // Put the GitHub version of the open file back (drops applied edits)
  const handleRevertToGithub = useCallback(() => {
    const original = fetchedContents.current[selectedFile];
    if (original === undefined) return;
    setFileContents(prev => ({ ...prev, [selectedFile]: original }));
    setEditedContent(prev => {
      const next = { ...prev };
      delete next[selectedFile];
      return next;
    });
  }, [selectedFile]);

  // Handle discarding edits
  const handleDiscardEdits = useCallback(() => {
    setEditedContent(prev => {
      const next = { ...prev };
      delete next[selectedFile];
      return next;
    });
    setEditMode(false);
  }, [selectedFile]);

  // Handle entering edit mode
  const handleEnterEditMode = useCallback(() => {
    if (!editedContent[selectedFile]) {
      setEditedContent(prev => ({ ...prev, [selectedFile]: fileContents[selectedFile] || '' }));
    }
    setEditMode(true);
  }, [selectedFile, editedContent, fileContents]);

  const hasUnsavedChanges = editMode && editedContent[selectedFile] !== fileContents[selectedFile];
  const isEdited = (path: string) =>
    path in fetchedContents.current && fileContents[path] !== undefined && fileContents[path] !== fetchedContents.current[path];
  const selectedFileEdited = isEdited(selectedFile);
  // Typed in the editor but not applied (kept when switching files)
  const hasDraft = (path: string) =>
    editedContent[path] !== undefined && editedContent[path] !== fileContents[path];
  const hasDraftRef = useRef(hasDraft);
  hasDraftRef.current = hasDraft;

  // Edits that exist only in this session. Leaving (Disconnect, switching product) asks first;
  // closing or reloading the tab gets the browser's leave-page prompt.
  const draftCount = Object.keys(editedContent).filter(hasDraft).length;
  const appliedCount = Object.keys(fileContents).filter(isEdited).length;
  const unsavedRef = useRef<UnsavedEdits>({ drafts: 0, applied: 0 });
  unsavedRef.current = { drafts: draftCount, applied: appliedCount };
  const [pendingLeave, setPendingLeave] = useState<{ label: string; leave: () => void; unsaved: UnsavedEdits } | null>(null);
  useEffect(() => setLeaveGuard((proceed, label) => {
    const unsaved = unsavedRef.current;
    if (unsaved.drafts + unsaved.applied === 0) return false;
    setPendingLeave({ label, leave: proceed, unsaved });
    return true;
  }), []);
  const stayOnPage = useCallback(() => setPendingLeave(null), []);
  useEffect(() => {
    if (draftCount + appliedCount === 0) return;
    const warn = (e: BeforeUnloadEvent) => {
      e.preventDefault();
      e.returnValue = '';
    };
    window.addEventListener('beforeunload', warn);
    return () => window.removeEventListener('beforeunload', warn);
  }, [draftCount, appliedCount]);

  // Built once per file version, for checking review line references
  const refContexts = useRef(new Map<string, { text: string; ctx: RefContext }>());
  const refContextFor = useCallback((filePath: string): RefContext | undefined => {
    const text = fileContents[filePath];
    if (text === undefined) return undefined;
    const cached = refContexts.current.get(filePath);
    if (cached && cached.text === text) return cached.ctx;
    const ctx = buildRefContext(text);
    refContexts.current.set(filePath, { text, ctx });
    return ctx;
  }, [fileContents]);

  // What BRD exports state about the shown BRD (same facts as the panel's labels and banner)
  const brdExportInfo = useMemo<BrdExportInfo>(() => ({
    generatedAt: brdGeneratedAt || brdCompletedAt,
    fromEdits: brdFromEdits,
    changedOnGitHub: brdUpdateAvailable && brdLatestCommitInfo ? { date: brdLatestCommitInfo.date ?? '' } : null,
  }), [brdGeneratedAt, brdCompletedAt, brdFromEdits, brdUpdateAvailable, brdLatestCommitInfo]);

  // Each file's scroll position this session (code view and editor). A file opened for the
  // first time starts at the top; returning restores it. Restored before paint; link jumps
  // scroll afterwards (pendingScroll effect), so they still land on their lines.
  const editorRef = useRef<HTMLTextAreaElement>(null);
  const scrollPositions = useRef(new Map<string, { view?: [number, number]; edit?: [number, number] }>());
  // The file whose position scroll events belong to (set before restoring, so a scroll
  // event caused by switching files is never saved under the previous file)
  const scrollFileRef = useRef(selectedFile);
  const rememberScroll = (mode: 'view' | 'edit', el: HTMLElement) => {
    const saved = scrollPositions.current.get(scrollFileRef.current) ?? {};
    saved[mode] = [el.scrollTop, el.scrollLeft];
    scrollPositions.current.set(scrollFileRef.current, saved);
  };
  useLayoutEffect(() => {
    scrollFileRef.current = selectedFile;
    const saved = scrollPositions.current.get(selectedFile);
    const box = codeRef.current?.parentElement;
    if (!editMode && box) {
      const [top, left] = saved?.view ?? [0, 0];
      box.scrollTop = top;
      box.scrollLeft = left;
    }
    const editor = editorRef.current;
    if (editMode && editor) {
      const [top, left] = saved?.edit ?? [0, 0];
      editor.scrollTop = top;
      editor.scrollLeft = left;
    }
  }, [selectedFile, editMode]);
  useEffect(() => {
    const box = codeRef.current?.parentElement;
    if (editMode || !box) return;
    const save = () => {
      const saved = scrollPositions.current.get(scrollFileRef.current) ?? {};
      saved.view = [box.scrollTop, box.scrollLeft];
      scrollPositions.current.set(scrollFileRef.current, saved);
    };
    box.addEventListener('scroll', save, { passive: true });
    return () => box.removeEventListener('scroll', save);
  }, [editMode]);

  const content = fileContents[selectedFile] || '      * File content not available';
  const lines = splitLines(content);
  // Colours for the whole file (SQL blocks span lines; comments depend on the file type)
  const lineHighlights = useMemo(
    () => highlightLines(splitLines(content), codeFileType(selectedFile)),
    [content, selectedFile],
  );
  const lineColourList = useMemo(
    () => lineColours(splitLines(content), codeFileType(selectedFile)),
    [content, selectedFile],
  );
  const colourOfLine = useCallback(
    (_text: string, lineNumber: number) => lineColourList[lineNumber - 1] ?? lineColourList[0] ?? '#9fb0c6',
    [lineColourList],
  );
  const fileEntry = fileTree.flatMap(f => f.children).find(f => f.path === selectedFile);

  // Compute search matches (line numbers that contain the query)
  const searchMatches = useMemo(() => {
    if (!searchQuery) return [];
    const q = searchQuery.toLowerCase();
    const matches: number[] = [];
    lines.forEach((line, i) => {
      if (line.toLowerCase().includes(q)) matches.push(i + 1);
    });
    return matches;
  }, [searchQuery, lines]);

  // Scroll to the current match when it changes
  useEffect(() => {
    if (searchMatches.length > 0) {
      const lineNum = searchMatches[searchMatchIndex];
      const el = lineRefs.current.get(lineNum);
      if (el) el.scrollIntoView({ behavior: 'smooth', block: 'center' });
    }
  }, [searchMatchIndex, searchMatches]);

  // Extract PROGRAM-ID from COBOL source
  const programName = useMemo(() => {
    const match = content.match(/PROGRAM-ID\.\s+([A-Za-z0-9_-]+)/i);
    return match ? match[1] : null;
  }, [content]);

  // File tree props: a stable BRD callback (handleGenerateBrd changes with panel state), and the
  // folders that hold the selected file and the BRD file, so only those folders redraw on a click.
  const generateBrdRef = useRef(handleGenerateBrd);
  generateBrdRef.current = handleGenerateBrd;
  const generateBrdStable = useCallback((path: string) => generateBrdRef.current(path), []);
  const selectedFolder = folderOf(selectedFile);
  const brdActiveFolder = rightPanelMode === 'brd' && brdFilePath ? folderOf(brdFilePath) : null;
  const editedList = Object.keys(fileContents).filter(isEdited);
  const draftList = Object.keys(editedContent).filter(hasDraft);
  const pathsIn = (list: string[], folder: string) => list.filter(p => folderOf(p) === folder).join('\n');

  // Empty state: no sources loaded
  if (initialSources.length === 0) {
    return (
      <div className="flex-1 flex items-center justify-center">
        <div className="text-center">
          <p className="text-[14px] text-[#7a869a] mb-2" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
            No source files found
          </p>
          <p className="text-[12px] text-[#5b6577]" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
            The repository may not contain COBOL files, or they could not be fetched.
          </p>
          <button
            onClick={onDisconnect}
            className="mt-4 px-4 py-2 text-[12px] text-[#45c4b0] border border-[#45c4b0] rounded hover:bg-[#45c4b010] transition-colors"
            style={{ fontFamily: "'IBM Plex Mono', monospace" }}
          >
            Go back
          </button>
        </div>
      </div>
    );
  }

  return (
    <div className="flex-1 flex overflow-hidden">
      {/* Left Sidebar - File Tree */}
      <div className="w-[240px] border-r border-[#1e2736] bg-[#0c1018] flex flex-col">
        <div className="px-3 py-2.5 border-b border-[#1e2736]">
          <div className="flex items-center justify-between">
            <span
              className="text-[10.5px] text-[#5b6577] uppercase tracking-wider"
              style={{ fontFamily: "'IBM Plex Mono', monospace" }}
            >
              Repository
            </span>
            <button
              onClick={() => leaveWithConfirmation(onDisconnect, 'Disconnect anyway')}
              className="text-[10px] text-[#5b6577] hover:text-[#9fb0c6] transition-colors"
              style={{ fontFamily: "'IBM Plex Mono', monospace" }}
            >
              Disconnect
            </button>
          </div>
          <p
            className="text-[11px] text-[#9fb0c6] mt-1 truncate"
            style={{ fontFamily: "'IBM Plex Mono', monospace" }}
          >
            {repoUrl.replace(/^https?:\/\//, '').replace(/^github\.com\//, '').replace(/\/+$/, '').replace(/\.git$/, '')}
          </p>
          <div className="flex items-center gap-1.5 mt-1 flex-wrap">
            <span
              className={`inline-block text-[9px] px-1.5 py-0.5 rounded ${
                sourcesFromCache
                  ? 'text-[#45c4b0] bg-[#45c4b018]'
                  : 'text-[#58b0ff] bg-[#58b0ff18]'
              }`}
              style={{ fontFamily: "'IBM Plex Mono', monospace" }}
              title={sourcesFromCache
                ? 'Loaded from the local copy; GitHub has no newer commit'
                : 'Just downloaded from GitHub'}
            >
              {sourcesFromCache ? 'Cached' : 'Fresh'}
            </span>
            {currentCommitDate && !Number.isNaN(new Date(currentCommitDate).getTime()) ? (
              <span
                className="text-[9px] text-[#5b6577]"
                style={{ fontFamily: "'IBM Plex Mono', monospace" }}
                title={`Last commit: ${new Date(currentCommitDate).toLocaleString()}${
                  currentCommitSha && currentCommitSha !== 'unknown' ? ` (${currentCommitSha.slice(0, 7)})` : ''
                }`}
              >
                Last commit {new Date(currentCommitDate).toLocaleDateString(undefined, { day: 'numeric', month: 'short', year: 'numeric' })}
              </span>
            ) : currentCommitSha && currentCommitSha !== 'unknown' ? (
              <span
                className="text-[9px] text-[#5b6577]"
                style={{ fontFamily: "'IBM Plex Mono', monospace" }}
                title={`Last commit ${currentCommitSha} (date not recorded)`}
              >
                Commit {currentCommitSha.slice(0, 7)}
              </span>
            ) : null}
          </div>
          <ScanSummary summary={scanSummary} />
        </div>

        <ReviewHistoryTabs historyKey={historyKey} tab={leftTab} onTabChange={setLeftTab} />
        {leftTab === 'history' && (
          <ReviewHistoryPanel historyKey={historyKey} fileContents={fileContents} onOpen={handleOpenHistoryEntry} />
        )}

        <div className={`flex-1 overflow-y-auto py-2${leftTab === 'files' ? '' : ' hidden'}`}>
          {fileTree.map(folder => (
            <FileTreeFolder
              key={folder.name}
              folder={folder}
              expanded={expandedFolders.has(folder.name)}
              selectedPath={selectedFolder === folder.name ? selectedFile : ''}
              brdActivePath={brdActiveFolder === folder.name ? brdFilePath : ''}
              editedPaths={pathsIn(editedList, folder.name)}
              draftPaths={pathsIn(draftList, folder.name)}
              onToggle={toggleFolder}
              onSelect={setSelectedFile}
              onBrd={generateBrdStable}
            />
          ))}
        </div>
      </div>

      {/* Center - Code Viewer with text selection */}
      <div className="flex-1 flex flex-col min-w-0 relative">
        <div className="flex items-center h-9 px-3 bg-[#0c1018] border-b border-[#1e2736]">
          <span
            className="text-[11px] text-[#9fb0c6]"
            style={{ fontFamily: "'IBM Plex Mono', monospace" }}
          >
            {selectedFile}
          </span>
          {programName && (
            <span
              className="text-[10px] text-[#45c4b0] ml-3 px-1.5 py-0.5 bg-[#45c4b010] border border-[#45c4b025] rounded"
              style={{ fontFamily: "'IBM Plex Mono', monospace" }}
            >
              {programName}
            </span>
          )}
          {fileEntry && (
            <span
              className="text-[10px] text-[#5b6577] ml-2"
              style={{ fontFamily: "'IBM Plex Mono', monospace" }}
            >
              {fileEntry.loc.toLocaleString()} LOC
            </span>
          )}
          <div className="ml-auto flex items-center gap-2">
            {saveConfirmation && (
              <span
                className="text-[10px] text-[#45c4b0] whitespace-nowrap"
                style={{ fontFamily: "'IBM Plex Mono', monospace" }}
                title="Your edits are used in this session only; nothing is saved to GitHub"
              >
                Applied · this session only
              </span>
            )}
            {selectedFileEdited && !editMode && (
              <>
                <span
                  className="text-[9px] text-[#d29922] px-1.5 py-0.5 rounded border border-[#d2992240] bg-[#d2992210] whitespace-nowrap"
                  style={{ fontFamily: "'IBM Plex Mono', monospace" }}
                  title="Edited in this session only; GitHub's version is unchanged"
                >
                  Edited
                </span>
                <button
                  onClick={handleRevertToGithub}
                  className="text-[10px] text-[#9fb0c6] hover:text-[#e6edf7] px-1.5 py-0.5 rounded transition-colors whitespace-nowrap"
                  style={{ fontFamily: "'IBM Plex Mono', monospace" }}
                  title="Discard the applied edits and show GitHub's version"
                >
                  Revert
                </button>
              </>
            )}
            {editMode ? (
              <>
                <button
                  onClick={handleSaveCode}
                  disabled={!hasUnsavedChanges}
                  title="Use these edits for this session (they are not saved to GitHub)"
                  className={`text-[10px] px-2 py-0.5 rounded transition-colors ${
                    !hasUnsavedChanges
                      ? 'text-[#5b6577] bg-[#1e2736] cursor-not-allowed'
                      : 'text-[#0a0e14] bg-[#45c4b0] hover:bg-[#3aad9c]'
                  }`}
                  style={{ fontFamily: "'IBM Plex Mono', monospace" }}
                >
                  Apply edits
                </button>
                <button
                  onClick={handleDiscardEdits}
                  className="text-[10px] text-[#9fb0c6] hover:text-[#e6edf7] px-2 py-0.5 rounded transition-colors"
                  style={{ fontFamily: "'IBM Plex Mono', monospace" }}
                >
                  Discard
                </button>
              </>
            ) : (
              <>
                {/* Always-visible Review action: enabled while lines are selected */}
                {loading ? (
                  <button
                    data-review-action
                    disabled
                    className="text-[10px] px-2.5 py-0.5 rounded text-[#7a869a] bg-[#1e2736] cursor-not-allowed"
                    style={{ fontFamily: "'IBM Plex Mono', monospace" }}
                    title="A review is in progress"
                  >
                    Analyzing…
                  </button>
                ) : selectedLineRange ? (
                  <button
                    data-review-action
                    onMouseDown={(e) => e.preventDefault()}
                    onClick={() => handleReview()}
                    className="text-[10px] px-2.5 py-0.5 rounded font-semibold text-[#0a0e14] bg-[#45c4b0] hover:bg-[#3aad9c] transition-colors"
                    style={{ fontFamily: "'IBM Plex Mono', monospace" }}
                    title="Get a business logic summary of the selected lines"
                  >
                    {selectedLineRange.start === selectedLineRange.end
                      ? `Review line ${selectedLineRange.start}`
                      : `Review lines ${selectedLineRange.start}–${selectedLineRange.end}`}
                  </button>
                ) : (
                  <span className="text-[10px] text-[#5b6577]" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
                    Select code to review
                  </span>
                )}
                {fileEntry?.type === 'cbl' && (
                  <button
                    onClick={() => handleGenerateBrd(selectedFile)}
                    disabled={brdLoading}
                    className={`text-[10px] px-2.5 py-0.5 rounded transition-colors ${
                      rightPanelMode === 'brd' && brdFilePath === selectedFile
                        ? 'text-[#0a0e14] bg-[#45c4b0] hover:bg-[#3aad9c]'
                        : 'text-[#45c4b0] border border-[#45c4b0] hover:bg-[#45c4b010]'
                    } ${brdLoading ? 'opacity-50 cursor-not-allowed' : ''}`}
                    style={{ fontFamily: "'IBM Plex Mono', monospace" }}
                    title={rightPanelMode === 'brd' && brdFilePath === selectedFile ? 'Close BRD panel' : 'Generate Business Requirements Document'}
                  >
                    {brdLoading && brdFilePath === selectedFile ? 'Generating...' : 'BRD'}
                  </button>
                )}
                <button
                  onClick={handleEnterEditMode}
                  className="text-[10px] text-[#7a869a] hover:text-[#e6edf7] px-2 py-0.5 border border-[#1e2736] rounded hover:border-[#3a4250] transition-colors"
                  style={{ fontFamily: "'IBM Plex Mono', monospace" }}
                >
                  Edit
                </button>
              </>
            )}
          </div>
        </div>

        {/* Search bar */}
        {searchOpen && (
          <div className="flex items-center gap-2 h-8 px-3 bg-[#111823] border-b border-[#1e2736]">
            <svg width="12" height="12" viewBox="0 0 16 16" fill="none" stroke="#5b6577" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round">
              <circle cx="7" cy="7" r="4.5" />
              <path d="M10.5 10.5L14 14" />
            </svg>
            <input
              ref={searchInputRef}
              value={searchQuery}
              onChange={(e) => { setSearchQuery(e.target.value); setSearchMatchIndex(0); }}
              onKeyDown={(e) => {
                if (e.key === 'Enter') {
                  e.preventDefault();
                  if (searchMatches.length > 0) {
                    setSearchMatchIndex(prev => (e.shiftKey ? (prev - 1 + searchMatches.length) % searchMatches.length : (prev + 1) % searchMatches.length));
                  }
                }
                if (e.key === 'Escape') {
                  setSearchOpen(false);
                  setSearchQuery('');
                  setSearchMatchIndex(0);
                }
              }}
              placeholder="Search in file..."
              className="flex-1 bg-transparent text-[11px] text-[#e6edf7] outline-none placeholder-[#3a4250]"
              style={{ fontFamily: "'IBM Plex Mono', monospace" }}
              autoFocus
            />
            {searchQuery && (
              <span className="text-[10px] text-[#5b6577] shrink-0" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
                {searchMatches.length > 0
                  ? `${searchMatchIndex + 1} / ${searchMatches.length}`
                  : 'No results'}
              </span>
            )}
            {searchMatches.length > 1 && (
              <>
                <button
                  onClick={() => setSearchMatchIndex(prev => (prev - 1 + searchMatches.length) % searchMatches.length)}
                  className="text-[#5b6577] hover:text-[#e6edf7] transition-colors text-[14px] leading-none px-0.5"
                  title="Previous match (Shift+Enter)"
                >
                  &#x25B2;
                </button>
                <button
                  onClick={() => setSearchMatchIndex(prev => (prev + 1) % searchMatches.length)}
                  className="text-[#5b6577] hover:text-[#e6edf7] transition-colors text-[14px] leading-none px-0.5"
                  title="Next match (Enter)"
                >
                  &#x25BC;
                </button>
              </>
            )}
            <button
              onClick={() => { setSearchOpen(false); setSearchQuery(''); setSearchMatchIndex(0); }}
              className="text-[#5b6577] hover:text-[#e6edf7] transition-colors text-[14px] leading-none px-1"
            >
              &times;
            </button>
          </div>
        )}

        <div ref={editorScrollRef} className="flex-1 overflow-auto bg-[#0a0e14] relative">
          {editMode ? (
            <textarea
              ref={editorRef}
              onScroll={(e) => rememberScroll('edit', e.currentTarget)}
              value={editedContent[selectedFile] ?? content}
              onChange={(e) => setEditedContent(prev => ({ ...prev, [selectedFile]: e.target.value }))}
              className="w-full h-full bg-[#0a0e14] text-[#9fb0c6] text-[12px] leading-[1.6] p-0 pl-14 resize-none outline-none border-none"
              style={{ fontFamily: "'IBM Plex Mono', monospace" }}
              spellCheck={false}
            />
          ) : (
            <>
              <pre
                ref={codeRef}
                className="text-[12px] leading-[1.6] relative"
                style={{ fontFamily: "'IBM Plex Mono', monospace" }}
              >
                <code>
                  {lines.map((line, i) => {
                    const lineNum = i + 1;
                    const isHighlighted = highlightedLines
                      ? lineNum >= highlightedLines.start && lineNum <= highlightedLines.end
                      : false;
                    const isSearchMatch = searchQuery && searchMatches.includes(lineNum);
                    const isCurrentMatch = isSearchMatch && searchMatches[searchMatchIndex] === lineNum;
                    return (
                      <div
                        key={i}
                        data-line={lineNum}
                        ref={(el) => {
                          if (el) lineRefs.current.set(lineNum, el);
                          else lineRefs.current.delete(lineNum);
                        }}
                        className={`flex ${
                          isHighlighted
                            ? 'border-l-[3px] border-[#45c4b0]'
                            : isCurrentMatch
                              ? 'border-l-[3px] border-[#d29922]'
                              : 'hover:bg-[#111823]'
                        }`}
                        style={
                          isCurrentMatch
                            ? { backgroundColor: 'rgba(210, 153, 34, 0.2)' }
                            : isSearchMatch
                              ? { backgroundColor: 'rgba(210, 153, 34, 0.08)' }
                              : isHighlighted
                                ? { backgroundColor: 'rgba(69, 196, 176, 0.15)' }
                                : undefined
                        }
                      >
                        <span
                          className="inline-block w-12 text-right pr-4 select-none shrink-0"
                          style={{ color: isCurrentMatch ? '#d29922' : isHighlighted ? '#45c4b0' : '#3a4250' }}
                        >
                          {lineNum}
                        </span>
                        {lineHighlights[i]}
                      </div>
                    );
                  })}
                </code>
              </pre>

              {/* Magnified view of the selection, with the Review action */}
              {reviewButtonPos && selectedLineRange && (
                <SelectionCard
                  containerRef={editorScrollRef}
                  lines={splitLines(fileContents[selectedFile] ?? '').slice(selectedLineRange.start - 1, selectedLineRange.end)}
                  startLine={selectedLineRange.start}
                  popup={reviewButtonPos}
                  loading={loading}
                  onReview={() => handleReview()}
                  onClose={() => { window.getSelection()?.removeAllRanges(); clearSelectionState(); }}
                  colorFor={colourOfLine}
                />
              )}
              {/* Magnifier that follows the mouse while a selection is being dragged */}
              <DragLoupe preRef={codeRef} colorFor={colourOfLine} />
            </>
          )}
        </div>

        {/* Overlay review cards — stacked on the editor */}
        {!reviewListVisible && (overlayReviews.length > 0 || loading || !!error) && (
          <div className="absolute bottom-10 right-4 z-40 flex flex-col-reverse gap-2 max-h-[60%] overflow-y-auto" style={{ width: 340 }}>
            {error && !loading && (
              <div className="shadow-xl rounded-md" style={{ backgroundColor: '#111823' }}>
                <ErrorNotice
                  title="Review failed"
                  message={error}
                  compact
                  onRetry={canRetry ? handleRetry : undefined}
                  onDismiss={dismissError}
                />
              </div>
            )}
            {loading && (
              <div
                className="rounded-lg border border-[#232c3c] shadow-xl p-3"
                style={{ backgroundColor: '#111823', fontFamily: "'IBM Plex Mono', monospace" }}
              >
                <div className="flex items-center gap-2 mb-2">
                  <div className="w-3 h-3 border-2 border-[#45c4b0] border-t-transparent rounded-full animate-spin" />
                  <span className="text-[11px] text-[#7a869a]">{streamingText ? 'Writing review...' : 'Analyzing...'}</span>
                </div>
                {streamingText ? (
                  <StreamingText text={streamingText} className="text-[11px] text-[#c9d4e3] leading-relaxed max-h-48" />
                ) : (
                  <pre className="text-[10px] text-[#5b6577] whitespace-pre max-h-12 overflow-hidden">
                    {selectedText.slice(0, 150)}{selectedText.length > 150 ? '...' : ''}
                  </pre>
                )}
              </div>
            )}
            {overlayReviews.map((review, i) => (
              <div
                key={review.id}
                className="rounded-lg border border-[#232c3c] shadow-xl"
                style={{
                  backgroundColor: '#111823',
                  fontFamily: "'IBM Plex Mono', monospace",
                  opacity: Math.max(0.5, 1 - i * 0.15),
                }}
              >
                <div className="flex items-center justify-between px-3 pt-2.5 pb-1">
                  <div className="flex items-center gap-2 min-w-0">
                    <span className="text-[9px] text-[#5b6577] truncate">{review.filePath.split('/').pop()}</span>
                    <span className="text-[8px] text-[#3a4250]">{review.timestamp.toLocaleTimeString()}</span>
                  </div>
                  <div className="flex items-center gap-1 shrink-0">
                    <button
                      onClick={() => handleRegenerate(review)}
                      disabled={review.id in regenerating}
                      className="text-[#5b6577] hover:text-[#45c4b0] transition-colors px-1 disabled:text-[#45c4b0] disabled:cursor-wait"
                      title={review.id in regenerating ? 'Regenerating…' : 'Regenerate review'}
                    >
                      <svg className={review.id in regenerating ? 'animate-spin' : undefined} width="11" height="11" viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round">
                        <path d="M2 8a6 6 0 0 1 10.3-4.2M14 2v4h-4M14 8a6 6 0 0 1-10.3 4.2M2 14v-4h4" />
                      </svg>
                    </button>
                    <button
                      onClick={() => dismissOverlayReview(review.id)}
                      className="text-[#5b6577] hover:text-[#e6edf7] transition-colors text-[14px] leading-none px-1"
                    >
                      &times;
                    </button>
                  </div>
                </div>
                <div className="px-3 pb-1">
                  <div className="bg-[#0a0e14] border border-[#1e2736] rounded p-1.5 mb-1.5">
                    <pre className="text-[9px] text-[#7a869a] whitespace-pre max-h-10 overflow-hidden">
                      {review.snippet.slice(0, 120)}{review.snippet.length > 120 ? '...' : ''}
                    </pre>
                  </div>
                </div>
                <div className="px-3 pb-2.5">
                  <span className="text-[8px] text-[#45c4b0] uppercase tracking-wider block mb-1">
                    {review.id in regenerating ? 'Regenerating…' : 'Business Logic'}
                  </span>
                  {review.id in regenerating ? (
                    regenerating[review.id] ? (
                      <StreamingText text={regenerating[review.id]} className="text-[10px] text-[#c9d4e3] leading-relaxed max-h-24" />
                    ) : (
                      <div className="text-[10px] text-[#5b6577] flex items-center gap-2">
                        <span className="w-3 h-3 border-2 border-[#45c4b0] border-t-transparent rounded-full animate-spin" />
                        Analyzing…
                      </div>
                    )
                  ) : (
                    <div className="text-[10px] text-[#dbe4f0] leading-relaxed break-words max-h-24 overflow-y-auto">
                      {renderReviewMarkdown(review.summary, (t, k) => (
                        <span key={k}>
                          {renderSummaryWithRefs(t, (start, end) => goToLines(review.filePath, start, end), refContextFor(review.filePath))}
                        </span>
                      ))}
                    </div>
                  )}
                </div>
              </div>
            ))}
          </div>
        )}

        {/* Bottom hint bar */}
        <div className="border-t border-[#1e2736] bg-[#0c1018] px-3 py-2">
          <p className="text-[10.5px] text-[#5b6577]" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
            {editMode
              ? hasUnsavedChanges
                ? 'You have unapplied changes — click Apply edits (this session only) or Discard'
                : 'Editing — make changes to the code above'
              : 'Highlight any section of code, then click "Review" to get a business logic summary'}
          </p>
        </div>
      </div>

      {/* Right Panel — conditional: BRD cross-ref or Reviews */}
      {rightPanelMode === 'brd' ? (
        // BRD Cross-Reference Panel (sections are shown as they arrive)
        brdLoading && !brdData ? (
          <div className="w-[360px] border-l border-[#1e2736] bg-[#0c1018] flex flex-col">
            <div className="flex items-center justify-between px-3 py-2.5 border-b border-[#1e2736]">
              <span
                className="text-[11px] font-semibold text-[#e6edf7]"
                style={{ fontFamily: "'IBM Plex Mono', monospace" }}
              >
                BRD Cross-Reference
              </span>
              <button
                onClick={handleCloseBrdPanel}
                className="text-[#5b6577] hover:text-[#e6edf7] transition-colors text-[16px] leading-none px-1"
              >
                &times;
              </button>
            </div>
            <div className="flex-1 flex flex-col items-center justify-center gap-3 px-4">
              <div className="w-6 h-6 border-2 border-[#45c4b0] border-t-transparent rounded-full animate-spin" />
              <p className="text-[11px] text-[#9fb0c6] text-center" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
                {brdLoadingStage || 'Generating BRD...'}
              </p>
              {brdLoadingDetail && (
                <p className="text-[10px] text-[#5b6577] text-center" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
                  {brdLoadingDetail}
                </p>
              )}
            </div>
          </div>
        ) : brdError ? (
          <div className="w-[360px] border-l border-[#1e2736] bg-[#0c1018] flex flex-col">
            <div className="flex items-center justify-between px-3 py-2.5 border-b border-[#1e2736]">
              <span
                className="text-[11px] font-semibold text-[#e6edf7]"
                style={{ fontFamily: "'IBM Plex Mono', monospace" }}
              >
                BRD Cross-Reference
              </span>
              <button
                onClick={handleCloseBrdPanel}
                className="text-[#5b6577] hover:text-[#e6edf7] transition-colors text-[16px] leading-none px-1"
              >
                &times;
              </button>
            </div>
            <div className="flex-1 flex items-center justify-center px-4">
              <div className="max-w-sm w-full">
                <ErrorNotice
                  title="BRD Generation Failed"
                  message={brdError}
                  compact
                  onRetry={brdErrorRetryable && brdFilePath ? () => generateBrd(brdFilePath) : undefined}
                />
              </div>
            </div>
          </div>
        ) : brdData ? (
          <div className="w-[360px] border-l border-[#1e2736] bg-[#0c1018] flex flex-col min-h-0 overflow-hidden">
            {brdLoading ? (
              <div className="px-3 py-1.5 border-b border-[#1e2736] bg-[#58b0ff08] flex items-center gap-2" role="status">
                <div className="w-3 h-3 border-2 border-[#58b0ff] border-t-transparent rounded-full animate-spin shrink-0" />
                <span className="text-[9px] text-[#9fb0c6]" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
                  Generating BRD · {brdProgress ? `${brdProgress.completed} of ${brdProgress.total}` : '0'} sections done
                </span>
              </div>
            ) : (
            <div className={`px-3 py-1 border-b border-[#1e2736] flex items-center gap-2 ${
              brdFromEdits ? 'bg-[#d2992210]' : brdCached ? 'bg-[#45c4b010]' : 'bg-[#58b0ff08]'
            }`}>
              <span
                className={`text-[9px] px-1.5 py-0.5 rounded ${
                  brdFromEdits
                    ? 'text-[#d29922] bg-[#d2992218]'
                    : brdCached
                    ? 'text-[#45c4b0] bg-[#45c4b018]'
                    : 'text-[#58b0ff] bg-[#58b0ff18]'
                }`}
                style={{ fontFamily: "'IBM Plex Mono', monospace" }}
              >
                {brdFromEdits ? 'Your edits' : brdCached ? 'Cached' : 'Fresh'}
              </span>
              <span
                className="text-[9px] text-[#5b6577]"
                style={{ fontFamily: "'IBM Plex Mono', monospace" }}
              >
                {brdFromEdits
                  ? 'Built from your edits — not on GitHub'
                  : brdCached ? 'Served from cache — code unchanged' : 'Newly generated from source'}
              </span>
            </div>
            )}
            {brdFailedSections.length > 0 && (
              <div className="px-3 py-1.5 bg-[#d2992210] border-b border-[#d2992230]">
                <p className="text-[9px] text-[#d29922] leading-relaxed" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
                  {brdFailedSections.length === 1 ? 'Section' : 'Sections'} not generated:{' '}
                  {brdFailedSections.map(k => BRD_SECTION_LABELS[k] ?? k).join(', ')}.
                  {!brdLoading && ' This BRD was not cached — close and reopen it to try again.'}
                </p>
              </div>
            )}
            {brdGeneratedAt && !brdLoading && (
              <div className="px-3 py-1 border-b border-[#1e2736]">
                <span
                  className="text-[9px] text-[#5b6577]"
                  style={{ fontFamily: "'IBM Plex Mono', monospace" }}
                >
                  Generated {new Date(brdGeneratedAt).toLocaleDateString(undefined, { month: 'short', day: 'numeric' })}{', '}
                  {new Date(brdGeneratedAt).toLocaleTimeString(undefined, { hour: 'numeric', minute: '2-digit' })}
                </span>
              </div>
            )}
            {brdUpdateAvailable && brdLatestCommitInfo && !brdLoading && (
              <div className="px-3 py-2 bg-[#d2992210] border-b border-[#d2992230]">
                <div className="flex items-start gap-2">
                  <span className="text-[11px] leading-none mt-0.5" style={{ color: '#d29922' }}>&#9888;</span>
                  <div className="flex-1 min-w-0">
                    <p
                      className="text-[10px] text-[#d29922] font-semibold"
                      style={{ fontFamily: "'IBM Plex Mono', monospace" }}
                    >
                      This program changed on GitHub since the BRD was generated
                    </p>
                    <p
                      className="text-[9px] text-[#5b6577] mt-0.5"
                      style={{ fontFamily: "'IBM Plex Mono', monospace" }}
                    >
                      BRD generated: {brdGeneratedAt ? new Date(brdGeneratedAt).toLocaleDateString(undefined, { month: 'short', day: 'numeric' }) + ', ' + new Date(brdGeneratedAt).toLocaleTimeString(undefined, { hour: 'numeric', minute: '2-digit' }) : 'unknown'}
                      {'  ·  Program changed: '}
                      {brdLatestCommitInfo.date ? new Date(brdLatestCommitInfo.date).toLocaleDateString(undefined, { month: 'short', day: 'numeric' }) : 'unknown'}
                    </p>
                    <button
                      onClick={handleFetchAndRegenerate}
                      disabled={brdFetching}
                      className="mt-1.5 inline-flex items-center gap-1.5 text-[9px] text-[#d29922] hover:text-[#e6b84d] border border-[#d2992240] hover:border-[#d2992260] px-2 py-0.5 rounded transition-colors disabled:opacity-70 disabled:cursor-wait"
                      style={{ fontFamily: "'IBM Plex Mono', monospace" }}
                    >
                      {brdFetching && (
                        <span className="inline-block w-2.5 h-2.5 border border-[#d29922] border-t-transparent rounded-full animate-spin" />
                      )}
                      {brdFetching ? 'Fetching latest code from GitHub...' : 'Fetch & Regenerate'}
                    </button>
                  </div>
                </div>
              </div>
            )}
            {brdFetchMessage && !brdLoading && (
              <div
                className={`px-3 py-1.5 border-b ${brdFetchMessage.kind === 'error' ? 'bg-[#ef444410] border-[#ef444430]' : 'bg-[#45c4b010] border-[#45c4b030]'}`}
                role={brdFetchMessage.kind === 'error' ? 'alert' : 'status'}
              >
                <p
                  className={`text-[9px] leading-relaxed ${brdFetchMessage.kind === 'error' ? 'text-[#ef9a9a]' : 'text-[#45c4b0]'}`}
                  style={{ fontFamily: "'IBM Plex Mono', monospace" }}
                >
                  {brdFetchMessage.kind === 'error' ? `Fetch & Regenerate failed: ${brdFetchMessage.text}` : brdFetchMessage.text}
                </p>
              </div>
            )}
            <BrdCrossRefPanel
              data={brdData}
              filePath={brdFilePath}
              selectedFile={selectedFile}
              activeLines={activeLineRange}
              onNavigateToLines={handleNavigateToLines}
              onOpenFullBrd={handleOpenFullBrd}
              onClose={handleCloseBrdPanel}
              onSwitchFile={(path) => setSelectedFile(path)}
            />
          </div>
        ) : (
          <div className="w-[360px] border-l border-[#1e2736] bg-[#0c1018] flex flex-col">
            <div className="flex items-center justify-between px-3 py-2.5 border-b border-[#1e2736]">
              <span
                className="text-[11px] font-semibold text-[#e6edf7]"
                style={{ fontFamily: "'IBM Plex Mono', monospace" }}
              >
                BRD Cross-Reference
              </span>
              <button
                onClick={handleCloseBrdPanel}
                className="text-[#5b6577] hover:text-[#e6edf7] transition-colors text-[16px] leading-none px-1"
              >
                &times;
              </button>
            </div>
            <div className="flex-1" />
          </div>
        )
      ) : (
        // Reviews Panel
        <div className="w-[360px] border-l border-[#1e2736] bg-[#0c1018] flex flex-col">
          <div className="flex items-center justify-between px-3 py-2.5 border-b border-[#1e2736]">
            <span
              className="text-[11px] font-semibold text-[#e6edf7]"
              style={{ fontFamily: "'IBM Plex Mono', monospace" }}
            >
              Business Review
            </span>
            <div className="flex items-center gap-2">
              {reviews.length > 0 && (
                <button
                  onClick={() => {
                    const text = reviews.map(r => [
                      `File: ${r.filePath}`,
                      `Date: ${r.timestamp.toLocaleString()}`,
                      ``,
                      `--- Selected Code ---`,
                      r.snippet,
                      ``,
                      `--- Business Logic ---`,
                      reviewMarkdownToPlainText(r.summary),
                      ``,
                      `${'='.repeat(60)}`,
                      ``,
                    ].join('\n')).join('\n');
                    const blob = new Blob([text], { type: 'text/plain;charset=utf-8' });
                    const url = URL.createObjectURL(blob);
                    const a = document.createElement('a');
                    a.href = url;
                    a.download = `business_reviews_${new Date().toISOString().split('T')[0]}.txt`;
                    document.body.appendChild(a);
                    a.click();
                    document.body.removeChild(a);
                    URL.revokeObjectURL(url);
                  }}
                  className="text-[9px] text-[#5b6577] hover:text-[#9fb0c6] border border-[#1e2736] hover:border-[#3a4250] px-1.5 py-0.5 rounded transition-colors"
                  style={{ fontFamily: "'IBM Plex Mono', monospace" }}
                  title="Download all reviews"
                >
                  Export All
                </button>
              )}
              <span
                className="text-[10px] text-[#5b6577]"
                style={{ fontFamily: "'IBM Plex Mono', monospace" }}
              >
                {reviews.length} review{reviews.length !== 1 ? 's' : ''}
              </span>
            </div>
          </div>

          <div className="flex-1 overflow-y-auto">
            {/* Loading state */}
            {loading && (
              <div className="px-3 py-4 border-b border-[#1e2736]">
                <div className="flex items-center gap-2 mb-2">
                  <div className="w-3 h-3 border-2 border-[#45c4b0] border-t-transparent rounded-full animate-spin" />
                  <span className="text-[11px] text-[#7a869a]" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
                    {streamingText ? 'Writing review...' : 'Analyzing...'}
                  </span>
                </div>
                {streamingText ? (
                  <StreamingText text={streamingText} className="text-[12px] text-[#c9d4e3] leading-relaxed max-h-80" />
                ) : (
                  <div className="bg-[#111823] border border-[#232c3c] rounded-md p-2 mb-2">
                    <pre className="text-[10px] text-[#5b6577] whitespace-pre max-h-16 overflow-hidden" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
                      {selectedText.slice(0, 200)}{selectedText.length > 200 ? '...' : ''}
                    </pre>
                  </div>
                )}
              </div>
            )}

            {/* Error state */}
            {error && (
              <div className="px-3 py-3 border-b border-[#1e2736]">
                <ErrorNotice
                  message={error}
                  onRetry={canRetry ? handleRetry : undefined}
                  retryDisabled={loading && failure?.action.kind === 'review'}
                  onDismiss={dismissError}
                />
              </div>
            )}

            {/* Review history */}
            {reviews.map(review => (
              <ReviewCard
                key={review.id}
                review={review}
                defaultExpanded={review.id === expandedReviewId}
                onRegenerate={handleRegenerate}
                regenerating={review.id in regenerating}
                liveText={regenerating[review.id] ?? ''}
                onHighlightLines={(start, end) => goToLines(review.filePath, start, end)}
                refContext={refContextFor(review.filePath)}
              />
            ))}

            {/* Empty state */}
            {!loading && reviews.length === 0 && !error && (
              <div className="flex flex-col items-center justify-center h-full px-6 text-center">
                <span className="text-2xl mb-3 opacity-30">▤</span>
                <p className="text-[12px] text-[#5b6577] mb-2" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
                  No reviews yet
                </p>
                <p className="text-[11px] text-[#3a4250] leading-relaxed">
                  Select a section of COBOL code in the editor and click &quot;Review&quot; to get a plain-English business logic explanation.
                </p>
              </div>
            )}
          </div>
        </div>
      )}

      {/* BRD Modal */}
      <BrdModal
        open={brdModalOpen}
        onClose={() => setBrdModalOpen(false)}
        loading={brdLoading}
        error={brdError}
        data={brdData}
        filePath={brdFilePath}
        info={brdExportInfo}
      />

      {pendingLeave && (
        <UnsavedEditsDialog
          unsaved={pendingLeave.unsaved}
          leaveLabel={pendingLeave.label}
          onStay={stayOnPage}
          onLeave={() => {
            const { leave } = pendingLeave;
            setPendingLeave(null);
            leave();
          }}
        />
      )}
    </div>
  );
}
