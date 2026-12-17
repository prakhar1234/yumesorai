'use client';

import { useState, useEffect, useCallback, useRef, useMemo } from 'react';
import { useTestingMode } from './TestingModeContext';

interface SourceFile {
  path: string;
  name: string;
  ext: string;
  type: string;
  content: string;
}

interface XformWorkspaceProps {
  repoUrl: string;
  branch: string;
  sources: SourceFile[];
  commitSha: string;
  targetLang: string;
  targetDb: string;
  onBack: () => void;
}

type Stage = 'plan' | 'transform' | 'parity' | 'performance';

interface ProgramEntry {
  name: string;
  path: string;
  loc: number;
  calls: number;
  sql: number;
  complexity: 'LOW' | 'MED' | 'HIGH';
  content: string;
}

/* ---------- Parity Types ---------- */

interface ParityDiffLine {
  lineNum: number;
  expected: string;
  actual: string;
  status: 'match' | 'mismatch' | 'missing_expected' | 'missing_actual';
}

interface ParityComparisonResult {
  totalLines: number;
  matchCount: number;
  mismatchCount: number;
  diffs: ParityDiffLine[];
}

function runParityComparison(expected: string, actual: string): ParityComparisonResult {
  const expLines = expected.split('\n');
  const actLines = actual.split('\n');
  const maxLen = Math.max(expLines.length, actLines.length);
  const diffs: ParityDiffLine[] = [];
  let matchCount = 0;
  let mismatchCount = 0;

  for (let i = 0; i < maxLen; i++) {
    const exp = i < expLines.length ? expLines[i] : undefined;
    const act = i < actLines.length ? actLines[i] : undefined;

    if (exp === undefined) {
      diffs.push({ lineNum: i + 1, expected: '', actual: act!, status: 'missing_expected' });
      mismatchCount++;
    } else if (act === undefined) {
      diffs.push({ lineNum: i + 1, expected: exp, actual: '', status: 'missing_actual' });
      mismatchCount++;
    } else if (exp === act) {
      diffs.push({ lineNum: i + 1, expected: exp, actual: act, status: 'match' });
      matchCount++;
    } else {
      diffs.push({ lineNum: i + 1, expected: exp, actual: act, status: 'mismatch' });
      mismatchCount++;
    }
  }

  return { totalLines: maxLen, matchCount, mismatchCount, diffs };
}

const COMPLEXITY_COLORS: Record<string, string> = {
  LOW: '#4ade80',
  MED: '#fbbf24',
  HIGH: '#f97316',
};

/* ---------- Agent Loop Types ---------- */

interface LoopEvent {
  type: 'iteration_start' | 'status' | 'error' | 'result';
  iteration?: number;
  max_iterations?: number;
  step?: string;
  message?: string;
  errors?: string;
  diff?: string;
  notes?: string;
  actual_output?: string;
  success?: boolean;
  iterations?: number;
  reason?: string;
  modern_source?: string;
}

/* ---------- Performance Types ---------- */

interface PerfCategory {
  name: string;
  cobol_score: number;
  modern_score: number;
  cobol_notes: string;
  modern_notes: string;
  recommendation: string;
}

interface PerfData {
  summary: string;
  verdict: 'faster' | 'comparable' | 'slower';
  categories: PerfCategory[];
  overall_cobol_score: number;
  overall_modern_score: number;
}

/* ---------- Execution Benchmark Types ---------- */

interface BenchmarkTimingStats {
  mean_ms: number;
  min_ms: number;
  max_ms: number;
  runs: number[];
}

interface BenchmarkResult {
  cobol: BenchmarkTimingStats;
  modern: BenchmarkTimingStats;
  speedup: number;
  outputs_match: boolean;
  cobol_output: string;
  modern_output: string;
}

/* ---------- Per-program transform result ---------- */

interface ProgramTransformResult {
  cobolSource: string;
  modernSource: string;
  editedModernSource: string;
  fileTree: string[];
  cached: boolean;
  editIndicator: 'Original' | 'Cached' | 'Edited';
  testInput: string;
  expectedOutput: string;
  loopRunning: boolean;
  loopEvents: LoopEvent[];
  loopResult: LoopEvent | null;
  /** Outcome of the transform request for this program */
  status: 'done' | 'cached' | 'failed' | 'cancelled';
  /** Short, safe message when the status is failed or cancelled */
  error?: string;
  /** Standards check of the delivered project (Java), run in the sandbox */
  verify?: VerifyState;
  /** AI fix loop for the failing checks (Java) */
  fix?: FixState;
}

interface FixChange {
  path: string;
  reason: string;
  review: boolean;
  changes_test_expectation: boolean;
  cobol_evidence: string;
  round: number;
}

interface FixResult {
  status: 'passed' | 'failed' | 'error';
  stop: string;
  rounds: { round: number; applied: number; rejected: number; summary?: string }[];
  ai_calls: number;
  usage: { input: number; output: number; cost: number | null };
  best_round: number;
  source: string | null;
  report: VerifyReport;
  changes: FixChange[];
  seconds: number;
  cached?: boolean;
}

interface FixState {
  running: boolean;
  step: string;
  result: FixResult | null;
  error: string | null;
}

interface VerifyFinding {
  file: string;
  line: number | null;
  rule: string;
  message: string;
}

interface VerifyGate {
  id: string;
  label: string;
  status: 'passed' | 'failed' | 'not_run';
  count: number;
  findings: VerifyFinding[];
  run?: number;
  advisory?: number;
  components?: number | null;
}

interface VerifyReport {
  status: 'passed' | 'failed' | 'error';
  gates: VerifyGate[];
  coverage_line_pct: number | null;
  formatting: { applied: boolean; files_changed: number; error: string | null };
  formatted_source: string | null;
  timing_s: { sandbox_start: number; build: number; total: number };
  cached?: boolean;
}

interface VerifyState {
  running: boolean;
  step: string;
  report: VerifyReport | null;
  error: string | null;
  /** The code that was checked (to show when the editor has changed since) */
  source: string;
}

const mono = { fontFamily: "'IBM Plex Mono', monospace" };
const sans = { fontFamily: "'IBM Plex Sans', sans-serif" };

/* ---------- Multi-file parsing ---------- */

interface ParsedFile {
  path: string;
  filename: string;
  content: string;
}

function parseModernFiles(source: string): ParsedFile[] {
  const separator = /^\/\/ === FILE: (.+?) ===$/gm;
  const matches: { path: string; index: number; fullMatchEnd: number }[] = [];
  let match: RegExpExecArray | null;

  while ((match = separator.exec(source)) !== null) {
    matches.push({
      path: match[1].trim(),
      index: match.index,
      fullMatchEnd: match.index + match[0].length,
    });
  }

  if (matches.length === 0) {
    return [{ path: 'output', filename: 'output', content: source }];
  }

  const files: ParsedFile[] = [];
  for (let i = 0; i < matches.length; i++) {
    const start = matches[i].fullMatchEnd;
    const end = i + 1 < matches.length ? matches[i + 1].index : source.length;
    const raw = source.substring(start, end).replace(/^\n/, '').replace(/\n+$/, '');
    const path = matches[i].path;
    const filename = path.includes('/') ? path.split('/').pop()! : path;
    files.push({ path, filename, content: raw });
  }

  return files;
}

function reassembleModernSource(files: ParsedFile[]): string {
  if (files.length === 1 && files[0].path === 'output') return files[0].content;
  return files.map(f => `// === FILE: ${f.path} ===\n${f.content}`).join('\n\n');
}

/* ---------- Syntax highlighting (matches CodeFlux) ---------- */

function highlightCobolLine(line: string): JSX.Element {
  const trimmed = line.trimStart();

  // Comment lines (column 7 = *)
  if (line.length >= 7 && line[6] === '*') {
    return <span style={{ color: '#57634f' }}>{line}</span>;
  }

  // JCL lines
  if (trimmed.startsWith('//')) {
    return <span style={{ color: '#c9a56a' }}>{line}</span>;
  }

  // SQL
  if (trimmed.includes('EXEC SQL') || trimmed.includes('END-EXEC') ||
      trimmed.includes('INSERT INTO') || trimmed.includes('UPDATE ') ||
      trimmed.includes('SELECT ') || trimmed.includes('DELETE ') ||
      trimmed.includes('VALUES') || trimmed.includes('WHERE ') ||
      trimmed.includes('SET ') || trimmed.includes('INTO :') ||
      trimmed.includes('FROM ')) {
    return <span style={{ color: '#58b0ff' }}>{line}</span>;
  }

  // Vendor calls (ANBX)
  if (trimmed.includes('ANBX') || trimmed.includes("CALL 'ANBX")) {
    return <span style={{ color: '#d29922' }}>{line}</span>;
  }

  // DIVISION / SECTION / COPY
  if (trimmed.includes('DIVISION') || trimmed.includes('SECTION') ||
      trimmed.startsWith('COPY ') || trimmed.includes('PROGRAM-ID') ||
      trimmed.includes('EXEC CICS')) {
    return <span style={{ color: '#7de0cf' }}>{line}</span>;
  }

  return <span style={{ color: '#9fb0c6' }}>{line}</span>;
}

/* ---------- Old browser cache clean-up ---------- */

/**
 * Results are cached on the server (keyed on the code, database and model).
 * Earlier versions also kept a copy of every result in localStorage; remove
 * those copies so they can't be served stale or fill the browser's storage.
 */
const OLD_CACHE_PREFIX = 'xform_cache:';

function clearOldBrowserCache(): void {
  try {
    for (const key of Object.keys(localStorage)) {
      if (key.startsWith(OLD_CACHE_PREFIX)) localStorage.removeItem(key);
    }
  } catch {
    // Storage unavailable — nothing to clear
  }
}

/* ---------- Helper: derive programs from sources ---------- */

/**
 * Files are labelled "program" from their name or folder, so screen maps, data
 * files and empty files can carry the label. Only real COBOL programs are
 * transformed; the rest are listed with a reason and never sent to the AI.
 * Same rules as flask-api/services/cobol_source_kind.py (which also refuses them).
 */
const SKIP_REASONS = {
  empty: 'Empty file',
  screen_map: 'Screen map (BMS), not a program',
  not_cobol: 'Not a COBOL program (no IDENTIFICATION and PROCEDURE DIVISION)',
} as const;

function sourceKind(content: string): keyof typeof SKIP_REASONS | 'program' {
  if (!content.trim()) return 'empty';
  // Fixed-format COBOL comments: '*' or '/' in column 7
  const code = content.split(/\r?\n/).filter(l => !(l.length > 6 && (l[6] === '*' || l[6] === '/'))).join('\n');
  if (/\b(?:DFHMSD|DFHMDI|DFHMDF)\b/i.test(code)) return 'screen_map';
  if (/\b(?:IDENTIFICATION|ID)\s+DIVISION\b/i.test(code) && /\bPROCEDURE\s+DIVISION\b/i.test(code)) return 'program';
  return 'not_cobol';
}

interface SkippedFile {
  name: string;
  path: string;
  reason: string;
}

function deriveProgramList(sources: SourceFile[]): { programs: ProgramEntry[]; skipped: SkippedFile[] } {
  const candidates = sources.filter(s => s.type === 'program');
  const skipped: SkippedFile[] = [];
  const programs = candidates
    .filter(s => {
      const kind = sourceKind(s.content);
      if (kind === 'program') return true;
      skipped.push({ name: s.name, path: s.path, reason: SKIP_REASONS[kind] });
      return false;
    })
    .map(s => {
      const lines = s.content.split('\n');
      const loc = lines.length;
      const sqlCount = (s.content.match(/EXEC\s+SQL/gi) || []).length;
      const callCount = (s.content.match(/\bCALL\s+/gi) || []).length;

      let complexity: 'LOW' | 'MED' | 'HIGH' = 'LOW';
      if (loc > 2000 || sqlCount > 15 || callCount > 6) complexity = 'HIGH';
      else if (loc > 500 || sqlCount > 3 || callCount > 2) complexity = 'MED';

      const baseName = s.name.replace(/\.(cbl|cob|CBL|COB)$/i, '');
      return {
        name: baseName,
        path: s.path,
        loc,
        calls: callCount,
        sql: sqlCount,
        complexity,
        content: s.content,
      };
    })
    .sort((a, b) => b.loc - a.loc);
  return { programs, skipped };
}

/** An empty result for a program that has no output (failed or cancelled). */
function emptyResult(program: ProgramEntry, status: 'failed' | 'cancelled', error: string): ProgramTransformResult {
  return {
    cobolSource: program.content,
    modernSource: '',
    editedModernSource: '',
    fileTree: [],
    cached: false,
    editIndicator: 'Original',
    testInput: '',
    expectedOutput: '',
    loopRunning: false,
    loopEvents: [],
    loopResult: null,
    status,
    error,
  };
}

/** Short, safe text for a failed transform request (no raw server details). */
function transformFailureMessage(httpStatus: number): string {
  if (httpStatus === 422) return 'Not transformed: this file is not a COBOL program.';
  if (httpStatus === 504) return 'Transform failed: it took too long and was stopped.';
  return `Transform failed (server error ${httpStatus}).`;
}

export function XformWorkspace({
  repoUrl,
  branch,
  sources,
  commitSha,
  targetLang,
  targetDb,
  onBack,
}: XformWorkspaceProps) {
  const { testingMode } = useTestingMode();
  const { programs, skipped } = useMemo(() => deriveProgramList(sources), [sources]);

  const [stage, setStage] = useState<Stage>('plan');

  // Batch transform state (replaces single-program transform state)
  const [results, setResults] = useState<Record<string, ProgramTransformResult>>({});
  const [activeTab, setActiveTab] = useState<string>(programs[0]?.path || '');
  const [batchTransforming, setBatchTransforming] = useState(false);
  const [batchDone, setBatchDone] = useState(false);
  const [batchError, setBatchError] = useState<string | null>(null);
  const [batchProgress, setBatchProgress] = useState<{ done: number; total: number; current: string }>({ done: 0, total: 0, current: '' });
  // Programs chosen on the Plan page (all real programs by default) and the ones in the last run
  const [selectedPaths, setSelectedPaths] = useState<Set<string>>(() => new Set(programs.map(p => p.path)));
  const [batchPaths, setBatchPaths] = useState<string[]>([]);
  const [retryingPath, setRetryingPath] = useState<string | null>(null);

  // Refs
  const loopAbortRef = useRef<AbortController | null>(null);
  const batchAbortRef = useRef<AbortController | null>(null);
  const retryAbortRef = useRef<AbortController | null>(null);

  // Parity stage state
  const [parityInputData, setParityInputData] = useState('');
  const [parityExpectedOutput, setParityExpectedOutput] = useState('');
  const [parityActualOutput, setParityActualOutput] = useState('');
  const [parityResult, setParityResult] = useState<ParityComparisonResult | null>(null);
  const [parityDone, setParityDone] = useState(false);
  const [parityShowOnlyMismatches, setParityShowOnlyMismatches] = useState(false);

  // Performance stage state
  const [perfLoading, setPerfLoading] = useState(false);
  const [perfData, setPerfData] = useState<PerfData | null>(null);
  const [perfError, setPerfError] = useState<string | null>(null);

  // COBOL run state (used in Parity stage)
  const [cobolRunLoading, setCobolRunLoading] = useState(false);
  const [cobolRunError, setCobolRunError] = useState<string | null>(null);
  // Why the open program can't run in the sandbox (CICS/DB2, subprogram): a note, not an error
  const [cobolRunNote, setCobolRunNote] = useState<string | null>(null);
  // A Run COBOL message belongs to the program it was about
  useEffect(() => {
    setCobolRunError(null);
    setCobolRunNote(null);
  }, [activeTab]);

  // Execution benchmark state (used in Performance stage)
  const [benchInput, setBenchInput] = useState('');
  const [benchLoading, setBenchLoading] = useState(false);
  const [benchResult, setBenchResult] = useState<BenchmarkResult | null>(null);
  const [benchError, setBenchError] = useState<string | null>(null);

  const activeResult = results[activeTab] || null;
  const activeProgram = programs.find(p => p.path === activeTab) || programs[0];

  const stages: { key: Stage; label: string }[] = [
    { key: 'plan', label: 'Plan' },
    { key: 'transform', label: 'Transform' },
    { key: 'parity', label: 'Parity Testing' },
    { key: 'performance', label: 'Performance' },
  ];

  const langLabel = targetLang === 'java' ? 'Java' : targetLang === 'csharp' ? 'C#' : targetLang === 'python' ? 'Python' : 'Microservices';

  // Remove copies of results that earlier versions kept in this browser
  useEffect(() => {
    clearOldBrowserCache();
  }, []);

  /* ---------- Batch Transform: call the transform API for all programs sequentially ---------- */
  /*
   * Results are cached on the server, keyed on the program's code, the target
   * database and the AI model: an unchanged program is served from the cache
   * (no AI call) and a changed one is regenerated.
   */

  /** Transform one program; never throws (failures and cancellation become a status). */
  const transformProgram = useCallback(async (program: ProgramEntry, signal: AbortSignal): Promise<ProgramTransformResult> => {
    try {
      const resp = await fetch('/api/demystifier/transform', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          program_content: program.content,
          file_path: program.path,
          repo_url: repoUrl,
          commit_sha: commitSha,
          branch,
          target_lang: targetLang,
          target_db: targetDb,
          ...(testingMode && { testing_mode: true }),
        }),
        signal,
      });
      if (!resp.ok) {
        const err = await resp.json().catch(() => null);
        const message = err && err.code && typeof err.error === 'string' ? err.error : transformFailureMessage(resp.status);
        return emptyResult(program, 'failed', message);
      }

      const data = await resp.json();
      const modernSrc = data.modern_source || '';
      const apiCached = data.cached ?? false;
      return {
        cobolSource: data.cobol_source || program.content,
        modernSource: modernSrc,
        editedModernSource: modernSrc,
        fileTree: data.file_tree || [],
        cached: apiCached,
        editIndicator: apiCached ? 'Cached' : 'Original',
        testInput: '',
        expectedOutput: '',
        loopRunning: false,
        loopEvents: [],
        loopResult: null,
        status: apiCached ? 'cached' : 'done',
      };
    } catch (e) {
      if (e instanceof Error && e.name === 'AbortError') {
        return emptyResult(program, 'cancelled', 'Cancelled before it finished.');
      }
      return emptyResult(program, 'failed', "Transform failed: couldn't reach the server.");
    }
  }, [repoUrl, commitSha, branch, targetLang, targetDb, testingMode]);

  /* ---------- Batch Transform: the selected programs, one after another ---------- */
  /*
   * Results are cached on the server, keyed on the program's code, the target
   * database and the AI model: an unchanged program is served from the cache
   * (no AI call) and a changed one is regenerated. Cancel (or leaving the page)
   * stops the batch: nothing more is sent.
   */
  const handleStartBatchTransform = useCallback(async () => {
    const chosen = programs.filter(p => selectedPaths.has(p.path));
    if (chosen.length === 0) return;

    batchAbortRef.current?.abort();
    const controller = new AbortController();
    batchAbortRef.current = controller;

    setBatchPaths(chosen.map(p => p.path));
    setStage('transform');
    setBatchTransforming(true);
    setBatchDone(false);
    setBatchError(null);
    setResults({});

    for (let i = 0; i < chosen.length; i++) {
      if (controller.signal.aborted) {
        const rest = chosen.slice(i);
        setResults(prev => {
          const next = { ...prev };
          for (const p of rest) next[p.path] = emptyResult(p, 'cancelled', 'Cancelled before it started.');
          return next;
        });
        break;
      }
      const program = chosen[i];
      setBatchProgress({ done: i, total: chosen.length, current: program.name });
      const result = await transformProgram(program, controller.signal);
      setResults(prev => ({ ...prev, [program.path]: result }));
    }

    if (batchAbortRef.current === controller) batchAbortRef.current = null;
    setBatchProgress({ done: chosen.length, total: chosen.length, current: '' });
    setBatchTransforming(false);
    setBatchDone(true);
    setActiveTab(chosen[0].path);
  }, [programs, selectedPaths, transformProgram]);

  const handleCancelBatch = useCallback(() => {
    batchAbortRef.current?.abort();
  }, []);

  /** Transform one failed or cancelled program again. */
  const handleRetry = useCallback(async (path: string) => {
    const program = programs.find(p => p.path === path);
    if (!program) return;
    retryAbortRef.current?.abort();
    const controller = new AbortController();
    retryAbortRef.current = controller;
    setRetryingPath(path);
    const result = await transformProgram(program, controller.signal);
    if (controller.signal.aborted) return;
    setResults(prev => ({ ...prev, [path]: result }));
    setRetryingPath(null);
  }, [programs, transformProgram]);

  // Leaving the workspace (Back, another product, closing) stops any batch or retry
  useEffect(() => {
    return () => {
      batchAbortRef.current?.abort();
      retryAbortRef.current?.abort();
    };
  }, []);

  const handleToggleSelected = useCallback((path: string) => {
    setSelectedPaths(prev => {
      const next = new Set(prev);
      if (next.has(path)) next.delete(path);
      else next.add(path);
      return next;
    });
  }, []);

  const handleSetAllSelected = useCallback((all: boolean) => {
    setSelectedPaths(all ? new Set(programs.map(p => p.path)) : new Set());
  }, [programs]);

  const batchPrograms = useMemo(
    () => programs.filter(p => batchPaths.includes(p.path)),
    [programs, batchPaths],
  );

  /* ---------- Transform: edits stay in this browser session ---------- */

  // Nothing is sent to the server: the edits are this user's own and never
  // change the shared cached result that other users are served.
  const handleModernCodeEdit = useCallback((newCode: string) => {
    setResults(prev => {
      const current = prev[activeTab];
      if (!current) return prev;
      return {
        ...prev,
        [activeTab]: { ...current, editedModernSource: newCode, editIndicator: 'Edited' },
      };
    });
  }, [activeTab]);

  const handleRevertEdits = useCallback(() => {
    setResults(prev => {
      const current = prev[activeTab];
      if (!current) return prev;
      return {
        ...prev,
        [activeTab]: {
          ...current,
          editedModernSource: current.modernSource,
          editIndicator: current.cached ? 'Cached' : 'Original',
        },
      };
    });
  }, [activeTab]);

  /* ---------- Per-tab test input / expected output handlers ---------- */

  const handleTestInputChange = useCallback((v: string) => {
    setResults(prev => {
      const current = prev[activeTab];
      if (!current) return prev;
      return { ...prev, [activeTab]: { ...current, testInput: v } };
    });
  }, [activeTab]);

  const handleExpectedOutputChange = useCallback((v: string) => {
    setResults(prev => {
      const current = prev[activeTab];
      if (!current) return prev;
      return { ...prev, [activeTab]: { ...current, expectedOutput: v } };
    });
  }, [activeTab]);

  /* ---------- Agent Loop: transform-build-test-fix (per active tab) ---------- */

  const handleRunLoop = useCallback(async () => {
    const result = results[activeTab];
    if (!result) return;
    const program = programs.find(p => p.path === activeTab);
    if (!program) return;

    if (loopAbortRef.current) loopAbortRef.current.abort();
    const controller = new AbortController();
    loopAbortRef.current = controller;

    const tabPath = activeTab; // capture for stable closure

    setResults(prev => ({
      ...prev,
      [tabPath]: { ...prev[tabPath], loopRunning: true, loopEvents: [], loopResult: null },
    }));

    try {
      const resp = await fetch('/api/demystifier/transform/loop', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          program_content: program.content,
          file_path: program.path,
          target_lang: targetLang,
          target_db: targetDb,
          test_input: result.testInput,
          expected_output: result.expectedOutput,
          max_iterations: 5,
          ...(testingMode && { testing_mode: true }),
        }),
        signal: controller.signal,
      });

      if (!resp.ok || !resp.body) {
        const err = await resp.json().catch(() => ({ error: 'Loop request failed' }));
        setResults(prev => ({
          ...prev,
          [tabPath]: {
            ...prev[tabPath],
            loopEvents: [...prev[tabPath].loopEvents, { type: 'error', message: err.error || `HTTP ${resp.status}` }],
            loopRunning: false,
          },
        }));
        return;
      }

      const reader = resp.body.getReader();
      const decoder = new TextDecoder();
      let buffer = '';

      while (true) {
        const { done, value } = await reader.read();
        if (done) break;

        buffer += decoder.decode(value, { stream: true });
        const lines = buffer.split('\n');
        buffer = lines.pop() || '';

        for (const line of lines) {
          if (!line.trim()) continue;
          try {
            const event: LoopEvent = JSON.parse(line);
            setResults(prev => {
              const current = prev[tabPath];
              if (!current) return prev;
              const newEvents = [...current.loopEvents, event];
              const updates: Partial<ProgramTransformResult> = { loopEvents: newEvents };
              if (event.type === 'result') {
                updates.loopResult = event;
                if (event.success && event.modern_source) {
                  updates.editedModernSource = event.modern_source;
                  updates.modernSource = event.modern_source;
                  updates.editIndicator = 'Edited';
                }
              }
              return { ...prev, [tabPath]: { ...current, ...updates } };
            });
          } catch {
            // skip malformed lines
          }
        }
      }

      // Process any remaining buffer
      if (buffer.trim()) {
        try {
          const event: LoopEvent = JSON.parse(buffer);
          setResults(prev => {
            const current = prev[tabPath];
            if (!current) return prev;
            const newEvents = [...current.loopEvents, event];
            const updates: Partial<ProgramTransformResult> = { loopEvents: newEvents };
            if (event.type === 'result') {
              updates.loopResult = event;
              if (event.success && event.modern_source) {
                updates.editedModernSource = event.modern_source;
                updates.modernSource = event.modern_source;
                updates.editIndicator = 'Edited';
              }
            }
            return { ...prev, [tabPath]: { ...current, ...updates } };
          });
        } catch {
          // skip
        }
      }
    } catch (e) {
      if (e instanceof Error && e.name === 'AbortError') return;
      setResults(prev => ({
        ...prev,
        [tabPath]: {
          ...prev[tabPath],
          loopEvents: [...prev[tabPath].loopEvents, {
            type: 'error',
            message: e instanceof Error ? e.message : 'Unknown error',
          }],
        },
      }));
    } finally {
      if (!controller.signal.aborted) {
        setResults(prev => ({
          ...prev,
          [tabPath]: { ...prev[tabPath], loopRunning: false },
        }));
      }
    }
  }, [activeTab, results, programs, targetLang, targetDb, testingMode]);

  // Cleanup loop abort on unmount
  useEffect(() => {
    return () => {
      if (loopAbortRef.current) loopAbortRef.current.abort();
    };
  }, []);

  /* ---------- Standards check: format + every gate, in the sandbox (Java) ---------- */

  const verifyAbortRef = useRef<AbortController | null>(null);

  const handleVerify = useCallback(async () => {
    const result = results[activeTab];
    if (!result) return;
    const tabPath = activeTab;
    const source = result.editedModernSource || result.modernSource;
    const setVerify = (v: Partial<VerifyState>) =>
      setResults(prev => {
        const current = prev[tabPath];
        if (!current) return prev;
        const base: VerifyState = current.verify || { running: false, step: '', report: null, error: null, source: '' };
        return { ...prev, [tabPath]: { ...current, verify: { ...base, ...v } } };
      });

    if (verifyAbortRef.current) verifyAbortRef.current.abort();
    const controller = new AbortController();
    verifyAbortRef.current = controller;
    setVerify({ running: true, step: 'Starting...', report: null, error: null, source });

    try {
      const resp = await fetch('/api/demystifier/transform/verify', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ modern_source: source }),
        signal: controller.signal,
      });
      if (!resp.ok || !resp.body) {
        const err = await resp.json().catch(() => ({ error: 'The standards check failed. Please try again.' }));
        setVerify({ error: err.error || 'The standards check failed. Please try again.' });
        return;
      }
      const reader = resp.body.getReader();
      const decoder = new TextDecoder();
      let buffer = '';
      const handle = (line: string) => {
        if (!line.trim()) return;
        try {
          const event = JSON.parse(line);
          if (event.type === 'status') setVerify({ step: event.message || '' });
          else if (event.type === 'result') setVerify({ report: event.report as VerifyReport });
          else if (event.type === 'error') setVerify({ error: event.error || event.message || 'The standards check failed.' });
        } catch {
          // skip malformed lines
        }
      };
      while (true) {
        const { done, value } = await reader.read();
        if (done) break;
        buffer += decoder.decode(value, { stream: true });
        const lines = buffer.split('\n');
        buffer = lines.pop() || '';
        lines.forEach(handle);
      }
      handle(buffer);
    } catch (e) {
      if (e instanceof Error && e.name === 'AbortError') return;
      setVerify({ error: 'The standards check failed. Please try again.' });
    } finally {
      if (!controller.signal.aborted) setVerify({ running: false });
    }
  }, [activeTab, results]);

  /** Use the code exactly as the standard formatted it (shown as Edited; Revert undoes it). */
  const handleApplyFormatting = useCallback(() => {
    setResults(prev => {
      const current = prev[activeTab];
      const formatted = current?.verify?.report?.formatted_source;
      if (!current || !formatted || !current.verify?.report) return prev;
      return {
        ...prev,
        [activeTab]: {
          ...current,
          editedModernSource: formatted,
          editIndicator: 'Edited',
          verify: {
            ...current.verify,
            source: formatted,
            report: {
              ...current.verify.report,
              formatted_source: null,
              formatting: { ...current.verify.report.formatting, files_changed: 0 },
            },
          },
        },
      };
    });
  }, [activeTab]);

  useEffect(() => {
    return () => {
      if (verifyAbortRef.current) verifyAbortRef.current.abort();
    };
  }, []);

  /* ---------- Fix with AI: fix the failing checks (Java), each round re-checked in the sandbox ---------- */

  const fixAbortRef = useRef<AbortController | null>(null);

  const handleFix = useCallback(async () => {
    const result = results[activeTab];
    const program = programs.find(p => p.path === activeTab);
    if (!result || !program) return;
    const tabPath = activeTab;
    const source = result.editedModernSource || result.modernSource;
    const setFix = (v: Partial<FixState>) =>
      setResults(prev => {
        const current = prev[tabPath];
        if (!current) return prev;
        const base: FixState = current.fix || { running: false, step: '', result: null, error: null };
        return { ...prev, [tabPath]: { ...current, fix: { ...base, ...v } } };
      });

    if (fixAbortRef.current) fixAbortRef.current.abort();
    const controller = new AbortController();
    fixAbortRef.current = controller;
    setFix({ running: true, step: 'Starting...', result: null, error: null });

    const applyResult = (fixResult: FixResult) =>
      setResults(prev => {
        const current = prev[tabPath];
        if (!current) return prev;
        const updated: ProgramTransformResult = { ...current, fix: { ...(current.fix as FixState), result: fixResult } };
        if (fixResult.source) {
          // The best version replaces the code (shown as Edited; Revert undoes it) and its report is shown
          updated.editedModernSource = fixResult.source;
          updated.editIndicator = 'Edited';
          updated.verify = { running: false, step: '', error: null, report: fixResult.report, source: fixResult.source };
        }
        return { ...prev, [tabPath]: updated };
      });

    try {
      const resp = await fetch('/api/demystifier/transform/fix', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          modern_source: source,
          cobol_source: program.content,
          ...(testingMode && { testing_mode: true }),
        }),
        signal: controller.signal,
      });
      if (!resp.ok || !resp.body) {
        const err = await resp.json().catch(() => ({ error: 'Fixing with AI failed. Please try again.' }));
        setFix({ error: err.error || 'Fixing with AI failed. Please try again.' });
        return;
      }
      const reader = resp.body.getReader();
      const decoder = new TextDecoder();
      let buffer = '';
      const handle = (line: string) => {
        if (!line.trim()) return;
        try {
          const event = JSON.parse(line);
          if (event.type === 'status') setFix({ step: event.message || '' });
          else if (event.type === 'round') setFix({ step: `Round ${event.round}: ${event.applied} change(s) applied` });
          else if (event.type === 'result') applyResult(event.result as FixResult);
          else if (event.type === 'error') setFix({ error: event.error || event.message || 'Fixing with AI failed.' });
        } catch {
          // skip malformed lines
        }
      };
      while (true) {
        const { done, value } = await reader.read();
        if (done) break;
        buffer += decoder.decode(value, { stream: true });
        const lines = buffer.split('\n');
        buffer = lines.pop() || '';
        lines.forEach(handle);
      }
      handle(buffer);
    } catch (e) {
      if (e instanceof Error && e.name === 'AbortError') return;
      setFix({ error: 'Fixing with AI failed. Please try again.' });
    } finally {
      if (!controller.signal.aborted) setFix({ running: false });
    }
  }, [activeTab, results, programs, testingMode]);

  useEffect(() => {
    return () => {
      if (fixAbortRef.current) fixAbortRef.current.abort();
    };
  }, []);

  /* ---------- Parity: compare expected vs actual output ---------- */

  const handleRunParity = useCallback(() => {
    const result = runParityComparison(parityExpectedOutput, parityActualOutput);
    setParityResult(result);
    setParityDone(true);
  }, [parityExpectedOutput, parityActualOutput]);

  const handleResetParity = useCallback(() => {
    setParityResult(null);
    setParityDone(false);
  }, []);

  const handleRunCobol = useCallback(async () => {
    const program = programs.find(p => p.path === activeTab);
    if (!program) return;

    setCobolRunLoading(true);
    setCobolRunError(null);
    setCobolRunNote(null);
    try {
      const res = await fetch('/api/demystifier/cobol-run', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          cobol_source: program.content,
          test_input: parityInputData,
        }),
      });
      const data = await res.json();
      if (!res.ok) {
        throw new Error(data.error || `API returned ${res.status}`);
      }
      if (!data.success && data.cannot_run) {
        setCobolRunNote(data.build_errors);
        return;
      }
      if (!data.success) {
        throw new Error(data.build_errors || data.stderr || 'COBOL run failed');
      }
      setParityExpectedOutput(data.stdout);
    } catch (err) {
      const msg = err instanceof Error ? err.message : 'Unknown error';
      setCobolRunError(msg);
    } finally {
      setCobolRunLoading(false);
    }
  }, [activeTab, programs, parityInputData]);

  const handleProceedToPerformance = useCallback(() => {
    setStage('performance');
    setPerfData(null);
    setPerfError(null);
  }, []);

  /* ---------- Performance: call real LLM perf-eval (uses active tab) ---------- */

  const handleRunPerfEval = useCallback(async () => {
    const result = results[activeTab];
    const program = programs.find(p => p.path === activeTab);
    if (!result || !program) return;

    setPerfLoading(true);
    setPerfError(null);
    try {
      const res = await fetch('/api/demystifier/perf-eval', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          cobol_source: result.cobolSource || program.content,
          modern_source: result.editedModernSource || result.modernSource,
          target_lang: langLabel,
          program_name: program.name,
          ...(testingMode && { testing_mode: true }),
        }),
      });
      if (!res.ok) {
        const err = await res.json().catch(() => null);
        throw new Error(err && typeof err.error === 'string' ? err.error : `Performance analysis failed (server error ${res.status}).`);
      }
      const data: PerfData = await res.json();
      setPerfData(data);
    } catch (err) {
      const msg = err instanceof Error ? err.message : 'Unknown error';
      setPerfError(msg);
    } finally {
      setPerfLoading(false);
    }
  }, [activeTab, results, programs, langLabel, testingMode]);

  /* ---------- Execution benchmark ---------- */

  const handleRunBenchmark = useCallback(async () => {
    const result = results[activeTab];
    const program = programs.find(p => p.path === activeTab);
    if (!result || !program) return;

    setBenchLoading(true);
    setBenchError(null);
    try {
      const res = await fetch('/api/demystifier/perf-benchmark', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          cobol_source: result.cobolSource || program.content,
          modern_source: result.editedModernSource || result.modernSource,
          target_lang: targetLang,
          test_input: benchInput,
          iterations: 5,
        }),
      });
      if (!res.ok) {
        const errData = await res.json().catch(() => ({ error: `API returned ${res.status}` }));
        throw new Error(errData.error || errData.build_errors || `API returned ${res.status}`);
      }
      const data: BenchmarkResult = await res.json();
      setBenchResult(data);
    } catch (err) {
      const msg = err instanceof Error ? err.message : 'Unknown error';
      setBenchError(msg);
    } finally {
      setBenchLoading(false);
    }
  }, [activeTab, results, programs, targetLang, benchInput]);

  return (
    <div className="flex-1 flex flex-col overflow-hidden">
      {/* Sub-header with back + stepper */}
      <div className="flex items-center gap-4 px-5 py-3 bg-[#0c1018] border-b border-[#1e2736]">
        <button
          onClick={onBack}
          className="text-[11px] text-[#7a869a] hover:text-[#dbe4f0] transition-colors"
          style={mono}
        >
          {'\u2190'} Back
        </button>
        <div className="flex-1 flex items-center justify-center gap-1">
          {stages.map((s, i) => (
            <div key={s.key} className="flex items-center gap-1">
              <button
                onClick={() => {
                  if (s.key === 'plan') setStage('plan');
                  if (s.key === 'transform' && stage !== 'plan') setStage('transform');
                  if (s.key === 'parity' && batchDone) setStage('parity');
                  if (s.key === 'performance' && parityDone) setStage('performance');
                }}
                className={`px-3 py-1 text-[11px] rounded-md transition-colors ${
                  stage === s.key
                    ? 'bg-[#182233] text-[#45c4b0] border border-[#45c4b0]/30'
                    : 'text-[#5b6577] hover:text-[#9fb0c6]'
                }`}
                style={mono}
              >
                {i + 1}. {s.label}
              </button>
              {i < stages.length - 1 && (
                <span className="text-[#2a3140] text-xs">{'\u2192'}</span>
              )}
            </div>
          ))}
        </div>
        <div className="text-[10px] text-[#5b6577]" style={mono}>
          {langLabel} / {targetDb}
        </div>
      </div>

      {/* Stage content */}
      {/* Transform stage gets a full-height overflow-hidden container (IDE layout) */}
      {stage === 'transform' && (
        <div className="flex-1 flex flex-col overflow-hidden">
          <TransformStage
            programs={batchPrograms}
            skippedCount={skipped.length}
            results={results}
            activeTab={activeTab}
            onTabChange={setActiveTab}
            batchTransforming={batchTransforming}
            batchProgress={batchProgress}
            batchDone={batchDone}
            langLabel={langLabel}
            onCancelBatch={handleCancelBatch}
            onRetry={handleRetry}
            retryingPath={retryingPath}
            onModernCodeEdit={handleModernCodeEdit}
            onRevertEdits={handleRevertEdits}
            onProceedToParity={() => setStage('parity')}
            onTestInputChange={handleTestInputChange}
            onExpectedOutputChange={handleExpectedOutputChange}
            onRunLoop={handleRunLoop}
            onVerify={handleVerify}
            onApplyFormatting={handleApplyFormatting}
            onFix={handleFix}
          />
        </div>
      )}
      {/* Other stages keep padded scrollable container */}
      <div className={`flex-1 overflow-auto p-5 ${stage === 'transform' ? 'hidden' : ''}`}>
        {stage === 'plan' && (
          <PlanStage
            programs={programs}
            skipped={skipped}
            selected={selectedPaths}
            onToggle={handleToggleSelected}
            onSetAll={handleSetAllSelected}
            onStartBatchTransform={handleStartBatchTransform}
          />
        )}
        {stage === 'parity' && (
          <ParityStage
            inputData={parityInputData}
            expectedOutput={parityExpectedOutput}
            actualOutput={parityActualOutput}
            onInputDataChange={setParityInputData}
            onExpectedOutputChange={setParityExpectedOutput}
            onActualOutputChange={setParityActualOutput}
            onRunComparison={handleRunParity}
            onReset={handleResetParity}
            comparisonResult={parityResult}
            done={parityDone}
            showOnlyMismatches={parityShowOnlyMismatches}
            onToggleMismatchFilter={setParityShowOnlyMismatches}
            langLabel={langLabel}
            onProceedToPerformance={handleProceedToPerformance}
            onRunCobol={handleRunCobol}
            cobolRunLoading={cobolRunLoading}
            cobolRunError={cobolRunError}
            cobolRunNote={cobolRunNote}
          />
        )}
        {stage === 'performance' && (
          <PerformanceStage
            perfData={perfData}
            perfLoading={perfLoading}
            perfError={perfError}
            langLabel={langLabel}
            onRunLLMAnalysis={handleRunPerfEval}
            programName={activeProgram?.name || ''}
            benchInput={benchInput}
            onBenchInputChange={setBenchInput}
            benchLoading={benchLoading}
            benchResult={benchResult}
            benchError={benchError}
            onRunBenchmark={handleRunBenchmark}
          />
        )}
      </div>
    </div>
  );
}

/** How each program's outcome is shown in the batch progress list. */
const STATUS_CHIPS: Record<ProgramTransformResult['status'], { icon: string; suffix: string; className: string }> = {
  done: { icon: '\u2713', suffix: '', className: 'text-[#45c4b0] border-[#45c4b0]/20' },
  cached: { icon: '\u21BB', suffix: ' (cached)', className: 'text-[#60a5fa] border-[#60a5fa]/20' },
  failed: { icon: '\u2717', suffix: ' (failed)', className: 'text-[#f87171] border-[#f87171]/30' },
  cancelled: { icon: '\u2298', suffix: ' (cancelled)', className: 'text-[#7a869a] border-[#2a3140]' },
};

/* ---------- Plan Stage ---------- */

function PlanStage({
  programs,
  skipped,
  selected,
  onToggle,
  onSetAll,
  onStartBatchTransform,
}: {
  programs: ProgramEntry[];
  skipped: SkippedFile[];
  selected: Set<string>;
  onToggle: (path: string) => void;
  onSetAll: (all: boolean) => void;
  onStartBatchTransform: () => void;
}) {
  const selectedCount = programs.filter(p => selected.has(p.path)).length;
  const allSelected = programs.length > 0 && selectedCount === programs.length;

  const skippedList = skipped.length > 0 && (
    <div className="bg-[#0c1018] border border-[#1e2736] rounded-xl overflow-hidden mb-6">
      <div className="px-4 py-2.5 border-b border-[#1e2736] text-[10px] font-semibold text-[#5b6577] uppercase tracking-wider" style={mono}>
        Not transformed ({skipped.length})
      </div>
      {skipped.map(f => (
        <div key={f.path} className="flex items-center gap-4 px-4 py-2 border-b border-[#1e2736]/50 last:border-b-0">
          <span className="text-[11px] text-[#7a869a] w-56 truncate" style={mono} title={f.path}>{f.path}</span>
          <span className="text-[11px] text-[#5b6577]" style={sans}>{f.reason}</span>
        </div>
      ))}
    </div>
  );

  if (programs.length === 0) {
    return (
      <div className="max-w-4xl mx-auto mt-12">
        <p className="text-[13px] text-[#7a869a] text-center mb-6" style={sans}>
          No COBOL programs found in the repository sources.
        </p>
        {skippedList}
      </div>
    );
  }

  return (
    <div className="max-w-4xl mx-auto">
      <h2 className="text-[14px] font-semibold text-[#e6edf7] mb-1" style={mono}>
        Programs to Transform
      </h2>
      <p className="text-[11px] text-[#7a869a] mb-4" style={sans}>
        Choose the programs to transform; they are transformed one after another. Complexity is computed from LOC, call depth, and SQL density.
      </p>

      <div className="bg-[#0c1018] border border-[#1e2736] rounded-xl overflow-hidden mb-6">
        <table className="w-full">
          <thead>
            <tr className="border-b border-[#1e2736]">
              <th className="w-10 pl-4 py-2.5 text-left">
                <input
                  type="checkbox"
                  checked={allSelected}
                  onChange={() => onSetAll(!allSelected)}
                  aria-label={allSelected ? 'Select no programs' : 'Select all programs'}
                  className="accent-[#45c4b0] cursor-pointer"
                />
              </th>
              <th className="text-left px-4 py-2.5 text-[10px] font-semibold text-[#5b6577] uppercase tracking-wider" style={mono}>Program</th>
              <th className="text-left px-4 py-2.5 text-[10px] font-semibold text-[#5b6577] uppercase tracking-wider" style={mono}>Path</th>
              <th className="text-right px-4 py-2.5 text-[10px] font-semibold text-[#5b6577] uppercase tracking-wider" style={mono}>LOC</th>
              <th className="text-right px-4 py-2.5 text-[10px] font-semibold text-[#5b6577] uppercase tracking-wider" style={mono}>Calls</th>
              <th className="text-right px-4 py-2.5 text-[10px] font-semibold text-[#5b6577] uppercase tracking-wider" style={mono}>SQL</th>
              <th className="text-center px-4 py-2.5 text-[10px] font-semibold text-[#5b6577] uppercase tracking-wider" style={mono}>Complexity</th>
            </tr>
          </thead>
          <tbody>
            {programs.map((p) => (
              <tr
                key={p.path}
                onClick={() => onToggle(p.path)}
                className={`border-b border-[#1e2736]/50 last:border-b-0 cursor-pointer hover:bg-[#111823] ${selected.has(p.path) ? '' : 'opacity-50'}`}
              >
                <td className="w-10 pl-4 py-3">
                  <input
                    type="checkbox"
                    checked={selected.has(p.path)}
                    onChange={() => onToggle(p.path)}
                    onClick={e => e.stopPropagation()}
                    aria-label={`Transform ${p.name}`}
                    className="accent-[#45c4b0] cursor-pointer"
                  />
                </td>
                <td className="px-4 py-3">
                  <span className="text-[12px] font-semibold text-[#dbe4f0]" style={mono}>{p.name}</span>
                </td>
                <td className="px-4 py-3">
                  <span className="text-[10px] text-[#5b6577] truncate block max-w-[200px]" style={mono}>{p.path}</span>
                </td>
                <td className="px-4 py-3 text-right">
                  <span className="text-[11px] text-[#9fb0c6]" style={mono}>{p.loc.toLocaleString()}</span>
                </td>
                <td className="px-4 py-3 text-right">
                  <span className="text-[11px] text-[#9fb0c6]" style={mono}>{p.calls}</span>
                </td>
                <td className="px-4 py-3 text-right">
                  <span className="text-[11px] text-[#9fb0c6]" style={mono}>{p.sql}</span>
                </td>
                <td className="px-4 py-3 text-center">
                  <span
                    className="text-[10px] font-bold px-2 py-0.5 rounded inline-block"
                    style={{
                      ...mono,
                      color: COMPLEXITY_COLORS[p.complexity],
                      backgroundColor: COMPLEXITY_COLORS[p.complexity] + '15',
                    }}
                  >
                    {p.complexity}
                  </span>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      {skippedList}

      <div className="flex items-center justify-end gap-4">
        <span className="text-[11px] text-[#5b6577]" style={mono}>
          {selectedCount} of {programs.length} selected
        </span>
        <button
          onClick={onStartBatchTransform}
          disabled={selectedCount === 0}
          className="px-5 py-2 text-[12px] font-semibold rounded-lg bg-[#45c4b0] text-[#0a0e14] hover:bg-[#3db3a0] transition-colors disabled:opacity-40 disabled:cursor-not-allowed"
          style={mono}
        >
          Transform {selectedCount} Program{selectedCount !== 1 ? 's' : ''}
        </button>
      </div>
    </div>
  );
}

/* ---------- Transform Stage ---------- */

function TransformStage({
  programs,
  skippedCount,
  results,
  activeTab,
  onTabChange,
  batchTransforming,
  batchProgress,
  batchDone,
  langLabel,
  onCancelBatch,
  onRetry,
  retryingPath,
  onModernCodeEdit,
  onRevertEdits,
  onProceedToParity,
  onTestInputChange,
  onExpectedOutputChange,
  onRunLoop,
  onVerify,
  onApplyFormatting,
  onFix,
}: {
  programs: ProgramEntry[];
  skippedCount: number;
  results: Record<string, ProgramTransformResult>;
  activeTab: string;
  onTabChange: (path: string) => void;
  batchTransforming: boolean;
  batchProgress: { done: number; total: number; current: string };
  batchDone: boolean;
  langLabel: string;
  onCancelBatch: () => void;
  onRetry: (path: string) => void;
  retryingPath: string | null;
  onModernCodeEdit: (code: string) => void;
  onRevertEdits: () => void;
  onProceedToParity: () => void;
  onTestInputChange: (v: string) => void;
  onExpectedOutputChange: (v: string) => void;
  onRunLoop: () => void;
  onVerify: () => void;
  onApplyFormatting: () => void;
  onFix: () => void;
}) {
  const activeResult = results[activeTab] || null;
  const activeProgram = programs.find(p => p.path === activeTab);

  const [activeFileIndex, setActiveFileIndex] = useState(0);

  // Reset file index when program tab changes
  useEffect(() => {
    setActiveFileIndex(0);
  }, [activeTab]);

  const parsedFiles = useMemo(
    () => activeResult ? parseModernFiles(activeResult.editedModernSource) : [],
    [activeResult?.editedModernSource]
  );
  const activeFile = parsedFiles[activeFileIndex] || parsedFiles[0];
  const isMultiFile = parsedFiles.length > 1;

  const handleFileEdit = useCallback((newContent: string) => {
    const updated = parsedFiles.map((f, i) =>
      i === activeFileIndex ? { ...f, content: newContent } : f
    );
    onModernCodeEdit(reassembleModernSource(updated));
  }, [parsedFiles, activeFileIndex, onModernCodeEdit]);

  // While batch is running, show progress card (centered with padding)
  if (batchTransforming) {
    return (
      <div className="max-w-2xl mx-auto mt-16 text-center px-5">
        <div className="inline-block w-8 h-8 border-2 border-[#45c4b0] border-t-transparent rounded-full animate-spin mb-4" />
        <h2 className="text-[14px] font-semibold text-[#e6edf7] mb-2" style={mono}>
          Transforming {batchProgress.done + 1} of {batchProgress.total} programs
        </h2>
        <p className="text-[11px] text-[#7a869a] mb-6" style={sans}>
          Currently transforming <span className="text-[#dbe4f0] font-semibold" style={mono}>{batchProgress.current}</span>
          {' '}&mdash; analyzing call graph, extracting SQL, mapping to {langLabel} idioms...
        </p>

        {/* Progress bar */}
        <div className="w-full bg-[#111823] rounded-full h-2 border border-[#1e2736] overflow-hidden mb-3">
          <div
            className="h-full bg-[#45c4b0] rounded-full transition-all duration-300"
            style={{ width: `${batchProgress.total > 0 ? Math.round((batchProgress.done / batchProgress.total) * 100) : 0}%` }}
          />
        </div>
        <p className="text-[11px] text-[#5b6577]" style={mono}>
          {batchProgress.done} / {batchProgress.total} complete
        </p>
        <button
          onClick={onCancelBatch}
          className="mt-4 px-4 py-1.5 text-[11px] font-semibold rounded-md border border-[#2a3140] text-[#9fb0c6] hover:text-[#e6edf7] hover:border-[#f87171] transition-colors"
          style={mono}
          title="Stop the batch: nothing more is sent"
        >
          Cancel
        </button>

        {/* Completed tabs preview */}
        {batchProgress.done > 0 && (
          <div className="mt-6 flex flex-wrap gap-2 justify-center">
            {programs.slice(0, batchProgress.done).map(p => {
              const chip = STATUS_CHIPS[results[p.path]?.status ?? 'done'];
              return (
                <span
                  key={p.path}
                  className={`px-3 py-1 text-[10px] rounded-md border bg-[#182233] ${chip.className}`}
                  style={mono}
                >
                  {chip.icon} {p.name}{chip.suffix}
                </span>
              );
            })}
            {programs.slice(batchProgress.done).map(p => (
              <span
                key={p.path}
                className="px-3 py-1 text-[10px] rounded-md bg-[#111823] text-[#5b6577] border border-[#1e2736]"
                style={mono}
              >
                {p.name}
              </span>
            ))}
          </div>
        )}
      </div>
    );
  }

  if (!batchDone || !activeResult || !activeProgram) {
    return null;
  }

  const cobolLines = activeResult.cobolSource.split('\n');
  const cobolLoc = cobolLines.length;
  const modernContent = activeFile ? activeFile.content : activeResult.editedModernSource;
  const modernLines = modernContent.split('\n');
  const modernLoc = modernLines.length;

  const indicatorColors = {
    Original: { bg: 'bg-[#45c4b0]/10', border: 'border-[#45c4b0]/30', text: 'text-[#45c4b0]' },
    Cached: { bg: 'bg-[#60a5fa]/10', border: 'border-[#60a5fa]/30', text: 'text-[#60a5fa]' },
    Edited: { bg: 'bg-[#fbbf24]/10', border: 'border-[#fbbf24]/30', text: 'text-[#fbbf24]' },
    Failed: { bg: 'bg-[#f87171]/10', border: 'border-[#f87171]/30', text: 'text-[#f87171]' },
    Cancelled: { bg: 'bg-[#5b6577]/10', border: 'border-[#5b6577]/30', text: 'text-[#7a869a]' },
  };
  const notTransformed = activeResult.status === 'failed' || activeResult.status === 'cancelled';
  const badge = activeResult.status === 'failed' ? 'Failed'
    : activeResult.status === 'cancelled' ? 'Cancelled'
    : activeResult.editIndicator;
  const ic = indicatorColors[badge];

  // e.g. "5 done · 1 failed · 3 skipped (not programs)"
  const counts = { done: 0, failed: 0, cancelled: 0 };
  for (const p of programs) {
    const st = results[p.path]?.status;
    if (st === 'done' || st === 'cached') counts.done++;
    else if (st === 'failed') counts.failed++;
    else if (st === 'cancelled') counts.cancelled++;
  }
  const summary = [
    `${counts.done} done`,
    counts.failed ? `${counts.failed} failed` : '',
    counts.cancelled ? `${counts.cancelled} cancelled` : '',
    // files the Plan step set aside (screen maps, data, empty files), not programs still to do
    skippedCount ? `${skippedCount} skipped (not programs)` : '',
  ].filter(Boolean).join(' \u00B7 ');

  return (
    <div className="flex flex-col h-full">
      {/* ── Tab bar ────────────────────────────────────────── */}
      <div className="flex items-center justify-between px-4 py-0 bg-[#0c1018] border-b border-[#1e2736] shrink-0">
        <div className="flex items-center gap-0">
          {programs.map(p => {
            const hasResult = !!results[p.path];
            const isActive = p.path === activeTab;
            const pResult = results[p.path];
            const isEdited = pResult?.editIndicator === 'Edited';
            const isFailed = pResult?.status === 'failed';
            const isCancelled = pResult?.status === 'cancelled';
            return (
              <button
                key={p.path}
                onClick={() => hasResult && onTabChange(p.path)}
                disabled={!hasResult}
                className={`px-4 py-2.5 text-[11px] border-b-2 transition-colors ${
                  isActive
                    ? 'bg-[#0a0e14] text-[#e6edf7] border-[#45c4b0]'
                    : hasResult
                      ? 'text-[#7a869a] border-transparent hover:text-[#9fb0c6] hover:bg-[#111823]'
                      : 'text-[#3a4456] border-transparent cursor-not-allowed'
                }`}
                style={mono}
              >
                {p.name}
                {isEdited && <span className="ml-1.5 text-[#fbbf24]">{'\u2022'}</span>}
                {isFailed && <span className="ml-1.5 text-[#f87171]" aria-label="failed">{'\u2717'}</span>}
                {isCancelled && <span className="ml-1.5 text-[#7a869a]" aria-label="cancelled">{'\u2298'}</span>}
              </button>
            );
          })}
        </div>
        <div className="flex items-center gap-3">
          <span className="text-[10px] text-[#5b6577] whitespace-nowrap" style={mono}>{summary}</span>
          <span
            className={`text-[9px] font-semibold px-2 py-0.5 rounded-full border ${ic.bg} ${ic.border} ${ic.text}`}
            style={mono}
            title={activeResult.editIndicator === 'Edited' ? 'Your edits stay in this browser tab only; they are not saved or shared' : undefined}
          >
            {badge}{activeResult.cached && badge === 'Cached' ? ' (from cache)' : ''}
          </span>
          {activeResult.editIndicator === 'Edited' && (
            <button
              onClick={onRevertEdits}
              className="px-2.5 py-1 text-[10px] font-semibold rounded-md border border-[#2a3140] text-[#9fb0c6] hover:text-[#e6edf7] hover:border-[#45c4b0] transition-colors"
              style={mono}
              title="Discard your edits to this program and show the generated code again"
            >
              Revert
            </button>
          )}
          <button
            onClick={onProceedToParity}
            className="px-4 py-1.5 text-[11px] font-semibold rounded-md bg-[#45c4b0] text-[#0a0e14] hover:bg-[#3db3a0] transition-colors"
            style={mono}
          >
            Proceed to Parity {'\u2192'}
          </button>
        </div>
      </div>

      {/* ── Code panels (flex-1, two-pane with divider) ─── */}
      <div className="flex-1 flex min-h-0 overflow-hidden">

        {/* LEFT: COBOL Source (read-only, CodeFlux-style) */}
        <div className="flex-1 flex flex-col min-w-0 border-r border-[#1e2736]">
          {/* File tab bar */}
          <div className="flex items-center h-9 px-3 bg-[#0c1018] border-b border-[#1e2736] shrink-0">
            <span className="w-2 h-2 rounded-full bg-[#f97316] mr-2 shrink-0" />
            <span className="text-[11px] text-[#9fb0c6] truncate" style={mono}>
              {activeProgram.path}
            </span>
            <span className="text-[10px] text-[#5b6577] ml-3 shrink-0" style={mono}>
              {cobolLoc.toLocaleString()} LOC
            </span>
          </div>
          {/* Code content */}
          <div className="flex-1 overflow-auto bg-[#0a0e14]">
            <pre className="text-[12px] leading-[1.6]" style={mono}>
              <code>
                {cobolLines.map((line, i) => (
                  <div key={i} className="flex hover:bg-[#111823]">
                    <span
                      className="inline-block w-12 text-right pr-4 select-none shrink-0"
                      style={{ color: '#3a4250' }}
                    >
                      {i + 1}
                    </span>
                    {highlightCobolLine(line)}
                  </div>
                ))}
              </code>
            </pre>
          </div>
        </div>

        {/* RIGHT when not transformed: the reason and Retry */}
        {notTransformed && (
          <div className="flex-1 flex flex-col items-center justify-center min-w-0 gap-3 px-6 text-center bg-[#0a0e14]">
            <span className={`text-[13px] ${activeResult.status === 'failed' ? 'text-[#f87171]' : 'text-[#7a869a]'}`} style={mono}>
              {activeResult.status === 'failed' ? '\u2717' : '\u2298'} {activeResult.error}
            </span>
            <button
              onClick={() => onRetry(activeTab)}
              disabled={retryingPath === activeTab}
              className="px-4 py-1.5 text-[11px] font-semibold rounded-md bg-[#45c4b0] text-[#0a0e14] hover:bg-[#3db3a0] transition-colors disabled:opacity-50"
              style={mono}
            >
              {retryingPath === activeTab ? 'Transforming\u2026' : 'Retry'}
            </button>
          </div>
        )}

        {/* RIGHT: Modern Output (editable, CodeFlux-style) */}
        {!notTransformed && (
        <div className="flex-1 flex flex-col min-w-0">
          {/* File tab bar */}
          <div className="flex items-center justify-between bg-[#0c1018] border-b border-[#1e2736] shrink-0" style={{ minHeight: 36 }}>
            {isMultiFile ? (
              <>
                <div className="flex items-center min-w-0 overflow-x-auto gap-0 flex-1" style={{ scrollbarWidth: 'none' }}>
                  <span className="w-2 h-2 rounded-full bg-[#45c4b0] mx-2 shrink-0" />
                  {parsedFiles.map((f, i) => (
                    <button
                      key={f.path}
                      title={f.path}
                      onClick={() => setActiveFileIndex(i)}
                      className={`px-3 py-2 text-[11px] border-b-2 transition-colors whitespace-nowrap shrink-0 ${
                        i === activeFileIndex
                          ? 'text-[#e6edf7] border-[#45c4b0] bg-[#0a0e14]'
                          : 'text-[#7a869a] border-transparent hover:text-[#9fb0c6] hover:bg-[#111823]'
                      }`}
                      style={mono}
                    >
                      {f.filename}
                    </button>
                  ))}
                </div>
                <div className="flex items-center gap-2 px-3 shrink-0">
                  <span className="text-[10px] text-[#5b6577]" style={mono}>
                    {modernLoc.toLocaleString()} LOC
                  </span>
                  <span className="text-[9px] text-[#5b6577] bg-[#111823] px-1.5 py-0.5 rounded" style={mono}>
                    {parsedFiles.length} files
                  </span>
                  <span className="text-[9px] text-[#5b6577]" style={mono}>editable</span>
                </div>
              </>
            ) : (
              <>
                <div className="flex items-center min-w-0 px-3">
                  <span className="w-2 h-2 rounded-full bg-[#45c4b0] mr-2 shrink-0" />
                  <span className="text-[11px] text-[#9fb0c6] truncate" style={mono}>
                    {langLabel} Output
                  </span>
                  <span className="text-[10px] text-[#5b6577] ml-3 shrink-0" style={mono}>
                    {modernLoc.toLocaleString()} LOC
                  </span>
                </div>
                <span className="text-[9px] text-[#5b6577] shrink-0 px-3" style={mono}>editable</span>
              </>
            )}
          </div>
          {/* Editable code with line numbers */}
          <div className="flex-1 flex min-h-0 overflow-hidden bg-[#0a0e14]">
            {/* Line numbers gutter */}
            <div className="overflow-hidden shrink-0 select-none pt-0">
              <div className="text-[12px] leading-[1.6]" style={mono}>
                {modernLines.map((_, i) => (
                  <div
                    key={i}
                    className="w-12 text-right pr-4"
                    style={{ color: '#3a4250' }}
                  >
                    {i + 1}
                  </div>
                ))}
              </div>
            </div>
            {/* Textarea */}
            <textarea
              value={modernContent}
              onChange={e => isMultiFile ? handleFileEdit(e.target.value) : onModernCodeEdit(e.target.value)}
              className="flex-1 bg-transparent text-[12px] text-[#9fb0c6] leading-[1.6] resize-none focus:outline-none p-0 m-0 border-none"
              style={{ ...mono, tabSize: 4 }}
              spellCheck={false}
              wrap="off"
            />
          </div>
        </div>
        )}
      </div>

      {/* ── Results panel (below the code) ─────────────── */}
      <div className="shrink-0 border-t border-[#1e2736] bg-[#0c1018]">
        {/* Results header */}
        <div className="flex items-center px-4 py-2 border-b border-[#1e2736]">
          <span className="text-[10px] text-[#5b6577] uppercase tracking-wider font-semibold" style={mono}>
            Results
          </span>
          <span className="text-[10px] text-[#3a4456] mx-2" style={mono}>&mdash;</span>
          <span className="text-[10px] text-[#5b6577]" style={mono}>
            {activeProgram.name} {'\u2192'} {langLabel}
          </span>
        </div>

        <div className="flex divide-x divide-[#1e2736]">
          {/* Left: File tree */}
          <div className="w-[280px] shrink-0 px-4 py-3 max-h-[220px] overflow-y-auto">
            <span className="text-[10px] text-[#5b6577] uppercase tracking-wider font-semibold block mb-2" style={mono}>
              Generated Package Structure
            </span>
            {activeResult.fileTree.length > 0 ? (
              <div className="text-[11px] text-[#9fb0c6] leading-relaxed" style={mono}>
                {activeResult.fileTree.map((line, i) => {
                  const fileIdx = parsedFiles.findIndex(f => f.path === line);
                  const isClickable = fileIdx >= 0;
                  const isActiveFile = fileIdx === activeFileIndex;
                  return (
                    <div
                      key={i}
                      className={`whitespace-pre px-1 -mx-1 rounded ${
                        isActiveFile ? 'bg-[#45c4b0]/10' : 'hover:bg-[#111823]'
                      } ${isClickable ? 'cursor-pointer' : ''}`}
                      onClick={() => { if (isClickable) setActiveFileIndex(fileIdx); }}
                    >
                      {line.includes('/') || line.includes('\\') ? (
                        <span className={isActiveFile ? 'text-[#45c4b0]' : 'text-[#60a5fa]'}>{line}</span>
                      ) : (
                        <span>{line}</span>
                      )}
                    </div>
                  );
                })}
              </div>
            ) : (
              <p className="text-[10px] text-[#3a4456]" style={mono}>No file tree available</p>
            )}
          </div>

          {/* Right: Verification loop */}
          <div className="flex-1 px-4 py-3 max-h-[220px] overflow-y-auto">
            <span className="text-[10px] text-[#5b6577] uppercase tracking-wider font-semibold block mb-2" style={mono}>
              Verification Loop
            </span>

            <div className="flex gap-3 mb-3">
              <div className="flex-1">
                <label className="block text-[9px] text-[#5b6577] mb-1 uppercase tracking-wider" style={mono}>
                  Test Input (stdin)
                </label>
                <textarea
                  value={activeResult.testInput}
                  onChange={e => onTestInputChange(e.target.value)}
                  disabled={activeResult.loopRunning}
                  placeholder="Pipe-delimited records, one per line"
                  className="w-full h-20 p-2 text-[11px] text-[#9fb0c6] bg-[#111823] border border-[#232c3c] rounded-md resize-none focus:outline-none focus:border-[#45c4b0] disabled:opacity-50 placeholder-[#4a5568]"
                  style={mono}
                  spellCheck={false}
                />
              </div>
              <div className="flex-1">
                <label className="block text-[9px] text-[#5b6577] mb-1 uppercase tracking-wider" style={mono}>
                  Expected Output (stdout)
                </label>
                <textarea
                  value={activeResult.expectedOutput}
                  onChange={e => onExpectedOutputChange(e.target.value)}
                  disabled={activeResult.loopRunning}
                  placeholder="Expected stdout, one record per line"
                  className="w-full h-20 p-2 text-[11px] text-[#9fb0c6] bg-[#111823] border border-[#232c3c] rounded-md resize-none focus:outline-none focus:border-[#45c4b0] disabled:opacity-50 placeholder-[#4a5568]"
                  style={mono}
                  spellCheck={false}
                />
              </div>
              <div className="flex flex-col justify-end shrink-0">
                {!activeResult.loopRunning && !activeResult.loopResult && (
                  <button
                    onClick={onRunLoop}
                    disabled={!activeResult.testInput.trim() || !activeResult.expectedOutput.trim()}
                    className="px-4 py-2 text-[11px] font-semibold rounded-md bg-[#60a5fa] text-[#0a0e14] hover:bg-[#4f8fe8] transition-colors disabled:opacity-40 whitespace-nowrap"
                    style={mono}
                  >
                    Run Loop
                  </button>
                )}
                {!activeResult.loopRunning && activeResult.loopResult && (
                  <button
                    onClick={onRunLoop}
                    disabled={!activeResult.testInput.trim() || !activeResult.expectedOutput.trim()}
                    className={`px-4 py-2 text-[11px] font-semibold rounded-md border transition-colors whitespace-nowrap ${
                      activeResult.loopResult.success
                        ? 'border-[#4ade80]/30 text-[#4ade80] hover:bg-[#4ade80]/10'
                        : 'border-[#f87171]/30 text-[#f87171] hover:bg-[#f87171]/10'
                    }`}
                    style={mono}
                  >
                    Run Again
                  </button>
                )}
              </div>
            </div>

            {/* Loop running indicator */}
            {activeResult.loopRunning && (() => {
              const latestStatus = [...activeResult.loopEvents].reverse().find(e => e.type === 'status');
              const latestIterStart = [...activeResult.loopEvents].reverse().find(e => e.type === 'iteration_start');
              const currentIter = latestIterStart?.iteration ?? 0;
              const maxIter = latestIterStart?.max_iterations ?? 5;
              return (
                <div className="flex items-center gap-3 p-3 bg-[#111823] border border-[#232c3c] rounded-md">
                  <div className="w-4 h-4 border-2 border-[#60a5fa] border-t-transparent rounded-full animate-spin shrink-0" />
                  <div>
                    <span className="text-[11px] font-semibold text-[#e6edf7]" style={mono}>
                      Running
                    </span>
                    {currentIter > 0 && (
                      <span className="text-[10px] text-[#9fb0c6] ml-2" style={mono}>
                        Iteration {currentIter}/{maxIter}
                      </span>
                    )}
                    {latestStatus?.message && (
                      <span className="text-[10px] text-[#7a869a] ml-2" style={mono}>
                        {latestStatus.message}
                      </span>
                    )}
                  </div>
                </div>
              );
            })()}

            {/* Loop result */}
            {!activeResult.loopRunning && activeResult.loopResult && (
              <div className={`flex items-center gap-2 p-3 rounded-md border ${
                activeResult.loopResult.success
                  ? 'bg-[#4ade80]/10 border-[#4ade80]/30'
                  : 'bg-[#f87171]/10 border-[#f87171]/30'
              }`}>
                <span className={`text-[14px] ${activeResult.loopResult.success ? 'text-[#4ade80]' : 'text-[#f87171]'}`}>
                  {activeResult.loopResult.success ? '\u2713' : '\u2717'}
                </span>
                <div>
                  <span className={`text-[11px] font-semibold ${activeResult.loopResult.success ? 'text-[#4ade80]' : 'text-[#f87171]'}`} style={mono}>
                    {activeResult.loopResult.success ? 'Passed' : 'Failed'}
                  </span>
                  <span className="text-[10px] text-[#9fb0c6] ml-2" style={sans}>
                    {activeResult.loopResult.iterations} iteration{activeResult.loopResult.iterations !== 1 ? 's' : ''}
                    {activeResult.loopResult.reason && activeResult.loopResult.reason !== 'match'
                      ? ` \u2014 ${activeResult.loopResult.reason.replace(/_/g, ' ')}`
                      : ''}
                  </span>
                  {activeResult.loopResult.success && (
                    <span className="text-[9px] text-[#7a869a] ml-2" style={sans}>
                      Verified code applied to editor
                    </span>
                  )}
                </div>
              </div>
            )}
          </div>

          {/* Right: Standards check (projects built on the Yumesorai Java standard) */}
          {activeResult.fileTree.includes('yumesorai-java-parent/pom.xml') && (
            <StandardsPanel
              verify={activeResult.verify}
              fix={activeResult.fix}
              currentSource={activeResult.editedModernSource || activeResult.modernSource}
              onVerify={onVerify}
              onApplyFormatting={onApplyFormatting}
              onFix={onFix}
            />
          )}
        </div>
      </div>
    </div>
  );
}

/* ---------- Standards check panel ---------- */

const GATE_STYLE: Record<VerifyGate['status'], { icon: string; color: string }> = {
  passed: { icon: '✓', color: '#4ade80' },
  failed: { icon: '✗', color: '#f87171' },
  not_run: { icon: '–', color: '#5b6577' },
};

const FIX_STOP: Record<string, string> = {
  passed: 'all checks pass',
  max_rounds: 'stopped after 3 rounds',
  no_progress: 'stopped: a round did not improve the checks',
  no_valid_edits: 'stopped: the AI proposed no change that could be applied',
  unusable_answer: "stopped: the AI's answer could not be used",
  answer_too_long: "stopped: the AI's answer was too long",
  nothing_to_fix: 'nothing the AI can fix in the code',
  build_error: 'stopped: the build could not finish (for example, it ran out of time)',
  check_failed: 'stopped: a sandbox check could not finish; kept the best version',
  ai_error: 'stopped: the AI service could not be reached; kept the best version',
};

function FixSummary({ fix }: { fix: FixState }) {
  const r = fix.result;
  if (!r) return null;
  const cost = r.usage.cost !== null && r.usage.cost !== undefined ? ` · $${r.usage.cost.toFixed(2)}` : '';
  return (
    <div className="mt-2 p-2 rounded-md bg-[#111823] border border-[#232c3c]">
      <p className="text-[10px] text-[#9fb0c6]" style={sans}>
        <span className="font-semibold" style={{ color: r.status === 'passed' ? '#4ade80' : '#fbbf24' }}>AI fix:</span>{' '}
        {FIX_STOP[r.stop] || r.stop}
        {r.source ? '' : ' (code unchanged)'}
      </p>
      <p className="text-[9px] text-[#7a869a] mt-0.5" style={mono}>
        {r.cached ? 'saved result' : `${r.ai_calls} AI call${r.ai_calls !== 1 ? 's' : ''}${cost} · ${Math.round(r.seconds)} s`}
        {r.best_round > 0 ? ` · kept round ${r.best_round}` : ''}
      </p>
      {r.changes.length > 0 && (
        <ul className="mt-1 space-y-1">
          {r.changes.map((c, i) => (
            <li key={i} className="text-[9px] leading-snug" style={mono}>
              <span className="text-[#60a5fa]">{c.path.split('/').pop()}</span>
              {c.review && <span className="ml-1 px-1 rounded bg-[#fbbf24]/15 text-[#fbbf24]">review</span>}
              <span className="text-[#7a869a] ml-1" style={sans}>{c.reason}</span>
              {c.changes_test_expectation && c.cobol_evidence && (
                <span className="block ml-2 text-[#5b6577]" style={sans}>COBOL: {c.cobol_evidence}</span>
              )}
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}

function StandardsPanel({
  verify,
  fix,
  currentSource,
  onVerify,
  onApplyFormatting,
  onFix,
}: {
  verify: VerifyState | undefined;
  fix: FixState | undefined;
  currentSource: string;
  onVerify: () => void;
  onApplyFormatting: () => void;
  onFix: () => void;
}) {
  const [openGate, setOpenGate] = useState<string | null>(null);
  const report = verify?.report || null;
  const stale = !!report && !verify?.running && verify?.source !== currentSource;
  const failing = report ? report.gates.filter(g => g.status === 'failed').length : 0;

  return (
    <div className="w-[380px] shrink-0 px-4 py-3 max-h-[220px] overflow-y-auto">
      <div className="flex items-center justify-between mb-2">
        <span className="text-[10px] text-[#5b6577] uppercase tracking-wider font-semibold" style={mono}>
          Standards Check
        </span>
        {!verify?.running && !fix?.running && (
          <button
            onClick={onVerify}
            className="px-3 py-1 text-[10px] font-semibold rounded-md bg-[#45c4b0] text-[#0a0e14] hover:bg-[#3bb09e] transition-colors"
            style={mono}
          >
            {report ? 'Check again' : 'Verify'}
          </button>
        )}
      </div>

      {!verify && (
        <p className="text-[10px] text-[#7a869a] leading-relaxed" style={sans}>
          Builds this project in an isolated sandbox and runs every check of the Yumesorai Java
          standard: compile, Error Prone, tests, architecture rules, Google style, SpotBugs, PMD
          and the SBOM. Takes about a minute.
        </p>
      )}

      {fix?.running && (
        <div className="flex items-center gap-2 p-2 mb-2 bg-[#111823] border border-[#232c3c] rounded-md">
          <div className="w-3.5 h-3.5 border-2 border-[#60a5fa] border-t-transparent rounded-full animate-spin shrink-0" />
          <span className="text-[10px] text-[#9fb0c6]" style={mono}>{fix.step || 'Working...'}</span>
        </div>
      )}
      {fix?.error && !fix.running && (
        <p className="text-[10px] text-[#f87171] mb-2" style={sans}>{fix.error}</p>
      )}
      {fix?.result && !fix.running && <FixSummary fix={fix} />}

      {verify?.running && (
        <div className="flex items-center gap-2 p-2 bg-[#111823] border border-[#232c3c] rounded-md">
          <div className="w-3.5 h-3.5 border-2 border-[#45c4b0] border-t-transparent rounded-full animate-spin shrink-0" />
          <span className="text-[10px] text-[#9fb0c6]" style={mono}>{verify.step || 'Working...'}</span>
        </div>
      )}

      {verify?.error && !verify.running && (
        <p className="text-[10px] text-[#f87171]" style={sans}>{verify.error}</p>
      )}

      {report && !verify?.running && (
        <div>
          <div className={`flex items-center gap-2 px-2 py-1.5 mb-2 rounded-md border ${
            report.status === 'passed' ? 'bg-[#4ade80]/10 border-[#4ade80]/30' : 'bg-[#f87171]/10 border-[#f87171]/30'
          }`}>
            <span className="text-[11px] font-semibold" style={{ ...mono, color: report.status === 'passed' ? '#4ade80' : '#f87171' }}>
              {report.status === 'passed'
                ? 'All checks passed'
                : report.status === 'error'
                  ? 'The build could not finish'
                  : `${failing} check${failing !== 1 ? 's' : ''} failed`}
            </span>
            <span className="text-[9px] text-[#7a869a] ml-auto" style={mono}>
              {report.cached ? 'saved result' : `${Math.round(report.timing_s.total)} s`}
            </span>
          </div>

          {stale && (
            <p className="text-[9px] text-[#fbbf24] mb-2" style={sans}>
              The code has changed since this check. Check again to verify the current code.
            </p>
          )}

          {report.status !== 'passed' && !stale && !fix?.running && (
            <button
              onClick={onFix}
              className="w-full mb-2 px-3 py-1 text-[10px] font-semibold rounded-md border border-[#60a5fa]/40 text-[#60a5fa] hover:bg-[#60a5fa]/10 transition-colors"
              style={mono}
            >
              Fix with AI (up to 3 rounds)
            </button>
          )}

          {report.formatted_source && !stale && (
            <div className="flex items-center gap-2 mb-2">
              <span className="text-[9px] text-[#9fb0c6]" style={sans}>
                {report.formatting.files_changed} file{report.formatting.files_changed !== 1 ? 's' : ''} reformatted (google-java-format)
              </span>
              <button
                onClick={onApplyFormatting}
                className="ml-auto px-2 py-0.5 text-[9px] rounded border border-[#45c4b0]/40 text-[#45c4b0] hover:bg-[#45c4b0]/10"
                style={mono}
              >
                Apply formatting
              </button>
            </div>
          )}

          <ul className="space-y-0.5">
            {report.gates.map(g => {
              const style = GATE_STYLE[g.status];
              const open = openGate === g.id && g.findings.length > 0;
              return (
                <li key={g.id}>
                  <button
                    onClick={() => setOpenGate(open ? null : g.id)}
                    className={`w-full flex items-center gap-2 text-left px-1 py-0.5 rounded ${
                      g.findings.length ? 'hover:bg-[#111823] cursor-pointer' : 'cursor-default'
                    }`}
                  >
                    <span className="w-3 text-[11px]" style={{ color: style.color }}>{style.icon}</span>
                    <span className="flex-1 text-[10px] text-[#9fb0c6]" style={sans}>{g.label}</span>
                    <span className="text-[9px]" style={{ ...mono, color: style.color }}>
                      {g.status === 'failed'
                        ? `${g.count} issue${g.count !== 1 ? 's' : ''}`
                        : g.status === 'not_run'
                          ? 'not run'
                          : g.run !== undefined
                            ? `${g.run} run`
                            : g.components
                              ? `${g.components} parts`
                              : 'ok'}
                    </span>
                  </button>
                  {open && (
                    <ul className="ml-5 mt-0.5 mb-1 space-y-1">
                      {g.findings.map((f, i) => (
                        <li key={i} className="text-[9px] leading-snug" style={mono}>
                          <span className="text-[#60a5fa]">{f.file.split('/').pop()}{f.line ? `:${f.line}` : ''}</span>
                          <span className="text-[#fbbf24] ml-1">{f.rule}</span>
                          <span className="text-[#7a869a] ml-1" style={sans}>{f.message}</span>
                        </li>
                      ))}
                      {g.count > g.findings.length && (
                        <li className="text-[9px] text-[#5b6577]" style={sans}>and {g.count - g.findings.length} more</li>
                      )}
                    </ul>
                  )}
                </li>
              );
            })}
          </ul>
          {report.coverage_line_pct !== null && (
            <p className="text-[9px] text-[#7a869a] mt-2" style={sans}>
              Line coverage {report.coverage_line_pct}% (the strict profile requires 80%).
            </p>
          )}
        </div>
      )}
    </div>
  );
}

/* ---------- Loop Event Row ---------- */

function LoopEventRow({ event, langLabel }: { event: LoopEvent; langLabel: string }) {
  if (event.type === 'iteration_start') {
    return (
      <div className="text-[10px] text-[#60a5fa] font-semibold pt-2" style={mono}>
        --- Iteration {event.iteration}/{event.max_iterations} ---
      </div>
    );
  }

  const stepIcons: Record<string, string> = {
    transforming: '\u25B6',
    fixing: '\u21BB',
    generated: '\u2713',
    building: '\u2692',
    built: '\u2713',
    build_failed: '\u2717',
    running: '\u25B6',
    ran: '\u2713',
    run_failed: '\u2717',
    comparing: '\u2194',
    match: '\u2713',
    mismatch: '\u2260',
  };

  const stepColors: Record<string, string> = {
    transforming: '#9fb0c6',
    fixing: '#fbbf24',
    generated: '#4ade80',
    building: '#9fb0c6',
    built: '#4ade80',
    build_failed: '#f87171',
    running: '#9fb0c6',
    ran: '#4ade80',
    run_failed: '#f87171',
    comparing: '#9fb0c6',
    match: '#4ade80',
    mismatch: '#f87171',
  };

  const step = event.step || '';
  const icon = stepIcons[step] || '\u2022';
  const color = event.type === 'error' ? '#f87171' : (stepColors[step] || '#9fb0c6');

  return (
    <div>
      <div className="flex items-start gap-2">
        <span className="text-[10px] shrink-0 w-4 text-center" style={{ ...mono, color }}>{icon}</span>
        <span className="text-[10px]" style={{ ...mono, color }}>{event.message}</span>
      </div>
      {event.errors && (
        <pre className="ml-6 mt-1 text-[9px] text-[#f87171] bg-[#111823] rounded p-2 overflow-x-auto max-h-24" style={mono}>
          {event.errors.slice(0, 1500)}
        </pre>
      )}
      {event.diff && (
        <pre className="ml-6 mt-1 text-[9px] text-[#fbbf24] bg-[#111823] rounded p-2 overflow-x-auto max-h-24" style={mono}>
          {event.diff.slice(0, 1500)}
        </pre>
      )}
    </div>
  );
}

/* ---------- Parity Stage ---------- */

function handleFileRead(setter: (v: string) => void) {
  return (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
      if (typeof reader.result === 'string') setter(reader.result);
    };
    reader.readAsText(file);
    e.target.value = ''; // reset so same file can be re-selected
  };
}

function ParityStage({
  inputData,
  expectedOutput,
  actualOutput,
  onInputDataChange,
  onExpectedOutputChange,
  onActualOutputChange,
  onRunComparison,
  onReset,
  comparisonResult,
  done,
  showOnlyMismatches,
  onToggleMismatchFilter,
  langLabel,
  onProceedToPerformance,
  onRunCobol,
  cobolRunLoading,
  cobolRunError,
  cobolRunNote,
}: {
  inputData: string;
  expectedOutput: string;
  actualOutput: string;
  onInputDataChange: (v: string) => void;
  onExpectedOutputChange: (v: string) => void;
  onActualOutputChange: (v: string) => void;
  onRunComparison: () => void;
  onReset: () => void;
  comparisonResult: ParityComparisonResult | null;
  done: boolean;
  showOnlyMismatches: boolean;
  onToggleMismatchFilter: (v: boolean) => void;
  langLabel: string;
  onProceedToPerformance: () => void;
  onRunCobol: () => void;
  cobolRunLoading: boolean;
  cobolRunError: string | null;
  cobolRunNote: string | null;
}) {
  const canCompare = expectedOutput.trim().length > 0 && actualOutput.trim().length > 0;

  return (
    <div className="max-w-6xl mx-auto">
      <div className="flex items-center justify-between mb-1">
        <h2 className="text-[14px] font-semibold text-[#e6edf7]" style={mono}>
          Parity Testing
        </h2>
        {done && (
          <button
            onClick={onProceedToPerformance}
            className="px-4 py-1.5 text-[11px] font-semibold rounded-lg bg-[#45c4b0] text-[#0a0e14] hover:bg-[#3db3a0] transition-colors"
            style={mono}
          >
            Proceed to Performance Evaluation {'\u2192'}
          </button>
        )}
      </div>
      <p className="text-[11px] text-[#7a869a] mb-5" style={sans}>
        Provide test input, expected output (from COBOL), and actual output (from {langLabel}).
        Compare line-by-line to verify output parity.
      </p>

      {/* Three input panels */}
      <div className="grid grid-cols-3 gap-4 mb-5">
        {/* Input Records */}
        <ParityFilePanel
          label="Input Records"
          sublabel="Test data fed to both programs"
          value={inputData}
          onChange={onInputDataChange}
          onFileRead={handleFileRead(onInputDataChange)}
          disabled={false}
          color="#60a5fa"
        />

        {/* Expected Output */}
        <div className="flex flex-col">
          <ParityFilePanel
            label="Expected Output"
            sublabel="Golden reference (COBOL output)"
            value={expectedOutput}
            onChange={onExpectedOutputChange}
            onFileRead={handleFileRead(onExpectedOutputChange)}
            disabled={false}
            color="#f97316"
          />
          <button
            onClick={onRunCobol}
            disabled={cobolRunLoading}
            className="mt-2 px-3 py-1.5 text-[10px] font-semibold rounded-md border border-[#f97316]/30 text-[#f97316] hover:bg-[#f97316]/10 transition-colors disabled:opacity-40 flex items-center gap-1.5 self-start"
            style={mono}
          >
            {cobolRunLoading ? (
              <>
                <span className="inline-block w-3 h-3 border border-[#f97316] border-t-transparent rounded-full animate-spin" />
                Running COBOL...
              </>
            ) : (
              'Run COBOL'
            )}
          </button>
          {cobolRunError && (
            <p className="mt-1 text-[10px] text-[#f87171]" style={mono}>
              {cobolRunError}
            </p>
          )}
          {cobolRunNote && (
            <div className="mt-2 px-3 py-2 rounded-md border border-[#9fb0c6]/20 bg-[#9fb0c6]/5 text-[10px] leading-relaxed" style={mono}>
              <p className="text-[#9fb0c6]">{cobolRunNote}</p>
              <p className="mt-1 text-[#7a869a]">
                To test parity, paste the output of a mainframe run into Expected Output, or open a program that runs on its own.
              </p>
            </div>
          )}
        </div>

        {/* Actual Output */}
        <ParityFilePanel
          label="Actual Output"
          sublabel={`${langLabel} program output`}
          value={actualOutput}
          onChange={onActualOutputChange}
          onFileRead={handleFileRead(onActualOutputChange)}
          disabled={false}
          color="#45c4b0"
        />
      </div>

      {/* Compare / Reset buttons */}
      <div className="flex items-center gap-3 mb-6">
        {!done ? (
          <button
            onClick={onRunComparison}
            disabled={!canCompare}
            className="px-5 py-2 text-[12px] font-semibold rounded-lg bg-[#45c4b0] text-[#0a0e14] hover:bg-[#3db3a0] transition-colors disabled:opacity-40"
            style={mono}
          >
            Compare Outputs
          </button>
        ) : (
          <button
            onClick={onReset}
            className="px-5 py-2 text-[12px] font-semibold rounded-lg border border-[#45c4b0]/30 text-[#45c4b0] hover:bg-[#45c4b0]/10 transition-colors"
            style={mono}
          >
            Reset &amp; Edit
          </button>
        )}
        {!canCompare && !done && (
          <span className="text-[10px] text-[#5b6577]" style={mono}>
            Paste or upload both expected and actual output to compare
          </span>
        )}
      </div>

      {/* Comparison Results */}
      {done && comparisonResult && (
        <div className="bg-[#0c1018] border border-[#1e2736] rounded-xl overflow-hidden">
          {/* Summary stats bar */}
          <div className="flex items-center justify-between px-4 py-3 border-b border-[#1e2736]">
            <div className="flex items-center gap-4">
              <div className="flex items-center gap-1.5">
                <span className="text-[16px] text-[#4ade80]">{comparisonResult.mismatchCount === 0 ? '\u2713' : ''}</span>
                <span className="text-[13px] font-semibold text-[#e6edf7]" style={mono}>
                  {comparisonResult.mismatchCount === 0 ? 'Full Parity' : 'Mismatches Found'}
                </span>
              </div>
              <div className="flex items-center gap-3">
                <span className="text-[11px]" style={mono}>
                  <span className="text-[#4ade80] font-semibold">{comparisonResult.matchCount.toLocaleString()}</span>
                  <span className="text-[#5b6577]"> match</span>
                </span>
                {comparisonResult.mismatchCount > 0 && (
                  <span className="text-[11px]" style={mono}>
                    <span className="text-[#f87171] font-semibold">{comparisonResult.mismatchCount.toLocaleString()}</span>
                    <span className="text-[#5b6577]"> mismatch</span>
                  </span>
                )}
                <span className="text-[11px]" style={mono}>
                  <span className="text-[#9fb0c6]">{comparisonResult.totalLines.toLocaleString()}</span>
                  <span className="text-[#5b6577]"> total</span>
                </span>
              </div>
            </div>
            {comparisonResult.mismatchCount > 0 && (
              <button
                onClick={() => onToggleMismatchFilter(!showOnlyMismatches)}
                className={`px-3 py-1 text-[10px] rounded-md border transition-colors ${
                  showOnlyMismatches
                    ? 'bg-[#f87171]/10 border-[#f87171]/30 text-[#f87171]'
                    : 'border-[#232c3c] text-[#7a869a] hover:text-[#9fb0c6]'
                }`}
                style={mono}
              >
                {showOnlyMismatches ? 'Show all' : 'Show mismatches only'}
              </button>
            )}
          </div>

          {/* Parity progress bar */}
          <div className="px-4 py-2 border-b border-[#1e2736]">
            <div className="w-full bg-[#111823] rounded-full h-1.5 overflow-hidden flex">
              {comparisonResult.matchCount > 0 && (
                <div
                  className="h-full bg-[#4ade80]"
                  style={{ width: `${(comparisonResult.matchCount / comparisonResult.totalLines) * 100}%` }}
                />
              )}
              {comparisonResult.mismatchCount > 0 && (
                <div
                  className="h-full bg-[#f87171]"
                  style={{ width: `${(comparisonResult.mismatchCount / comparisonResult.totalLines) * 100}%` }}
                />
              )}
            </div>
          </div>

          {/* Diff table */}
          <div className="max-h-[400px] overflow-auto">
            <table className="w-full text-[11px]" style={mono}>
              <thead className="sticky top-0 bg-[#0c1018] z-10">
                <tr className="border-b border-[#1e2736]">
                  <th className="text-left px-3 py-2 text-[10px] text-[#5b6577] font-semibold w-12">#</th>
                  <th className="text-left px-3 py-2 text-[10px] text-[#5b6577] font-semibold w-10"></th>
                  <th className="text-left px-3 py-2 text-[10px] text-[#f97316] font-semibold">Expected</th>
                  <th className="text-left px-3 py-2 text-[10px] text-[#45c4b0] font-semibold">Actual</th>
                </tr>
              </thead>
              <tbody>
                {comparisonResult.diffs
                  .filter(d => !showOnlyMismatches || d.status !== 'match')
                  .map(d => {
                    const isMismatch = d.status !== 'match';
                    return (
                      <tr
                        key={d.lineNum}
                        className={`border-b border-[#1e2736]/30 ${
                          isMismatch ? 'bg-[#f87171]/5' : 'hover:bg-[#111823]'
                        }`}
                      >
                        <td className="px-3 py-1 text-[#3a4250] select-none">{d.lineNum}</td>
                        <td className="px-1 py-1 text-center">
                          {d.status === 'match' && <span className="text-[#4ade80]">{'\u2713'}</span>}
                          {d.status === 'mismatch' && <span className="text-[#f87171]">{'\u2260'}</span>}
                          {d.status === 'missing_actual' && <span className="text-[#fbbf24]">{'\u2212'}</span>}
                          {d.status === 'missing_expected' && <span className="text-[#fbbf24]">{'\u002B'}</span>}
                        </td>
                        <td className={`px-3 py-1 whitespace-pre ${
                          isMismatch ? 'text-[#f87171]/80' : 'text-[#9fb0c6]'
                        }`}>
                          {d.expected || <span className="text-[#3a4456] italic">{'(empty)'}</span>}
                        </td>
                        <td className={`px-3 py-1 whitespace-pre ${
                          isMismatch ? 'text-[#f87171]' : 'text-[#9fb0c6]'
                        }`}>
                          {d.actual || <span className="text-[#3a4456] italic">{'(empty)'}</span>}
                        </td>
                      </tr>
                    );
                  })}
              </tbody>
            </table>
          </div>

          {/* Bottom action */}
          {comparisonResult.mismatchCount === 0 && (
            <div className="px-4 py-3 border-t border-[#1e2736] flex items-center justify-between">
              <p className="text-[11px] text-[#4ade80]" style={sans}>
                All {comparisonResult.totalLines.toLocaleString()} lines match. Output parity confirmed.
              </p>
              <button
                onClick={onProceedToPerformance}
                className="px-4 py-1.5 text-[11px] font-semibold rounded-lg bg-[#45c4b0] text-[#0a0e14] hover:bg-[#3db3a0] transition-colors"
                style={mono}
              >
                Proceed to Performance {'\u2192'}
              </button>
            </div>
          )}
        </div>
      )}
    </div>
  );
}

/* ---------- Parity File Panel ---------- */

function ParityFilePanel({
  label,
  sublabel,
  value,
  onChange,
  onFileRead,
  disabled,
  color,
}: {
  label: string;
  sublabel: string;
  value: string;
  onChange: (v: string) => void;
  onFileRead: (e: React.ChangeEvent<HTMLInputElement>) => void;
  disabled: boolean;
  color: string;
}) {
  const lineCount = value ? value.split('\n').length : 0;
  const inputId = `parity-file-${label.replace(/\s+/g, '-').toLowerCase()}`;

  return (
    <div className="bg-[#0c1018] border border-[#1e2736] rounded-xl overflow-hidden flex flex-col">
      {/* Header */}
      <div className="flex items-center justify-between px-3 py-2 border-b border-[#1e2736]">
        <div className="flex items-center gap-2 min-w-0">
          <span className="w-2 h-2 rounded-full shrink-0" style={{ backgroundColor: color }} />
          <div className="min-w-0">
            <span className="text-[11px] font-semibold text-[#e6edf7] block" style={mono}>{label}</span>
            <span className="text-[9px] text-[#5b6577] block" style={mono}>{sublabel}</span>
          </div>
        </div>
        <div className="flex items-center gap-2 shrink-0">
          {lineCount > 0 && (
            <span className="text-[9px] text-[#5b6577]" style={mono}>
              {lineCount} lines
            </span>
          )}
          <label
            htmlFor={inputId}
            className="text-[9px] text-[#60a5fa] hover:text-[#93bbfc] cursor-pointer transition-colors"
            style={mono}
          >
            Upload
          </label>
          <input
            id={inputId}
            type="file"
            accept=".txt,.dat,.csv,.out,.log,.lst,*"
            onChange={onFileRead}
            className="hidden"
          />
        </div>
      </div>
      {/* Textarea */}
      <textarea
        value={value}
        onChange={e => onChange(e.target.value)}
        disabled={disabled}
        placeholder={`Paste ${label.toLowerCase()} or upload a file...`}
        className="flex-1 min-h-[180px] p-3 text-[11px] text-[#9fb0c6] bg-[#0a0e14] resize-none focus:outline-none disabled:opacity-50 placeholder-[#3a4456]"
        style={mono}
        spellCheck={false}
        wrap="off"
      />
    </div>
  );
}

/* ---------- Performance Stage ---------- */

function ScoreBar({ score, color }: { score: number; color: string }) {
  return (
    <div className="flex items-center gap-2 flex-1">
      <div className="flex-1 bg-[#111823] rounded-full h-2 border border-[#1e2736] overflow-hidden">
        <div
          className="h-full rounded-full transition-all duration-500"
          style={{ width: `${score}%`, backgroundColor: color }}
        />
      </div>
      <span className="text-[11px] font-semibold w-8 text-right" style={{ ...mono, color }}>
        {score}
      </span>
    </div>
  );
}

function PerformanceStage({
  perfData,
  perfLoading,
  perfError,
  langLabel,
  onRunLLMAnalysis,
  programName,
  benchInput,
  onBenchInputChange,
  benchLoading,
  benchResult,
  benchError,
  onRunBenchmark,
}: {
  perfData: PerfData | null;
  perfLoading: boolean;
  perfError: string | null;
  langLabel: string;
  onRunLLMAnalysis: () => void;
  programName: string;
  benchInput: string;
  onBenchInputChange: (v: string) => void;
  benchLoading: boolean;
  benchResult: BenchmarkResult | null;
  benchError: string | null;
  onRunBenchmark: () => void;
}) {
  const verdictConfig = perfData ? {
    faster: { label: `${langLabel} is faster overall`, bg: 'bg-[#4ade80]/10', border: 'border-[#4ade80]/30', text: 'text-[#4ade80]' },
    comparable: { label: 'Roughly comparable', bg: 'bg-[#fbbf24]/10', border: 'border-[#fbbf24]/30', text: 'text-[#fbbf24]' },
    slower: { label: 'COBOL is faster overall', bg: 'bg-[#f87171]/10', border: 'border-[#f87171]/30', text: 'text-[#f87171]' },
  } : null;
  const vc = perfData && verdictConfig ? verdictConfig[perfData.verdict] : null;

  const benchMaxTime = benchResult
    ? Math.max(...benchResult.cobol.runs, ...benchResult.modern.runs)
    : 0;

  return (
    <div className="max-w-5xl mx-auto">
      <h2 className="text-[14px] font-semibold text-[#e6edf7] mb-1" style={mono}>
        Performance Evaluation
      </h2>
      <p className="text-[11px] text-[#7a869a] mb-5" style={sans}>
        Compare COBOL and {langLabel} performance with execution benchmarks and LLM static analysis.
        {programName && <> Evaluating: <span className="text-[#dbe4f0]" style={mono}>{programName}</span></>}
      </p>

      {/* ===== Execution Benchmark Section ===== */}
      <div className="bg-[#0c1018] border border-[#1e2736] rounded-xl p-5 mb-6">
        <h3 className="text-[12px] font-semibold text-[#e6edf7] mb-1" style={mono}>
          Execution Benchmark
        </h3>
        <p className="text-[10px] text-[#5b6577] mb-4" style={sans}>
          Compile and run both COBOL and {langLabel} programs multiple times to compare wall-clock execution time.
        </p>

        <div className="flex items-start gap-4 mb-4">
          <div className="flex-1">
            <label className="text-[10px] text-[#7a869a] mb-1 block" style={mono}>Test Input (stdin)</label>
            <textarea
              value={benchInput}
              onChange={e => onBenchInputChange(e.target.value)}
              placeholder="Paste test input data here..."
              className="w-full min-h-[80px] p-2 text-[11px] text-[#9fb0c6] bg-[#0a0e14] border border-[#1e2736] rounded-lg resize-none focus:outline-none focus:border-[#45c4b0]/40 placeholder-[#3a4456]"
              style={mono}
              spellCheck={false}
              wrap="off"
            />
          </div>
          <div className="pt-5">
            <button
              onClick={onRunBenchmark}
              disabled={benchLoading}
              className="px-5 py-2 text-[11px] font-semibold rounded-lg bg-[#45c4b0] text-[#0a0e14] hover:bg-[#3db3a0] transition-colors disabled:opacity-40 flex items-center gap-2"
              style={mono}
            >
              {benchLoading ? (
                <>
                  <span className="inline-block w-3.5 h-3.5 border-2 border-[#0a0e14] border-t-transparent rounded-full animate-spin" />
                  Running...
                </>
              ) : (
                'Run Benchmark'
              )}
            </button>
          </div>
        </div>

        {/* Bench error */}
        {benchError && (
          <div className="mb-4 px-3 py-2 rounded-lg bg-[#f87171]/10 border border-[#f87171]/30">
            <p className="text-[10px] text-[#f87171]" style={mono}>{benchError}</p>
          </div>
        )}

        {/* Bench results */}
        {benchResult && (
          <div>
            {/* Summary stats row */}
            <div className="grid grid-cols-3 gap-4 mb-4">
              <div className="bg-[#111823] rounded-lg p-3 border border-[#1e2736] text-center">
                <div className="text-[18px] font-bold text-[#f97316]" style={mono}>
                  {benchResult.cobol.mean_ms.toFixed(1)}ms
                </div>
                <div className="text-[9px] text-[#7a869a] mt-1" style={mono}>COBOL avg</div>
              </div>
              <div className="bg-[#111823] rounded-lg p-3 border border-[#1e2736] text-center">
                <div className="text-[18px] font-bold text-[#45c4b0]" style={mono}>
                  {benchResult.modern.mean_ms.toFixed(1)}ms
                </div>
                <div className="text-[9px] text-[#7a869a] mt-1" style={mono}>{langLabel} avg</div>
              </div>
              <div className="bg-[#111823] rounded-lg p-3 border border-[#1e2736] text-center">
                <div className={`text-[18px] font-bold ${benchResult.speedup > 1 ? 'text-[#4ade80]' : benchResult.speedup < 1 ? 'text-[#f87171]' : 'text-[#fbbf24]'}`} style={mono}>
                  {benchResult.speedup.toFixed(2)}x
                </div>
                <div className="text-[9px] text-[#7a869a] mt-1" style={mono}>Speedup</div>
              </div>
            </div>

            {/* Output match indicator */}
            <div className="flex items-center gap-2 mb-4">
              <span className={`text-[12px] ${benchResult.outputs_match ? 'text-[#4ade80]' : 'text-[#f87171]'}`}>
                {benchResult.outputs_match ? '\u2713' : '\u2717'}
              </span>
              <span className="text-[10px] text-[#9fb0c6]" style={mono}>
                {benchResult.outputs_match ? 'Outputs match' : 'Outputs differ'}
              </span>
              <span className="text-[10px] text-[#5b6577] ml-2" style={mono}>
                COBOL: {benchResult.cobol.min_ms.toFixed(1)}&ndash;{benchResult.cobol.max_ms.toFixed(1)}ms
                {' | '}
                {langLabel}: {benchResult.modern.min_ms.toFixed(1)}&ndash;{benchResult.modern.max_ms.toFixed(1)}ms
              </span>
            </div>

            {/* Bar chart: per-run timings */}
            <div className="bg-[#111823] rounded-lg p-4 border border-[#1e2736]">
              <div className="text-[10px] text-[#5b6577] mb-3" style={mono}>Per-run timings</div>
              <div className="space-y-2">
                {benchResult.cobol.runs.map((t, i) => (
                  <div key={`run-${i}`} className="flex items-center gap-2">
                    <span className="text-[9px] text-[#5b6577] w-10 shrink-0 text-right" style={mono}>Run {i + 1}</span>
                    <div className="flex-1 flex items-center gap-1">
                      <div className="flex-1 flex items-center gap-1">
                        <div
                          className="h-3 rounded-sm bg-[#f97316]/70"
                          style={{ width: `${benchMaxTime > 0 ? (t / benchMaxTime) * 100 : 0}%`, minWidth: '2px' }}
                          title={`COBOL: ${t.toFixed(1)}ms`}
                        />
                        <span className="text-[8px] text-[#f97316] shrink-0" style={mono}>{t.toFixed(1)}</span>
                      </div>
                      <div className="flex-1 flex items-center gap-1">
                        <div
                          className="h-3 rounded-sm bg-[#45c4b0]/70"
                          style={{ width: `${benchMaxTime > 0 ? (benchResult.modern.runs[i] / benchMaxTime) * 100 : 0}%`, minWidth: '2px' }}
                          title={`${langLabel}: ${benchResult.modern.runs[i].toFixed(1)}ms`}
                        />
                        <span className="text-[8px] text-[#45c4b0] shrink-0" style={mono}>{benchResult.modern.runs[i].toFixed(1)}</span>
                      </div>
                    </div>
                  </div>
                ))}
              </div>
              <div className="flex items-center gap-4 mt-3 pt-2 border-t border-[#1e2736]">
                <div className="flex items-center gap-1.5">
                  <span className="w-2.5 h-2.5 rounded-sm bg-[#f97316]/70" />
                  <span className="text-[9px] text-[#7a869a]" style={mono}>COBOL (ms)</span>
                </div>
                <div className="flex items-center gap-1.5">
                  <span className="w-2.5 h-2.5 rounded-sm bg-[#45c4b0]/70" />
                  <span className="text-[9px] text-[#7a869a]" style={mono}>{langLabel} (ms)</span>
                </div>
              </div>
            </div>
          </div>
        )}
      </div>

      {/* ===== LLM Static Analysis Section ===== */}
      <div className="mb-6">
        <h3 className="text-[12px] font-semibold text-[#e6edf7] mb-1" style={mono}>
          LLM Static Analysis
        </h3>
        <p className="text-[10px] text-[#5b6577] mb-4" style={sans}>
          AI-powered analysis of code structure, patterns, and performance characteristics.
        </p>
      </div>

      {/* LLM loading spinner */}
      {perfLoading && (
        <div className="text-center mb-6">
          <div className="inline-block w-6 h-6 border-2 border-[#45c4b0] border-t-transparent rounded-full animate-spin mb-3" />
          <p className="text-[11px] text-[#7a869a]" style={sans}>
            Sending COBOL and {langLabel} code to LLM for static performance evaluation...
          </p>
        </div>
      )}

      {/* LLM not yet run */}
      {!perfData && !perfError && !perfLoading && (
        <div className="text-center mb-6">
          <button
            onClick={onRunLLMAnalysis}
            className="px-5 py-2 text-[12px] font-semibold rounded-lg bg-[#45c4b0] text-[#0a0e14] hover:bg-[#3db3a0] transition-colors"
            style={mono}
          >
            Run LLM Analysis
          </button>
        </div>
      )}

      {/* LLM error (no data) */}
      {perfError && !perfData && (
        <div className="mb-6">
          <div className="mb-4 px-4 py-3 rounded-lg bg-[#f87171]/10 border border-[#f87171]/30">
            <p className="text-[11px] text-[#f87171]" style={mono}>
              LLM analysis failed: {perfError}
            </p>
          </div>
          <div className="text-center">
            <button
              onClick={onRunLLMAnalysis}
              className="px-5 py-2 text-[12px] font-semibold rounded-lg bg-[#45c4b0] text-[#0a0e14] hover:bg-[#3db3a0] transition-colors"
              style={mono}
            >
              Retry
            </button>
          </div>
        </div>
      )}

      {/* LLM results */}
      {perfData && vc && (
        <>
          {/* Error banner with cached data */}
          {perfError && (
            <div className="mb-4 px-4 py-3 rounded-lg bg-[#f87171]/10 border border-[#f87171]/30">
              <p className="text-[11px] text-[#f87171]" style={mono}>
                LLM analysis failed: {perfError}. Showing cached data.
              </p>
              <button
                onClick={onRunLLMAnalysis}
                className="mt-2 text-[11px] text-[#f87171] underline hover:text-[#fca5a5] transition-colors"
                style={mono}
              >
                Retry
              </button>
            </div>
          )}

          {/* Summary card */}
          <div className="bg-[#0c1018] border border-[#1e2736] rounded-xl p-5 mb-6">
            <div className="flex items-center justify-between mb-4">
              <div className="flex items-center gap-3">
                <span className={`text-[11px] font-semibold px-3 py-1 rounded-full border ${vc.bg} ${vc.border} ${vc.text}`} style={mono}>
                  {vc.label}
                </span>
              </div>
              <button
                onClick={onRunLLMAnalysis}
                className="px-4 py-1.5 text-[11px] font-semibold rounded-lg border border-[#45c4b0]/30 text-[#45c4b0] hover:bg-[#45c4b0]/10 transition-colors"
                style={mono}
              >
                Re-run LLM Analysis
              </button>
            </div>

            {/* Overall scores side-by-side */}
            <div className="grid grid-cols-2 gap-4 mb-4">
              <div className="bg-[#111823] rounded-lg p-4 border border-[#1e2736] text-center">
                <div className="text-[24px] font-bold text-[#f97316]" style={mono}>
                  {perfData.overall_cobol_score}
                </div>
                <div className="text-[10px] text-[#7a869a] mt-1 flex items-center justify-center gap-1.5" style={mono}>
                  <span className="w-2 h-2 rounded-full bg-[#f97316]" />
                  COBOL Overall
                </div>
              </div>
              <div className="bg-[#111823] rounded-lg p-4 border border-[#1e2736] text-center">
                <div className="text-[24px] font-bold text-[#45c4b0]" style={mono}>
                  {perfData.overall_modern_score}
                </div>
                <div className="text-[10px] text-[#7a869a] mt-1 flex items-center justify-center gap-1.5" style={mono}>
                  <span className="w-2 h-2 rounded-full bg-[#45c4b0]" />
                  {langLabel} Overall
                </div>
              </div>
            </div>

            <p className="text-[11px] text-[#9fb0c6] leading-relaxed" style={sans}>
              {perfData.summary}
            </p>
          </div>

          {/* Category cards */}
          <div className="grid grid-cols-2 gap-4">
            {perfData.categories.map((cat) => (
              <div
                key={cat.name}
                className="bg-[#0c1018] border border-[#1e2736] rounded-xl p-4"
              >
                <h3 className="text-[12px] font-semibold text-[#e6edf7] mb-3" style={mono}>
                  {cat.name}
                </h3>

                <div className="space-y-2 mb-3">
                  <div className="flex items-center gap-2">
                    <span className="text-[10px] text-[#f97316] w-14 shrink-0" style={mono}>COBOL</span>
                    <ScoreBar score={cat.cobol_score} color="#f97316" />
                  </div>
                  <div className="flex items-center gap-2">
                    <span className="text-[10px] text-[#45c4b0] w-14 shrink-0" style={mono}>{langLabel}</span>
                    <ScoreBar score={cat.modern_score} color="#45c4b0" />
                  </div>
                </div>

                <div className="space-y-2 mb-3">
                  <p className="text-[10px] text-[#7a869a] leading-relaxed" style={sans}>
                    <span className="text-[#f97316] font-semibold" style={mono}>COBOL: </span>
                    {cat.cobol_notes}
                  </p>
                  <p className="text-[10px] text-[#7a869a] leading-relaxed" style={sans}>
                    <span className="text-[#45c4b0] font-semibold" style={mono}>{langLabel}: </span>
                    {cat.modern_notes}
                  </p>
                </div>

                <div className="pt-2 border-t border-[#1e2736]">
                  <p className="text-[10px] text-[#60a5fa] leading-relaxed" style={sans}>
                    <span className="font-semibold" style={mono}>Rec: </span>
                    {cat.recommendation}
                  </p>
                </div>
              </div>
            ))}
          </div>
        </>
      )}
    </div>
  );
}
