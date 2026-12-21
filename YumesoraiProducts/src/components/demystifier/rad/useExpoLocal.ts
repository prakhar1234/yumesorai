import { useState, useCallback, useRef, useEffect } from 'react';

interface FileEntry {
  path: string;
  content: string;
}

interface AppConfig {
  appName: string;
  appSlug: string;
  primaryColor?: string;
  framework?: string;
}

export interface UseExpoLocalReturn {
  status: 'idle' | 'starting' | 'ready' | 'error';
  port: number | null;
  url: string | null;
  start: (files: FileEntry[], config: AppConfig) => Promise<void>;
  updateFiles: (files: FileEntry[]) => Promise<void>;
  stop: () => Promise<void>;
}

async function postExpoLocal(body: Record<string, unknown>): Promise<Record<string, unknown> | null> {
  const response = await fetch('/api/demystifier/rad/expo-local', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  });
  if (!response.ok) return null;
  return response.json();
}

function delay(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

export function useExpoLocal(projectId: string): UseExpoLocalReturn {
  const [status, setStatus] = useState<'idle' | 'starting' | 'ready' | 'error'>('idle');
  const [port, setPort] = useState<number | null>(null);
  const [url, setUrl] = useState<string | null>(null);
  const mountedRef = useRef(true);
  const abortRef = useRef(false);

  useEffect(() => {
    mountedRef.current = true;

    // On mount, check if the server is already running from a previous session.
    // This makes re-entering the dashboard near-instant.
    async function checkExisting() {
      const data = await postExpoLocal({ action: 'status', projectId });
      if (!mountedRef.current) return;
      if (data && data.status === 'ready' && typeof data.port === 'number') {
        setStatus('ready');
        setPort(data.port);
        setUrl(data.url as string);
      }
    }
    checkExisting();

    return () => {
      mountedRef.current = false;
    };
  }, [projectId]);

  const start = useCallback(async (files: FileEntry[], config: AppConfig) => {
    // Abort any in-flight start
    abortRef.current = true;
    await delay(0);
    abortRef.current = false;

    setStatus('starting');
    setPort(null);
    setUrl(null);

    // Retry the start call up to 3 times (handles transient 404s during HMR recompilation)
    let data: Record<string, unknown> | null = null;
    for (let attempt = 0; attempt < 3; attempt++) {
      if (abortRef.current || !mountedRef.current) return;

      data = await postExpoLocal({ action: 'start', projectId, files, config });
      if (data) break;

      // Wait before retrying — route may be recompiling
      await delay(2000);
    }

    if (!mountedRef.current || abortRef.current) return;

    if (!data) {
      setStatus('error');
      return;
    }

    if (data.status === 'ready') {
      setStatus('ready');
      setPort(data.port as number);
      setUrl(data.url as string);
      return;
    }

    if (data.status === 'error' || data.fallback === 'snack') {
      setStatus('error');
      return;
    }

    // Server is starting — poll until ready
    for (let attempt = 0; attempt < 45; attempt++) {
      await delay(2000);
      if (!mountedRef.current || abortRef.current) return;

      const statusData = await postExpoLocal({ action: 'status', projectId });
      if (!statusData) continue;

      if (statusData.status === 'ready') {
        if (!mountedRef.current) return;
        setStatus('ready');
        setPort(statusData.port as number);
        setUrl(statusData.url as string);
        return;
      }

      if (statusData.status === 'stopped') {
        if (mountedRef.current) setStatus('error');
        return;
      }
    }

    // Timed out
    if (mountedRef.current) setStatus('error');
  }, [projectId]);

  const updateFiles = useCallback(async (files: FileEntry[]) => {
    await postExpoLocal({ action: 'update', projectId, files });
  }, [projectId]);

  const stop = useCallback(async () => {
    abortRef.current = true;
    await postExpoLocal({ action: 'stop', projectId });
    if (mountedRef.current) {
      setStatus('idle');
      setPort(null);
      setUrl(null);
    }
  }, [projectId]);

  return { status, port, url, start, updateFiles, stop };
}
