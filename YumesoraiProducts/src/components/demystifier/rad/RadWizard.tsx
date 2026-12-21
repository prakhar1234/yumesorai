'use client';

import { useState, useCallback } from 'react';
import { useRouter } from 'next/navigation';
import { TopBar } from '../TopBar';
import { FRAMEWORKS } from './frameworks';
import { VISUAL_THEMES } from './themes';
import { LAYOUT_PATTERNS } from './layout-patterns';
import { DEFAULT_SCREENS } from '../RadClient';
import type { CreateProjectPayload } from './types';

type Step = 'name' | 'framework' | 'theme' | 'template';
const STEPS: Step[] = ['name', 'framework', 'theme', 'template'];

export function RadWizard() {
  const router = useRouter();
  const [step, setStep] = useState<Step>('name');
  const [name, setName] = useState('');
  const [framework, setFramework] = useState('ionic');
  const [themeId, setThemeId] = useState('midnight');
  const [primaryColor, setPrimaryColor] = useState('#45c4b0');
  const [layoutId, setLayoutId] = useState<string | null>(null);
  const [creating, setCreating] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const stepIndex = STEPS.indexOf(step);

  const handleProductChange = useCallback((product: string) => {
    if (product === 'demystifier') router.push('/demystifier');
    else if (product === 'codeflux') router.push('/demystifier/codeflux');
    else if (product === 'transformer') router.push('/demystifier/transformer');
    else if (product === 'business-review') router.push('/demystifier/business-review');
  }, [router]);

  const canAdvance = () => {
    if (step === 'name') return name.trim().length > 0;
    return true;
  };

  const handleNext = () => {
    if (stepIndex < STEPS.length - 1) {
      setError(null);
      setStep(STEPS[stepIndex + 1]);
    }
  };

  const handleBack = () => {
    if (stepIndex > 0) {
      setError(null);
      setStep(STEPS[stepIndex - 1]);
    } else {
      router.push('/demystifier/rad');
    }
  };

  const handleCreate = async () => {
    setCreating(true);
    setError(null);
    try {
      const screens = layoutId
        ? LAYOUT_PATTERNS.find(p => p.id === layoutId)?.screens ?? DEFAULT_SCREENS
        : DEFAULT_SCREENS;

      const payload: CreateProjectPayload = {
        name: name.trim(),
        framework,
        themeId,
        primaryColor,
        layoutId,
        screens,
      };

      const res = await fetch('/api/demystifier/rad/projects', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
      });

      if (res.ok) {
        const project = await res.json();
        router.push(`/demystifier/rad/${project.id}`);
      } else {
        const data = await res.json().catch(() => ({ error: 'Failed to create project' }));
        setError(data.error || `HTTP ${res.status}`);
      }
    } catch {
      setError('Network error — could not reach the server');
    } finally {
      setCreating(false);
    }
  };

  return (
    <div className="flex flex-col h-screen bg-[#0a0e14]">
      <TopBar activeProduct="rad" onProductChange={handleProductChange} />

      <div className="flex-1 flex items-center justify-center overflow-auto">
        <div className="w-full max-w-2xl mx-auto px-6">
          {/* Back to dashboard */}
          <button
            onClick={() => router.push('/demystifier/rad')}
            className="text-[12px] text-[#5b6577] hover:text-[#e6edf7] transition-colors mb-6 cursor-pointer"
          >
            ← Back to Projects
          </button>

          {/* Step indicators */}
          <div className="flex items-center justify-center gap-2 mb-8">
            {STEPS.map((s, i) => (
              <div
                key={s}
                className={`w-2 h-2 rounded-full transition-colors ${
                  i === stepIndex ? 'bg-[#45c4b0]' : i < stepIndex ? 'bg-[#45c4b0]/40' : 'bg-[#1e2736]'
                }`}
              />
            ))}
          </div>

          {/* Step content */}
          <div className="bg-[#111823] border border-[#1e2736] rounded-2xl p-8">
            {/* Name step */}
            {step === 'name' && (
              <div className="text-center">
                <h2 className="text-xl font-semibold text-[#e6edf7] mb-2">What&apos;s your app called?</h2>
                <p className="text-[13px] text-[#5b6577] mb-8">Give your project a name to get started.</p>
                <input
                  type="text"
                  value={name}
                  onChange={e => setName(e.target.value)}
                  onKeyDown={e => { if (e.key === 'Enter' && canAdvance()) handleNext(); }}
                  placeholder="My Awesome App"
                  autoFocus
                  className="w-full max-w-md mx-auto block text-center text-lg bg-transparent border-b-2 border-[#1e2736] focus:border-[#45c4b0] text-[#e6edf7] placeholder-[#2a3140] outline-none py-3 transition-colors"
                />
              </div>
            )}

            {/* Framework step */}
            {step === 'framework' && (
              <div>
                <h2 className="text-xl font-semibold text-[#e6edf7] mb-2 text-center">Choose a framework</h2>
                <p className="text-[13px] text-[#5b6577] mb-6 text-center">This determines the generated code and preview style.</p>
                <div className="grid grid-cols-3 gap-3">
                  {FRAMEWORKS.map(fw => (
                    <button
                      key={fw.id}
                      onClick={() => setFramework(fw.id)}
                      className={`p-5 rounded-xl text-center transition-all cursor-pointer ${
                        framework === fw.id
                          ? 'bg-[#45c4b0]/10 border-2 border-[#45c4b0]'
                          : 'bg-[#0c1018] border-2 border-[#1e2736] hover:border-[#2a3140]'
                      }`}
                    >
                      <div className="text-2xl mb-2">{fw.icon}</div>
                      <div className="text-[13px] font-semibold text-[#e6edf7] mb-1">{fw.label}</div>
                      <div className="text-[11px] text-[#5b6577] leading-tight">{fw.description}</div>
                    </button>
                  ))}
                </div>
              </div>
            )}

            {/* Theme step */}
            {step === 'theme' && (
              <div>
                <h2 className="text-xl font-semibold text-[#e6edf7] mb-2 text-center">Pick a theme</h2>
                <p className="text-[13px] text-[#5b6577] mb-6 text-center">Sets the color palette for your app.</p>
                <div className="grid grid-cols-3 gap-3">
                  {VISUAL_THEMES.map(t => (
                    <button
                      key={t.id}
                      onClick={() => {
                        setThemeId(t.id);
                        setPrimaryColor(t.accent);
                      }}
                      className={`p-4 rounded-xl transition-all cursor-pointer ${
                        themeId === t.id
                          ? 'border-2 border-[#45c4b0]'
                          : 'border-2 border-[#1e2736] hover:border-[#2a3140]'
                      }`}
                    >
                      {/* Swatch */}
                      <div
                        className="w-full h-10 rounded-lg mb-3 relative overflow-hidden"
                        style={{ backgroundColor: t.phoneBg }}
                      >
                        <div className="absolute inset-x-2 top-2 h-2 rounded-full" style={{ backgroundColor: t.surfaceBg }} />
                        <div className="absolute bottom-2 left-2 w-4 h-2 rounded-full" style={{ backgroundColor: t.accent }} />
                      </div>
                      <div className="text-[12px] font-medium text-[#e6edf7]">{t.label}</div>
                    </button>
                  ))}
                </div>
              </div>
            )}

            {/* Template step */}
            {step === 'template' && (
              <div>
                <h2 className="text-xl font-semibold text-[#e6edf7] mb-2 text-center">Start from a template</h2>
                <p className="text-[13px] text-[#5b6577] mb-6 text-center">Choose a pre-built layout or start blank.</p>
                <div className="grid grid-cols-2 gap-3 max-h-[360px] overflow-auto pr-1">
                  {/* Blank option */}
                  <button
                    onClick={() => setLayoutId(null)}
                    className={`p-4 rounded-xl text-left transition-all cursor-pointer ${
                      layoutId === null
                        ? 'bg-[#45c4b0]/10 border-2 border-[#45c4b0]'
                        : 'bg-[#0c1018] border-2 border-[#1e2736] hover:border-[#2a3140]'
                    }`}
                  >
                    <div className="text-lg mb-1">📄</div>
                    <div className="text-[13px] font-semibold text-[#e6edf7] mb-1">Blank</div>
                    <div className="text-[11px] text-[#5b6577] leading-tight">Start with default sample screens</div>
                  </button>

                  {/* Layout patterns */}
                  {LAYOUT_PATTERNS.map(lp => (
                    <button
                      key={lp.id}
                      onClick={() => setLayoutId(lp.id)}
                      className={`p-4 rounded-xl text-left transition-all cursor-pointer ${
                        layoutId === lp.id
                          ? 'bg-[#45c4b0]/10 border-2 border-[#45c4b0]'
                          : 'bg-[#0c1018] border-2 border-[#1e2736] hover:border-[#2a3140]'
                      }`}
                    >
                      <div className="text-lg mb-1">{lp.icon === 'store' ? '🛍️' : lp.icon === 'message-square' ? '💬' : lp.icon === 'bar-chart-2' ? '📊' : lp.icon === 'layout' ? '📐' : lp.icon === 'grid' ? '📱' : lp.icon === 'list' ? '📋' : '📦'}</div>
                      <div className="text-[13px] font-semibold text-[#e6edf7] mb-1">{lp.label}</div>
                      <div className="text-[11px] text-[#5b6577] leading-tight">{lp.description}</div>
                    </button>
                  ))}
                </div>
              </div>
            )}
          </div>

          {/* Error message */}
          {error && (
            <div className="mt-4 px-4 py-2.5 rounded-lg bg-red-500/10 border border-red-500/20 text-red-400 text-[12px]">
              {error}
            </div>
          )}

          {/* Navigation */}
          <div className="flex items-center justify-between mt-6">
            <button
              onClick={handleBack}
              className="px-5 py-2.5 rounded-lg text-[13px] font-medium text-[#5b6577] hover:text-[#e6edf7] transition-colors cursor-pointer"
            >
              {stepIndex === 0 ? 'Cancel' : 'Back'}
            </button>

            {step === 'template' ? (
              <button
                onClick={handleCreate}
                disabled={creating}
                className={`px-6 py-2.5 rounded-lg text-[13px] font-semibold transition-colors ${
                  creating
                    ? 'bg-[#45c4b0]/20 text-[#45c4b0]/60 cursor-wait'
                    : 'bg-[#45c4b0] text-[#0a0e14] hover:bg-[#3ab3a0] cursor-pointer'
                }`}
              >
                {creating ? 'Creating...' : 'Create Project'}
              </button>
            ) : (
              <button
                onClick={handleNext}
                disabled={!canAdvance()}
                className={`px-6 py-2.5 rounded-lg text-[13px] font-semibold transition-colors ${
                  canAdvance()
                    ? 'bg-[#45c4b0] text-[#0a0e14] hover:bg-[#3ab3a0] cursor-pointer'
                    : 'bg-[#1e2736] text-[#5b6577] cursor-not-allowed'
                }`}
              >
                Next
              </button>
            )}
          </div>
        </div>
      </div>
    </div>
  );
}
