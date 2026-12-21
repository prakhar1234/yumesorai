'use client';

import type { Screen, ScreenElement } from './PhonePreview';

interface ElementPropertiesProps {
  screen: Screen;
  allScreens: Screen[];
  selectedIndex: number | null;
  onUpdate: (index: number, updated: ScreenElement) => void;
  onDelete: (index: number) => void;
  onMove: (index: number, direction: 'up' | 'down') => void;
}

function FieldLabel({ children }: { children: React.ReactNode }) {
  return (
    <label className="block text-[10px] font-medium text-[#7a869a] uppercase tracking-wider mb-1.5">
      {children}
    </label>
  );
}

function TextInput({ value, onChange, placeholder }: { value: string; onChange: (v: string) => void; placeholder?: string }) {
  return (
    <input
      type="text"
      value={value}
      onChange={e => onChange(e.target.value)}
      placeholder={placeholder}
      className="w-full px-3 py-2 rounded-md bg-[#111823] border border-[#232c3c] text-[12px] text-[#dbe4f0] outline-none focus:border-[#45c4b0]/40"
      style={{ fontFamily: "'IBM Plex Mono', monospace" }}
    />
  );
}

function SelectInput({ value, onChange, options }: { value: string; onChange: (v: string) => void; options: { value: string; label: string }[] }) {
  return (
    <select
      value={value}
      onChange={e => onChange(e.target.value)}
      className="w-full px-3 py-2 rounded-md bg-[#111823] border border-[#232c3c] text-[12px] text-[#dbe4f0] outline-none focus:border-[#45c4b0]/40 appearance-none cursor-pointer"
      style={{ fontFamily: "'IBM Plex Mono', monospace" }}
    >
      {options.map(o => (
        <option key={o.value} value={o.value}>{o.label}</option>
      ))}
    </select>
  );
}

function BottomNavEditor({ items, onChange, allScreens, currentScreenId }: {
  items: { icon: string; label: string; active?: boolean; navigateTo?: string }[];
  onChange: (items: { icon: string; label: string; active?: boolean; navigateTo?: string }[]) => void;
  allScreens?: Screen[];
  currentScreenId?: string;
}) {
  const updateItem = (idx: number, field: string, value: string | boolean) => {
    const updated = items.map((item, i) =>
      i === idx ? { ...item, [field]: value } : field === 'active' && value ? { ...item, active: false } : item
    );
    onChange(updated);
  };

  const addItem = () => {
    if (items.length < 5) {
      onChange([...items, { icon: '\u25CB', label: 'Tab' }]);
    }
  };

  const removeItem = (idx: number) => {
    if (items.length > 1) {
      onChange(items.filter((_, i) => i !== idx));
    }
  };

  return (
    <div className="space-y-2">
      {items.map((item, i) => (
        <div key={i} className="p-2 rounded bg-[#111823] border border-[#1e2736] space-y-1.5">
          <div className="flex items-center justify-between">
            <span className="text-[9px] text-[#5b6577]">Tab {i + 1}</span>
            <div className="flex items-center gap-2">
              <label className="flex items-center gap-1 cursor-pointer">
                <input
                  type="checkbox"
                  checked={!!item.active}
                  onChange={e => updateItem(i, 'active', e.target.checked)}
                  className="w-3 h-3 rounded border-[#232c3c] bg-[#111823] accent-[#45c4b0]"
                />
                <span className="text-[9px] text-[#5b6577]">Active</span>
              </label>
              {items.length > 1 && (
                <button onClick={() => removeItem(i)} className="text-[10px] text-[#5b6577] hover:text-red-400">{'\u2715'}</button>
              )}
            </div>
          </div>
          <div className="flex gap-2">
            <input
              value={item.icon}
              onChange={e => updateItem(i, 'icon', e.target.value)}
              className="w-10 px-1.5 py-1 text-center rounded bg-[#0c1018] border border-[#1e2736] text-[12px] text-[#dbe4f0] outline-none"
              title="Icon character"
            />
            <input
              value={item.label}
              onChange={e => updateItem(i, 'label', e.target.value)}
              className="flex-1 px-2 py-1 rounded bg-[#0c1018] border border-[#1e2736] text-[11px] text-[#dbe4f0] outline-none"
              placeholder="Label"
            />
          </div>
          {allScreens && allScreens.length > 0 && (
            <div>
              <span className="text-[9px] text-[#5b6577]">Navigate To</span>
              <SelectInput
                value={item.navigateTo || ''}
                onChange={v => updateItem(i, 'navigateTo', v)}
                options={[
                  { value: '', label: 'None' },
                  ...allScreens
                    .filter(s => s.id !== currentScreenId)
                    .map(s => ({ value: s.id, label: s.label })),
                ]}
              />
            </div>
          )}
        </div>
      ))}
      {items.length < 5 && (
        <button onClick={addItem} className="w-full py-1.5 text-[10px] text-[#45c4b0] border border-dashed border-[#45c4b0]/20 rounded hover:bg-[#45c4b0]/5 transition-colors">
          + Add Tab
        </button>
      )}
    </div>
  );
}

function ElementEditor({ element, index, total, onUpdate, onDelete, onMove, allScreens, currentScreenId }: {
  element: ScreenElement;
  index: number;
  total: number;
  onUpdate: (updated: ScreenElement) => void;
  onDelete: () => void;
  onMove: (dir: 'up' | 'down') => void;
  allScreens?: Screen[];
  currentScreenId?: string;
}) {
  const update = (patch: Partial<ScreenElement>) => onUpdate({ ...element, ...patch });

  return (
    <div className="space-y-4">
      {/* Type + actions bar */}
      <div className="flex items-center justify-between">
        <div className="px-2 py-1 rounded bg-[#45c4b0]/10 border border-[#45c4b0]/20">
          <span className="text-[10px] font-semibold text-[#45c4b0]" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
            {element.type}
          </span>
        </div>
        <div className="flex items-center gap-1">
          <button
            onClick={() => onMove('up')}
            disabled={index === 0}
            className="w-6 h-6 rounded flex items-center justify-center text-[12px] text-[#7a869a] hover:bg-white/[0.06] disabled:opacity-30 disabled:cursor-not-allowed"
            title="Move up"
          >
            {'\u2191'}
          </button>
          <button
            onClick={() => onMove('down')}
            disabled={index === total - 1}
            className="w-6 h-6 rounded flex items-center justify-center text-[12px] text-[#7a869a] hover:bg-white/[0.06] disabled:opacity-30 disabled:cursor-not-allowed"
            title="Move down"
          >
            {'\u2193'}
          </button>
          <button
            onClick={onDelete}
            className="w-6 h-6 rounded flex items-center justify-center text-[12px] text-[#7a869a] hover:bg-red-500/10 hover:text-red-400"
            title="Delete element"
          >
            {'\u2715'}
          </button>
        </div>
      </div>

      {/* Type-specific fields */}
      {element.type === 'header' && (
        <>
          <div><FieldLabel>Text</FieldLabel><TextInput value={element.text || ''} onChange={v => update({ text: v })} /></div>
          <div><FieldLabel>Icon</FieldLabel><TextInput value={element.icon || ''} onChange={v => update({ icon: v })} placeholder="e.g. = or \u2190" /></div>
        </>
      )}

      {element.type === 'search' && (
        <div><FieldLabel>Placeholder</FieldLabel><TextInput value={element.text || ''} onChange={v => update({ text: v })} /></div>
      )}

      {element.type === 'card' && (
        <>
          <div><FieldLabel>Title</FieldLabel><TextInput value={element.text || ''} onChange={v => update({ text: v })} /></div>
          <div><FieldLabel>Subtitle</FieldLabel><TextInput value={element.subtext || ''} onChange={v => update({ subtext: v })} /></div>
          <div>
            <FieldLabel>Variant</FieldLabel>
            <SelectInput value={element.variant || ''} onChange={v => update({ variant: v })} options={[
              { value: '', label: 'Default' },
              { value: 'accent', label: 'Accent' },
              { value: 'avatar', label: 'Avatar' },
              { value: 'toggle', label: 'Toggle' },
            ]} />
          </div>
          <div><FieldLabel>Badge</FieldLabel><TextInput value={element.badge || ''} onChange={v => update({ badge: v })} placeholder="e.g. +12%" /></div>
        </>
      )}

      {element.type === 'list-item' && (
        <>
          <div><FieldLabel>Text</FieldLabel><TextInput value={element.text || ''} onChange={v => update({ text: v })} /></div>
          <div><FieldLabel>Subtitle</FieldLabel><TextInput value={element.subtext || ''} onChange={v => update({ subtext: v })} /></div>
          <div><FieldLabel>Icon</FieldLabel><TextInput value={element.icon || ''} onChange={v => update({ icon: v })} placeholder="e.g. \u2699 or \u2605" /></div>
          <div><FieldLabel>Badge</FieldLabel><TextInput value={element.badge || ''} onChange={v => update({ badge: v })} placeholder="e.g. 3 or \u2713" /></div>
        </>
      )}

      {element.type === 'button' && (
        <>
          <div><FieldLabel>Label</FieldLabel><TextInput value={element.text || ''} onChange={v => update({ text: v })} /></div>
          <div>
            <FieldLabel>Variant</FieldLabel>
            <SelectInput value={element.variant || 'primary'} onChange={v => update({ variant: v })} options={[
              { value: 'primary', label: 'Primary' },
              { value: 'secondary', label: 'Secondary' },
            ]} />
          </div>
        </>
      )}

      {element.type === 'text' && (
        <>
          <div><FieldLabel>Text</FieldLabel><TextInput value={element.text || ''} onChange={v => update({ text: v })} /></div>
          <div>
            <FieldLabel>Variant</FieldLabel>
            <SelectInput value={element.variant || 'body'} onChange={v => update({ variant: v })} options={[
              { value: 'title', label: 'Title' },
              { value: 'body', label: 'Body' },
              { value: 'label', label: 'Label' },
            ]} />
          </div>
        </>
      )}

      {element.type === 'input' && (
        <>
          <div><FieldLabel>Placeholder</FieldLabel><TextInput value={element.text || ''} onChange={v => update({ text: v })} /></div>
          <div>
            <FieldLabel>Variant</FieldLabel>
            <SelectInput value={element.variant || ''} onChange={v => update({ variant: v })} options={[
              { value: '', label: 'Single line' },
              { value: 'textarea', label: 'Multi-line' },
            ]} />
          </div>
        </>
      )}

      {element.type === 'image-placeholder' && (
        <div><FieldLabel>Label</FieldLabel><TextInput value={element.text || ''} onChange={v => update({ text: v })} /></div>
      )}

      {element.type === 'bottom-nav' && (
        <div>
          <FieldLabel>Tabs</FieldLabel>
          <BottomNavEditor
            items={element.items || []}
            onChange={items => update({ items })}
            allScreens={allScreens}
            currentScreenId={currentScreenId}
          />
        </div>
      )}

      {/* Navigate To — shown for interactive element types */}
      {allScreens && (
        element.type === 'button' ||
        element.type === 'list-item' ||
        (element.type === 'card' && element.variant !== 'toggle')
      ) && (
        <div>
          <FieldLabel>Navigate To</FieldLabel>
          <SelectInput
            value={element.navigateTo || ''}
            onChange={v => update({ navigateTo: v || undefined })}
            options={[
              { value: '', label: 'None' },
              ...allScreens
                .filter(s => s.id !== currentScreenId)
                .map(s => ({ value: s.id, label: s.label })),
            ]}
          />
        </div>
      )}

      {/* status-bar and divider have no editable properties */}
      {(element.type === 'status-bar' || element.type === 'divider') && (
        <div className="text-[10px] text-[#5b6577] italic">No editable properties</div>
      )}
    </div>
  );
}

export function ElementProperties({ screen, allScreens, selectedIndex, onUpdate, onDelete, onMove }: ElementPropertiesProps) {
  const selectedElement = selectedIndex !== null ? screen.elements[selectedIndex] : null;

  return (
    <div className="w-64 border-l border-[#1e2736] bg-[#0c1018] flex flex-col">
      <div className="px-4 py-3 border-b border-[#1e2736]">
        <span className="text-[11px] font-semibold text-[#7a869a] uppercase tracking-wider" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
          {selectedElement ? 'Properties' : 'Screen Info'}
        </span>
      </div>
      <div className="flex-1 overflow-y-auto p-4 space-y-4">
        {selectedElement && selectedIndex !== null ? (
          <ElementEditor
            element={selectedElement}
            index={selectedIndex}
            total={screen.elements.length}
            onUpdate={updated => onUpdate(selectedIndex, updated)}
            onDelete={() => onDelete(selectedIndex)}
            onMove={dir => onMove(selectedIndex, dir)}
            allScreens={allScreens}
            currentScreenId={screen.id}
          />
        ) : (
          <>
            <div>
              <FieldLabel>Screen Name</FieldLabel>
              <div className="px-3 py-2 rounded-md bg-[#111823] border border-[#232c3c] text-[12px] text-[#dbe4f0]" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
                {screen.label}
              </div>
            </div>
            <div>
              <FieldLabel>Elements</FieldLabel>
              <div className="px-3 py-2 rounded-md bg-[#111823] border border-[#232c3c] text-[12px] text-[#dbe4f0]" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>
                {screen.elements.length} components
              </div>
            </div>
            <div>
              <FieldLabel>Component Breakdown</FieldLabel>
              <div className="space-y-1">
                {Object.entries(
                  screen.elements.reduce<Record<string, number>>((acc, el) => {
                    acc[el.type] = (acc[el.type] || 0) + 1;
                    return acc;
                  }, {})
                ).map(([type, count]) => (
                  <div key={type} className="flex items-center justify-between px-3 py-1.5 rounded bg-[#111823] border border-[#1e2736]">
                    <span className="text-[10px] text-[#9fb0c6]" style={{ fontFamily: "'IBM Plex Mono', monospace" }}>{type}</span>
                    <span className="text-[10px] text-[#5b6577]">{count}</span>
                  </div>
                ))}
              </div>
            </div>
          </>
        )}
      </div>
    </div>
  );
}
