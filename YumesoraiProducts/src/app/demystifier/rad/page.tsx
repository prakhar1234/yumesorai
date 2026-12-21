import type { Metadata } from 'next';
import { redirect } from 'next/navigation';

export const metadata: Metadata = {
  title: 'RAD | Yumesorai',
};

export default function RadPage() {
  redirect('/demystifier');
}
