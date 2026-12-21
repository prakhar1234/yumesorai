import type { Metadata } from 'next';
import { redirect } from 'next/navigation';

export const metadata: Metadata = {
  title: 'New App | RAD | Yumesorai',
};

export default function RadNewPage() {
  redirect('/demystifier');
}
