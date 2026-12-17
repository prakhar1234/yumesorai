// Business Review history, kept in this browser only (localStorage).
// Option A in docs/business-review-plan.md: nothing here talks to the server,
// so history survives refresh, disconnect/reconnect and redeploys, but not a
// cleared browser or a different device.

import { useCallback, useEffect, useRef, useSyncExternalStore } from 'react';

export interface ReviewHistoryEntry {
  v: 1;                    // schema version, so storage can be migrated later
  id: string;              // stable across reloads
  filePath: string;
  startLine: number;
  endLine: number;
  linesHash: string;       // hash of the file's lines startLine..endLine when reviewed
  snippet: string | null;  // the reviewed text; null if longer than MAX_SNIPPET_CHARS
  summary: string;
  createdAt: string;       // ISO date
}

export type EntryStatus = 'current' | 'outdated' | 'missing';

/** Newest entries kept per repository + branch; older ones are dropped. */
export const MAX_HISTORY_ENTRIES = 200;
/** Longer snippets are not stored; they are rebuilt from the file while it is unchanged. */
export const MAX_SNIPPET_CHARS = 16_000;

const KEY_PREFIX = 'yumesorai:review-history:v1:';
const EMPTY: ReviewHistoryEntry[] = [];

export function historyKeyFor(repoUrl: string, branch: string): string {
  const repo = repoUrl.trim().toLowerCase()
    .replace(/^https?:\/\//, '')
    .replace(/^(www\.)?github\.com\//, '')
    .replace(/\.git$/, '')
    .replace(/\/+$/, '');
  return `${KEY_PREFIX}${repo}@${branch || 'main'}`;
}

// ---------------------------------------------------------------------------
// Line helpers (used for the "outdated" check)
// ---------------------------------------------------------------------------
export function linesOf(content: string, start: number, end: number): string {
  return content.split('\n').slice(start - 1, end).map(l => l.replace(/\r$/, '')).join('\n');
}

/** FNV-1a (32-bit) plus length. Detects changed code; not a security hash. */
export function hashText(text: string): string {
  let h = 0x811c9dc5;
  for (let i = 0; i < text.length; i++) {
    h ^= text.charCodeAt(i);
    h = Math.imul(h, 0x01000193);
  }
  return `${text.length}:${(h >>> 0).toString(36)}`;
}

/** `split` caches each file's lines across calls (one Map per render). */
export function entryStatus(
  entry: ReviewHistoryEntry,
  fileContents: Record<string, string>,
  split: Map<string, string[]>,
): EntryStatus {
  const content = fileContents[entry.filePath];
  if (content === undefined) return 'missing';
  let lines = split.get(entry.filePath);
  if (!lines) {
    lines = content.split('\n');
    split.set(entry.filePath, lines);
  }
  if (entry.endLine > lines.length) return 'outdated';
  const text = lines.slice(entry.startLine - 1, entry.endLine).map(l => l.replace(/\r$/, '')).join('\n');
  return hashText(text) === entry.linesHash ? 'current' : 'outdated';
}

// Statuses per loaded file set; recomputed only when an entry or the files change
// (an in-app Save replaces the fileContents object). Weak, so nothing is kept after disconnect.
const statusCache = new WeakMap<Record<string, string>, Map<string, EntryStatus>>();

export function entryStatuses(
  entries: ReviewHistoryEntry[],
  fileContents: Record<string, string>,
): Map<string, EntryStatus> {
  let known = statusCache.get(fileContents);
  if (!known) {
    known = new Map();
    statusCache.set(fileContents, known);
  }
  const split = new Map<string, string[]>();
  const result = new Map<string, EntryStatus>();
  for (const e of entries) {
    const k = `${e.id}:${e.startLine}:${e.endLine}:${e.linesHash}`;
    let s = known.get(k);
    if (!s) {
      s = entryStatus(e, fileContents, split);
      known.set(k, s);
    }
    result.set(e.id, s);
  }
  return result;
}

/** First non-empty line of a summary, without markdown symbols. */
export function firstLine(summary: string): string {
  for (const raw of summary.split('\n')) {
    const line = raw.replace(/^[\s#>*\-]+/, '').replace(/\*\*|__|`/g, '').trim();
    if (line) return line;
  }
  return '';
}

// ---------------------------------------------------------------------------
// Store: in-memory copy of each key, written through to localStorage.
// A failed write (storage full or blocked) keeps the in-memory copy and sets
// a flag the History tab shows; the review itself is never affected.
// ---------------------------------------------------------------------------
const cache = new Map<string, ReviewHistoryEntry[]>();
const saveFailed = new Map<string, boolean>();
const listeners = new Set<() => void>();

function emit() {
  listeners.forEach(l => l());
}

function isEntry(e: unknown): e is ReviewHistoryEntry {
  const x = e as ReviewHistoryEntry;
  return !!x && x.v === 1 && typeof x.id === 'string' && typeof x.filePath === 'string'
    && typeof x.startLine === 'number' && typeof x.endLine === 'number' && typeof x.summary === 'string';
}

function read(key: string): ReviewHistoryEntry[] {
  const hit = cache.get(key);
  if (hit) return hit;
  let list = EMPTY;
  try {
    const raw = localStorage.getItem(key);
    if (raw) {
      const parsed: unknown = JSON.parse(raw);
      if (Array.isArray(parsed)) list = parsed.filter(isEntry);
    }
  } catch {
    // Storage unavailable or corrupt entry: start empty
  }
  cache.set(key, list);
  return list;
}

function write(key: string, list: ReviewHistoryEntry[]): boolean {
  cache.set(key, list);
  let ok = true;
  try {
    if (list.length) localStorage.setItem(key, JSON.stringify(list));
    else localStorage.removeItem(key);
  } catch {
    ok = false; // QuotaExceededError or storage disabled
  }
  saveFailed.set(key, !ok);
  emit();
  return ok;
}

/** Insert or replace (by id) and move to the top. Returns false if storage refused the write. */
export function recordReview(key: string, entry: ReviewHistoryEntry): boolean {
  const rest = read(key).filter(e => e.id !== entry.id);
  return write(key, [entry, ...rest].slice(0, MAX_HISTORY_ENTRIES));
}

export function deleteReview(key: string, id: string): void {
  write(key, read(key).filter(e => e.id !== id));
}

export function clearHistory(key: string): void {
  write(key, []);
}

function subscribe(listener: () => void): () => void {
  listeners.add(listener);
  // Another tab changed history: drop our copy so the next read reloads it
  const onStorage = (e: StorageEvent) => {
    if (e.key === null || e.key.startsWith(KEY_PREFIX)) {
      if (e.key) cache.delete(e.key);
      else cache.clear();
      listener();
    }
  };
  window.addEventListener('storage', onStorage);
  return () => {
    listeners.delete(listener);
    window.removeEventListener('storage', onStorage);
  };
}

export function useReviewHistory(key: string): { entries: ReviewHistoryEntry[]; saveFailed: boolean } {
  const entries = useSyncExternalStore(subscribe, () => read(key), () => EMPTY);
  const failed = useSyncExternalStore(subscribe, () => saveFailed.get(key) ?? false, () => false);
  return { entries, saveFailed: failed };
}

// ---------------------------------------------------------------------------
// Workspace side: save every new or regenerated review to history.
// Runs as an effect on the workspace's `reviews` list, so the review flow
// itself is unchanged, and the workspace never re-renders because of history.
// ---------------------------------------------------------------------------
interface ReviewLike {
  id: number;
  historyId?: string;
  filePath: string;
  snippet: string;
  summary: string;
  timestamp: Date;
  startLine: number;
  endLine: number;
}

function newId(): string {
  return typeof crypto !== 'undefined' && 'randomUUID' in crypto
    ? crypto.randomUUID()
    : `${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 10)}`;
}

export function useReviewHistorySync(
  key: string,
  reviews: ReviewLike[],
  fileContents: Record<string, string>,
): (review: ReviewLike) => string | undefined {
  // workspace review id -> history id and the timestamp last saved
  const saved = useRef(new Map<number, { hid: string; ts: number }>());

  useEffect(() => {
    // Oldest first, so several new reviews keep newest-first order in history
    for (let i = reviews.length - 1; i >= 0; i--) {
      const r = reviews[i];
      const ts = r.timestamp.getTime();
      const known = saved.current.get(r.id);
      if (known && known.ts === ts) continue;
      if (!known && r.historyId) {
        // Opened from the History tab: already stored
        saved.current.set(r.id, { hid: r.historyId, ts });
        continue;
      }
      const hid = known?.hid ?? r.historyId ?? newId();
      saved.current.set(r.id, { hid, ts });
      // A regenerated review keeps the code reference it was first saved with
      const prev = known ? read(key).find(e => e.id === hid) : undefined;
      recordReview(key, {
        v: 1,
        id: hid,
        filePath: r.filePath,
        startLine: r.startLine,
        endLine: r.endLine,
        linesHash: prev?.linesHash ?? hashText(linesOf(fileContents[r.filePath] ?? '', r.startLine, r.endLine)),
        snippet: prev ? prev.snippet : r.snippet.length <= MAX_SNIPPET_CHARS ? r.snippet : null,
        summary: r.summary,
        createdAt: r.timestamp.toISOString(),
      });
    }
  }, [key, reviews, fileContents]);

  return useCallback((r: ReviewLike) => r.historyId ?? saved.current.get(r.id)?.hid, []);
}
