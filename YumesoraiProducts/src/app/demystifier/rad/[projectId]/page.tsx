import type { Metadata } from 'next';
import { RadClient } from '@/components/demystifier/RadClient';

export const metadata: Metadata = {
  title: 'RAD Editor | Yumesorai',
  description: 'Edit your RAD app project',
};

export default async function RadProjectPage({ params }: { params: Promise<{ projectId: string }> }) {
  const { projectId } = await params;
  return <RadClient projectId={projectId} />;
}
