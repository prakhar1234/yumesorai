'use client';

import { useState, useCallback, useEffect, useRef, useMemo } from 'react';
import { useRouter } from 'next/navigation';
import { useTestingMode } from '../TestingModeContext';
// Monaco editor muted — will reactivate later
// import Editor from '@monaco-editor/react';
import { QRCodeSVG } from 'qrcode.react';
import { SnackEmbed } from './SnackEmbed';
import { StackBlitzEmbed } from './StackBlitzEmbed';
import { ExpoLocalEmbed } from './ExpoLocalEmbed';
import { useExpoLocal } from './useExpoLocal';
import { FRAMEWORKS } from './frameworks';
import { FileTree } from './FileTree';
import { DashboardTopBar } from './DashboardTopBar';
// import { langFromPath } from './dashboard-utils';

/* ── CRC-32 for ZIP ── */
const crc32Table = (() => {
  const table = new Uint32Array(256);
  for (let i = 0; i < 256; i++) {
    let c = i;
    for (let j = 0; j < 8; j++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    table[i] = c;
  }
  return table;
})();

function crc32(data: Uint8Array): number {
  let crc = 0xffffffff;
  for (let i = 0; i < data.length; i++) crc = crc32Table[(crc ^ data[i]) & 0xff] ^ (crc >>> 8);
  return (crc ^ 0xffffffff) >>> 0;
}

interface RadDeployDashboardProps {
  projectId: string;
}

interface GeneratedFile {
  path: string;
  content: string;
}

export function RadDeployDashboard({ projectId }: RadDeployDashboardProps) {
  const router = useRouter();
  const { testingMode } = useTestingMode();

  // File state
  const [files, setFiles] = useState<Map<string, string>>(new Map());
  const [activeFilePath, setActiveFilePath] = useState<string | null>(null);
  const [dirtyFiles, setDirtyFiles] = useState<Set<string>>(new Set());

  // Preview state
  const [previewType, setPreviewType] = useState<'stackblitz' | 'snack' | 'expo-local'>('stackblitz');
  const [previewStatus, setPreviewStatus] = useState<'idle' | 'loading' | 'ready' | 'error'>('idle');
  const [previewKey, setPreviewKey] = useState(0);
  const [snackId, setSnackId] = useState<string | null>(null);
  const [snackUrl, setSnackUrl] = useState<string | null>(null);
  const [snackWebUrl, setSnackWebUrl] = useState<string | null>(null);

  // Project metadata
  const [projectName, setProjectName] = useState('My App');
  const [frameworkId, setFrameworkId] = useState('ionic');
  const [appSlug, setAppSlug] = useState('my-app');

  // Loading state
  const [initialLoading, setInitialLoading] = useState(true);
  const [loadingMessage, setLoadingMessage] = useState('Loading dashboard...');

  // Panel visibility
  const [fileTreeCollapsed, setFileTreeCollapsed] = useState(false);
  const [previewCollapsed, setPreviewCollapsed] = useState(false);

  const mountedRef = useRef(true);

  // Expo local dev server hook
  const expoLocal = useExpoLocal(projectId);

  const framework = useMemo(
    () => FRAMEWORKS.find(f => f.id === frameworkId) || FRAMEWORKS[0],
    [frameworkId]
  );

  // ── Mount: load files from sessionStorage or generate ──
  useEffect(() => {
    mountedRef.current = true;

    async function init() {
      const storageKey = `rad-dashboard-files-${projectId}`;
      const stored = sessionStorage.getItem(storageKey);

      if (stored) {
        try {
          const data = JSON.parse(stored);
          const fileMap = new Map<string, string>();
          for (const f of data.files as GeneratedFile[]) {
            fileMap.set(f.path, f.content);
          }
          if (!mountedRef.current) return;
          setFiles(fileMap);
          setActiveFilePath(data.files[0]?.path || null);
          setProjectName(data.config?.appName || 'My App');
          setFrameworkId(data.config?.framework || 'ionic');
          setAppSlug(data.config?.appSlug || 'my-app');

          const fw = FRAMEWORKS.find(f => f.id === (data.config?.framework || 'ionic')) || FRAMEWORKS[0];
          setPreviewType(fw.previewType);

          // Persist files to the project so subsequent loads skip generation
          fetch(`/api/demystifier/rad/projects/${projectId}`, {
            method: 'PUT',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ generatedFiles: data.files }),
          }).catch(() => {/* best-effort */});

          // Initialize preview
          if (fw.previewType === 'expo-local') {
            setInitialLoading(false);
            sessionStorage.removeItem(storageKey);
            // Start expo after initial loading is done
            expoLocal.start(data.files, data.config);
          } else if (fw.previewType === 'snack') {
            await pushToSnack(data.files, data.config);
            setInitialLoading(false);
            sessionStorage.removeItem(storageKey);
          } else {
            setPreviewStatus('ready');
            setInitialLoading(false);
            sessionStorage.removeItem(storageKey);
          }
          return;
        } catch {
          // Fall through to fetch + generate
        }
      }

      // No sessionStorage data — fetch project, use cached files or generate fresh
      setLoadingMessage('Loading project...');
      try {
        const projectRes = await fetch(`/api/demystifier/rad/projects/${projectId}`);
        if (!projectRes.ok) {
          router.push('/demystifier/rad');
          return;
        }
        const project = await projectRes.json();
        if (!mountedRef.current) return;

        setProjectName(project.name || 'My App');
        setFrameworkId(project.framework || 'ionic');
        setAppSlug(project.slug || 'my-app');

        const fw = FRAMEWORKS.find(f => f.id === (project.framework || 'ionic')) || FRAMEWORKS[0];
        setPreviewType(fw.previewType);

        const projectConfig = {
          appName: project.name || 'My App',
          appSlug: project.slug || 'my-app',
          primaryColor: project.primaryColor || '#45c4b0',
          themeId: project.themeId || 'midnight',
          framework: project.framework || 'ionic',
        };

        // ── Fast path: use previously-generated files cached in the project ──
        if (project.generatedFiles && project.generatedFiles.length > 0) {
          const cachedFiles: GeneratedFile[] = project.generatedFiles;
          const fileMap = new Map<string, string>();
          for (const f of cachedFiles) {
            fileMap.set(f.path, f.content);
          }
          if (!mountedRef.current) return;
          setFiles(fileMap);
          setActiveFilePath(cachedFiles[0]?.path || null);

          if (fw.previewType === 'expo-local') {
            setInitialLoading(false);
            expoLocal.start(cachedFiles, projectConfig);
          } else if (fw.previewType === 'snack') {
            await pushToSnack(cachedFiles, projectConfig);
            setInitialLoading(false);
          } else {
            setPreviewStatus('ready');
            setInitialLoading(false);
          }
          return;
        }

        // ── Slow path: generate fresh code via LLM ──
        setLoadingMessage('Generating code...');
        const validScreens = (project.screens || []).filter(
          (s: { elements: unknown[] }) => s.elements.length > 0
        );

        if (validScreens.length === 0) {
          router.push(`/demystifier/rad/${projectId}`);
          return;
        }

        const genRes = await fetch('/api/demystifier/rad/generate', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            config: projectConfig,
            screens: validScreens,
            ...(testingMode && { testing_mode: true }),
          }),
        });

        if (!genRes.ok) throw new Error('Generation failed');
        const genData = await genRes.json();
        if (!mountedRef.current) return;

        const generatedFiles: GeneratedFile[] = genData.files;
        const fileMap = new Map<string, string>();
        for (const f of generatedFiles) {
          fileMap.set(f.path, f.content);
        }

        setFiles(fileMap);
        setActiveFilePath(generatedFiles[0]?.path || null);

        // Persist generated files to the project for fast subsequent loads.
        // Fire-and-forget — don't block the UI.
        fetch(`/api/demystifier/rad/projects/${projectId}`, {
          method: 'PUT',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ generatedFiles }),
        }).catch(() => {/* best-effort */});

        // Initialize preview
        if (fw.previewType === 'expo-local') {
          setInitialLoading(false);
          expoLocal.start(generatedFiles, projectConfig);
        } else if (fw.previewType === 'snack') {
          await pushToSnack(generatedFiles, projectConfig);
          setInitialLoading(false);
        } else {
          setPreviewStatus('ready');
          setInitialLoading(false);
        }
      } catch {
        if (mountedRef.current) {
          setLoadingMessage('Failed to load. Redirecting...');
          setTimeout(() => router.push(`/demystifier/rad/${projectId}`), 2000);
        }
      }
    }

    init();
    return () => { mountedRef.current = false; };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [projectId]);

  // ── Push files to Snack API ──
  async function pushToSnack(
    fileList: GeneratedFile[],
    config: { appName?: string; appSlug?: string; primaryColor?: string; framework?: string }
  ) {
    setPreviewStatus('loading');
    try {
      const response = await fetch('/api/demystifier/rad/snack', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ files: fileList, config }),
      });
      if (!response.ok) throw new Error('Snack push failed');
      const data = await response.json();
      if (!mountedRef.current) return;
      setSnackId(data.snackId);
      setSnackUrl(data.snackUrl);
      setSnackWebUrl(data.webUrl);
      setPreviewStatus('ready');
    } catch {
      if (mountedRef.current) setPreviewStatus('error');
    }
  }

  // ── File change handler ──
  const handleFileChange = useCallback((value: string | undefined) => {
    if (!activeFilePath || value === undefined) return;
    setFiles(prev => {
      const next = new Map(prev);
      next.set(activeFilePath, value);
      return next;
    });
    setDirtyFiles(prev => {
      const next = new Set(prev);
      next.add(activeFilePath);
      return next;
    });
  }, [activeFilePath]);

  // ── Build file array from map ──
  const filesArray = useMemo((): GeneratedFile[] => {
    const arr: GeneratedFile[] = [];
    files.forEach((content, path) => {
      arr.push({ path, content });
    });
    return arr;
  }, [files]);

  // ── Refresh preview ──
  const handleRefreshPreview = useCallback(async () => {
    if (previewType === 'expo-local') {
      // Metro hot-reloads in-place — no iframe remount needed
      await expoLocal.updateFiles(filesArray);
    } else if (previewType === 'snack') {
      await pushToSnack(filesArray, {
        appName: projectName,
        appSlug,
        framework: frameworkId,
      });
      setPreviewKey(k => k + 1);
    } else {
      setPreviewKey(k => k + 1);
    }
    setDirtyFiles(new Set());
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [previewType, filesArray, projectName, appSlug, frameworkId, expoLocal]);

  // ── Keyboard shortcut: Cmd/Ctrl+S ──
  useEffect(() => {
    function handleKeyDown(e: KeyboardEvent) {
      if ((e.metaKey || e.ctrlKey) && e.key === 's') {
        e.preventDefault();
        handleRefreshPreview();
      }
    }
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [handleRefreshPreview]);

  // ── Regenerate ──
  const handleRegenerate = useCallback(async () => {
    setPreviewStatus('loading');
    try {
      const projectRes = await fetch(`/api/demystifier/rad/projects/${projectId}`);
      if (!projectRes.ok) return;
      const project = await projectRes.json();

      const validScreens = (project.screens || []).filter(
        (s: { elements: unknown[] }) => s.elements.length > 0
      );
      if (validScreens.length === 0) return;

      const genRes = await fetch('/api/demystifier/rad/generate', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          config: {
            appName: project.name || 'My App',
            appSlug: project.slug || 'my-app',
            primaryColor: project.primaryColor || '#45c4b0',
            themeId: project.themeId || 'midnight',
            framework: project.framework || 'ionic',
          },
          screens: validScreens,
          ...(testingMode && { testing_mode: true }),
        }),
      });
      if (!genRes.ok) throw new Error('Generation failed');
      const genData = await genRes.json();

      const generatedFiles: GeneratedFile[] = genData.files;
      const fileMap = new Map<string, string>();
      for (const f of generatedFiles) {
        fileMap.set(f.path, f.content);
      }
      setFiles(fileMap);
      setActiveFilePath(generatedFiles[0]?.path || null);
      setDirtyFiles(new Set());

      // Persist for fast subsequent loads
      fetch(`/api/demystifier/rad/projects/${projectId}`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ generatedFiles }),
      }).catch(() => {/* best-effort */});

      if (previewType === 'expo-local') {
        await expoLocal.updateFiles(generatedFiles);
      } else if (previewType === 'snack') {
        await pushToSnack(generatedFiles, {
          appName: project.name,
          appSlug: project.slug,
          framework: project.framework,
        });
        setPreviewKey(k => k + 1);
      } else {
        setPreviewStatus('ready');
        setPreviewKey(k => k + 1);
      }
    } catch {
      setPreviewStatus('error');
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [projectId, previewType, expoLocal]);

  // ── Download ZIP (client-side, no server round-trip) ──
  const handleDownload = useCallback(() => {
    if (filesArray.length === 0) return;

    // Minimal ZIP builder — creates a valid ZIP archive in-browser
    const encoder = new TextEncoder();
    const localHeaders: Uint8Array[] = [];
    const centralHeaders: Uint8Array[] = [];
    let offset = 0;

    for (const file of filesArray) {
      const nameBytes = encoder.encode(file.path);
      const contentBytes = encoder.encode(file.content);
      const crc = crc32(contentBytes);

      // Local file header (30 bytes + name + content)
      const local = new Uint8Array(30 + nameBytes.length + contentBytes.length);
      const lv = new DataView(local.buffer);
      lv.setUint32(0, 0x04034b50, true);  // signature
      lv.setUint16(4, 20, true);           // version needed
      lv.setUint16(6, 0, true);            // flags
      lv.setUint16(8, 0, true);            // compression (store)
      lv.setUint16(10, 0, true);           // mod time
      lv.setUint16(12, 0, true);           // mod date
      lv.setUint32(14, crc, true);         // crc-32
      lv.setUint32(18, contentBytes.length, true); // compressed size
      lv.setUint32(22, contentBytes.length, true); // uncompressed size
      lv.setUint16(26, nameBytes.length, true);    // name length
      lv.setUint16(28, 0, true);           // extra length
      local.set(nameBytes, 30);
      local.set(contentBytes, 30 + nameBytes.length);
      localHeaders.push(local);

      // Central directory header (46 bytes + name)
      const central = new Uint8Array(46 + nameBytes.length);
      const cv = new DataView(central.buffer);
      cv.setUint32(0, 0x02014b50, true);  // signature
      cv.setUint16(4, 20, true);           // version made by
      cv.setUint16(6, 20, true);           // version needed
      cv.setUint16(8, 0, true);            // flags
      cv.setUint16(10, 0, true);           // compression
      cv.setUint16(12, 0, true);           // mod time
      cv.setUint16(14, 0, true);           // mod date
      cv.setUint32(16, crc, true);         // crc-32
      cv.setUint32(20, contentBytes.length, true); // compressed size
      cv.setUint32(24, contentBytes.length, true); // uncompressed size
      cv.setUint16(28, nameBytes.length, true);    // name length
      cv.setUint16(30, 0, true);           // extra length
      cv.setUint16(32, 0, true);           // comment length
      cv.setUint16(34, 0, true);           // disk number start
      cv.setUint16(36, 0, true);           // internal attrs
      cv.setUint32(38, 0, true);           // external attrs
      cv.setUint32(42, offset, true);      // local header offset
      central.set(nameBytes, 46);
      centralHeaders.push(central);

      offset += local.length;
    }

    const centralDirSize = centralHeaders.reduce((s, c) => s + c.length, 0);

    // End of central directory (22 bytes)
    const eocd = new Uint8Array(22);
    const ev = new DataView(eocd.buffer);
    ev.setUint32(0, 0x06054b50, true);   // signature
    ev.setUint16(4, 0, true);            // disk number
    ev.setUint16(6, 0, true);            // disk with central dir
    ev.setUint16(8, filesArray.length, true);  // entries on disk
    ev.setUint16(10, filesArray.length, true); // total entries
    ev.setUint32(12, centralDirSize, true);    // central dir size
    ev.setUint32(16, offset, true);            // central dir offset
    ev.setUint16(20, 0, true);           // comment length

    const blob = new Blob([...localHeaders, ...centralHeaders, eocd].map(b => b.buffer as ArrayBuffer), { type: 'application/zip' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `${appSlug || 'my-app'}.zip`;
    document.body.appendChild(a);
    a.click();
    document.body.removeChild(a);
    URL.revokeObjectURL(url);
  }, [appSlug, filesArray]);

  // ── Back to editor ──
  // Don't stop the Expo server on back navigation — keep it alive so
  // re-entering the dashboard is near-instant (server reuse).
  const handleBack = useCallback(() => {
    router.push(`/demystifier/rad/${projectId}`);
  }, [router, projectId]);

  // ── External link ──
  const externalUrl = useMemo(() => {
    if (previewType === 'expo-local' && expoLocal.url) return expoLocal.url;
    if (previewType === 'snack' && snackWebUrl) return snackWebUrl;
    // StackBlitz doesn't have a persistent URL from embed, skip
    return null;
  }, [previewType, snackWebUrl, expoLocal.url]);

  const externalLabel = previewType === 'expo-local'
    ? 'Open in Browser'
    : previewType === 'snack'
      ? 'Open in Snack'
      : 'Open in StackBlitz';

  // ── Active file content ──
  const activeFileContent = activeFilePath ? files.get(activeFilePath) ?? '' : '';

  // ── Loading screen ──
  if (initialLoading) {
    return (
      <div className="flex flex-col h-screen bg-[#0a0e14]">
        <div className="flex items-center h-12 px-4 bg-[#0c1018] border-b border-[#1e2736]">
          <span className="text-[13px] font-semibold tracking-wide text-[#7a869a]" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
            YUMESORAI
          </span>
          <span className="mx-3 text-[#2a3140]">|</span>
          <span className="text-[12px] text-[#e6edf7] font-medium" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
            Rapid App Deployment Dashboard
          </span>
        </div>
        <div className="flex-1 flex flex-col items-center justify-center gap-4">
          <div className="w-8 h-8 border-[3px] border-[#45c4b0] border-t-transparent rounded-full animate-spin" />
          <p className="text-[12px] text-[#7a869a]" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
            {loadingMessage}
          </p>
        </div>
      </div>
    );
  }

  return (
    <div className="flex flex-col h-screen bg-[#0a0e14]" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
      {/* Top Bar */}
      <DashboardTopBar
        projectName={projectName}
        framework={framework.label}
        projectId={projectId}
        dirtyCount={dirtyFiles.size}
        previewStatus={previewStatus}
        onRefreshPreview={handleRefreshPreview}
        onRegenerate={handleRegenerate}
        onDownload={handleDownload}
        onBack={handleBack}
        externalUrl={externalUrl}
        externalLabel={externalLabel}
      />

      {/* Main content */}
      <div className="flex-1 flex overflow-hidden">
        {/* File Tree */}
        {!fileTreeCollapsed && (
          <div className="w-[200px] shrink-0 border-r border-[#1e2736]">
            <FileTree
              files={files}
              activeFilePath={activeFilePath}
              dirtyFiles={dirtyFiles}
              onSelectFile={setActiveFilePath}
            />
          </div>
        )}

        {/* Monaco Editor */}
        <div className="flex-1 flex flex-col min-w-0">
          {/* Breadcrumb bar */}
          <div className="flex items-center px-4 py-1.5 bg-[#080c12] border-b border-[#1e2736] shrink-0">
            <button
              onClick={() => setFileTreeCollapsed(p => !p)}
              className="text-[#5b6577] hover:text-[#e6edf7] transition-colors mr-3 cursor-pointer"
              title={fileTreeCollapsed ? 'Show file tree' : 'Hide file tree'}
            >
              <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
                <rect x="3" y="3" width="18" height="18" rx="2" ry="2" />
                <line x1="9" y1="3" x2="9" y2="21" />
              </svg>
            </button>
            <span className="text-[10px] text-[#5b6577]">
              {activeFilePath || 'No file selected'}
            </span>
            {activeFilePath && dirtyFiles.has(activeFilePath) && (
              <span className="ml-2 w-1.5 h-1.5 rounded-full bg-[#fbbf24]" />
            )}
          </div>

          {/* Editor — Monaco muted, using plain code viewer */}
          <div className="flex-1 overflow-hidden">
            {activeFilePath ? (
              <pre className="h-full overflow-auto p-4 bg-[#1e1e1e] text-[#d4d4d4] text-[12px] leading-5 font-mono whitespace-pre-wrap break-words m-0"
                   style={{ fontFamily: "'IBM Plex Mono', monospace" }}
              >{activeFileContent}</pre>
            ) : (
              <div className="flex items-center justify-center h-full text-[#5b6577] text-[12px]">
                Select a file from the tree to view code
              </div>
            )}
          </div>
        </div>

        {/* Preview Panel */}
        {!previewCollapsed && (
          <div className="w-[40%] min-w-[350px] shrink-0 border-l border-[#1e2736] flex flex-col">
            {/* Preview header */}
            <div className="flex items-center justify-between px-4 py-2 border-b border-[#1e2736] shrink-0">
              <span className="text-[10px] text-[#5b6577] uppercase tracking-wider">Live Preview</span>
              <div className="flex items-center gap-2">
                <button
                  onClick={() => setPreviewCollapsed(true)}
                  className="text-[#5b6577] hover:text-[#e6edf7] transition-colors text-[14px] leading-none px-1 cursor-pointer"
                  title="Hide preview"
                >
                  &times;
                </button>
              </div>
            </div>

            {/* Preview content */}
            <div className="flex-1 overflow-hidden">
              {previewType === 'expo-local' ? (
                <ExpoLocalEmbed
                  port={expoLocal.port}
                  status={expoLocal.status}
                />
              ) : (
                <>
                  {previewStatus === 'loading' && (
                    <div className="flex flex-col items-center justify-center h-full gap-4">
                      <div className="w-8 h-8 border-[3px] border-[#45c4b0] border-t-transparent rounded-full animate-spin" />
                      <p className="text-[12px] text-[#7a869a]">
                        {previewType === 'snack' ? 'Publishing to Expo Snack...' : 'Loading preview...'}
                      </p>
                    </div>
                  )}

                  {previewStatus === 'error' && (
                    <div className="flex items-center justify-center h-full p-6">
                      <div className="bg-[#ef444420] border border-[#ef4444] rounded-lg p-4 max-w-sm">
                        <p className="text-[12px] text-[#ef4444] font-semibold mb-1">Preview Failed</p>
                        <p className="text-[11px] text-[#ef9a9a]">Could not load preview. Try refreshing.</p>
                      </div>
                    </div>
                  )}

                  {previewStatus === 'ready' && (
                    <>
                      {previewType === 'stackblitz' ? (
                        <StackBlitzEmbed
                          key={previewKey}
                          files={filesArray}
                          appName={projectName}
                          theme="dark"
                        />
                      ) : snackId ? (
                        <SnackEmbed
                          key={previewKey}
                          snackId={snackId}
                          platform="web"
                          theme="dark"
                        />
                      ) : null}
                    </>
                  )}

                  {previewStatus === 'idle' && (
                    <div className="flex items-center justify-center h-full text-[#5b6577] text-[12px]">
                      Preview will appear here
                    </div>
                  )}
                </>
              )}
            </div>

            {/* QR code for Expo local */}
            {previewType === 'expo-local' && expoLocal.status === 'ready' && expoLocal.url && (
              <div className="border-t border-[#1e2736] p-4 flex items-center gap-4 shrink-0">
                <div className="bg-white p-2 rounded-lg shrink-0">
                  <QRCodeSVG value={`exp://localhost:19000`} size={80} level="M" bgColor="#ffffff" fgColor="#000000" />
                </div>
                <div className="flex flex-col gap-1 min-w-0">
                  <span className="text-[11px] text-[#e6edf7] font-medium">Scan with Expo Go</span>
                  <span className="text-[9px] text-[#5b6577] leading-relaxed">
                    Open Expo Go on your phone (same network) and scan this QR code.
                  </span>
                  <a
                    href={expoLocal.url}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="text-[10px] text-[#45c4b0] hover:text-[#7de0cf] transition-colors underline underline-offset-2 mt-1"
                  >
                    Open in browser
                  </a>
                </div>
              </div>
            )}

            {/* QR code for Snack (Expo) */}
            {previewType === 'snack' && previewStatus === 'ready' && snackUrl && (
              <div className="border-t border-[#1e2736] p-4 flex items-center gap-4 shrink-0">
                <div className="bg-white p-2 rounded-lg shrink-0">
                  <QRCodeSVG value={snackUrl} size={80} level="M" bgColor="#ffffff" fgColor="#000000" />
                </div>
                <div className="flex flex-col gap-1 min-w-0">
                  <span className="text-[11px] text-[#e6edf7] font-medium">Scan with Expo Go</span>
                  <span className="text-[9px] text-[#5b6577] leading-relaxed">
                    Install Expo Go on your phone and scan this QR code to preview your app on device.
                  </span>
                  {snackWebUrl && (
                    <a
                      href={snackWebUrl}
                      target="_blank"
                      rel="noopener noreferrer"
                      className="text-[10px] text-[#45c4b0] hover:text-[#7de0cf] transition-colors underline underline-offset-2 mt-1"
                    >
                      Open in Snack web editor
                    </a>
                  )}
                </div>
              </div>
            )}
          </div>
        )}

        {/* Collapsed preview toggle */}
        {previewCollapsed && (
          <button
            onClick={() => setPreviewCollapsed(false)}
            className="w-10 shrink-0 border-l border-[#1e2736] flex items-center justify-center bg-[#0c1018] hover:bg-[#111823] transition-colors cursor-pointer"
            title="Show preview"
          >
            <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="#5b6577" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
              <polyline points="15 18 9 12 15 6" />
            </svg>
          </button>
        )}
      </div>

      {/* Bottom status bar */}
      <div className="flex items-center px-4 py-2 bg-[#0c1018] border-t border-[#1e2736] shrink-0">
        <span className="text-[10px] text-[#5b6577]">
          {files.size} files
        </span>
        <span className="mx-2 text-[#1e2736]">|</span>
        <span className={`text-[10px] ${dirtyFiles.size > 0 ? 'text-[#fbbf24]' : 'text-[#5b6577]'}`}>
          {dirtyFiles.size > 0
            ? `${dirtyFiles.size} unsaved ${dirtyFiles.size === 1 ? 'change' : 'changes'}`
            : 'All changes synced'}
        </span>
        <span className="mx-2 text-[#1e2736]">|</span>
        <span className={`text-[10px] ${
          (previewType === 'expo-local' ? expoLocal.status : previewStatus) === 'ready' ? 'text-[#45c4b0]' :
          (previewType === 'expo-local' ? expoLocal.status : previewStatus) === 'error' ? 'text-[#ef4444]' :
          'text-[#5b6577]'
        }`}>
          Preview: {previewType === 'expo-local' ? expoLocal.status : previewStatus}
        </span>
        <div className="flex-1" />
        <span className="text-[10px] text-[#5b6577]">
          {dirtyFiles.size > 0 ? 'Press Cmd+S to refresh preview' : ''}
        </span>
      </div>
    </div>
  );
}
