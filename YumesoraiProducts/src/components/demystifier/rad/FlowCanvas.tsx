'use client';

import React, { useCallback, useEffect, useMemo, useRef } from 'react';
import {
  ReactFlow,
  Background,
  Controls,
  MiniMap,
  useNodesState,
  useEdgesState,
  type Connection,
  type Edge,
  type NodeTypes,
  type Node,
} from '@xyflow/react';
import '@xyflow/react/dist/style.css';

import type { Screen, ScreenElement } from './PhonePreview';
import { ScreenNode } from './flow/ScreenNode';
import {
  deriveNodes,
  deriveEdges,
  getLayoutedElements,
  type ScreenNodeData,
} from './flow/flow-utils';

const nodeTypes: NodeTypes = {
  screenNode: ScreenNode as unknown as NodeTypes[string],
};

interface FlowCanvasProps {
  screens: Screen[];
  onUpdateElement: (screenId: string, elementIndex: number, updated: ScreenElement) => void;
  onSelectScreen?: (screenId: string) => void;
}

export function FlowCanvas({ screens, onUpdateElement, onSelectScreen }: FlowCanvasProps) {
  const [nodes, setNodes, onNodesChange] = useNodesState<Node<ScreenNodeData>>([]);
  const [edges, setEdges, onEdgesChange] = useEdgesState<Edge>([]);
  const positionMapRef = useRef<Map<string, { x: number; y: number }>>(new Map());
  const initializedRef = useRef(false);

  // Derive nodes/edges from screens
  const { derivedNodes, derivedEdges } = useMemo(() => ({
    derivedNodes: deriveNodes(screens),
    derivedEdges: deriveEdges(screens),
  }), [screens]);

  // Apply layout on first mount or when re-layout is requested
  const applyLayout = useCallback(async () => {
    const layouted = await getLayoutedElements(derivedNodes, derivedEdges);
    setNodes(layouted);
    setEdges(derivedEdges);
    // Store positions
    positionMapRef.current.clear();
    for (const node of layouted) {
      positionMapRef.current.set(node.id, node.position);
    }
  }, [derivedNodes, derivedEdges, setNodes, setEdges]);

  // On screen changes, merge with existing positions
  useEffect(() => {
    if (!initializedRef.current) {
      applyLayout();
      initializedRef.current = true;
      return;
    }

    // Merge: reuse existing positions for known nodes, layout new ones
    const merged = derivedNodes.map(node => {
      const existingPos = positionMapRef.current.get(node.id);
      if (existingPos) {
        return { ...node, position: existingPos };
      }
      return node;
    });

    // Check if there are new nodes that need positioning
    const hasNewNodes = derivedNodes.some(n => !positionMapRef.current.has(n.id));
    if (hasNewNodes) {
      (async () => {
        const layouted = await getLayoutedElements(merged, derivedEdges);
        // Only take positions from new nodes
        const finalNodes = layouted.map(node => {
          const existingPos = positionMapRef.current.get(node.id);
          if (existingPos) {
            return { ...node, position: existingPos };
          }
          positionMapRef.current.set(node.id, node.position);
          return node;
        });
        setNodes(finalNodes);
      })();
    } else {
      setNodes(merged);
    }
    setEdges(derivedEdges);
  }, [derivedNodes, derivedEdges, setNodes, setEdges, applyLayout]);

  // Track user-dragged positions
  const handleNodesChange: typeof onNodesChange = useCallback((changes) => {
    onNodesChange(changes);
    for (const change of changes) {
      if (change.type === 'position' && change.position && change.id) {
        positionMapRef.current.set(change.id, change.position);
      }
    }
  }, [onNodesChange]);

  // onConnect — create navigateTo link
  const handleConnect = useCallback((connection: Connection) => {
    if (!connection.source || !connection.sourceHandle || !connection.target) return;

    const parts = connection.sourceHandle.split(':');
    const screenId = parts[0];
    const elementIndex = parseInt(parts[1], 10);
    const screen = screens.find(s => s.id === screenId);
    if (!screen) return;

    const element = screen.elements[elementIndex];
    if (!element) return;

    // Handle bottom-nav item connections
    if (parts.length === 4 && parts[2] === 'nav') {
      const itemIndex = parseInt(parts[3], 10);
      const updatedItems = element.items?.map((item, i) =>
        i === itemIndex ? { ...item, navigateTo: connection.target! } : item
      );
      onUpdateElement(screenId, elementIndex, { ...element, items: updatedItems });
    } else {
      onUpdateElement(screenId, elementIndex, { ...element, navigateTo: connection.target! });
    }
  }, [screens, onUpdateElement]);

  // onEdgesDelete — clear navigateTo
  const handleEdgesDelete = useCallback((deletedEdges: Edge[]) => {
    for (const edge of deletedEdges) {
      if (!edge.sourceHandle) continue;

      const parts = edge.sourceHandle.split(':');
      const screenId = parts[0];
      const elementIndex = parseInt(parts[1], 10);
      const screen = screens.find(s => s.id === screenId);
      if (!screen) continue;

      const element = screen.elements[elementIndex];
      if (!element) continue;

      if (parts.length === 4 && parts[2] === 'nav') {
        const itemIndex = parseInt(parts[3], 10);
        const updatedItems = element.items?.map((item, i) =>
          i === itemIndex ? { ...item, navigateTo: undefined } : item
        );
        onUpdateElement(screenId, elementIndex, { ...element, items: updatedItems });
      } else {
        onUpdateElement(screenId, elementIndex, { ...element, navigateTo: undefined });
      }
    }
  }, [screens, onUpdateElement]);

  // onNodeClick — sync with sidebar
  const handleNodeClick = useCallback((_: React.MouseEvent, node: Node) => {
    onSelectScreen?.(node.id);
  }, [onSelectScreen]);

  return (
    <div className="flex-1 relative bg-[#080b10]">
      {/* Re-layout button */}
      <button
        onClick={() => applyLayout()}
        className="absolute top-4 left-4 z-10 px-3 py-1.5 rounded-md bg-[#111823] border border-[#232c3c] text-[10px] font-medium text-[#9fb0c6] hover:text-[#e6edf7] hover:border-[#45c4b0]/40 transition-colors"
      >
        Auto Layout
      </button>

      <ReactFlow
        nodes={nodes}
        edges={edges}
        onNodesChange={handleNodesChange}
        onEdgesChange={onEdgesChange}
        onConnect={handleConnect}
        onEdgesDelete={handleEdgesDelete}
        onNodeClick={handleNodeClick}
        nodeTypes={nodeTypes}
        fitView
        fitViewOptions={{ padding: 0.2 }}
        deleteKeyCode="Backspace"
        proOptions={{ hideAttribution: true }}
        style={{ backgroundColor: '#080b10' }}
      >
        <Background color="#1e2736" gap={20} size={1} />
        <Controls
          showInteractive={false}
          style={{ bottom: 16, left: 16 }}
        />
        <MiniMap
          nodeColor="#1e2736"
          maskColor="rgba(10, 14, 20, 0.8)"
          style={{
            backgroundColor: '#0c1018',
            border: '1px solid #232c3c',
          }}
        />
      </ReactFlow>
    </div>
  );
}
