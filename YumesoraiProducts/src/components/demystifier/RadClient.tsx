'use client';

import { useState, useCallback, useEffect, useRef, useMemo } from 'react';
import { useRouter } from 'next/navigation';
import dynamic from 'next/dynamic';
import { TopBar } from './TopBar';
import { useTestingMode } from './TestingModeContext';
import { ScreenList } from './rad/ScreenList';
import { ElementPalette } from './rad/ElementPalette';
import { VISUAL_THEMES } from './rad/themes';
import { LAYOUT_PATTERNS } from './rad/layout-patterns';
import { FRAMEWORKS } from './rad/frameworks';
import type { Screen, ScreenElement, AppConfig } from './rad/PhonePreview';

/* ── Lazy-loaded heavy components ── */

const lazySpinner = <div className="flex-1 flex items-center justify-center bg-[#080b10]"><div className="w-6 h-6 border-2 border-[#45c4b0] border-t-transparent rounded-full animate-spin" /></div>;

const PhonePreview = dynamic(
  () => import('./rad/PhonePreview').then(mod => mod.PhonePreview),
  { ssr: false, loading: () => lazySpinner }
);

const FlowCanvas = dynamic(
  () => import('./rad/FlowCanvas').then(mod => mod.FlowCanvas),
  { ssr: false, loading: () => lazySpinner }
);

const ElementProperties = dynamic(
  () => import('./rad/ElementProperties').then(mod => mod.ElementProperties),
  { ssr: false, loading: () => <div className="w-72 bg-[#0c1018] border-l border-[#1e2736]" /> }
);

const AppConfigPanel = dynamic(
  () => import('./rad/AppConfigPanel').then(mod => mod.AppConfigPanel),
  { ssr: false }
);

const QRPreviewModal = dynamic(
  () => import('./rad/QRPreviewModal').then(mod => mod.QRPreviewModal),
  { ssr: false }
);

const SnackEmbed = dynamic(
  () => import('./rad/SnackEmbed').then(mod => mod.SnackEmbed),
  { ssr: false }
);

const StackBlitzEmbed = dynamic(
  () => import('./rad/StackBlitzEmbed').then(mod => mod.StackBlitzEmbed),
  { ssr: false }
);

/* ── default screens ── */

export const DEFAULT_SCREENS: Screen[] = [
  {
    id: 'home',
    label: 'Home',
    elements: [
      { type: 'status-bar' },
      { type: 'header', text: 'My App', icon: 'menu' },
      { type: 'search', text: 'Search...' },
      { type: 'card', text: 'Welcome back!', subtext: 'You have 3 new notifications', variant: 'accent' },
      { type: 'card', text: 'Quick Actions', subtext: 'View recent activity and manage your tasks' },
      { type: 'card', text: 'Analytics', subtext: 'Revenue up 12% this week', badge: '+12%' },
      { type: 'bottom-nav', items: [
        { icon: 'home', label: 'Home', active: true },
        { icon: 'star', label: 'Favorites' },
        { icon: 'plus-circle', label: 'Create' },
        { icon: 'user', label: 'Profile' },
      ]},
    ],
  },
  {
    id: 'list',
    label: 'List View',
    elements: [
      { type: 'status-bar' },
      { type: 'header', text: 'Tasks', icon: 'arrow-left' },
      { type: 'list-item', text: 'Design system setup', subtext: 'In progress', badge: 'circle-dot' },
      { type: 'list-item', text: 'API integration', subtext: 'Review needed' },
      { type: 'list-item', text: 'User authentication', subtext: 'Completed', badge: 'check' },
      { type: 'list-item', text: 'Push notifications', subtext: 'Planned' },
      { type: 'list-item', text: 'Offline support', subtext: 'Backlog' },
      { type: 'list-item', text: 'Analytics dashboard', subtext: 'In progress', badge: 'circle-dot' },
      { type: 'button', text: '+ Add Task', variant: 'primary' },
      { type: 'bottom-nav', items: [
        { icon: 'home', label: 'Home' },
        { icon: 'star', label: 'Favorites' },
        { icon: 'plus-circle', label: 'Create' },
        { icon: 'user', label: 'Profile' },
      ]},
    ],
  },
  {
    id: 'detail',
    label: 'Detail View',
    elements: [
      { type: 'status-bar' },
      { type: 'header', text: 'Task Detail', icon: 'arrow-left' },
      { type: 'image-placeholder', text: 'Preview Image' },
      { type: 'text', text: 'Design System Setup', variant: 'title' },
      { type: 'text', text: 'Create a unified component library with tokens for colors, typography, spacing, and elevation. Ensure cross-platform consistency.', variant: 'body' },
      { type: 'divider' },
      { type: 'text', text: 'Assignee', variant: 'label' },
      { type: 'text', text: 'Prakhar T.', variant: 'body' },
      { type: 'text', text: 'Due Date', variant: 'label' },
      { type: 'text', text: 'Nov 15, 2026', variant: 'body' },
      { type: 'divider' },
      { type: 'button', text: 'Mark Complete', variant: 'primary' },
      { type: 'button', text: 'Edit Task', variant: 'secondary' },
    ],
  },
  {
    id: 'form',
    label: 'Form',
    elements: [
      { type: 'status-bar' },
      { type: 'header', text: 'New Task', icon: 'arrow-left' },
      { type: 'text', text: 'Title', variant: 'label' },
      { type: 'input', text: 'Enter task name...' },
      { type: 'text', text: 'Description', variant: 'label' },
      { type: 'input', text: 'Add details...', variant: 'textarea' },
      { type: 'text', text: 'Priority', variant: 'label' },
      { type: 'card', text: 'Low  /  Medium  /  High', variant: 'toggle' },
      { type: 'text', text: 'Due Date', variant: 'label' },
      { type: 'input', text: 'Select date...' },
      { type: 'divider' },
      { type: 'button', text: 'Create Task', variant: 'primary' },
      { type: 'button', text: 'Cancel', variant: 'secondary' },
    ],
  },
  {
    id: 'profile',
    label: 'Profile',
    elements: [
      { type: 'status-bar' },
      { type: 'header', text: 'Profile', icon: 'arrow-left' },
      { type: 'card', text: 'PT', subtext: 'Prakhar Tripathi\nprakhar@yumesorai.com', variant: 'avatar' },
      { type: 'divider' },
      { type: 'list-item', text: 'Account Settings', icon: 'settings' },
      { type: 'list-item', text: 'Notifications', icon: 'bell', badge: '3' },
      { type: 'list-item', text: 'Privacy & Security', icon: 'shield' },
      { type: 'list-item', text: 'Help & Support', icon: 'help-circle' },
      { type: 'divider' },
      { type: 'list-item', text: 'Sign Out', icon: 'log-out' },
      { type: 'bottom-nav', items: [
        { icon: 'home', label: 'Home' },
        { icon: 'star', label: 'Favorites' },
        { icon: 'plus-circle', label: 'Create' },
        { icon: 'user', label: 'Profile', active: true },
      ]},
    ],
  },
];

/* ── main client ── */

interface RadClientProps {
  projectId: string;
}

export function RadClient({ projectId }: RadClientProps) {
  const router = useRouter();
  const { testingMode } = useTestingMode();

  // Loading + save state
  const [loading, setLoading] = useState(true);
  const [saveStatus, setSaveStatus] = useState<'saved' | 'saving' | 'unsaved'>('saved');
  const saveTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);
  const lastSavedRef = useRef<string>('');

  // Screen state
  const [screens, setScreens] = useState<Screen[]>(DEFAULT_SCREENS);
  const [activeScreenId, setActiveScreenId] = useState(DEFAULT_SCREENS[0].id);
  const [selectedElementIndex, setSelectedElementIndex] = useState<number | null>(null);

  // Preview mode state
  const [previewMode, setPreviewMode] = useState<'edit' | 'preview' | 'flow'>('edit');
  const [screenHistory, setScreenHistory] = useState<string[]>([]);

  // App config
  const [appConfig, setAppConfig] = useState<AppConfig>({
    appName: 'My App',
    appSlug: 'my-app',
    primaryColor: '#45c4b0',
    themeId: 'midnight',
    framework: 'ionic',
  });

  // Theme & layout state
  const [activeThemeId, setActiveThemeId] = useState('midnight');
  const [activeLayoutId, setActiveLayoutId] = useState<string | null>(null);

  // Derived active theme
  const activeTheme = VISUAL_THEMES.find(t => t.id === activeThemeId) || VISUAL_THEMES[0];

  // ── Load project on mount ──
  useEffect(() => {
    async function loadProject() {
      try {
        const res = await fetch(`/api/demystifier/rad/projects/${projectId}`);
        if (!res.ok) {
          router.push('/demystifier/rad');
          return;
        }
        const project = await res.json();
        setScreens(project.screens || DEFAULT_SCREENS);
        setActiveScreenId(project.screens?.[0]?.id || DEFAULT_SCREENS[0].id);
        setActiveThemeId(project.themeId || 'midnight');
        setActiveLayoutId(project.layoutId || null);
        setAppConfig({
          appName: project.name || 'My App',
          appSlug: project.slug || 'my-app',
          primaryColor: project.primaryColor || '#45c4b0',
          themeId: project.themeId || 'midnight',
          framework: project.framework || 'ionic',
        });
        // Snapshot initial state so auto-save doesn't fire immediately
        const initial = JSON.stringify({
          name: project.name,
          framework: project.framework,
          themeId: project.themeId,
          primaryColor: project.primaryColor,
          layoutId: project.layoutId,
          screens: project.screens,
        });
        lastSavedRef.current = initial;
      } catch {
        router.push('/demystifier/rad');
      } finally {
        setLoading(false);
      }
    }
    loadProject();
  }, [projectId, router]);

  // ── Auto-save (debounced 2s) ──
  const savePayload = useMemo(() => JSON.stringify({
    name: appConfig.appName,
    framework: appConfig.framework,
    themeId: activeThemeId,
    primaryColor: appConfig.primaryColor,
    layoutId: activeLayoutId,
    screens,
  }), [appConfig, activeThemeId, activeLayoutId, screens]);

  useEffect(() => {
    if (loading) return;
    if (savePayload === lastSavedRef.current) return;
    setSaveStatus('unsaved');
    if (saveTimerRef.current) clearTimeout(saveTimerRef.current);
    saveTimerRef.current = setTimeout(async () => {
      setSaveStatus('saving');
      try {
        const res = await fetch(`/api/demystifier/rad/projects/${projectId}`, {
          method: 'PUT',
          headers: { 'Content-Type': 'application/json' },
          body: savePayload,
        });
        if (res.ok) {
          lastSavedRef.current = savePayload;
          setSaveStatus('saved');
        }
      } catch {
        setSaveStatus('unsaved');
      }
    }, 2000);
    return () => { if (saveTimerRef.current) clearTimeout(saveTimerRef.current); };
  }, [savePayload, loading, projectId]);

  // Generation state
  const [generationStatus, setGenerationStatus] = useState<'idle' | 'generating' | 'complete' | 'error'>('idle');
  const [generationError, setGenerationError] = useState<string | null>(null);

  // Generated files cache (for preview reuse)
  const [generatedFiles, setGeneratedFiles] = useState<{ path: string; content: string }[] | null>(null);

  // Preview state
  const [previewStatus, setPreviewStatus] = useState<'idle' | 'pushing' | 'ready' | 'error'>('idle');
  const [previewError, setPreviewError] = useState<string | null>(null);
  const [snackId, setSnackId] = useState<string | null>(null);
  const [snackUrl, setSnackUrl] = useState<string | null>(null);
  const [snackWebUrl, setSnackWebUrl] = useState<string | null>(null);
  const [showQRModal, setShowQRModal] = useState(false);
  const [showInlineSimulator, setShowInlineSimulator] = useState(false);

  const activeScreen = screens.find(s => s.id === activeScreenId) || screens[0];

  const handleProductChange = useCallback((product: string) => {
    if (product === 'demystifier') router.push('/demystifier');
    else if (product === 'codeflux') router.push('/demystifier/codeflux');
    else if (product === 'transformer') router.push('/demystifier/transformer');
    else if (product === 'business-review') router.push('/demystifier/business-review');
  }, [router]);

  // ── Theme handler ──
  const handleThemeChange = useCallback((themeId: string) => {
    setActiveThemeId(themeId);
    const theme = VISUAL_THEMES.find(t => t.id === themeId);
    if (theme) {
      setAppConfig(prev => ({ ...prev, themeId, primaryColor: theme.accent }));
    }
  }, []);

  // ── Layout pattern handler ──
  const handleLayoutChange = useCallback((patternId: string) => {
    const pattern = LAYOUT_PATTERNS.find(p => p.id === patternId);
    if (!pattern) return;
    setScreens(pattern.screens);
    setActiveLayoutId(patternId);
    setActiveScreenId(pattern.screens[0].id);
    setSelectedElementIndex(null);
    // Clear generation state since screens changed
    setGeneratedFiles(null);
    setSnackId(null);
    setSnackUrl(null);
    setSnackWebUrl(null);
    setPreviewStatus('idle');
    setShowInlineSimulator(false);
    setGenerationStatus('idle');
  }, []);

  // ── Screen handlers ──
  const addScreen = useCallback((label: string) => {
    const newScreen: Screen = {
      id: crypto.randomUUID(),
      label,
      elements: [],
    };
    setScreens(prev => [...prev, newScreen]);
    setActiveScreenId(newScreen.id);
    setSelectedElementIndex(null);
  }, []);

  const deleteScreen = useCallback((id: string) => {
    setScreens(prev => {
      const next = prev.filter(s => s.id !== id);
      if (next.length === 0) return prev; // never delete last screen
      return next;
    });
    if (activeScreenId === id) {
      setScreens(prev => {
        const remaining = prev.filter(s => s.id !== id);
        if (remaining.length > 0) setActiveScreenId(remaining[0].id);
        return prev; // setScreens already handled above
      });
      // Simpler: just pick first available
      setActiveScreenId(prev => {
        const remaining = screens.filter(s => s.id !== id);
        return remaining.length > 0 ? remaining[0].id : prev;
      });
    }
    setSelectedElementIndex(null);
  }, [activeScreenId, screens]);

  const renameScreen = useCallback((id: string, newLabel: string) => {
    setScreens(prev => prev.map(s => s.id === id ? { ...s, label: newLabel } : s));
  }, []);

  // ── Element handlers ──
  const updateScreenElements = useCallback((screenId: string, updater: (elements: ScreenElement[]) => ScreenElement[]) => {
    setScreens(prev => prev.map(s =>
      s.id === screenId ? { ...s, elements: updater(s.elements) } : s
    ));
  }, []);

  const addElement = useCallback((element: ScreenElement) => {
    updateScreenElements(activeScreenId, elements => {
      if (selectedElementIndex !== null) {
        const next = [...elements];
        next.splice(selectedElementIndex + 1, 0, element);
        return next;
      }
      return [...elements, element];
    });
    if (selectedElementIndex !== null) {
      setSelectedElementIndex(selectedElementIndex + 1);
    } else {
      setSelectedElementIndex(activeScreen.elements.length);
    }
  }, [activeScreenId, selectedElementIndex, activeScreen.elements.length, updateScreenElements]);

  const updateElement = useCallback((index: number, updated: ScreenElement) => {
    updateScreenElements(activeScreenId, elements =>
      elements.map((el, i) => i === index ? updated : el)
    );
  }, [activeScreenId, updateScreenElements]);

  const deleteElement = useCallback((index: number) => {
    updateScreenElements(activeScreenId, elements =>
      elements.filter((_, i) => i !== index)
    );
    setSelectedElementIndex(null);
  }, [activeScreenId, updateScreenElements]);

  const moveElement = useCallback((index: number, direction: 'up' | 'down') => {
    updateScreenElements(activeScreenId, elements => {
      const next = [...elements];
      const targetIndex = direction === 'up' ? index - 1 : index + 1;
      if (targetIndex < 0 || targetIndex >= next.length) return next;
      [next[index], next[targetIndex]] = [next[targetIndex], next[index]];
      return next;
    });
    setSelectedElementIndex(prev => {
      if (prev === null) return null;
      return direction === 'up' ? prev - 1 : prev + 1;
    });
  }, [activeScreenId, updateScreenElements]);

  const reorderElement = useCallback((fromIndex: number, toIndex: number) => {
    updateScreenElements(activeScreenId, elements => {
      const next = [...elements];
      const [moved] = next.splice(fromIndex, 1);
      next.splice(toIndex, 0, moved);
      return next;
    });
    // Keep selection tracking the moved element
    setSelectedElementIndex(prev => {
      if (prev === null) return null;
      if (prev === fromIndex) return toIndex;
      // Adjust if the selection was between the from/to positions
      if (fromIndex < toIndex && prev > fromIndex && prev <= toIndex) return prev - 1;
      if (fromIndex > toIndex && prev >= toIndex && prev < fromIndex) return prev + 1;
      return prev;
    });
  }, [activeScreenId, updateScreenElements]);

  // ── Preview mode navigation ──
  const handlePreviewNavigate = useCallback((screenId: string) => {
    setScreenHistory(prev => [...prev, activeScreenId]);
    setActiveScreenId(screenId);
    setSelectedElementIndex(null);
  }, [activeScreenId]);

  const handlePreviewBack = useCallback(() => {
    setScreenHistory(prev => {
      if (prev.length === 0) return prev;
      const stack = [...prev];
      const previousId = stack.pop()!;
      setActiveScreenId(previousId);
      setSelectedElementIndex(null);
      return stack;
    });
  }, []);

  const handleModeChange = useCallback((mode: 'edit' | 'preview' | 'flow') => {
    setPreviewMode(mode);
    setSelectedElementIndex(null);
    setScreenHistory([]);
  }, []);

  // ── Update element on any screen (for FlowCanvas connections) ──
  const updateElementOnScreen = useCallback((screenId: string, elementIndex: number, updated: ScreenElement) => {
    updateScreenElements(screenId, elements =>
      elements.map((el, i) => i === elementIndex ? updated : el)
    );
  }, [updateScreenElements]);

  // ── Generation handler ──
  const handleGenerate = useCallback(async (preservePreviewStatus = false): Promise<{ path: string; content: string }[] | null> => {
    const validScreens = screens.filter(s => s.elements.length > 0);
    if (validScreens.length === 0) return null;

    setGenerationStatus('generating');
    setGenerationError(null);
    // Clear cached files so re-generate picks up edits
    setGeneratedFiles(null);
    setSnackId(null);
    setSnackUrl(null);
    setSnackWebUrl(null);
    if (!preservePreviewStatus) {
      setPreviewStatus('idle');
    }
    setShowInlineSimulator(false);

    // Build config payload with full theme tokens
    const configPayload = {
      ...appConfig,
      theme: { ...activeTheme, accent: appConfig.primaryColor },
    };

    try {
      const response = await fetch('/api/demystifier/rad/generate', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ config: configPayload, screens: validScreens, ...(testingMode && { testing_mode: true }) }),
      });

      if (!response.ok) {
        const err = await response.json().catch(() => ({ error: 'Generation failed' }));
        throw new Error(err.error || `HTTP ${response.status}`);
      }

      const data = await response.json();
      const files: { path: string; content: string }[] = data.files;
      setGeneratedFiles(files);

      // Decode base64 zip and trigger download
      const zipBytes = Uint8Array.from(atob(data.zipBase64), c => c.charCodeAt(0));
      const blob = new Blob([zipBytes.buffer as ArrayBuffer], { type: 'application/zip' });
      const url = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = url;
      a.download = `${appConfig.appSlug || 'my-app'}.zip`;
      document.body.appendChild(a);
      a.click();
      document.body.removeChild(a);
      URL.revokeObjectURL(url);

      setGenerationStatus('complete');
      return files;
    } catch (err) {
      setGenerationError(err instanceof Error ? err.message : 'Unknown error');
      setGenerationStatus('error');
      return null;
    }
  }, [screens, appConfig, activeTheme]);

  // ── Resolve active framework's preview type ──
  const activeFramework = FRAMEWORKS.find(f => f.id === appConfig.framework) || FRAMEWORKS[0];

  // ── Preview handler ──
  const handlePreview = useCallback(async () => {
    setShowQRModal(true);
    setPreviewError(null);
    setPreviewStatus('pushing');

    try {
      // Use cached files or generate first
      let files = generatedFiles;
      if (!files) {
        files = await handleGenerate(true);
        if (!files) {
          setPreviewError('Generation failed — cannot preview');
          setPreviewStatus('error');
          return;
        }
      }

      if (activeFramework.previewType === 'stackblitz') {
        // StackBlitz frameworks (Ionic, Ant Design) — files go directly to SDK, no server call
        setPreviewStatus('ready');
        setShowInlineSimulator(true);
      } else {
        // Expo — push to Snack API
        const response = await fetch('/api/demystifier/rad/snack', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ files, config: appConfig }),
        });

        if (!response.ok) {
          const err = await response.json().catch(() => ({ error: 'Snack push failed' }));
          throw new Error(err.error || `HTTP ${response.status}`);
        }

        const data = await response.json();
        setSnackId(data.snackId);
        setSnackUrl(data.snackUrl);
        setSnackWebUrl(data.webUrl);
        setPreviewStatus('ready');
        setShowInlineSimulator(true);
      }
    } catch (err) {
      setPreviewError(err instanceof Error ? err.message : 'Unknown error');
      setPreviewStatus('error');
    }
  }, [generatedFiles, handleGenerate, appConfig, activeFramework]);

  // ── Dashboard handler ──
  const handleOpenDashboard = useCallback(async () => {
    // Ensure files are generated
    let files = generatedFiles;
    if (!files) {
      files = await handleGenerate(true);
      if (!files) return;
    }

    // Store in sessionStorage for the dashboard to pick up
    const storageKey = `rad-dashboard-files-${projectId}`;
    sessionStorage.setItem(storageKey, JSON.stringify({
      files,
      config: appConfig,
    }));

    router.push(`/demystifier/rad/${projectId}/dashboard`);
  }, [generatedFiles, handleGenerate, appConfig, projectId, router]);

  const hasValidScreens = screens.some(s => s.elements.length > 0);

  return (
    <div className="flex flex-col h-screen bg-[#0a0e14]">
      <TopBar activeProduct="rad" onProductChange={handleProductChange} />

      {/* App config bar */}
      <AppConfigPanel
        config={appConfig}
        onChange={setAppConfig}
        activeThemeId={activeThemeId}
        onThemeChange={handleThemeChange}
        activeLayoutId={activeLayoutId}
        onLayoutChange={handleLayoutChange}
      />

      <div className="flex-1 flex overflow-hidden">
        {/* Left: screen list */}
        <ScreenList
          screens={screens}
          activeScreenId={activeScreenId}
          onSelect={id => { setActiveScreenId(id); setSelectedElementIndex(null); }}
          onAdd={addScreen}
          onDelete={deleteScreen}
          onRename={renameScreen}
        />

        {/* Center: phone preview / flow canvas + optional simulator + toolbar */}
        <div className="flex-1 flex flex-col">
          <div className="flex-1 flex overflow-hidden relative">
            {/* Loading overlay while project data loads */}
            {loading && (
              <div className="absolute inset-0 bg-[#0a0e14]/80 flex items-center justify-center z-20">
                <div className="w-6 h-6 border-2 border-[#45c4b0] border-t-transparent rounded-full animate-spin" />
              </div>
            )}

            {/* Mode toggle overlay */}
            <div className="absolute top-4 right-4 flex items-center gap-1 bg-[#111823] border border-[#232c3c] rounded-full p-0.5 z-10">
              {(['edit', 'preview', 'flow'] as const).map((m) => (
                <button
                  key={m}
                  onClick={() => handleModeChange(m)}
                  className={`px-3 py-1 rounded-full text-[10px] font-semibold transition-colors ${
                    previewMode === m ? 'bg-[#45c4b0] text-[#0a0e14]' : 'text-[#7a869a] hover:text-[#e6edf7]'
                  }`}
                >
                  {m.charAt(0).toUpperCase() + m.slice(1)}
                </button>
              ))}
            </div>

            {previewMode === 'flow' ? (
              <FlowCanvas
                screens={screens}
                onUpdateElement={updateElementOnScreen}
                onSelectScreen={(id) => { setActiveScreenId(id); setSelectedElementIndex(null); }}
              />
            ) : (
              <PhonePreview
                screen={activeScreen}
                allScreens={screens}
                theme={activeTheme}
                skin={activeFramework.skin}
                mode={previewMode}
                selectedIndex={previewMode === 'edit' ? selectedElementIndex : null}
                onElementClick={previewMode === 'edit' ? setSelectedElementIndex : () => {}}
                onDeselect={() => setSelectedElementIndex(null)}
                onReorder={previewMode === 'edit' ? reorderElement : undefined}
                onNavigate={handlePreviewNavigate}
                onBack={handlePreviewBack}
              />
            )}

            {/* Inline live simulator */}
            {showInlineSimulator && (activeFramework.previewType === 'stackblitz' ? generatedFiles : snackId) && (
              <div className="flex flex-col border-l border-[#1e2736] flex-1 min-w-0">
                <div className="flex items-center justify-between px-4 py-2 border-b border-[#1e2736] shrink-0">
                  <span className="text-[10px] text-[#5b6577] uppercase tracking-wider">Live Preview</span>
                  <button
                    onClick={() => setShowInlineSimulator(false)}
                    className="text-[#5b6577] hover:text-[#e6edf7] transition-colors text-[14px] leading-none px-1"
                  >
                    &times;
                  </button>
                </div>
                <div className="flex-1">
                  {activeFramework.previewType === 'stackblitz' && generatedFiles ? (
                    <StackBlitzEmbed files={generatedFiles} appName={appConfig.appName} theme="dark" />
                  ) : snackId ? (
                    <SnackEmbed snackId={snackId} platform="web" theme="dark" />
                  ) : null}
                </div>
              </div>
            )}
          </div>

          {/* Bottom toolbar */}
          <div className="flex items-center gap-3 px-6 py-3 bg-[#0c1018] border-t border-[#1e2736]">
            <button
              onClick={() => router.push('/demystifier/rad')}
              className="text-[11px] text-[#5b6577] hover:text-[#e6edf7] transition-colors cursor-pointer shrink-0"
            >
              ← Projects
            </button>
            <div className="w-px h-4 bg-[#1e2736]" />
            <div className="w-48">
              <ElementPalette onAdd={addElement} />
            </div>
            <div className="flex-1" />
            {/* Save status */}
            <span className={`text-[10px] shrink-0 ${
              saveStatus === 'saving' ? 'text-[#5b6577]' :
              saveStatus === 'saved' ? 'text-[#45c4b0]' :
              'text-[#fbbf24]'
            }`}>
              {saveStatus === 'saving' ? 'Saving...' : saveStatus === 'saved' ? 'Saved' : 'Unsaved changes'}
            </span>
            {generationStatus === 'error' && generationError && (
              <span className="text-[10px] text-red-400 max-w-xs truncate" title={generationError}>
                {generationError}
              </span>
            )}
            {generationStatus === 'complete' && (
              <span className="text-[10px] text-emerald-400">Downloaded!</span>
            )}
            <button
              onClick={handlePreview}
              disabled={generationStatus === 'generating' || previewStatus === 'pushing' || !hasValidScreens}
              className={`flex items-center gap-1.5 px-4 py-2 rounded-lg text-[12px] font-semibold transition-colors ${
                previewStatus === 'pushing' || generationStatus === 'generating'
                  ? 'bg-[#45c4b0]/10 text-[#45c4b0]/50 cursor-wait'
                  : !hasValidScreens
                    ? 'bg-[#1e2736] text-[#5b6577] cursor-not-allowed'
                    : 'bg-[#111823] text-[#45c4b0] border border-[#45c4b040] hover:bg-[#182233] cursor-pointer'
              }`}
            >
              <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
                <rect x="5" y="2" width="14" height="20" rx="2" ry="2" />
                <line x1="12" y1="18" x2="12" y2="18" />
              </svg>
              {previewStatus === 'pushing'
                ? 'Publishing...'
                : activeFramework.previewType === 'stackblitz'
                  ? 'Live Preview'
                  : 'Preview on Phone'}
            </button>
            <button
              onClick={handleOpenDashboard}
              disabled={generationStatus === 'generating' || !hasValidScreens}
              className={`flex items-center gap-1.5 px-4 py-2 rounded-lg text-[12px] font-semibold transition-colors ${
                generationStatus === 'generating'
                  ? 'bg-[#45c4b0]/10 text-[#45c4b0]/50 cursor-wait'
                  : !hasValidScreens
                    ? 'bg-[#1e2736] text-[#5b6577] cursor-not-allowed'
                    : 'bg-[#111823] text-[#9fb0c6] border border-[#1e2736] hover:text-[#e6edf7] hover:bg-[#182233] cursor-pointer'
              }`}
            >
              <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
                <polyline points="16 18 22 12 16 6" />
                <polyline points="8 6 2 12 8 18" />
              </svg>
              Code Dashboard
            </button>
            <button
              onClick={() => handleGenerate()}
              disabled={generationStatus === 'generating' || !hasValidScreens}
              className={`px-5 py-2 rounded-lg text-[12px] font-semibold transition-colors ${
                generationStatus === 'generating'
                  ? 'bg-[#45c4b0]/20 text-[#45c4b0]/60 cursor-wait'
                  : !hasValidScreens
                    ? 'bg-[#1e2736] text-[#5b6577] cursor-not-allowed'
                    : 'bg-[#45c4b0] text-[#0a0e14] hover:bg-[#3ab3a0] cursor-pointer'
              }`}
            >
              {generationStatus === 'generating' ? 'Generating...' : 'Generate Project'}
            </button>
          </div>
        </div>

        {/* Right: properties panel */}
        <ElementProperties
          screen={activeScreen}
          allScreens={screens}
          selectedIndex={selectedElementIndex}
          onUpdate={updateElement}
          onDelete={deleteElement}
          onMove={moveElement}
        />
      </div>

      {/* QR Preview Modal */}
      <QRPreviewModal
        open={showQRModal}
        onClose={() => setShowQRModal(false)}
        previewType={activeFramework.previewType}
        snackId={snackId}
        snackUrl={snackUrl}
        webUrl={snackWebUrl}
        loading={previewStatus === 'pushing'}
        error={previewError}
        files={generatedFiles}
        appName={appConfig.appName}
      />
    </div>
  );
}
