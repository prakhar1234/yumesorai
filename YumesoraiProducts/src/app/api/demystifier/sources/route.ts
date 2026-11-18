import { NextRequest, NextResponse } from 'next/server';

const FLASK_API_URL = process.env.FLASK_API_URL || 'http://localhost:5050';

export async function POST(request: NextRequest) {
  try {
    const body = await request.json();

    if (!body.repo_url) {
      return NextResponse.json(
        { error: 'repo_url is required' },
        { status: 400 }
      );
    }

    const controller = new AbortController();
    // 60-second timeout for Flask to start answering (source fetching only, no LLM).
    // Cleared once headers arrive, so a large body is never cut off mid-stream.
    const timeout = setTimeout(() => controller.abort(), 60000);

    try {
      const response = await fetch(`${FLASK_API_URL}/api/sources`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', 'Accept-Encoding': 'gzip' },
        body: JSON.stringify(body),
        signal: controller.signal,
      });

      clearTimeout(timeout);

      if (!response.ok) {
        const error = await response.json().catch(() => ({ error: 'Flask API error' }));
        return NextResponse.json(error, { status: response.status });
      }

      // Stream the body through instead of parsing and rebuilding it (it can be hundreds of MB).
      // fetch has already decompressed it, so the upstream Content-Encoding and Content-Length
      // must not be forwarded. Next does not compress route-handler responses, so gzip it here.
      const headers: Record<string, string> = {
        'Content-Type': response.headers.get('content-type') || 'application/json',
        Vary: 'Accept-Encoding',
      };
      let stream = response.body;
      if (stream && /\bgzip\b/i.test(request.headers.get('accept-encoding') || '')) {
        stream = stream.pipeThrough(new CompressionStream('gzip'));
        headers['Content-Encoding'] = 'gzip';
      }
      return new Response(stream, { status: response.status, headers });
    } catch (err: unknown) {
      clearTimeout(timeout);
      if (err instanceof Error && err.name === 'AbortError') {
        return NextResponse.json(
          { error: 'Source fetching timed out.' },
          { status: 504 }
        );
      }
      throw err;
    }
  } catch (err) {
    console.error('Sources proxy error:', err);
    return NextResponse.json(
      { error: 'Internal server error' },
      { status: 500 }
    );
  }
}
