import type { ReactNode } from 'react';

/**
 * A small markdown renderer for AI review text.
 *
 * Covers what reviews use: headings, **bold**, *italic*, `code`, bullet and
 * numbered lists, paragraphs, code blocks and horizontal rules. Everything is
 * built as React elements (no HTML strings), so text that looks like HTML is
 * shown as text. Plain-text pieces go through `renderText` (e.g. to turn line
 * references into clickable chips). Unfinished markup while an answer is still
 * streaming (an unclosed `**`) simply shows as text until it is closed.
 */

type RenderText = (text: string, key: string) => ReactNode;

const HEADING = /^(#{1,6})\s+(.*?)\s*#*\s*$/;
const BULLET = /^(\s*)[-*+]\s+(.*)$/;
const NUMBERED = /^(\s*)(\d+)[.)]\s+(.*)$/;
const FENCE = /^\s*```/;
const RULE = /^\s*(?:-{3,}|\*{3,}|_{3,})\s*$/;

// `code` | **bold** | __bold__ | *italic* | _italic_
const INLINE = /(`+)([^`]+?)\1|\*\*(.+?)\*\*|__(.+?)__|\*([^*\s](?:[^*]*?[^*\s])?)\*|_([^_\s](?:[^_]*?[^_\s])?)_/g;

function isWordChar(ch: string | undefined): boolean {
  return !!ch && /[A-Za-z0-9]/.test(ch);
}

function renderInline(text: string, renderText: RenderText, key: string): ReactNode[] {
  const out: ReactNode[] = [];
  let last = 0;
  let m: RegExpExecArray | null;
  const re = new RegExp(INLINE.source, 'g');
  while ((m = re.exec(text)) !== null) {
    // _italic_ only when not inside a word (COBOL/snake names keep their underscores)
    if (m[6] !== undefined && (isWordChar(text[m.index - 1]) || isWordChar(text[m.index + m[0].length]))) {
      continue;
    }
    if (m.index > last) out.push(renderText(text.slice(last, m.index), `${key}t${last}`));
    const k = `${key}m${m.index}`;
    if (m[2] !== undefined) {
      out.push(
        <code key={k} className="px-1 py-px rounded bg-[#1e2736] text-[#e6edf7] text-[0.92em]" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
          {renderText(m[2], `${k}c`)}
        </code>,
      );
    } else if (m[3] !== undefined || m[4] !== undefined) {
      out.push(<strong key={k} className="font-semibold text-[#e6edf7]">{renderInline(m[3] ?? m[4], renderText, k)}</strong>);
    } else {
      out.push(<em key={k}>{renderInline(m[5] ?? m[6], renderText, k)}</em>);
    }
    last = m.index + m[0].length;
  }
  if (last < text.length) out.push(renderText(text.slice(last), `${key}t${last}`));
  return out;
}

interface ListItem { indent: number; text: string }

function renderList(items: ListItem[], ordered: boolean, start: number, renderText: RenderText, key: string): ReactNode {
  const base = Math.min(...items.map(i => i.indent));
  const Tag = ordered ? 'ol' : 'ul';
  return (
    <Tag
      key={key}
      start={ordered ? start : undefined}
      className={`${ordered ? 'list-decimal' : 'list-disc'} pl-5 my-1 space-y-0.5 marker:text-[#5b6577]`}
    >
      {items.map((item, i) => (
        <li key={`${key}i${i}`} style={item.indent > base ? { marginLeft: `${Math.min(item.indent - base, 6) * 0.5}rem` } : undefined}>
          {renderInline(item.text, renderText, `${key}i${i}`)}
        </li>
      ))}
    </Tag>
  );
}

/** Render review markdown as React elements. */
export function renderReviewMarkdown(text: string, renderText: RenderText = t => t): ReactNode {
  const lines = text.replace(/\r\n/g, '\n').split('\n');
  const blocks: ReactNode[] = [];
  let i = 0;
  let b = 0;

  while (i < lines.length) {
    const line = lines[i];
    const key = `b${b++}`;

    if (!line.trim()) { i++; continue; }

    if (FENCE.test(line)) {
      const body: string[] = [];
      i++;
      while (i < lines.length && !FENCE.test(lines[i])) body.push(lines[i++]);
      i++; // closing fence (or end of text while streaming)
      blocks.push(
        <pre key={key} className="my-1.5 p-2 rounded bg-[#111823] border border-[#232c3c] text-[0.92em] whitespace-pre-wrap break-words" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
          {renderText(body.join('\n'), `${key}c`)}
        </pre>,
      );
      continue;
    }

    const heading = HEADING.exec(line);
    if (heading) {
      const level = heading[1].length;
      blocks.push(
        <p
          key={key}
          className={`${level <= 2 ? 'text-[1.08em]' : 'text-[1em]'} font-semibold text-[#e6edf7] mt-2 first:mt-0 mb-1`}
        >
          {renderInline(heading[2], renderText, key)}
        </p>,
      );
      i++;
      continue;
    }

    if (RULE.test(line)) {
      blocks.push(<hr key={key} className="my-2 border-[#1e2736]" />);
      i++;
      continue;
    }

    const bullet = BULLET.exec(line);
    const numbered = NUMBERED.exec(line);
    if (bullet || numbered) {
      const ordered = !bullet && !!numbered;
      const start = numbered ? parseInt(numbered[2], 10) : 1;
      const items: ListItem[] = [];
      while (i < lines.length) {
        const bm = BULLET.exec(lines[i]);
        const nm = NUMBERED.exec(lines[i]);
        const m = ordered ? nm : bm;
        if (m) {
          items.push({ indent: m[1].length, text: ordered ? (m as RegExpExecArray)[3] : (m as RegExpExecArray)[2] });
          i++;
        } else if ((bm || nm) && items.length) {
          // A nested list of the other kind: keep it inside this list
          const other = (bm ?? nm) as RegExpExecArray;
          items.push({ indent: Math.max(other[1].length, 2), text: bm ? other[2] : `${other[2]}. ${other[3]}` });
          i++;
        } else if (lines[i].trim() && /^\s{2,}\S/.test(lines[i]) && items.length) {
          // Continuation line of the previous item
          items[items.length - 1].text += ` ${lines[i].trim()}`;
          i++;
        } else {
          break;
        }
      }
      blocks.push(renderList(items, ordered, start, renderText, key));
      continue;
    }

    // Paragraph: consecutive plain lines (line breaks kept, as before)
    const para: string[] = [];
    while (
      i < lines.length && lines[i].trim() &&
      !FENCE.test(lines[i]) && !HEADING.test(lines[i]) && !RULE.test(lines[i]) &&
      !BULLET.test(lines[i]) && !NUMBERED.test(lines[i])
    ) {
      para.push(lines[i].replace(/^>\s?/, ''));
      i++;
    }
    blocks.push(
      <p key={key} className="my-1 first:mt-0">
        {para.map((p, j) => (
          <span key={`${key}l${j}`}>
            {j > 0 && <br />}
            {renderInline(p, renderText, `${key}l${j}`)}
          </span>
        ))}
      </p>,
    );
  }

  return <>{blocks}</>;
}

/** Review markdown as clean plain text (for .txt exports). */
export function reviewMarkdownToPlainText(text: string): string {
  return text
    .replace(/\r\n/g, '\n')
    .split('\n')
    .filter(line => !FENCE.test(line))
    .map(line => {
      const heading = HEADING.exec(line);
      if (heading) return heading[2];
      if (RULE.test(line)) return '';
      const bullet = BULLET.exec(line);
      const body = bullet ? `${bullet[1]}• ${bullet[2]}` : line;
      return body
        .replace(/`+([^`]+?)`+/g, '$1')
        .replace(/\*\*(.+?)\*\*|__(.+?)__/g, (_, a, b2) => a ?? b2)
        .replace(/(^|[^A-Za-z0-9*])\*([^*\s](?:[^*]*?[^*\s])?)\*/g, '$1$2')
        .replace(/(^|[^A-Za-z0-9_])_([^_\s](?:[^_]*?[^_\s])?)_(?![A-Za-z0-9])/g, '$1$2');
    })
    .join('\n')
    .replace(/\n{3,}/g, '\n\n')
    .trim();
}
