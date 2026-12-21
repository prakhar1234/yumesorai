import React, { memo } from 'react';
import { Handle, Position } from '@xyflow/react';
import type { NodeProps } from '@xyflow/react';
import type { ScreenNodeData } from './flow-utils';

const TYPE_BADGES: Record<string, string> = {
  button: 'btn',
  card: 'card',
  'list-item': 'list',
  'bottom-nav': 'nav',
};

function ScreenNodeComponent({ data, selected }: NodeProps) {
  const nodeData = data as unknown as ScreenNodeData;
  const { label, screenId, interactiveElements } = nodeData;

  return (
    <div
      className="rounded-lg border overflow-hidden min-w-[240px]"
      style={{
        backgroundColor: '#111823',
        borderColor: selected ? '#45c4b0' : '#232c3c',
        boxShadow: selected ? '0 0 0 1px #45c4b0' : 'none',
      }}
    >
      {/* Target handle — top center */}
      <Handle
        type="target"
        position={Position.Top}
        id={`screen-${screenId}`}
        style={{
          width: 10,
          height: 10,
          background: '#232c3c',
          border: '2px solid #45c4b0',
          top: -5,
        }}
      />

      {/* Header */}
      <div
        className="px-3 py-2 border-b"
        style={{ borderColor: '#232c3c' }}
      >
        <span className="text-[11px] font-semibold text-[#e6edf7]">
          {label}
        </span>
      </div>

      {/* Interactive elements */}
      {interactiveElements.length > 0 ? (
        <div className="py-1">
          {interactiveElements.map((el) => {
            if (el.navItems && el.navItems.length > 0) {
              return el.navItems.map((navItem) => {
                const handleId = `${screenId}:${el.elementIndex}:nav:${navItem.itemIndex}`;
                return (
                  <div
                    key={handleId}
                    className="flex items-center gap-2 px-3 py-1 relative"
                  >
                    <span
                      className="text-[9px] font-medium px-1.5 py-0.5 rounded"
                      style={{
                        backgroundColor: '#45c4b0' + '15',
                        color: '#45c4b0',
                      }}
                    >
                      nav
                    </span>
                    <span className="text-[10px] text-[#9fb0c6] truncate flex-1">
                      {navItem.label}
                    </span>
                    {navItem.navigateTo && (
                      <span className="text-[8px] text-[#45c4b0]">linked</span>
                    )}
                    <Handle
                      type="source"
                      position={Position.Right}
                      id={handleId}
                      style={{
                        width: 8,
                        height: 8,
                        background: navItem.navigateTo ? '#45c4b0' : '#232c3c',
                        border: '2px solid #45c4b0',
                        right: -4,
                      }}
                    />
                  </div>
                );
              });
            }

            const handleId = `${screenId}:${el.elementIndex}`;
            const badge = TYPE_BADGES[el.type] || el.type;

            return (
              <div
                key={handleId}
                className="flex items-center gap-2 px-3 py-1 relative"
              >
                <span
                  className="text-[9px] font-medium px-1.5 py-0.5 rounded"
                  style={{
                    backgroundColor: '#45c4b0' + '15',
                    color: '#45c4b0',
                  }}
                >
                  {badge}
                </span>
                <span className="text-[10px] text-[#9fb0c6] truncate flex-1">
                  {el.text || '(no label)'}
                </span>
                {el.navigateTo && (
                  <span className="text-[8px] text-[#45c4b0]">linked</span>
                )}
                <Handle
                  type="source"
                  position={Position.Right}
                  id={handleId}
                  style={{
                    width: 8,
                    height: 8,
                    background: el.navigateTo ? '#45c4b0' : '#232c3c',
                    border: '2px solid #45c4b0',
                    right: -4,
                  }}
                />
              </div>
            );
          })}
        </div>
      ) : (
        <div className="px-3 py-2">
          <span className="text-[9px] text-[#5b6577] italic">
            No interactive elements
          </span>
        </div>
      )}
    </div>
  );
}

export const ScreenNode = memo(ScreenNodeComponent);
