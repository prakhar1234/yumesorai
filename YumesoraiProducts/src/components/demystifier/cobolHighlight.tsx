/**
 * Colouring for mainframe source shown in Business Review (editor and BRD code traces).
 *
 * Works on whole files (or snippets), not single lines, so that:
 * - SQL colour applies only inside EXEC SQL ... END-EXEC blocks, across lines
 *   (not to COBOL lines that merely contain SET, VALUES, FROM, DELETE ...);
 * - comments are recognised by file type: COBOL/copybook column 7 '*' or '/',
 *   BMS (assembler macros) column 1 '*', JCL '//*'.
 */

export type CodeFileType = 'cobol' | 'bms' | 'jcl';

const COLOURS = {
  comment: '#57634f',
  jcl: '#c9a56a',
  sql: '#58b0ff',
  call: '#d29922',
  structure: '#7de0cf',
  plain: '#9fb0c6',
} as const;

type LineKind = keyof typeof COLOURS;

const EXEC_SQL = /\bEXEC\s+SQL\b/i;
const END_EXEC = /\bEND-EXEC\b/i;
const ANY_EXEC = /\bEXEC\s+[A-Z]/i;
// SQL statement words, for a snippet that starts in the middle of an EXEC block
const SQL_WORDS = /\b(SELECT|INSERT|UPDATE|DELETE|FETCH|DECLARE|INCLUDE|WHERE|VALUES|CURSOR|COMMIT|ROLLBACK)\b|\bINTO\s+:/i;

/**
 * Lines of a source text, as editors count them: a final line break ends the last
 * line (no empty extra line), and both \n and \r\n end a line (no stray \r).
 */
export function splitLines(text: string): string[] {
  return text.replace(/\r?\n$/, '').split(/\r?\n/);
}

/** Number of lines in a source text (0 for an empty one). */
export function countLines(text: string): number {
  return text === '' ? 0 : splitLines(text).length;
}

/** File type from its path: BMS maps, JCL, otherwise COBOL (programs and copybooks). */
export function codeFileType(path: string): CodeFileType {
  const ext = path.split('.').pop()?.toLowerCase() ?? '';
  if (ext === 'bms') return 'bms';
  if (ext === 'jcl' || ext === 'prc' || ext === 'proc') return 'jcl';
  return 'cobol';
}

function isCobolComment(line: string): boolean {
  return line.length >= 7 && (line[6] === '*' || line[6] === '/');
}

/**
 * JCL: '//*' comment statements, and comments in a step's in-stream input
 * (lines not starting with '//' or '/*'): '*' in column 1 (e.g. DFHCSDUP) or '--' (SQL).
 */
function isJclComment(line: string): boolean {
  if (line.startsWith('//*')) return true;
  if (line.startsWith('//') || line.startsWith('/*')) return false;
  return line.startsWith('*') || line.trimStart().startsWith('--');
}

/** Colours that don't depend on context (unchanged from the previous per-line rules, minus SQL). */
function baseKind(line: string): LineKind {
  const trimmed = line.trimStart();
  if (trimmed.startsWith('//')) return 'jcl';
  if (trimmed.includes('ANBX') || trimmed.includes("CALL 'ANBX")) return 'call';
  if (trimmed.includes('DIVISION') || trimmed.includes('SECTION') ||
      trimmed.startsWith('COPY ') || trimmed.includes('PROGRAM-ID') ||
      trimmed.includes('EXEC CICS')) {
    return 'structure';
  }
  return 'plain';
}

/** Does a COBOL snippet start inside an EXEC SQL block (END-EXEC before any EXEC, with SQL before it)? */
function startsInsideSql(lines: string[]): boolean {
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i];
    if (isCobolComment(line)) continue;
    if (ANY_EXEC.test(line)) return false;
    if (END_EXEC.test(line)) {
      return lines.slice(0, i + 1).some(l => !isCobolComment(l) && SQL_WORDS.test(l));
    }
  }
  return false;
}

export function classifyLines(lines: string[], type: CodeFileType): LineKind[] {
  if (type === 'bms') {
    return lines.map(line => (line.startsWith('*') ? 'comment' : baseKind(line)));
  }
  if (type === 'jcl') {
    return lines.map(line => (isJclComment(line) ? 'comment' : baseKind(line)));
  }
  let inSql = startsInsideSql(lines);
  return lines.map(line => {
    if (isCobolComment(line)) return 'comment';
    if (!inSql && EXEC_SQL.test(line)) inSql = true;
    if (inSql) {
      if (END_EXEC.test(line)) inSql = false;
      return 'sql';
    }
    return baseKind(line);
  });
}

/** The colour of each line (e.g. for the selection magnifier). */
export function lineColours(lines: string[], type: CodeFileType): string[] {
  return classifyLines(lines, type).map(kind => COLOURS[kind]);
}

/** One coloured element per line. */
export function highlightLines(lines: string[], type: CodeFileType): JSX.Element[] {
  return classifyLines(lines, type).map((kind, i) => (
    <span key={i} style={{ color: COLOURS[kind] }}>{lines[i]}</span>
  ));
}
