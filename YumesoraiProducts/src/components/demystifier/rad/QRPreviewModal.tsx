'use client';

import { useEffect, useCallback, useState } from 'react';
import { QRCodeSVG } from 'qrcode.react';
// Monaco editor muted — will reactivate later
// import Editor from '@monaco-editor/react';
import { SnackEmbed } from './SnackEmbed';
import { StackBlitzEmbed } from './StackBlitzEmbed';
// import { langFromPath } from './dashboard-utils';

interface GeneratedFile {
  path: string;
  content: string;
}

interface QRPreviewModalProps {
  open: boolean;
  onClose: () => void;
  previewType: 'stackblitz' | 'snack' | 'expo-local';
  snackId: string | null;
  snackUrl: string | null;
  webUrl: string | null;
  loading: boolean;
  error: string | null;
  files: GeneratedFile[] | null;
  appName?: string;
}

export function QRPreviewModal({ open, onClose, previewType, snackId, snackUrl, webUrl, loading, error, files, appName }: QRPreviewModalProps) {
  const [activeFileIndex, setActiveFileIndex] = useState(0);
  const [showCode, setShowCode] = useState(false);

  const handleKeyDown = useCallback(
    (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose();
    },
    [onClose]
  );

  useEffect(() => {
    if (open) {
      document.addEventListener('keydown', handleKeyDown);
      return () => document.removeEventListener('keydown', handleKeyDown);
    }
  }, [open, handleKeyDown]);

  useEffect(() => {
    if (open) {
      setActiveFileIndex(0);
      setShowCode(false);
    }
  }, [open]);

  if (!open) return null;

  const activeFile = files?.[activeFileIndex];
  const isReady = !loading && !error && files && files.length > 0;

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center"
      style={{ backgroundColor: 'rgba(0, 0, 0, 0.7)' }}
      onClick={(e) => {
        if (e.target === e.currentTarget) onClose();
      }}
    >
      <div
        className="bg-[#0c1018] border border-[#1e2736] rounded-xl shadow-2xl flex flex-col"
        style={{
          width: isReady ? (showCode ? '95vw' : '820px') : '440px',
          maxWidth: '95vw',
          maxHeight: '90vh',
          fontFamily: "'IBM Plex Mono', monospace",
          transition: 'width 0.2s ease',
        }}
      >
        {/* Header */}
        <div className="flex items-center justify-between px-6 py-4 border-b border-[#1e2736] shrink-0">
          <h2 className="text-[14px] font-semibold text-[#e6edf7]">
            {previewType === 'snack' ? 'Preview on Phone' : 'Live Preview'}
          </h2>
          <div className="flex items-center gap-2">
            {isReady && files && files.length > 0 && (
              <button
                onClick={() => setShowCode(!showCode)}
                className={`flex items-center gap-1.5 text-[11px] px-3 py-1.5 rounded-md border transition-colors ${
                  showCode
                    ? 'text-[#45c4b0] bg-[#45c4b015] border-[#45c4b040]'
                    : 'text-[#9fb0c6] bg-[#111823] border-[#1e2736] hover:text-[#e6edf7] hover:bg-[#182233]'
                }`}
              >
                <svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
                  <polyline points="16 18 22 12 16 6" />
                  <polyline points="8 6 2 12 8 18" />
                </svg>
                {showCode ? 'Hide Code' : 'View Code'}
              </button>
            )}
            <button
              onClick={onClose}
              className="text-[#5b6577] hover:text-[#e6edf7] transition-colors text-[18px] leading-none px-2 py-1"
            >
              &times;
            </button>
          </div>
        </div>

        {/* Body */}
        <div className={`flex-1 overflow-hidden ${isReady ? 'flex' : ''}`}>
          {/* Left: QR / Status panel (Snack mode) or loading */}
          {previewType === 'snack' && (
            <div className={`px-6 py-6 ${isReady ? 'w-[300px] shrink-0 border-r border-[#1e2736] overflow-y-auto' : ''}`}>
              {loading && (
                <div className="flex flex-col items-center gap-4 py-8">
                  <div className="w-8 h-8 border-[3px] border-[#45c4b0] border-t-transparent rounded-full animate-spin" />
                  <p className="text-[12px] text-[#7a869a]">Publishing to Expo Snack...</p>
                </div>
              )}

              {!loading && error && (
                <div className="bg-[#ef444420] border border-[#ef4444] rounded-lg p-4">
                  <p className="text-[12px] text-[#ef4444] font-semibold mb-1">Preview Failed</p>
                  <p className="text-[11px] text-[#ef9a9a] leading-relaxed">{error}</p>
                </div>
              )}

              {isReady && snackUrl && (
                <div className="flex flex-col items-center gap-4">
                  <p className="text-[12px] text-[#9fb0c6] text-center">Scan with Expo Go</p>
                  <div className="bg-white p-3 rounded-lg">
                    <QRCodeSVG value={snackUrl} size={150} level="M" bgColor="#ffffff" fgColor="#000000" />
                  </div>
                  <div className="w-full space-y-1.5">
                    {['Install Expo Go', 'Scan this QR code', 'App loads on your device'].map((step, i) => (
                      <div key={i} className="flex items-start gap-2">
                        <span className="shrink-0 w-4 h-4 rounded-full bg-[#45c4b020] border border-[#45c4b040] text-[#45c4b0] text-[9px] flex items-center justify-center font-semibold mt-0.5">
                          {i + 1}
                        </span>
                        <p className="text-[10px] text-[#9fb0c6] leading-relaxed">{step}</p>
                      </div>
                    ))}
                  </div>
                  {webUrl && (
                    <a href={webUrl} target="_blank" rel="noopener noreferrer" className="text-[10px] text-[#45c4b0] hover:text-[#7de0cf] transition-colors underline underline-offset-2">
                      Open in Snack web editor
                    </a>
                  )}
                </div>
              )}
            </div>
          )}

          {/* StackBlitz mode: loading/error */}
          {previewType === 'stackblitz' && !isReady && (
            <div className="px-6 py-6">
              {loading && (
                <div className="flex flex-col items-center gap-4 py-8">
                  <div className="w-8 h-8 border-[3px] border-[#45c4b0] border-t-transparent rounded-full animate-spin" />
                  <p className="text-[12px] text-[#7a869a]">Generating project...</p>
                </div>
              )}
              {!loading && error && (
                <div className="bg-[#ef444420] border border-[#ef4444] rounded-lg p-4">
                  <p className="text-[12px] text-[#ef4444] font-semibold mb-1">Preview Failed</p>
                  <p className="text-[11px] text-[#ef9a9a] leading-relaxed">{error}</p>
                </div>
              )}
            </div>
          )}

          {/* Center: Live preview embed */}
          {isReady && (
            <div className="flex-1 flex flex-col min-w-0 border-r border-[#1e2736]">
              <div className="px-4 py-2 border-b border-[#1e2736] shrink-0">
                <span className="text-[10px] text-[#5b6577] uppercase tracking-wider">Live Preview</span>
              </div>
              <div className="flex-1">
                {previewType === 'snack' && snackId ? (
                  <SnackEmbed snackId={snackId} platform="web" theme="dark" />
                ) : previewType === 'stackblitz' && files ? (
                  <StackBlitzEmbed files={files} appName={appName} theme="dark" />
                ) : null}
              </div>
            </div>
          )}

          {/* Right: Code panel with file tree sidebar */}
          {isReady && showCode && files && files.length > 0 && (
            <div className="flex-1 flex min-w-0 overflow-hidden">
              {/* File tree sidebar */}
              <div className="w-[180px] shrink-0 border-r border-[#1e2736] bg-[#080c12] flex flex-col overflow-y-auto">
                <div className="px-3 py-2 border-b border-[#1e2736]">
                  <span className="text-[9px] text-[#5b6577] uppercase tracking-wider font-semibold">Files</span>
                </div>
                {files.map((f, i) => {
                  const fileName = f.path.split('/').pop() || f.path;
                  const dirPath = f.path.includes('/') ? f.path.substring(0, f.path.lastIndexOf('/')) : '';
                  return (
                    <button
                      key={f.path}
                      onClick={() => setActiveFileIndex(i)}
                      className={`w-full text-left px-3 py-1.5 text-[11px] transition-colors flex flex-col gap-0 ${
                        i === activeFileIndex
                          ? 'text-[#45c4b0] bg-[#45c4b015] border-l-2 border-[#45c4b0]'
                          : 'text-[#9fb0c6] hover:text-[#e6edf7] hover:bg-[#111823] border-l-2 border-transparent'
                      }`}
                    >
                      <span className="truncate">{fileName}</span>
                      {dirPath && (
                        <span className="text-[9px] text-[#5b6577] truncate">{dirPath}/</span>
                      )}
                    </button>
                  );
                })}
              </div>

              {/* Code editor */}
              <div className="flex-1 flex flex-col min-w-0 overflow-hidden">
                {/* File path bar */}
                <div className="px-4 py-1.5 bg-[#080c12] border-b border-[#1e2736] shrink-0">
                  <span className="text-[10px] text-[#5b6577]">{activeFile?.path}</span>
                </div>

                {/* Code content — Monaco muted, using plain code viewer */}
                <div className="flex-1 overflow-hidden">
                  {activeFile && (
                    <pre className="h-full overflow-auto p-4 bg-[#1e1e1e] text-[#d4d4d4] text-[12px] leading-5 font-mono whitespace-pre-wrap break-words m-0"
                         style={{ fontFamily: "'IBM Plex Mono', monospace" }}
                    >{activeFile.content}</pre>
                  )}
                </div>
              </div>
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
