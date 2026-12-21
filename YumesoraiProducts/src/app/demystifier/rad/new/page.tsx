import type { Metadata } from 'next';
import { RadWizard } from '@/components/demystifier/rad/RadWizard';

export const metadata: Metadata = {
  title: 'New App | RAD | Yumesorai',
  description: 'Create a new app project',
};

export default function RadNewPage() {
  return <RadWizard />;
}
