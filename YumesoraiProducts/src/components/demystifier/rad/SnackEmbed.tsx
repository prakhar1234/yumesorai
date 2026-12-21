'use client';

import { useEffect, useRef, useCallback } from 'react';

interface SnackEmbedProps {
  snackId: string;
  /** @default 'web' */
  platform?: 'web' | 'ios' | 'android';
  /** @default 'dark' */
  theme?: 'dark' | 'light';
  className?: string;
}

export function SnackEmbed({
  snackId,
  platform = 'web',
  theme = 'dark',
  className = '',
}: SnackEmbedProps) {
  const containerRef = useRef<HTMLDivElement>(null);
  const scriptLoaded = useRef(false);

  const loadEmbed = useCallback(() => {
    // If embed.js is already loaded, it exposes window.ExpoSnack
    if (typeof window !== 'undefined' && (window as any).ExpoSnack) {
      (window as any).ExpoSnack.initialize();
      return;
    }

    if (scriptLoaded.current) return;
    scriptLoaded.current = true;

    const script = document.createElement('script');
    script.src = 'https://snack.expo.dev/embed.js';
    script.async = true;
    document.body.appendChild(script);
  }, []);

  useEffect(() => {
    loadEmbed();
  }, [loadEmbed, snackId]);

  return (
    <div className={className} style={{ width: '100%', height: '100%', minHeight: '500px' }}>
      <div
        ref={containerRef}
        key={snackId}
        data-snack-id={snackId}
        data-snack-platform={platform}
        data-snack-preview="true"
        data-snack-theme={theme}
        data-snack-loading="lazy"
        data-snack-supportedplatforms="web"
        style={{
          overflow: 'hidden',
          background: theme === 'dark' ? '#0c0d0e' : '#ffffff',
          border: '1px solid #1e2736',
          borderRadius: '8px',
          height: '100%',
          width: '100%',
        }}
      />
    </div>
  );
}
