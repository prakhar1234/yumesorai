import { NextRequest, NextResponse } from 'next/server';
import { spawn, execSync, ChildProcess } from 'child_process';
import {
  ensureTemplate,
  createWorkspace,
  updateWorkspaceFiles,
  cleanupWorkspace,
  getExpoBin,
} from '@/lib/expo-workspace-manager';
import type { FileEntry, AppConfig } from '@/lib/expo-workspace-manager';

interface ProcessInfo {
  process: ChildProcess;
  projectId: string;
  port: number;
  url: string;
  logs: string[];
  ready: boolean;
}

// Expo start --web runs two servers:
//   Webpack Dev Server on WEBPACK_PORT (serves the actual web app HTML)
//   Metro/Expo server on METRO_PORT (serves native manifests, set via --port)
// The iframe must point at WEBPACK_PORT. METRO_PORT must differ to avoid collision.
const WEBPACK_PORT = 19006;
const METRO_PORT = 19008;
const MAX_LOG_LINES = 200;

// Module-level singleton — survives across requests in the same Next.js process
const activeProcesses = new Map<string, ProcessInfo>();

// Clean up child processes on server shutdown
function cleanupOnExit() {
  activeProcesses.forEach((info) => {
    try {
      info.process.kill('SIGTERM');
    } catch {
      // already dead
    }
  });
  activeProcesses.clear();
}

if (typeof process !== 'undefined') {
  // Increase listener limit to avoid MaxListenersExceeded warning during HMR reloads
  process.setMaxListeners(Math.max(process.getMaxListeners(), 20));
  process.on('SIGTERM', cleanupOnExit);
  process.on('SIGINT', cleanupOnExit);
}

function killProcess(info: ProcessInfo): Promise<void> {
  return new Promise((resolve) => {
    if (!info.process.pid || info.process.killed) {
      resolve();
      return;
    }

    const timeout = setTimeout(() => {
      try {
        info.process.kill('SIGKILL');
      } catch {
        // already dead
      }
      resolve();
    }, 5000);

    info.process.once('exit', () => {
      clearTimeout(timeout);
      resolve();
    });

    try {
      info.process.kill('SIGTERM');
    } catch {
      clearTimeout(timeout);
      resolve();
    }
  });
}

/** Kill any orphaned processes on our ports (e.g., from a previous Next.js restart). */
function killOrphansOnPorts() {
  for (const port of [WEBPACK_PORT, METRO_PORT]) {
    try {
      const pids = execSync(`lsof -ti :${port}`, { encoding: 'utf-8' }).trim();
      if (pids) {
        execSync(`kill -9 ${pids.split('\n').join(' ')}`, { stdio: 'ignore' });
      }
    } catch {
      // No process on port — expected
    }
  }
}

async function startExpoServer(
  projectId: string,
  files: FileEntry[],
  config: AppConfig,
): Promise<{ port: number; url: string }> {
  // If a server is already running for THIS project, just update files and return.
  // This makes re-entering the dashboard near-instant.
  const existing = activeProcesses.get(projectId);
  if (existing && !existing.process.killed && existing.ready) {
    await updateWorkspaceFiles(projectId, files);
    return { port: existing.port, url: existing.url };
  }

  // Kill any tracked process from a different project
  const existingIds = Array.from(activeProcesses.keys());
  for (const id of existingIds) {
    const info = activeProcesses.get(id);
    if (info) {
      await killProcess(info);
      activeProcesses.delete(id);
    }
  }

  // Kill any orphaned processes on our ports
  killOrphansOnPorts();

  // Ensure template node_modules are installed
  await ensureTemplate();

  // Create or reuse workspace with project files.
  // Reusing preserves the webpack cache → subsequent builds are near-instant.
  const { wsDir, reused } = await createWorkspace(projectId, files, config);

  const expoBin = getExpoBin();
  const url = `http://localhost:${WEBPACK_PORT}`;

  // Only clear webpack cache on fresh workspaces. Reused workspaces keep their
  // cache so the bundler starts in ~1-2s instead of ~15-30s.
  const args = ['start', '--web', '--port', String(METRO_PORT)];
  if (!reused) {
    args.push('--clear');
  }

  return new Promise((resolve, reject) => {
    const child = spawn(expoBin, args, {
      cwd: wsDir,
      env: {
        ...process.env,
        BROWSER: 'none',
        EXPO_NO_TELEMETRY: '1',
      },
      stdio: ['ignore', 'pipe', 'pipe'],
    });

    const info: ProcessInfo = {
      process: child,
      projectId,
      port: WEBPACK_PORT,
      url,
      logs: [],
      ready: false,
    };

    activeProcesses.set(projectId, info);

    const addLog = (line: string) => {
      info.logs.push(line);
      if (info.logs.length > MAX_LOG_LINES) {
        info.logs.shift();
      }
    };

    let resolved = false;
    const startTimeout = setTimeout(() => {
      if (!resolved) {
        resolved = true;
        info.ready = true;
        resolve({ port: WEBPACK_PORT, url });
      }
    }, 60_000);

    child.stdout?.on('data', (data: Buffer) => {
      const text = data.toString();
      addLog(text);

      // Detect server ready — look for webpack compilation success or Metro ready message
      if (!resolved && (
        text.includes('Waiting on') ||
        text.includes(`localhost:${METRO_PORT}`) ||
        text.includes('web compiled') ||
        text.includes('Webpack Compiled') ||
        text.includes('webpack compiled')
      )) {
        resolved = true;
        clearTimeout(startTimeout);
        info.ready = true;
        resolve({ port: WEBPACK_PORT, url });
      }
    });

    child.stderr?.on('data', (data: Buffer) => {
      addLog(data.toString());
    });

    child.on('error', (err) => {
      addLog(`Process error: ${err.message}`);
      if (!resolved) {
        resolved = true;
        clearTimeout(startTimeout);
        activeProcesses.delete(projectId);
        reject(new Error(`Expo process failed: ${err.message}`));
      }
    });

    child.on('exit', (code) => {
      addLog(`Process exited with code ${code}`);
      if (!resolved) {
        resolved = true;
        clearTimeout(startTimeout);
        activeProcesses.delete(projectId);
        reject(new Error(`Expo process exited with code ${code}`));
      } else {
        activeProcesses.delete(projectId);
      }
    });
  });
}

export async function POST(request: NextRequest) {
  // Production guard
  if (process.env.NODE_ENV === 'production') {
    return NextResponse.json(
      { error: 'Local Expo preview is development-only', fallback: 'snack' },
      { status: 403 },
    );
  }

  try {
    const body = await request.json();
    const { action, projectId, files, config } = body as {
      action: 'start' | 'update' | 'stop' | 'status';
      projectId: string;
      files?: FileEntry[];
      config?: AppConfig;
    };

    if (!projectId) {
      return NextResponse.json({ error: 'projectId is required' }, { status: 400 });
    }

    switch (action) {
      case 'start': {
        if (!files || !config) {
          return NextResponse.json(
            { error: 'files and config are required for start' },
            { status: 400 },
          );
        }

        try {
          const result = await startExpoServer(projectId, files, config);
          return NextResponse.json({
            status: 'ready',
            port: result.port,
            url: result.url,
          });
        } catch (err) {
          return NextResponse.json(
            { status: 'error', error: (err as Error).message },
            { status: 500 },
          );
        }
      }

      case 'update': {
        if (!files) {
          return NextResponse.json(
            { error: 'files are required for update' },
            { status: 400 },
          );
        }

        const existing = activeProcesses.get(projectId);
        if (!existing) {
          return NextResponse.json(
            { status: 'error', error: 'No active server for this project' },
            { status: 404 },
          );
        }

        await updateWorkspaceFiles(projectId, files);
        return NextResponse.json({ status: 'updated' });
      }

      case 'stop': {
        const proc = activeProcesses.get(projectId);
        if (proc) {
          await killProcess(proc);
          activeProcesses.delete(projectId);
        }
        // Don't clean workspace — preserve webpack cache for next start
        return NextResponse.json({ status: 'stopped' });
      }

      case 'status': {
        const info = activeProcesses.get(projectId);
        if (!info) {
          return NextResponse.json({
            status: 'stopped',
            port: null,
            url: null,
          });
        }

        return NextResponse.json({
          status: info.ready ? 'ready' : 'starting',
          port: info.port,
          url: info.url,
          logs: info.logs.slice(-20),
        });
      }

      default:
        return NextResponse.json(
          { error: `Unknown action: ${action}` },
          { status: 400 },
        );
    }
  } catch (err) {
    return NextResponse.json(
      { error: (err as Error).message },
      { status: 500 },
    );
  }
}
