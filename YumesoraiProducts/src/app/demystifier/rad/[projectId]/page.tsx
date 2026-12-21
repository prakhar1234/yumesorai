import type { Metadata } from 'next';
import { redirect } from 'next/navigation';

export const metadata: Metadata = {
  title: 'RAD Editor | Yumesorai',
};

export default async function RadProjectPage({ params }: { params: Promise<{ projectId: string }> }) {
  await params;
  redirect('/demystifier');
}
