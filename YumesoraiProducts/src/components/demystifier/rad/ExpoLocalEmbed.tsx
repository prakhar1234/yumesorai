'use client';

import { useState, useEffect, useCallback } from 'react';

interface ExpoLocalEmbedProps {
  port: number | null;
  status: 'idle' | 'starting' | 'ready' | 'error';
  className?: string;
}

const EXPO_PORT = 19006;

export function ExpoLocalEmbed({ port, status, className = '' }: ExpoLocalEmbedProps) {
  const [iframeLoaded, setIframeLoaded] = useState(false);
  const [iframeError, setIframeError] = useState(false);
  const [serverReachable, setServerReachable] = useState(false);

  // Probe the Expo server directly — this is independent of the hook's state.
  // If the server is reachable, we show the iframe even if the hook hasn't caught up.
  useEffect(() => {
    let cancelled = false;

    async function probe() {
      try {
        // Use a HEAD request to check if the server is alive.
        // We use no-cors mode since it's a different origin.
        const res = await fetch(`http://localhost:${EXPO_PORT}`, {
          method: 'HEAD',
          mode: 'no-cors',
        });
        // In no-cors mode, an opaque response (type 'opaque') still means the server is reachable.
        if (!cancelled) setServerReachable(true);
      } catch {
        // Server not reachable — will retry
        if (!cancelled && status === 'starting') {
          setTimeout(probe, 2000);
        }
      }
    }

    probe();
    return () => { cancelled = true; };
  }, [status]);

  const handleIframeLoad = useCallback(() => {
    setIframeLoaded(true);
    setIframeError(false);
  }, []);

  const handleIframeError = useCallback(() => {
    setIframeError(true);
  }, []);

  // Show iframe if either the hook reports a port OR our direct probe found the server.
  const effectivePort = port || (serverReachable ? EXPO_PORT : null);

  if (effectivePort) {
    return (
      <div
        className={className}
        style={{
          position: 'relative',
          width: '100%',
          height: '100%',
          minHeight: '500px',
        }}
      >
        <iframe
          src={`http://localhost:${effectivePort}`}
          title="Expo Local Preview"
          onLoad={handleIframeLoad}
          onError={handleIframeError}
          style={{
            position: 'absolute',
            top: 0,
            left: 0,
            width: '100%',
            height: '100%',
            border: '1px solid #1e2736',
            borderRadius: '8px',
            background: '#0c0d0e',
          }}
        />
        {/* Loading overlay — hides once iframe fires onLoad */}
        {!iframeLoaded && (
          <div
            style={{
              position: 'absolute',
              top: 0,
              left: 0,
              width: '100%',
              height: '100%',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              background: '#0c0d0e',
              borderRadius: '8px',
              zIndex: 1,
            }}
          >
            <div style={{ textAlign: 'center' }}>
              <div
                style={{
                  width: 32,
                  height: 32,
                  border: '3px solid #45c4b0',
                  borderTopColor: 'transparent',
                  borderRadius: '50%',
                  animation: 'spin 1s linear infinite',
                  margin: '0 auto 12px',
                }}
              />
              <p style={{ fontSize: 12, color: '#7a869a', fontFamily: "'IBM Plex Mono', monospace" }}>
                Loading preview...
              </p>
            </div>
          </div>
        )}
      </div>
    );
  }

  if (status === 'starting') {
    return (
      <div className={`flex flex-col items-center justify-center h-full gap-4 ${className}`}>
        <div className="w-8 h-8 border-[3px] border-[#45c4b0] border-t-transparent rounded-full animate-spin" />
        <p className="text-[12px] text-[#7a869a]" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
          Starting Expo dev server...
        </p>
        <p className="text-[10px] text-[#5b6577] max-w-xs text-center">
          First run may take longer while dependencies are installed.
        </p>
      </div>
    );
  }

  if (status === 'error') {
    return (
      <div className={`flex items-center justify-center h-full p-6 ${className}`}>
        <div className="bg-[#ef444420] border border-[#ef4444] rounded-lg p-4 max-w-sm">
          <p className="text-[12px] text-[#ef4444] font-semibold mb-1">
            Expo Dev Server Failed
          </p>
          <p className="text-[11px] text-[#ef9a9a]">
            Could not start local Expo server. Falling back to Expo Snack.
          </p>
        </div>
      </div>
    );
  }

  return (
    <div className={`flex items-center justify-center h-full text-[#5b6577] text-[12px] ${className}`}>
      Preview will appear here
    </div>
  );
}
