import { NextRequest } from 'next/server';
import { proxySSE } from '../../_lib/sseProxy';

export const dynamic = 'force-dynamic';

/** Streams a business review as it is written (Server-Sent Events from Flask). */
export async function POST(request: NextRequest) {
  return proxySSE(request, '/api/business-review/stream', 60000);
}
