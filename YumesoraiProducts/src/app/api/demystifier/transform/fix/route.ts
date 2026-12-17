import { NextRequest, NextResponse } from 'next/server';

const FLASK_API_URL = process.env.FLASK_API_URL || 'http://localhost:5050';

/** AI fix loop for a generated Java project (sandbox + AI); streams NDJSON. */
export async function POST(request: NextRequest) {
  try {
    const body = await request.json();

    if (!body.modern_source || !body.cobol_source) {
      return NextResponse.json({ error: 'modern_source and cobol_source are required' }, { status: 400 });
    }

    // Up to 3 AI rounds, each re-checked in the sandbox; allow up to 30 minutes
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 1800000);

    try {
      const response = await fetch(`${FLASK_API_URL}/api/transform/fix`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          modern_source: body.modern_source,
          cobol_source: body.cobol_source,
          ...(body.testing_mode && { testing_mode: true }),
        }),
        signal: controller.signal,
      });

      clearTimeout(timeout);

      if (!response.ok) {
        const error = await response.json().catch(() => ({ error: 'Fixing with AI failed. Please try again.' }));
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
        return NextResponse.json({ error: 'Fixing took too long. Please try again.' }, { status: 504 });
      }
      throw err;
    }
  } catch (err) {
    console.error('Fix proxy error:', err);
    return NextResponse.json({ error: 'Fixing with AI failed. Please try again.' }, { status: 500 });
  }
}
