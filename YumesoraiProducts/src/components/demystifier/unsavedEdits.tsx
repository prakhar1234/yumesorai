'use client';

import { useEffect, useRef } from 'react';

/** Files whose edits would be lost on leaving: typed but not applied, and applied this session. */
export interface UnsavedEdits {
  drafts: number;
  applied: number;
}

/** Returns true when it took over (asked the user), false to let the caller leave now. */
type LeaveGuard = (proceed: () => void, leaveLabel: string) => boolean;

let activeGuard: LeaveGuard | null = null;

/** The page with edits registers how to ask before leaving; returns the unregister function. */
export function setLeaveGuard(guard: LeaveGuard): () => void {
  activeGuard = guard;
  return () => {
    if (activeGuard === guard) activeGuard = null;
  };
}

/** Leave now, or after the user confirms if the open page has edits that would be lost. */
export function leaveWithConfirmation(proceed: () => void, leaveLabel = 'Leave anyway'): void {
  if (!activeGuard || !activeGuard(proceed, leaveLabel)) proceed();
}

function filesText(n: number): string {
  return n === 1 ? '1 file' : `${n} files`;
}

/** Asks before leaving while edits exist only in this session. */
export function UnsavedEditsDialog({ unsaved, leaveLabel, onStay, onLeave }: {
  unsaved: UnsavedEdits;
  leaveLabel: string;
  onStay: () => void;
  onLeave: () => void;
}) {
  const stayRef = useRef<HTMLButtonElement>(null);
  useEffect(() => {
    stayRef.current?.focus();
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onStay();
    };
    document.addEventListener('keydown', onKey);
    return () => document.removeEventListener('keydown', onKey);
  }, [onStay]);

  const parts = [
    unsaved.drafts > 0 && `${filesText(unsaved.drafts)} ${unsaved.drafts === 1 ? 'has' : 'have'} unapplied changes`,
    unsaved.applied > 0 && `${filesText(unsaved.applied)} ${unsaved.applied === 1 ? 'has' : 'have'} applied edits`,
  ].filter(Boolean);

  return (
    <div
      className="fixed inset-0 z-[60] flex items-center justify-center"
      style={{ backgroundColor: 'rgba(0, 0, 0, 0.6)' }}
      onClick={(e) => {
        if (e.target === e.currentTarget) onStay();
      }}
    >
      <div
        role="alertdialog"
        aria-modal="true"
        aria-labelledby="unsaved-edits-title"
        className="bg-[#0c1018] border border-[#1e2736] rounded-lg shadow-2xl p-5 max-w-sm w-[90vw]"
        style={{ fontFamily: "'IBM Plex Mono', monospace" }}
      >
        <h2 id="unsaved-edits-title" className="text-[13px] font-semibold text-[#e6edf7] mb-2">
          Leave with unsaved edits?
        </h2>
        <p className="text-[11px] text-[#9fb0c6] leading-relaxed">
          {parts.join(' and ')}. They exist only in this session and will be lost.
        </p>
        <div className="flex justify-end gap-2 mt-4">
          <button
            ref={stayRef}
            onClick={onStay}
            className="text-[11px] px-3 py-1.5 rounded border border-[#2a3446] text-[#e6edf7] hover:bg-[#182233] transition-colors"
          >
            Stay
          </button>
          <button
            onClick={onLeave}
            className="text-[11px] px-3 py-1.5 rounded border border-[#ef4444] text-[#ef4444] hover:bg-[#ef444420] transition-colors"
          >
            {leaveLabel}
          </button>
        </div>
      </div>
    </div>
  );
}
