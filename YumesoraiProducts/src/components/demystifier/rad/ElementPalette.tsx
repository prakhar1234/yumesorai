'use client';

import { useState, useRef, useEffect } from 'react';
import type { ScreenElement } from './PhonePreview';

interface ElementPaletteProps {
  onAdd: (element: ScreenElement) => void;
}

interface ElementTemplate {
  type: ScreenElement['type'];
  label: string;
  icon: string;
  description: string;
  defaults: Partial<ScreenElement>;
}

const ELEMENT_TEMPLATES: ElementTemplate[] = [
  { type: 'status-bar', label: 'Status Bar', icon: '\u2500', description: 'iOS-style status bar with time', defaults: {} },
  { type: 'header', label: 'Header', icon: '\u2261', description: 'Navigation header with title', defaults: { text: 'Header', icon: '=' } },
  { type: 'search', label: 'Search Bar', icon: '\u2315', description: 'Search input field', defaults: { text: 'Search...' } },
  { type: 'card', label: 'Card', icon: '\u25A1', description: 'Content card with title & subtitle', defaults: { text: 'Card Title', subtext: 'Description' } },
  { type: 'list-item', label: 'List Item', icon: '\u2022', description: 'Row item with optional icon', defaults: { text: 'List Item', subtext: 'Details' } },
  { type: 'button', label: 'Button', icon: '\u25CE', description: 'Tappable action button', defaults: { text: 'Button', variant: 'primary' } },
  { type: 'text', label: 'Text', icon: 'T', description: 'Static text label', defaults: { text: 'Text', variant: 'body' } },
  { type: 'input', label: 'Input', icon: '\u25A2', description: 'Text input / form field', defaults: { text: 'Enter value...' } },
  { type: 'image-placeholder', label: 'Image', icon: '\u25A3', description: 'Image placeholder area', defaults: { text: 'Image' } },
  { type: 'divider', label: 'Divider', icon: '\u2500', description: 'Horizontal separator', defaults: {} },
  { type: 'bottom-nav', label: 'Bottom Nav', icon: '\u2585', description: 'Tab bar navigation', defaults: { items: [
    { icon: '\u2302', label: 'Home', active: true },
    { icon: '\u2605', label: 'Favorites' },
    { icon: '\u263A', label: 'Profile' },
  ] } },
];

export function ElementPalette({ onAdd }: ElementPaletteProps) {
  const [open, setOpen] = useState(false);
  const panelRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    function handleClickOutside(e: MouseEvent) {
      if (panelRef.current && !panelRef.current.contains(e.target as Node)) {
        setOpen(false);
      }
    }
    if (open) document.addEventListener('mousedown', handleClickOutside);
    return () => document.removeEventListener('mousedown', handleClickOutside);
  }, [open]);

  return (
    <div className="relative" ref={panelRef}>
      <button
        onClick={() => setOpen(!open)}
        className="w-full text-center py-2 rounded-md text-[11px] font-medium text-[#45c4b0] border border-[#45c4b0]/20 bg-[#45c4b0]/5 hover:bg-[#45c4b0]/10 cursor-pointer transition-colors"
      >
        + Add Element
      </button>

      {open && (
        <div className="absolute bottom-full left-0 right-0 mb-2 bg-[#111823] border border-[#2a3140] rounded-lg shadow-xl shadow-black/40 overflow-hidden z-50 max-h-[400px] overflow-y-auto">
          <div className="px-3 py-2 border-b border-[#1e2736]">
            <span className="text-[10px] font-semibold text-[#7a869a] uppercase tracking-wider" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
              Elements
            </span>
          </div>
          {ELEMENT_TEMPLATES.map(tmpl => (
            <button
              key={tmpl.type}
              onClick={() => {
                onAdd({ type: tmpl.type, ...tmpl.defaults } as ScreenElement);
                setOpen(false);
              }}
              className="w-full text-left px-3 py-2.5 flex items-center gap-3 hover:bg-white/[0.04] transition-colors border-b border-[#1e2736]/50 last:border-0"
            >
              <span className="w-6 h-6 rounded bg-white/[0.06] flex items-center justify-center text-[12px] text-[#9fb0c6] shrink-0">
                {tmpl.icon}
              </span>
              <div className="min-w-0">
                <div className="text-[11px] font-medium text-[#dbe4f0]">{tmpl.label}</div>
                <div className="text-[9px] text-[#5b6577] mt-0.5">{tmpl.description}</div>
              </div>
            </button>
          ))}
        </div>
      )}
    </div>
  );
}
