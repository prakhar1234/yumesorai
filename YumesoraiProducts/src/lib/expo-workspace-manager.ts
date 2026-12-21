import { promises as fs } from 'fs';
import path from 'path';
import { execSync } from 'child_process';

export interface FileEntry {
  path: string;
  content: string;
}

export interface AppConfig {
  appName: string;
  appSlug: string;
  primaryColor?: string;
  framework?: string;
}

const ROOT = path.resolve(process.cwd(), '.expo-workspace-template');
const WORKSPACES = path.resolve(process.cwd(), '.expo-workspaces');

/** Ensure the template has node_modules installed (one-time). */
export async function ensureTemplate(): Promise<void> {
  const modulesDir = path.join(ROOT, 'node_modules');
  try {
    await fs.access(modulesDir);
  } catch {
    execSync('npm install --legacy-peer-deps', {
      cwd: ROOT,
      stdio: 'pipe',
      timeout: 120_000,
    });
  }
}

/**
 * Create or update a workspace for a project.
 * If the workspace already exists, only writes source files and updates config
 * (preserves node_modules symlink, babel config, and webpack cache).
 */
export async function createWorkspace(
  projectId: string,
  files: FileEntry[],
  config: AppConfig,
): Promise<{ wsDir: string; reused: boolean }> {
  const wsDir = path.join(WORKSPACES, projectId);
  const wsModules = path.join(wsDir, 'node_modules');

  let reused = false;
  try {
    await fs.access(wsModules);
    // Workspace exists with node_modules — reuse it
    reused = true;
  } catch {
    // Fresh workspace needed
    await fs.rm(wsDir, { recursive: true, force: true });
    await fs.mkdir(wsDir, { recursive: true });

    // Symlink node_modules from template
    const templateModules = path.join(ROOT, 'node_modules');
    await fs.symlink(templateModules, wsModules, 'junction');

    // Copy babel.config.js from template
    await fs.copyFile(
      path.join(ROOT, 'babel.config.js'),
      path.join(wsDir, 'babel.config.js'),
    );

    // Copy package.json from template
    await fs.copyFile(
      path.join(ROOT, 'package.json'),
      path.join(wsDir, 'package.json'),
    );
  }

  // Always write project-specific app.json (config may have changed)
  const appJson = {
    expo: {
      name: config.appName || 'RAD Preview',
      slug: config.appSlug || 'rad-preview',
      version: '1.0.0',
      sdkVersion: '51.0.0',
      platforms: ['web'],
      web: {
        bundler: 'webpack',
      },
    },
  };
  await fs.writeFile(
    path.join(wsDir, 'app.json'),
    JSON.stringify(appJson, null, 2),
  );

  // Write all generated source files
  await writeFiles(wsDir, files);

  return { wsDir, reused };
}

/** Write/update files in an existing workspace directory. */
export async function updateWorkspaceFiles(
  projectId: string,
  files: FileEntry[],
): Promise<void> {
  const wsDir = path.join(WORKSPACES, projectId);
  await writeFiles(wsDir, files);
}

/** Remove a project workspace. */
export async function cleanupWorkspace(projectId: string): Promise<void> {
  const wsDir = path.join(WORKSPACES, projectId);
  await fs.rm(wsDir, { recursive: true, force: true });
}

/** Get the workspace directory path for a project. */
export function getWorkspacePath(projectId: string): string {
  return path.join(WORKSPACES, projectId);
}

/** Get the path to the expo binary inside the template. */
export function getExpoBin(): string {
  return path.join(ROOT, 'node_modules', '.bin', 'expo');
}

// ── Internal ──

async function writeFiles(wsDir: string, files: FileEntry[]): Promise<void> {
  for (const file of files) {
    const filePath = path.join(wsDir, file.path);
    await fs.mkdir(path.dirname(filePath), { recursive: true });
    await fs.writeFile(filePath, file.content);
  }
}
