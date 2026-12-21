'use client';

import { useState, useRef, useEffect } from 'react';
import type { Screen } from './PhonePreview';

interface ScreenListProps {
  screens: Screen[];
  activeScreenId: string;
  onSelect: (id: string) => void;
  onAdd: (label: string) => void;
  onDelete: (id: string) => void;
  onRename: (id: string, newLabel: string) => void;
}

const SCREEN_ICONS: Record<string, string> = {
  home: '\u2302',
  list: '\u2261',
  detail: '\u25A2',
  form: '+',
  profile: '\u263A',
};

function getScreenIcon(id: string, index: number): string {
  return SCREEN_ICONS[id] || ['\u25A1', '\u25CB', '\u25C7', '\u2606', '\u2662'][index % 5];
}

export function ScreenList({ screens, activeScreenId, onSelect, onAdd, onDelete, onRename }: ScreenListProps) {
  const [adding, setAdding] = useState(false);
  const [newName, setNewName] = useState('');
  const [renamingId, setRenamingId] = useState<string | null>(null);
  const [renameValue, setRenameValue] = useState('');
  const addInputRef = useRef<HTMLInputElement>(null);
  const renameInputRef = useRef<HTMLInputElement>(null);

  useEffect(() => {
    if (adding) addInputRef.current?.focus();
  }, [adding]);

  useEffect(() => {
    if (renamingId) renameInputRef.current?.focus();
  }, [renamingId]);

  const handleAddSubmit = () => {
    const label = newName.trim();
    if (label) {
      onAdd(label);
      setNewName('');
    }
    setAdding(false);
  };

  const handleRenameSubmit = () => {
    const label = renameValue.trim();
    if (label && renamingId) {
      onRename(renamingId, label);
    }
    setRenamingId(null);
  };

  return (
    <div className="w-56 border-r border-[#1e2736] bg-[#0c1018] flex flex-col">
      <div className="px-4 py-3 border-b border-[#1e2736]">
        <span className="text-[11px] font-semibold text-[#7a869a] uppercase tracking-wider" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
          Screens
        </span>
      </div>
      <div className="flex-1 overflow-y-auto py-2">
        {screens.map((s, idx) => (
          <div key={s.id} className="group relative">
            {renamingId === s.id ? (
              <div className="px-4 py-2">
                <input
                  ref={renameInputRef}
                  value={renameValue}
                  onChange={e => setRenameValue(e.target.value)}
                  onBlur={handleRenameSubmit}
                  onKeyDown={e => {
                    if (e.key === 'Enter') handleRenameSubmit();
                    if (e.key === 'Escape') setRenamingId(null);
                  }}
                  className="w-full px-2 py-1 text-[12px] bg-[#111823] border border-[#45c4b0]/40 rounded text-[#dbe4f0] outline-none"
                  style={{ fontFamily: "'IBM Plex Mono', monospace" }}
                />
              </div>
            ) : (
              <button
                onClick={() => onSelect(s.id)}
                onDoubleClick={() => {
                  setRenamingId(s.id);
                  setRenameValue(s.label);
                }}
                className={`w-full text-left px-4 py-2.5 flex items-center gap-2.5 transition-colors ${
                  s.id === activeScreenId
                    ? 'bg-[#182233] text-[#45c4b0]'
                    : 'text-[#9fb0c6] hover:bg-[#111823] hover:text-[#dbe4f0]'
                }`}
              >
                <span className="w-5 h-5 rounded bg-white/[0.06] flex items-center justify-center text-[10px]">
                  {getScreenIcon(s.id, idx)}
                </span>
                <span className="text-[12px] font-medium flex-1 truncate" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
                  {s.label}
                </span>
                {screens.length > 1 && (
                  <span
                    onClick={e => {
                      e.stopPropagation();
                      onDelete(s.id);
                    }}
                    className="opacity-0 group-hover:opacity-100 text-[12px] text-[#5b6577] hover:text-red-400 transition-all cursor-pointer"
                    title="Delete screen"
                  >
                    {'\u2715'}
                  </span>
                )}
              </button>
            )}
          </div>
        ))}
      </div>
      <div className="px-4 py-3 border-t border-[#1e2736]">
        {adding ? (
          <input
            ref={addInputRef}
            value={newName}
            onChange={e => setNewName(e.target.value)}
            onBlur={handleAddSubmit}
            onKeyDown={e => {
              if (e.key === 'Enter') handleAddSubmit();
              if (e.key === 'Escape') { setAdding(false); setNewName(''); }
            }}
            placeholder="Screen name..."
            className="w-full px-3 py-2 text-[11px] bg-[#111823] border border-[#45c4b0]/40 rounded-md text-[#dbe4f0] placeholder-[#4a5568] outline-none"
            style={{ fontFamily: "'IBM Plex Mono', monospace" }}
          />
        ) : (
          <button
            onClick={() => setAdding(true)}
            className="w-full text-center py-2 rounded-md text-[11px] font-medium text-[#45c4b0] border border-[#45c4b0]/20 bg-[#45c4b0]/5 hover:bg-[#45c4b0]/10 cursor-pointer transition-colors"
          >
            + New Screen
          </button>
        )}
      </div>
    </div>
  );
}
