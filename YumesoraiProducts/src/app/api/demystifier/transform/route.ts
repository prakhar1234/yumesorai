import http from 'node:http';
import https from 'node:https';
import { NextRequest, NextResponse } from 'next/server';

const FLASK_API_URL = process.env.FLASK_API_URL || 'http://localhost:5050';

// A large program can take ~6.5 min (up to 32,000 output tokens at ~90 tokens/s).
const TIMEOUT_MS = 600000;

class ProxyTimeout extends Error {}

/**
 * POST JSON and read the whole reply. Node's own http module is used instead of
 * fetch: fetch gives up after 300 s without response headers, and Flask sends
 * its headers only when the transform is finished.
 */
function postJson(url: string, body: string, timeoutMs: number): Promise<{ status: number; text: string }> {
  return new Promise((resolve, reject) => {
    const target = new URL(url);
    const lib = target.protocol === 'https:' ? https : http;
    let settled = false;
    const finish = (err: Error | null, value?: { status: number; text: string }) => {
      if (settled) return;
      settled = true;
      clearTimeout(timer);
      if (err) reject(err);
      else resolve(value!);
    };

    const req = lib.request(
      target,
      {
        method: 'POST',
        agent: false,
        headers: { 'Content-Type': 'application/json', 'Content-Length': Buffer.byteLength(body) },
      },
      res => {
        const chunks: Buffer[] = [];
        res.on('data', (chunk: Buffer) => chunks.push(chunk));
        res.on('end', () => finish(null, { status: res.statusCode ?? 500, text: Buffer.concat(chunks).toString('utf8') }));
        res.on('error', err => finish(err));
      }
    );
    const timer = setTimeout(() => {
      finish(new ProxyTimeout());
      req.destroy();
    }, timeoutMs);
    req.on('error', err => finish(err));
    req.end(body);
  });
}

export async function POST(request: NextRequest) {
  try {
    const body = await request.json();

    if (!body.program_content) {
      return NextResponse.json(
        { error: 'program_content is required' },
        { status: 400 }
      );
    }

    try {
      const response = await postJson(`${FLASK_API_URL}/api/transform`, JSON.stringify(body), TIMEOUT_MS);

      if (response.status < 200 || response.status >= 300) {
        let error: unknown;
        try {
          error = JSON.parse(response.text);
        } catch {
          error = { error: 'Flask API error' };
        }
        return NextResponse.json(error, { status: response.status });
      }

      return NextResponse.json(JSON.parse(response.text));
    } catch (err: unknown) {
      if (err instanceof ProxyTimeout) {
        return NextResponse.json(
          { error: 'Transformation timed out.' },
          { status: 504 }
        );
      }
      throw err;
    }
  } catch (err) {
    console.error('Transform proxy error:', err);
    return NextResponse.json(
      { error: 'Internal server error' },
      { status: 500 }
    );
  }
}
