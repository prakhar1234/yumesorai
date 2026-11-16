import { NextRequest } from 'next/server';
import { proxySSE } from '../../_lib/sseProxy';

export const dynamic = 'force-dynamic';

/** Streams a program BRD section by section as each one is generated (Server-Sent Events from Flask). */
export async function POST(request: NextRequest) {
  return proxySSE(request, '/api/program-brd/stream', 60000);
}
