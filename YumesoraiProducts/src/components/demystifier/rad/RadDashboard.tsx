'use client';

import { useState, useEffect, useCallback } from 'react';
import { useRouter } from 'next/navigation';
import { TopBar } from '../TopBar';
import { FRAMEWORKS } from './frameworks';
import { VISUAL_THEMES } from './themes';
import type { RadProjectSummary } from './types';

function relativeTime(dateStr: string): string {
  const now = Date.now();
  const then = new Date(dateStr).getTime();
  const diffSec = Math.floor((now - then) / 1000);
  if (diffSec < 60) return 'just now';
  const diffMin = Math.floor(diffSec / 60);
  if (diffMin < 60) return `${diffMin}m ago`;
  const diffHr = Math.floor(diffMin / 60);
  if (diffHr < 24) return `${diffHr}h ago`;
  const diffDay = Math.floor(diffHr / 24);
  if (diffDay < 30) return `${diffDay}d ago`;
  const diffMon = Math.floor(diffDay / 30);
  return `${diffMon}mo ago`;
}

export function RadDashboard() {
  const router = useRouter();
  const [projects, setProjects] = useState<RadProjectSummary[]>([]);
  const [loading, setLoading] = useState(true);
  const [deletingId, setDeletingId] = useState<string | null>(null);
  const [confirmDeleteId, setConfirmDeleteId] = useState<string | null>(null);
  const [fetchError, setFetchError] = useState(false);

  const handleProductChange = useCallback((product: string) => {
    if (product === 'demystifier') router.push('/demystifier');
    else if (product === 'codeflux') router.push('/demystifier/codeflux');
    else if (product === 'transformer') router.push('/demystifier/transformer');
    else if (product === 'business-review') router.push('/demystifier/business-review');
  }, [router]);

  const fetchProjects = useCallback(async () => {
    setFetchError(false);
    try {
      const res = await fetch('/api/demystifier/rad/projects');
      if (res.ok) {
        const data = await res.json();
        setProjects(data);
      } else {
        setFetchError(true);
      }
    } catch {
      setFetchError(true);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => { fetchProjects(); }, [fetchProjects]);

  const handleDelete = async (id: string) => {
    setDeletingId(id);
    try {
      const res = await fetch(`/api/demystifier/rad/projects/${id}`, { method: 'DELETE' });
      if (res.ok) {
        setProjects(prev => prev.filter(p => p.id !== id));
      }
    } catch {
      // silently fail
    } finally {
      setDeletingId(null);
      setConfirmDeleteId(null);
    }
  };

  // Dismiss delete confirmation when clicking outside
  useEffect(() => {
    if (!confirmDeleteId) return;
    const dismiss = () => setConfirmDeleteId(null);
    window.addEventListener('click', dismiss);
    return () => window.removeEventListener('click', dismiss);
  }, [confirmDeleteId]);

  return (
    <div className="flex flex-col h-screen bg-[#0a0e14]">
      <TopBar activeProduct="rad" onProductChange={handleProductChange} />

      <div className="flex-1 overflow-auto">
        <div className="max-w-5xl mx-auto px-6 py-10">
          {/* Header */}
          <div className="flex items-center justify-between mb-8">
            <h1 className="text-2xl font-semibold text-[#e6edf7]">Your Apps</h1>
            <button
              onClick={() => router.push('/demystifier/rad/new')}
              className="px-5 py-2.5 rounded-lg text-[13px] font-semibold bg-[#45c4b0] text-[#0a0e14] hover:bg-[#3ab3a0] transition-colors cursor-pointer"
            >
              + Create New App
            </button>
          </div>

          {/* Loading */}
          {loading && (
            <div className="flex items-center justify-center py-20">
              <div className="w-6 h-6 border-2 border-[#45c4b0] border-t-transparent rounded-full animate-spin" />
            </div>
          )}

          {/* Error state */}
          {!loading && fetchError && (
            <div className="flex flex-col items-center justify-center py-20 text-center">
              <h2 className="text-lg font-medium text-[#e6edf7] mb-2">Could not load projects</h2>
              <p className="text-[13px] text-[#5b6577] mb-6 max-w-sm">
                Make sure the Flask API is running on port 5050.
              </p>
              <button
                onClick={fetchProjects}
                className="px-5 py-2.5 rounded-lg text-[13px] font-semibold bg-[#111823] text-[#e6edf7] border border-[#1e2736] hover:border-[#45c4b0]/30 transition-colors cursor-pointer"
              >
                Retry
              </button>
            </div>
          )}

          {/* Empty state */}
          {!loading && !fetchError && projects.length === 0 && (
            <div className="flex flex-col items-center justify-center py-20 text-center">
              <div className="text-4xl mb-4">📱</div>
              <h2 className="text-lg font-medium text-[#e6edf7] mb-2">No apps yet</h2>
              <p className="text-[13px] text-[#5b6577] mb-6 max-w-sm">
                Create your first app to start designing screens, choosing themes, and generating production-ready code.
              </p>
              <button
                onClick={() => router.push('/demystifier/rad/new')}
                className="px-5 py-2.5 rounded-lg text-[13px] font-semibold bg-[#45c4b0] text-[#0a0e14] hover:bg-[#3ab3a0] transition-colors cursor-pointer"
              >
                + Create New App
              </button>
            </div>
          )}

          {/* Project grid */}
          {!loading && !fetchError && projects.length > 0 && (
            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
              {projects.map(project => {
                const fw = FRAMEWORKS.find(f => f.id === project.framework);
                const theme = VISUAL_THEMES.find(t => t.id === project.themeId);
                return (
                  <div
                    key={project.id}
                    onClick={() => router.push(`/demystifier/rad/${project.id}`)}
                    className="bg-[#111823] border border-[#1e2736] rounded-xl p-5 hover:border-[#45c4b0]/30 transition-all cursor-pointer group relative"
                  >
                    {/* App name */}
                    <h3 className="text-[15px] font-semibold text-[#e6edf7] mb-3 truncate">
                      {project.name}
                    </h3>

                    {/* Framework badge */}
                    {fw && (
                      <div className="flex items-center gap-1.5 mb-3">
                        <span className="text-xs">{fw.icon}</span>
                        <span className="text-[11px] text-[#7a869a] font-medium">{fw.label}</span>
                      </div>
                    )}

                    {/* Theme swatch + screen count */}
                    <div className="flex items-center justify-between">
                      <div className="flex items-center gap-2">
                        {theme && (
                          <div
                            className="w-6 h-4 rounded-[3px] border border-[#2a3140] relative overflow-hidden"
                            style={{ backgroundColor: theme.phoneBg }}
                          >
                            <div
                              className="absolute bottom-0 right-0 w-2 h-2 rounded-tl-[3px]"
                              style={{ backgroundColor: project.primaryColor }}
                            />
                          </div>
                        )}
                        <span className="text-[11px] text-[#5b6577]">
                          {project.screenCount} screen{project.screenCount !== 1 ? 's' : ''}
                        </span>
                      </div>
                      <span className="text-[11px] text-[#5b6577]">
                        {relativeTime(project.updated_at)}
                      </span>
                    </div>

                    {/* Delete button */}
                    <button
                      onClick={(e) => {
                        e.stopPropagation();
                        if (confirmDeleteId === project.id) {
                          handleDelete(project.id);
                        } else {
                          setConfirmDeleteId(project.id);
                        }
                      }}
                      disabled={deletingId === project.id}
                      className={`absolute top-3 right-3 w-7 h-7 rounded-md flex items-center justify-center transition-all ${
                        confirmDeleteId === project.id
                          ? 'bg-red-500/20 text-red-400'
                          : 'opacity-0 group-hover:opacity-100 text-[#5b6577] hover:text-red-400 hover:bg-red-500/10'
                      }`}
                      title={confirmDeleteId === project.id ? 'Click again to confirm' : 'Delete project'}
                    >
                      {deletingId === project.id ? (
                        <div className="w-3 h-3 border border-red-400 border-t-transparent rounded-full animate-spin" />
                      ) : (
                        <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
                          <polyline points="3 6 5 6 21 6" />
                          <path d="M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6m3 0V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2" />
                        </svg>
                      )}
                    </button>
                  </div>
                );
              })}
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
