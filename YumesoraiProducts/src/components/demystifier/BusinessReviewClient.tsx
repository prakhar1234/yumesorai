'use client';

import { useState, useCallback, useRef } from 'react';
import { useRouter } from 'next/navigation';
import { TopBar } from './TopBar';
import { FluxConnectView, type ConnectFeature } from './FluxConnectView';
import { ReviewWorkspace } from './ReviewWorkspace';

interface SourceFile {
  path: string;
  name: string;
  ext: string;
  type: string;
  content: string;
}

interface SourcesResult {
  sources: SourceFile[];
  cached: boolean;
  commit_sha: string;
  commit_date: string;
}

const CONNECT_SUBTITLE =
  'Connect a COBOL repository to get plain-English business summaries of any code you select';

const CONNECT_FEATURES: ConnectFeature[] = [
  { title: 'Business Reviews', desc: 'Select any COBOL code and get a plain-English summary of its business logic', icon: '▤' },
  { title: 'BRD Generation', desc: 'Generate a full Business Requirements Document for a program, section by section', icon: '◈' },
  { title: 'Traceable References', desc: 'Every statement links back to the exact source lines it came from', icon: '⇄' },
];

export function BusinessReviewClient() {
  const router = useRouter();
  const [view, setView] = useState<'connect' | 'workspace'>('connect');
  const [repoUrl, setRepoUrl] = useState('');
  const [branch, setBranch] = useState('');
  const sourcesRef = useRef<SourcesResult | null>(null);

  const handleProductChange = useCallback((product: string) => {
    if (product === 'demystifier') router.push('/demystifier');
    else if (product === 'codeflux') router.push('/demystifier/codeflux');
    else if (product === 'transformer') router.push('/demystifier/transformer');
    else if (product === 'rad') router.push('/demystifier/rad');
  }, [router]);

  const handleConnect = useCallback((url: string, branchName: string, result: SourcesResult) => {
    setRepoUrl(url);
    setBranch(branchName);
    sourcesRef.current = result;
    setView('workspace');
  }, []);

  const handleDisconnect = useCallback(() => {
    setView('connect');
    setRepoUrl('');
    sourcesRef.current = null;
  }, []);

  return (
    <div className="flex flex-col h-screen bg-[#0a0e14]">
      <TopBar
        activeProduct="business-review"
        onProductChange={handleProductChange}
      />
      {view === 'connect' ? (
        <FluxConnectView
          onConnect={handleConnect}
          title="Business Review"
          subtitle={CONNECT_SUBTITLE}
          features={CONNECT_FEATURES}
        />
      ) : (
        <ReviewWorkspace
          repoUrl={repoUrl}
          initialSources={sourcesRef.current?.sources || []}
          initialCached={sourcesRef.current?.cached || false}
          commitSha={sourcesRef.current?.commit_sha || ''}
          commitDate={sourcesRef.current?.commit_date || ''}
          branch={branch}
          onDisconnect={handleDisconnect}
        />
      )}
    </div>
  );
}
