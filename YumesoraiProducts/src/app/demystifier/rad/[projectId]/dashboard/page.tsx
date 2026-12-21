import type { Metadata } from 'next';
import { RadDeployDashboard } from '@/components/demystifier/rad/RadDeployDashboard';

export const metadata: Metadata = {
  title: 'RAD Dashboard | Yumesorai',
};

export default async function RadDashboardPage({
  params,
}: { params: Promise<{ projectId: string }> }) {
  const { projectId } = await params;
  return <RadDeployDashboard projectId={projectId} />;
}
