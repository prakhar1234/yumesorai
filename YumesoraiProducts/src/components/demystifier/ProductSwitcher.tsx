'use client';

import { useState, useRef, useEffect, type CSSProperties } from 'react';
import { useProductNavigation } from './productNavigation';

const PRODUCTS = [
  { id: 'demystifier', label: 'Demistifier', desc: 'COBOL knowledge graph · impact analysis', icon: '◎' },
  { id: 'business-review', label: 'Business Review', desc: 'Highlight code · business logic summary', icon: '▤' },
  { id: 'transformer', label: 'Transformer', desc: 'COBOL → modern language · cloud-ready', icon: '⟿' },
  { id: 'codeflux', label: 'Code Flux', desc: 'Change workflow · impact preview · approvals', icon: '⇌' },
  // RAD hidden until feature is ready
  // { id: 'rad', label: 'RAD', desc: 'Rapid app development · scaffold · deploy', icon: '⚡' },
];

const SWITCH_KEYFRAMES =
  '@keyframes yumesorai-switch-progress{0%{transform:translateX(-100%)}100%{transform:translateX(300%)}}' +
  '@keyframes yumesorai-switch-reveal{to{opacity:1}}';

// Loading indicators stay invisible for the first 150 ms, so instant (prefetched)
// switches don't flash them; slower switches still get clear feedback.
const REVEAL_IF_SLOW: CSSProperties = {
  opacity: 0,
  animation: 'yumesorai-switch-reveal 0s linear 150ms forwards',
};

interface ProductSwitcherProps {
  active: string;
}

export function ProductSwitcher({ active }: ProductSwitcherProps) {
  const [open, setOpen] = useState(false);
  const ref = useRef<HTMLDivElement>(null);
  const { navigate, prefetch, pendingProduct } = useProductNavigation();

  useEffect(() => {
    function handleClick(e: MouseEvent) {
      if (ref.current && !ref.current.contains(e.target as Node)) setOpen(false);
    }
    document.addEventListener('mousedown', handleClick);
    return () => document.removeEventListener('mousedown', handleClick);
  }, []);

  // While a switch is in flight, show the destination immediately.
  const shownId = pendingProduct ?? active;
  const current = PRODUCTS.find(p => p.id === shownId) || PRODUCTS[0];

  return (
    <div ref={ref} className="relative">
      {pendingProduct && (
        <div
          role="progressbar"
          aria-label={`Opening ${current.label}`}
          className="fixed top-0 left-0 right-0 h-[2px] z-[60] overflow-hidden pointer-events-none"
          style={REVEAL_IF_SLOW}
        >
          {/* Keyframes are local so the bar works in both the root app and the Products app. */}
          <style>{SWITCH_KEYFRAMES}</style>
          <div
            className="h-full w-1/3 bg-[#45c4b0]"
            style={{ animation: 'yumesorai-switch-progress 0.9s ease-in-out infinite' }}
          />
        </div>
      )}
      <button
        onClick={() => setOpen(!open)}
        aria-busy={pendingProduct ? true : undefined}
        className="flex items-center gap-2 px-2 py-1 rounded-md hover:bg-[#182233] transition-colors"
      >
        <span className="inline-flex w-5 justify-center text-[14px] text-[#45c4b0]">{current.icon}</span>
        <span className="text-[13px] font-semibold text-[#e6edf7]" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
          {current.label}
        </span>
        {pendingProduct ? (
          <span aria-hidden="true" className="inline-flex" style={REVEAL_IF_SLOW}>
            <span className="inline-block w-2.5 h-2.5 border border-[#45c4b0] border-t-transparent rounded-full animate-spin" />
          </span>
        ) : (
          <svg width="10" height="10" viewBox="0 0 10 10" className="text-[#5b6577]">
            <path d="M2 4 L5 7 L8 4" stroke="currentColor" strokeWidth="1.5" fill="none" />
          </svg>
        )}
      </button>

      {open && (
        <div className="absolute top-full left-0 mt-1 w-72 bg-[#111823] border border-[#232c3c] rounded-lg shadow-xl z-50 py-1">
          {PRODUCTS.map(p => (
            <button
              key={p.id}
              onMouseEnter={() => prefetch(p.id)}
              onFocus={() => prefetch(p.id)}
              onClick={() => { navigate(p.id); setOpen(false); }}
              className={`flex items-start gap-3 w-full px-3 py-2.5 text-left rounded-md transition-colors ${
                p.id === active ? 'bg-[#182233]' : 'hover:bg-[#182233]'
              }`}
            >
              <span
                className="inline-flex w-5 shrink-0 justify-center text-[16px] mt-0.5"
                style={{ color: p.id === active ? '#45c4b0' : '#5b6577' }}
              >
                {p.icon}
              </span>
              <span>
                <span className="block text-[12px] font-semibold text-[#e6edf7]" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
                  {p.label}
                </span>
                <span className="block text-[10.5px] text-[#7a869a]" style={{ fontFamily: "'IBM Plex Sans', sans-serif" }}>
                  {p.desc}
                </span>
              </span>
            </button>
          ))}
        </div>
      )}
    </div>
  );
}
