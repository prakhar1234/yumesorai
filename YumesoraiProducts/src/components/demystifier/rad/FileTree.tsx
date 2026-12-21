'use client';

import { useState, useMemo } from 'react';

interface FileTreeProps {
  files: Map<string, string>;
  activeFilePath: string | null;
  dirtyFiles: Set<string>;
  onSelectFile: (path: string) => void;
}

interface TreeNode {
  name: string;
  path: string;
  isDir: boolean;
  children: TreeNode[];
}

function buildTree(paths: string[]): TreeNode[] {
  const root: TreeNode[] = [];

  for (const filePath of paths) {
    const parts = filePath.split('/');
    let current = root;

    for (let i = 0; i < parts.length; i++) {
      const name = parts[i];
      const isDir = i < parts.length - 1;
      const nodePath = parts.slice(0, i + 1).join('/');

      let existing = current.find(n => n.name === name && n.isDir === isDir);
      if (!existing) {
        existing = { name, path: nodePath, isDir, children: [] };
        current.push(existing);
      }
      current = existing.children;
    }
  }

  // Sort: directories first, then alphabetical
  function sortNodes(nodes: TreeNode[]) {
    nodes.sort((a, b) => {
      if (a.isDir !== b.isDir) return a.isDir ? -1 : 1;
      return a.name.localeCompare(b.name);
    });
    for (const node of nodes) {
      if (node.isDir) sortNodes(node.children);
    }
  }
  sortNodes(root);
  return root;
}

const FILE_ICONS: Record<string, string> = {
  ts: 'TS',
  tsx: 'TX',
  js: 'JS',
  jsx: 'JX',
  json: '{}',
  css: '#',
  html: '<>',
  md: 'MD',
  py: 'PY',
};

function getFileIcon(name: string): string {
  const ext = name.split('.').pop()?.toLowerCase() || '';
  return FILE_ICONS[ext] || '··';
}

function DirNode({
  node,
  activeFilePath,
  dirtyFiles,
  onSelectFile,
  depth,
}: {
  node: TreeNode;
  activeFilePath: string | null;
  dirtyFiles: Set<string>;
  onSelectFile: (path: string) => void;
  depth: number;
}) {
  const [expanded, setExpanded] = useState(true);

  return (
    <div>
      <button
        onClick={() => setExpanded(p => !p)}
        className="w-full flex items-center gap-1.5 px-2 py-1 text-[11px] text-[#9fb0c6] hover:text-[#e6edf7] hover:bg-[#111823] transition-colors"
        style={{ paddingLeft: `${8 + depth * 12}px` }}
      >
        <svg
          width="10"
          height="10"
          viewBox="0 0 24 24"
          fill="none"
          stroke="currentColor"
          strokeWidth="2"
          className={`shrink-0 transition-transform ${expanded ? 'rotate-90' : ''}`}
        >
          <polyline points="9 18 15 12 9 6" />
        </svg>
        <span className="truncate font-medium">{node.name}</span>
      </button>
      {expanded && (
        <div>
          {node.children.map(child =>
            child.isDir ? (
              <DirNode
                key={child.path}
                node={child}
                activeFilePath={activeFilePath}
                dirtyFiles={dirtyFiles}
                onSelectFile={onSelectFile}
                depth={depth + 1}
              />
            ) : (
              <FileNode
                key={child.path}
                node={child}
                activeFilePath={activeFilePath}
                dirtyFiles={dirtyFiles}
                onSelectFile={onSelectFile}
                depth={depth + 1}
              />
            )
          )}
        </div>
      )}
    </div>
  );
}

function FileNode({
  node,
  activeFilePath,
  dirtyFiles,
  onSelectFile,
  depth,
}: {
  node: TreeNode;
  activeFilePath: string | null;
  dirtyFiles: Set<string>;
  onSelectFile: (path: string) => void;
  depth: number;
}) {
  const isActive = activeFilePath === node.path;
  const isDirty = dirtyFiles.has(node.path);

  return (
    <button
      onClick={() => onSelectFile(node.path)}
      className={`w-full flex items-center gap-1.5 px-2 py-1 text-[11px] transition-colors ${
        isActive
          ? 'text-[#45c4b0] bg-[#45c4b015] border-l-2 border-[#45c4b0]'
          : 'text-[#9fb0c6] hover:text-[#e6edf7] hover:bg-[#111823] border-l-2 border-transparent'
      }`}
      style={{ paddingLeft: `${8 + depth * 12}px` }}
    >
      <span className="text-[9px] text-[#5b6577] font-mono shrink-0 w-[16px] text-center">
        {getFileIcon(node.name)}
      </span>
      <span className="truncate">{node.name}</span>
      {isDirty && (
        <span className="ml-auto shrink-0 w-1.5 h-1.5 rounded-full bg-[#fbbf24]" />
      )}
    </button>
  );
}

export function FileTree({ files, activeFilePath, dirtyFiles, onSelectFile }: FileTreeProps) {
  const tree = useMemo(() => buildTree(Array.from(files.keys())), [files]);

  return (
    <div className="flex flex-col h-full bg-[#080c12] overflow-y-auto">
      <div className="px-3 py-2 border-b border-[#1e2736] shrink-0">
        <span className="text-[9px] text-[#5b6577] uppercase tracking-wider font-semibold">
          Files
        </span>
      </div>
      <div className="flex-1 py-1">
        {tree.map(node =>
          node.isDir ? (
            <DirNode
              key={node.path}
              node={node}
              activeFilePath={activeFilePath}
              dirtyFiles={dirtyFiles}
              onSelectFile={onSelectFile}
              depth={0}
            />
          ) : (
            <FileNode
              key={node.path}
              node={node}
              activeFilePath={activeFilePath}
              dirtyFiles={dirtyFiles}
              onSelectFile={onSelectFile}
              depth={0}
            />
          )
        )}
      </div>
    </div>
  );
}
