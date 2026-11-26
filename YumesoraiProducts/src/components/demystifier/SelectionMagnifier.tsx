'use client';

import { useEffect, useLayoutEffect, useRef, useState, type CSSProperties, type RefObject } from 'react';

// ---------------------------------------------------------------------------
// Magnified views of the code selection in the Business Review editor.
//
// - SelectionCard: after a selection, shows the selected lines ~1.3x larger,
//   with the exact selected part highlighted, and the Review action.
// - DragLoupe: while dragging a selection, a small magnifier above the mouse
//   shows the line under the cursor around the caret.
// ---------------------------------------------------------------------------

const CODE_PX = 12;                     // editor font size
export const MAGNIFICATION = 1.3;
const MAG_PX = Math.round(CODE_PX * MAGNIFICATION * 2) / 2;   // 15.5px
const LINE_HEIGHT = 1.5;
const MAX_VISIBLE_LINES = 10;
const CARD_MAX_WIDTH = 560;
const LOUPE_CHARS = 36;                 // characters shown around the caret
const mono = "'IBM Plex Mono', monospace";
const SELECTED_BG = 'rgba(69, 196, 176, 0.22)';
const DIMMED = 0.4;

/** Where the selection is, in the editor's scroll-content coordinates. */
export interface SelectionPopup {
  selTop: number;      // top of the first selected line
  selBottom: number;   // bottom of the last selected line
  x: number;           // horizontal position where the mouse was released
  startCol: number;    // selected text starts at this column of the first line
  endCol: number;      // ...and ends at this column of the last line
}

/** Character offset of (node, offset) inside `root`'s text. */
function offsetWithin(root: Node, node: Node, offset: number): number {
  const r = document.createRange();
  r.selectNodeContents(root);
  r.setEnd(node, offset);
  return r.toString().length;
}

/** Line text split into [before, selected, after] for the given column range. */
function segments(text: string, from: number, to: number): [string, string, string] {
  const a = Math.max(0, Math.min(from, text.length));
  const b = Math.max(a, Math.min(to, text.length));
  return [text.slice(0, a), text.slice(a, b), text.slice(b)];
}

// ---------------------------------------------------------------------------
// SelectionCard
// ---------------------------------------------------------------------------
interface SelectionCardProps {
  containerRef: RefObject<HTMLElement>;   // the scrolling editor (card is positioned inside it)
  lines: string[];                        // full text of the selected lines
  startLine: number;
  popup: SelectionPopup;
  loading: boolean;
  onReview: () => void;
  onClose: () => void;
  colorFor: (line: string, lineNumber: number) => string;
}

export function SelectionCard({ containerRef, lines, startLine, popup, loading, onReview, onClose, colorFor }: SelectionCardProps) {
  const cardRef = useRef<HTMLDivElement>(null);
  const [pos, setPos] = useState<{ top: number; left: number; width: number } | null>(null);
  const [viewportTick, setViewportTick] = useState(0);
  const endLine = startLine + lines.length - 1;

  // Remove the indentation shared by all non-blank lines so long COBOL lines fit.
  const indent = lines
    .filter(l => l.trim())
    .reduce((min, l) => Math.min(min, l.length - l.trimStart().length), Infinity);
  const cut = Number.isFinite(indent) ? indent : 0;
  const shown = lines.map(l => l.slice(Math.min(cut, l.length - l.trimStart().length)));

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => { if (e.key === 'Escape') onClose(); };
    const onResize = () => setViewportTick(t => t + 1);
    document.addEventListener('keydown', onKey);
    window.addEventListener('resize', onResize);
    return () => {
      document.removeEventListener('keydown', onKey);
      window.removeEventListener('resize', onResize);
    };
  }, [onClose]);

  // Place the card below the selection if it fits, otherwise above it,
  // always fully inside the visible editor area.
  useLayoutEffect(() => {
    const container = containerRef.current;
    const card = cardRef.current;
    if (!container || !card) return;
    const width = Math.min(CARD_MAX_WIDTH, container.clientWidth - 16);
    card.style.width = `${width}px`;
    const height = card.offsetHeight;
    const gap = 8;
    const vTop = container.scrollTop + 4;
    const vBottom = container.scrollTop + container.clientHeight - 4;
    const vLeft = container.scrollLeft + 8;
    const vRight = container.scrollLeft + container.clientWidth - 8;
    let top: number;
    if (popup.selBottom + gap + height <= vBottom) top = popup.selBottom + gap;
    else if (popup.selTop - gap - height >= vTop) top = popup.selTop - gap - height;
    else top = Math.max(vTop, vBottom - height);           // tall selection: dock at the bottom
    top = Math.min(Math.max(top, vTop), Math.max(vTop, vBottom - height));
    const left = Math.min(Math.max(popup.x - 24, vLeft), Math.max(vLeft, vRight - width));
    setPos({ top, left, width });
  }, [containerRef, popup, lines.length, viewportTick]);

  const last = shown.length - 1;
  const firstFrom = Math.max(0, popup.startCol - (lines[0].length - shown[0].length));
  const lastTo = Math.max(0, popup.endCol - (lines[last].length - shown[last].length));

  return (
    <div
      ref={cardRef}
      role="dialog"
      aria-label={`Selected ${lines.length === 1 ? `line ${startLine}` : `lines ${startLine} to ${endLine}`}`}
      data-review-action
      onMouseDown={(e) => e.preventDefault()}   // keep the editor selection while using the card
      className="absolute z-40 flex flex-col rounded-lg border border-[#2b3a4f] bg-[#0f1621] shadow-2xl select-none"
      style={{
        top: pos?.top ?? 0,
        left: pos?.left ?? 0,
        visibility: pos ? 'visible' : 'hidden',
        fontFamily: mono,
      }}
    >
      <div className="flex items-center justify-between px-3 py-1.5 border-b border-[#1e2736]">
        <span className="text-[10px] text-[#9fb0c6] tracking-wide">
          {lines.length === 1 ? `Line ${startLine}` : `Lines ${startLine}–${endLine}`}
          <span className="text-[#5b6577]"> · {lines.length} line{lines.length !== 1 ? 's' : ''} selected</span>
        </span>
        <button
          type="button"
          onClick={onClose}
          className="text-[#5b6577] hover:text-[#e6edf7] text-[14px] leading-none px-1"
          title="Close (Esc)"
          aria-label="Close magnified selection"
        >
          &times;
        </button>
      </div>

      <div
        className="overflow-auto px-2 py-1.5"
        style={{ maxHeight: MAX_VISIBLE_LINES * MAG_PX * LINE_HEIGHT + 12, fontSize: MAG_PX, lineHeight: LINE_HEIGHT }}
      >
        {shown.map((text, i) => {
          const from = i === 0 ? firstFrom : 0;
          const to = i === last ? lastTo : text.length;
          const [before, selected, after] = segments(text, from, to);
          const color = colorFor(lines[i], startLine + i);
          return (
            <div key={i} className="flex whitespace-pre">
              <span className="inline-block w-12 shrink-0 pr-3 text-right text-[#45c4b0]" style={{ opacity: 0.8 }}>
                {startLine + i}
              </span>
              <span style={{ color }}>
                {before && <span style={{ opacity: DIMMED }}>{before}</span>}
                {selected && <span className="rounded-sm" style={{ backgroundColor: SELECTED_BG }}>{selected}</span>}
                {after && <span style={{ opacity: DIMMED }}>{after}</span>}
                {!text && ' '}
              </span>
            </div>
          );
        })}
      </div>

      <div className="flex items-center justify-between gap-2 px-3 py-1.5 border-t border-[#1e2736]">
        <span className="text-[9px] text-[#5b6577]">
          {lines.length > MAX_VISIBLE_LINES ? `Scroll to see all ${lines.length} lines · Esc to close` : 'Esc to close'}
        </span>
        <button
          type="button"
          data-review-button
          disabled={loading}
          onClick={() => { if (!loading) onReview(); }}
          className={`px-3 py-1 rounded-md text-[11px] font-semibold transition-colors ${
            loading ? 'bg-[#1e2736] text-[#7a869a] cursor-not-allowed' : 'bg-[#45c4b0] hover:bg-[#3aad9c] text-[#0a0e14]'
          }`}
          title={loading ? 'A review is in progress' : 'Get a business logic summary of the selected lines'}
        >
          {loading ? 'Analyzing…' : 'Review'}
        </button>
      </div>
    </div>
  );
}

// ---------------------------------------------------------------------------
// DragLoupe
// ---------------------------------------------------------------------------
interface LoupeView {
  x: number;
  y: number;
  lineNo: number;
  text: string;
  col: number;
  selFrom: number;
  selTo: number;
}

interface DragLoupeProps {
  preRef: RefObject<HTMLElement>;          // the <pre> holding the code lines
  colorFor: (line: string, lineNumber: number) => string;
}

export function DragLoupe({ preRef, colorFor }: DragLoupeProps) {
  const [view, setView] = useState<LoupeView | null>(null);

  useEffect(() => {
    let dragging = false;
    let moved = false;
    let startX = 0;
    let startY = 0;
    let frame = 0;
    let last: MouseEvent | null = null;

    const update = () => {
      frame = 0;
      const e = last;
      const pre = preRef.current;
      const container = pre?.parentElement;
      if (!e || !dragging || !pre || !container) return;
      const hit = document.elementFromPoint(e.clientX, e.clientY);
      const lineEl = hit?.closest('[data-line]') as HTMLElement | null;
      if (!lineEl || !pre.contains(lineEl)) { setView(null); return; }
      const code = lineEl.lastElementChild;
      if (!code) { setView(null); return; }
      const text = code.textContent ?? '';

      // Caret column under the pointer
      let col = text.length;
      const doc = document as Document & {
        caretRangeFromPoint?: (x: number, y: number) => Range | null;
        caretPositionFromPoint?: (x: number, y: number) => { offsetNode: Node; offset: number } | null;
      };
      const caretRange = doc.caretRangeFromPoint?.(e.clientX, e.clientY);
      if (caretRange && code.contains(caretRange.startContainer)) {
        col = offsetWithin(code, caretRange.startContainer, caretRange.startOffset);
      } else {
        const caretPos = doc.caretPositionFromPoint?.(e.clientX, e.clientY);
        if (caretPos && code.contains(caretPos.offsetNode)) col = offsetWithin(code, caretPos.offsetNode, caretPos.offset);
      }

      // Part of this line that is selected so far
      let selFrom = 0;
      let selTo = 0;
      const sel = window.getSelection();
      if (sel && sel.rangeCount > 0) {
        const r = sel.getRangeAt(0);
        const cr = document.createRange();
        cr.selectNodeContents(code);
        if (r.compareBoundaryPoints(Range.START_TO_START, cr) > 0) cr.setStart(r.startContainer, r.startOffset);
        if (r.compareBoundaryPoints(Range.END_TO_END, cr) < 0) cr.setEnd(r.endContainer, r.endOffset);
        if (!cr.collapsed) {
          selFrom = offsetWithin(code, cr.startContainer, cr.startOffset);
          selTo = offsetWithin(code, cr.endContainer, cr.endOffset);
        }
      }

      const box = container.getBoundingClientRect();
      setView({
        x: e.clientX - box.left + container.scrollLeft,
        y: e.clientY - box.top + container.scrollTop,
        lineNo: Number(lineEl.dataset.line),
        text, col, selFrom, selTo,
      });
    };

    const onDown = (e: MouseEvent) => {
      if (e.button !== 0 || !preRef.current?.contains(e.target as Node)) return;
      dragging = true;
      moved = false;
      startX = e.clientX;
      startY = e.clientY;
    };
    const onMove = (e: MouseEvent) => {
      if (!dragging) return;
      if (!moved && Math.hypot(e.clientX - startX, e.clientY - startY) < 4) return;  // a click, not a drag
      moved = true;
      last = e;
      if (!frame) frame = requestAnimationFrame(update);
    };
    const onUp = () => {
      dragging = false;
      moved = false;
      last = null;
      if (frame) cancelAnimationFrame(frame);
      frame = 0;
      setView(null);
    };

    document.addEventListener('mousedown', onDown);
    document.addEventListener('mousemove', onMove);
    document.addEventListener('mouseup', onUp);
    return () => {
      document.removeEventListener('mousedown', onDown);
      document.removeEventListener('mousemove', onMove);
      document.removeEventListener('mouseup', onUp);
      if (frame) cancelAnimationFrame(frame);
    };
  }, [preRef]);

  if (!view) return null;
  const container = preRef.current?.parentElement;
  if (!container) return null;

  // Window of characters around the caret
  const start = Math.max(0, Math.min(view.col - Math.floor(LOUPE_CHARS / 2), view.text.length - LOUPE_CHARS));
  const end = Math.min(view.text.length, start + LOUPE_CHARS);
  const windowText = view.text.slice(start, end).padEnd(LOUPE_CHARS, ' ');
  const caret = view.col - start;
  const [before, selected, after] = segments(windowText, view.selFrom - start, view.selTo - start);
  const color = colorFor(view.text, view.lineNo);

  // Loupe sits above the pointer (below it near the top edge), inside the editor.
  const widthPx = (LOUPE_CHARS + 6) * MAG_PX * 0.6 + 24;
  const heightPx = MAG_PX * LINE_HEIGHT + 14;
  const vLeft = container.scrollLeft + 8;
  const vRight = container.scrollLeft + container.clientWidth - 8;
  const vTop = container.scrollTop + 4;
  let top = view.y - heightPx - 18;
  if (top < vTop) top = view.y + 22;
  const left = Math.min(Math.max(view.x - widthPx / 2, vLeft), Math.max(vLeft, vRight - widthPx));

  return (
    <div
      aria-hidden="true"
      className="absolute z-50 pointer-events-none rounded-md border border-[#45c4b0]/50 bg-[#0f1621] shadow-2xl px-3 py-1.5 whitespace-pre"
      style={{ top, left, fontFamily: mono, fontSize: MAG_PX, lineHeight: LINE_HEIGHT }}
      data-testid="drag-loupe"
    >
      <span className="inline-block w-12 pr-3 text-right text-[#45c4b0]" style={{ opacity: 0.8 }}>{view.lineNo}</span>
      <span style={{ color }}>
        {start > 0 ? '…' : ' '}
        {withCaret([
          { text: before, style: { opacity: DIMMED } },
          { text: selected, style: { backgroundColor: SELECTED_BG } },
          { text: after, style: { opacity: DIMMED } },
        ], caret)}
        {end < view.text.length ? '…' : ''}
      </span>
    </div>
  );
}

/** Render text segments in order, with a caret bar inserted at column `caret`. */
function withCaret(segs: { text: string; style: CSSProperties }[], caret: number): JSX.Element[] {
  const caretBar = (
    <span key="caret" className="inline-block align-middle bg-[#45c4b0]" style={{ width: 2, height: '1.1em', margin: '0 -1px' }} />
  );
  const out: JSX.Element[] = [];
  let pos = 0;
  let placed = false;
  segs.forEach((s, i) => {
    if (!s.text) return;
    if (!placed && caret >= pos && caret < pos + s.text.length) {
      const k = caret - pos;
      if (k > 0) out.push(<span key={`${i}a`} style={s.style}>{s.text.slice(0, k)}</span>);
      out.push(caretBar);
      out.push(<span key={`${i}b`} style={s.style}>{s.text.slice(k)}</span>);
      placed = true;
    } else {
      out.push(<span key={`${i}`} style={s.style}>{s.text}</span>);
    }
    pos += s.text.length;
  });
  if (!placed) out.push(caretBar);
  return out;
}
