import { NextRequest, NextResponse } from 'next/server';

const FLASK_API_URL = process.env.FLASK_API_URL || 'http://localhost:5050';

/** Standards check of a generated Java project (runs in the sandbox); streams NDJSON. */
export async function POST(request: NextRequest) {
  try {
    const body = await request.json();

    if (!body.modern_source) {
      return NextResponse.json({ error: 'modern_source is required' }, { status: 400 });
    }

    // A sandbox build takes about a minute; allow up to 20 minutes
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 1200000);

    try {
      const response = await fetch(`${FLASK_API_URL}/api/transform/verify`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ modern_source: body.modern_source }),
        signal: controller.signal,
      });

      clearTimeout(timeout);

      if (!response.ok) {
        const error = await response.json().catch(() => ({ error: 'The standards check failed. Please try again.' }));
        return NextResponse.json(error, { status: response.status });
      }

      return new Response(response.body, {
        headers: {
          'Content-Type': 'application/x-ndjson',
          'Transfer-Encoding': 'chunked',
          'Cache-Control': 'no-cache',
          'X-Accel-Buffering': 'no',
        },
      });
    } catch (err: unknown) {
      clearTimeout(timeout);
      if (err instanceof Error && err.name === 'AbortError') {
        return NextResponse.json({ error: 'The standards check took too long. Please try again.' }, { status: 504 });
      }
      throw err;
    }
  } catch (err) {
    console.error('Verify proxy error:', err);
    return NextResponse.json({ error: 'The standards check failed. Please try again.' }, { status: 500 });
  }
}
