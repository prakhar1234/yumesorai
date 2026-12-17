import { NextRequest, NextResponse } from 'next/server';

const FLASK_API_URL = process.env.FLASK_API_URL || 'http://localhost:5050';

/**
 * Proxy a POST to a Flask Server-Sent Events endpoint and stream the response
 * through unbuffered.
 *
 * `connectTimeoutMs` bounds only the wait for Flask's response headers (Flask
 * sends a "start" event at once); once streaming, the connection stays open
 * until Flask finishes. If the browser disconnects, the upstream request is
 * aborted so Flask stops generating.
 */
export async function proxySSE(request: NextRequest, flaskPath: string, connectTimeoutMs: number) {
  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return NextResponse.json({ error: 'Request body must be valid JSON' }, { status: 400 });
  }

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), connectTimeoutMs);
  request.signal.addEventListener('abort', () => controller.abort());

  let upstream: Response;
  try {
    upstream = await fetch(`${FLASK_API_URL}${flaskPath}`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(body),
      signal: controller.signal,
    });
  } catch (err: unknown) {
    clearTimeout(timeout);
    if (err instanceof Error && err.name === 'AbortError') {
      return NextResponse.json({ error: 'The analysis service did not respond in time.' }, { status: 504 });
    }
    console.error(`SSE proxy error (${flaskPath}):`, err);
    return NextResponse.json({ error: 'Internal server error' }, { status: 500 });
  }
  clearTimeout(timeout);

  if (!upstream.ok || !upstream.body) {
    const error = await upstream.json().catch(() => ({ error: 'Flask API error' }));
    return NextResponse.json(error, { status: upstream.status || 502 });
  }

  return new Response(upstream.body, {
    status: 200,
    headers: {
      'Content-Type': 'text/event-stream; charset=utf-8',
      'Cache-Control': 'no-cache, no-transform',
      'X-Accel-Buffering': 'no',
      Connection: 'keep-alive',
    },
  });
}
