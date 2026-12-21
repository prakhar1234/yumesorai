'use client';

import { useState } from 'react';
import type { AppConfig } from './PhonePreview';
import { VISUAL_THEMES } from './themes';
import { LAYOUT_PATTERNS } from './layout-patterns';
import { FRAMEWORKS } from './frameworks';
import { PhoneIcon } from './phone-icons';

interface AppConfigPanelProps {
  config: AppConfig;
  onChange: (config: AppConfig) => void;
  activeThemeId: string;
  onThemeChange: (themeId: string) => void;
  activeLayoutId: string | null;
  onLayoutChange: (patternId: string) => void;
}

function toSlug(name: string): string {
  return name
    .toLowerCase()
    .replace(/[^a-z0-9\s-]/g, '')
    .replace(/\s+/g, '-')
    .replace(/-+/g, '-')
    .replace(/^-|-$/g, '');
}

export function AppConfigPanel({ config, onChange, activeThemeId, onThemeChange, activeLayoutId, onLayoutChange }: AppConfigPanelProps) {
  const [collapsed, setCollapsed] = useState(true);
  const [confirmingLayout, setConfirmingLayout] = useState<string | null>(null);

  const update = (patch: Partial<AppConfig>) => {
    const next = { ...config, ...patch };
    if (patch.appName !== undefined) {
      next.appSlug = toSlug(patch.appName);
    }
    onChange(next);
  };

  return (
    <div className="border-b border-[#1e2736] bg-[#0c1018]">
      <button
        onClick={() => setCollapsed(!collapsed)}
        className="w-full flex items-center justify-between px-4 py-2.5 hover:bg-[#111823] transition-colors"
      >
        <span className="text-[11px] font-semibold text-[#7a869a] uppercase tracking-wider" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
          App Config
        </span>
        <span className="text-[11px] text-[#5b6577]">{collapsed ? '\u25B6' : '\u25BC'}</span>
      </button>

      {!collapsed && (
        <div className="px-4 pb-3 space-y-3">
          {/* Row 1: App Name, Slug, Accent Color */}
          <div className="grid grid-cols-3 gap-3 items-end">
            {/* App Name */}
            <div>
              <label className="block text-[9px] font-medium text-[#5b6577] uppercase tracking-wider mb-1">App Name</label>
              <input
                type="text"
                value={config.appName}
                onChange={e => update({ appName: e.target.value })}
                className="w-full px-2.5 py-1.5 rounded-md bg-[#111823] border border-[#232c3c] text-[11px] text-[#dbe4f0] outline-none focus:border-[#45c4b0]/40"
                style={{ fontFamily: "'IBM Plex Mono', monospace" }}
              />
            </div>

            {/* Slug (read-only derived) */}
            <div>
              <label className="block text-[9px] font-medium text-[#5b6577] uppercase tracking-wider mb-1">Slug</label>
              <div className="px-2.5 py-1.5 rounded-md bg-[#0a0e14] border border-[#1e2736] text-[11px] text-[#5b6577]" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
                {config.appSlug || 'my-app'}
              </div>
            </div>

            {/* Accent Color */}
            <div>
              <label className="block text-[9px] font-medium text-[#5b6577] uppercase tracking-wider mb-1">Accent</label>
              <div className="flex items-center gap-2">
                <input
                  type="text"
                  value={config.primaryColor}
                  onChange={e => update({ primaryColor: e.target.value })}
                  className="flex-1 px-2.5 py-1.5 rounded-md bg-[#111823] border border-[#232c3c] text-[11px] text-[#dbe4f0] outline-none focus:border-[#45c4b0]/40"
                  style={{ fontFamily: "'IBM Plex Mono', monospace" }}
                />
                <div
                  className="w-7 h-7 rounded border border-[#232c3c] shrink-0"
                  style={{ backgroundColor: config.primaryColor }}
                />
              </div>
            </div>
          </div>

          {/* Row 2: Framework selector */}
          <div>
            <label className="block text-[9px] font-medium text-[#5b6577] uppercase tracking-wider mb-1.5">Framework</label>
            <div className="flex items-center gap-2">
              {FRAMEWORKS.map(fw => (
                <button
                  key={fw.id}
                  onClick={() => update({ framework: fw.id })}
                  className="flex items-center gap-1.5 px-3 py-1.5 rounded-md text-[11px] font-medium transition-colors shrink-0"
                  style={config.framework === fw.id
                    ? { backgroundColor: 'rgba(69,196,176,0.15)', color: '#45c4b0', borderWidth: 1, borderColor: 'rgba(69,196,176,0.3)' }
                    : { backgroundColor: '#111823', color: '#9fb0c6', borderWidth: 1, borderColor: '#232c3c' }
                  }
                  title={fw.description}
                >
                  <span className="text-[13px]">{fw.icon}</span>
                  {fw.label}
                </button>
              ))}
            </div>
          </div>

          {/* Row 3: Visual Theme swatches */}
          <div>
            <label className="block text-[9px] font-medium text-[#5b6577] uppercase tracking-wider mb-1.5">Theme</label>
            <div className="flex items-center gap-2">
              {VISUAL_THEMES.map(t => (
                <button
                  key={t.id}
                  onClick={() => onThemeChange(t.id)}
                  className="relative group shrink-0 rounded-md transition-all"
                  style={{
                    width: 40,
                    height: 28,
                    backgroundColor: t.phoneBg,
                    border: activeThemeId === t.id ? `2px solid ${t.accent}` : '2px solid #232c3c',
                  }}
                  title={t.label}
                >
                  {/* Accent dot */}
                  <div
                    className="absolute bottom-1 left-1/2 -translate-x-1/2 w-2.5 h-2.5 rounded-full"
                    style={{ backgroundColor: t.accent }}
                  />
                  {/* Tooltip */}
                  <div className="absolute -bottom-6 left-1/2 -translate-x-1/2 whitespace-nowrap text-[9px] text-[#7a869a] opacity-0 group-hover:opacity-100 transition-opacity pointer-events-none">
                    {t.label}
                  </div>
                </button>
              ))}
            </div>
          </div>

          {/* Row 3: Design Patterns (structural) */}
          <div>
            <label className="block text-[9px] font-medium text-[#5b6577] uppercase tracking-wider mb-1.5">Design Pattern</label>
            <div className="flex items-center gap-2 overflow-x-auto pb-1" style={{ scrollbarWidth: 'thin' }}>
              {LAYOUT_PATTERNS.filter(p => p.category === 'structure').map(p => (
                <button
                  key={p.id}
                  onClick={() => {
                    if (activeLayoutId === p.id) return;
                    setConfirmingLayout(p.id);
                  }}
                  className="flex items-center gap-1.5 px-2.5 py-1.5 rounded-md text-[11px] font-medium transition-colors shrink-0 whitespace-nowrap"
                  style={activeLayoutId === p.id
                    ? { backgroundColor: 'rgba(69,196,176,0.15)', color: '#45c4b0', borderWidth: 1, borderColor: 'rgba(69,196,176,0.3)' }
                    : { backgroundColor: '#111823', color: '#9fb0c6', borderWidth: 1, borderColor: '#232c3c' }
                  }
                  title={p.description}
                >
                  <PhoneIcon name={p.icon} color="currentColor" size={14} />
                  {p.label}
                </button>
              ))}
            </div>
          </div>

          {/* Row 4: App Templates */}
          <div>
            <label className="block text-[9px] font-medium text-[#5b6577] uppercase tracking-wider mb-1.5">App Template</label>
            <div className="flex items-center gap-2 overflow-x-auto pb-1" style={{ scrollbarWidth: 'thin' }}>
              {LAYOUT_PATTERNS.filter(p => p.category === 'template').map(p => (
                <button
                  key={p.id}
                  onClick={() => {
                    if (activeLayoutId === p.id) return;
                    setConfirmingLayout(p.id);
                  }}
                  className="flex items-center gap-1.5 px-2.5 py-1.5 rounded-md text-[11px] font-medium transition-colors shrink-0 whitespace-nowrap"
                  style={activeLayoutId === p.id
                    ? { backgroundColor: 'rgba(69,196,176,0.15)', color: '#45c4b0', borderWidth: 1, borderColor: 'rgba(69,196,176,0.3)' }
                    : { backgroundColor: '#111823', color: '#9fb0c6', borderWidth: 1, borderColor: '#232c3c' }
                  }
                  title={p.description}
                >
                  <PhoneIcon name={p.icon} color="currentColor" size={14} />
                  {p.label}
                </button>
              ))}
            </div>
          </div>

          {/* Layout pattern confirmation dialog */}
          {confirmingLayout && (
            <div className="flex items-center gap-3 px-3 py-2 rounded-lg bg-[#1a2030] border border-[#2a3140]">
              <span className="text-[11px] text-[#9fb0c6] flex-1">
                Replace current screens with <strong className="text-[#dbe4f0]">{LAYOUT_PATTERNS.find(p => p.id === confirmingLayout)?.label}</strong> layout?
              </span>
              <button
                onClick={() => {
                  onLayoutChange(confirmingLayout);
                  setConfirmingLayout(null);
                }}
                className="px-3 py-1 rounded text-[10px] font-semibold bg-[#45c4b0] text-[#0a0e14] hover:bg-[#3ab3a0] transition-colors"
              >
                Replace
              </button>
              <button
                onClick={() => setConfirmingLayout(null)}
                className="px-3 py-1 rounded text-[10px] font-medium text-[#7a869a] hover:text-[#9fb0c6] transition-colors"
              >
                Cancel
              </button>
            </div>
          )}
        </div>
      )}
    </div>
  );
}
