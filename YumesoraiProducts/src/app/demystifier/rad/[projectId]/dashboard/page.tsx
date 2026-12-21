import type { Metadata } from 'next';
import { redirect } from 'next/navigation';

export const metadata: Metadata = {
  title: 'RAD Dashboard | Yumesorai',
};

export default async function RadDashboardPage({
  params,
}: { params: Promise<{ projectId: string }> }) {
  await params;
  redirect('/demystifier');
}
