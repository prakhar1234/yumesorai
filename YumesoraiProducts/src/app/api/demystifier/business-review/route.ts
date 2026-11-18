import { NextRequest, NextResponse } from 'next/server';

const FLASK_API_URL = process.env.FLASK_API_URL || 'http://localhost:5050';
const REVIEW_PROXY_TIMEOUT_MS = 120_000;

export async function POST(request: NextRequest) {
  try {
    const body = await request.json();

    if (!body.snippet) {
      return NextResponse.json(
        { error: 'snippet is required' },
        { status: 400 }
      );
    }

    // Flask stops the AI call at 110 s and returns what it has, so this
    // limit only fires if Flask itself is stuck.
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), REVIEW_PROXY_TIMEOUT_MS);

    try {
      const response = await fetch(`${FLASK_API_URL}/api/business-review`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(body),
        signal: controller.signal,
      });

      clearTimeout(timeout);

      if (!response.ok) {
        const error = await response.json().catch(() => ({ error: 'Flask API error' }));
        return NextResponse.json(error, { status: response.status });
      }

      const data = await response.json();
      return NextResponse.json(data);
    } catch (err: unknown) {
      clearTimeout(timeout);
      if (err instanceof Error && err.name === 'AbortError') {
        return NextResponse.json(
          { error: 'The review took longer than 120 s and was stopped. Select fewer lines and try again.' },
          { status: 504 }
        );
      }
      throw err;
    }
  } catch (err) {
    console.error('Business review proxy error:', err);
    return NextResponse.json(
      { error: 'Internal server error' },
      { status: 500 }
    );
  }
}
