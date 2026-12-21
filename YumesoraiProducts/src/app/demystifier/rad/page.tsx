import type { Metadata } from 'next';
import { RadDashboard } from '@/components/demystifier/rad/RadDashboard';

export const metadata: Metadata = {
  title: 'RAD | Yumesorai',
  description: 'Rapid App Development — scaffold, preview, and deploy modern apps',
};

export default function RadPage() {
  return <RadDashboard />;
}
