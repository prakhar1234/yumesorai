'use client';

interface DashboardTopBarProps {
  projectName: string;
  framework: string;
  projectId: string;
  dirtyCount: number;
  previewStatus: string;
  onRefreshPreview: () => void;
  onRegenerate: () => void;
  onDownload: () => void;
  onBack: () => void;
  externalUrl: string | null;
  externalLabel: string;
}

export function DashboardTopBar({
  projectName,
  framework,
  projectId,
  dirtyCount,
  previewStatus,
  onRefreshPreview,
  onRegenerate,
  onDownload,
  onBack,
  externalUrl,
  externalLabel,
}: DashboardTopBarProps) {
  return (
    <div
      className="flex items-center h-12 px-4 bg-[#0c1018] border-b border-[#1e2736] shrink-0"
      style={{ fontFamily: "'IBM Plex Mono', monospace" }}
    >
      {/* Left: Back + brand */}
      <button
        onClick={onBack}
        className="flex items-center gap-1.5 text-[11px] text-[#9fb0c6] hover:text-[#e6edf7] transition-colors mr-3 cursor-pointer"
      >
        <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
          <polyline points="15 18 9 12 15 6" />
        </svg>
        Back
      </button>

      <span className="text-[13px] font-semibold tracking-wide text-[#7a869a]">
        YUMESORAI
      </span>
      <span className="mx-3 text-[#2a3140]">|</span>
      <span className="text-[12px] text-[#e6edf7] font-medium">
        Rapid App Deployment Dashboard
      </span>

      {/* Project name + framework badge */}
      <span className="ml-4 text-[11px] text-[#5b6577]">{projectName}</span>
      <span className="ml-2 px-2 py-0.5 text-[9px] font-semibold uppercase tracking-wider rounded bg-[#111823] border border-[#1e2736] text-[#9fb0c6]">
        {framework}
      </span>

      <div className="flex-1" />

      {/* Dirty count */}
      {dirtyCount > 0 && (
        <span className="text-[10px] text-[#fbbf24] mr-3">
          {dirtyCount} unsaved {dirtyCount === 1 ? 'change' : 'changes'}
        </span>
      )}

      {/* Actions */}
      <div className="flex items-center gap-2">
        <button
          onClick={onRefreshPreview}
          disabled={previewStatus === 'loading'}
          className={`px-3 py-1.5 rounded-md text-[11px] font-medium transition-colors ${
            previewStatus === 'loading'
              ? 'bg-[#45c4b0]/10 text-[#45c4b0]/50 cursor-wait'
              : 'bg-[#111823] text-[#45c4b0] border border-[#45c4b040] hover:bg-[#182233] cursor-pointer'
          }`}
        >
          {previewStatus === 'loading' ? 'Refreshing...' : 'Refresh Preview'}
        </button>
        <button
          onClick={onRegenerate}
          className="px-3 py-1.5 rounded-md text-[11px] font-medium bg-[#111823] text-[#9fb0c6] border border-[#1e2736] hover:text-[#e6edf7] hover:bg-[#182233] transition-colors cursor-pointer"
        >
          Regenerate
        </button>
        <button
          onClick={onDownload}
          className="px-3 py-1.5 rounded-md text-[11px] font-medium bg-[#111823] text-[#9fb0c6] border border-[#1e2736] hover:text-[#e6edf7] hover:bg-[#182233] transition-colors cursor-pointer"
        >
          Download ZIP
        </button>
        {externalUrl && (
          <a
            href={externalUrl}
            target="_blank"
            rel="noopener noreferrer"
            className="px-3 py-1.5 rounded-md text-[11px] font-medium text-[#45c4b0] hover:text-[#7de0cf] transition-colors flex items-center gap-1"
          >
            {externalLabel}
            <svg width="10" height="10" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
              <path d="M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6" />
              <polyline points="15 3 21 3 21 9" />
              <line x1="10" y1="14" x2="21" y2="3" />
            </svg>
          </a>
        )}
      </div>
    </div>
  );
}
