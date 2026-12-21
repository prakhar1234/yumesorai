import type { Node, Edge } from '@xyflow/react';
import type { Screen, ScreenElement } from '../PhonePreview';

/** Returns true for element types that can navigate (source handles in the flow). */
export function isInteractiveType(type: ScreenElement['type'], variant?: string): boolean {
  if (type === 'button') return true;
  if (type === 'list-item') return true;
  if (type === 'card' && variant !== 'toggle') return true;
  return false;
}

export interface InteractiveElement {
  type: ScreenElement['type'];
  text?: string;
  variant?: string;
  elementIndex: number;
  navigateTo?: string;
  /** For bottom-nav, each tab is a sub-element with its own handle. */
  navItems?: { label: string; itemIndex: number; navigateTo?: string }[];
}

export interface ScreenNodeData {
  label: string;
  screenId: string;
  interactiveElements: InteractiveElement[];
  [key: string]: unknown;
}

/** Converts Screen[] into React Flow Node[] with type "screenNode". */
export function deriveNodes(screens: Screen[]): Node<ScreenNodeData>[] {
  return screens.map((screen, i) => {
    const interactiveElements: InteractiveElement[] = [];

    screen.elements.forEach((el, elIdx) => {
      if (el.type === 'bottom-nav') {
        interactiveElements.push({
          type: el.type,
          text: 'Navigation',
          elementIndex: elIdx,
          navItems: el.items?.map((item, itemIdx) => ({
            label: item.label,
            itemIndex: itemIdx,
            navigateTo: item.navigateTo,
          })) ?? [],
        });
      } else if (isInteractiveType(el.type, el.variant)) {
        interactiveElements.push({
          type: el.type,
          text: el.text,
          variant: el.variant,
          elementIndex: elIdx,
          navigateTo: el.navigateTo,
        });
      }
    });

    return {
      id: screen.id,
      type: 'screenNode',
      position: { x: i * 300, y: 0 },
      data: {
        label: screen.label,
        screenId: screen.id,
        interactiveElements,
      },
    };
  });
}

/** Scans all elements for navigateTo values and creates React Flow Edge[]. */
export function deriveEdges(screens: Screen[]): Edge[] {
  const edges: Edge[] = [];
  const screenIds = new Set(screens.map(s => s.id));

  for (const screen of screens) {
    screen.elements.forEach((el, elIdx) => {
      if (el.type === 'bottom-nav' && el.items) {
        el.items.forEach((item, itemIdx) => {
          if (item.navigateTo && screenIds.has(item.navigateTo)) {
            const sourceHandle = `${screen.id}:${elIdx}:nav:${itemIdx}`;
            const targetHandle = `screen-${item.navigateTo}`;
            edges.push({
              id: `e-${sourceHandle}-${item.navigateTo}`,
              source: screen.id,
              target: item.navigateTo,
              sourceHandle,
              targetHandle,
              animated: true,
              style: { stroke: '#45c4b0', strokeWidth: 1.5 },
            });
          }
        });
      } else if (el.navigateTo && screenIds.has(el.navigateTo)) {
        const sourceHandle = `${screen.id}:${elIdx}`;
        const targetHandle = `screen-${el.navigateTo}`;
        edges.push({
          id: `e-${sourceHandle}-${el.navigateTo}`,
          source: screen.id,
          target: el.navigateTo,
          sourceHandle,
          targetHandle,
          animated: true,
          style: { stroke: '#45c4b0', strokeWidth: 1.5 },
        });
      }
    });
  }

  return edges;
}

const NODE_WIDTH = 260;
const NODE_BASE_HEIGHT = 60;
const ROW_HEIGHT = 28;

/** Runs dagre auto-layout and returns nodes with computed positions. */
export async function getLayoutedElements(
  nodes: Node<ScreenNodeData>[],
  edges: Edge[],
): Promise<Node<ScreenNodeData>[]> {
  const dagre = (await import('dagre')).default;
  const g = new dagre.graphlib.Graph();
  g.setDefaultEdgeLabel(() => ({}));
  g.setGraph({ rankdir: 'LR', ranksep: 200, nodesep: 80 });

  for (const node of nodes) {
    const rowCount = node.data.interactiveElements.reduce((sum, el) => {
      return sum + (el.navItems ? el.navItems.length : 1);
    }, 0);
    const height = NODE_BASE_HEIGHT + rowCount * ROW_HEIGHT;
    g.setNode(node.id, { width: NODE_WIDTH, height });
  }

  for (const edge of edges) {
    g.setEdge(edge.source, edge.target);
  }

  dagre.layout(g);

  return nodes.map(node => {
    const pos = g.node(node.id);
    return {
      ...node,
      position: {
        x: pos.x - NODE_WIDTH / 2,
        y: pos.y - pos.height / 2,
      },
    };
  });
}
