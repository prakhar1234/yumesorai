/* ── Shared COBOL file reading utilities ── */

/** COBOL-relevant file extensions */
export const COBOL_RE = /\.(cbl|cob|cpy|jcl|prc|inc|cobol|pli|asm|bms)$/i;

/* ── Minimal ZIP extractor (no dependencies) ── */

export async function inflateRaw(compressed: Uint8Array): Promise<Uint8Array> {
  const formats = ['deflate-raw', 'raw'] as const;
  for (const fmt of formats) {
    try {
      // eslint-disable-next-line @typescript-eslint/no-explicit-any
      const ds = new DecompressionStream(fmt as any);
      const writer = ds.writable.getWriter();
      writer.write(compressed as unknown as BufferSource).catch(() => {});
      writer.close().catch(() => {});
      const reader = ds.readable.getReader();
      const chunks: Uint8Array[] = [];
      for (;;) {
        const { value, done } = await reader.read();
        if (value) chunks.push(value);
        if (done) break;
      }
      const totalLen = chunks.reduce((s, c) => s + c.length, 0);
      const result = new Uint8Array(totalLen);
      let pos = 0;
      for (const chunk of chunks) { result.set(chunk, pos); pos += chunk.length; }
      return result;
    } catch {
      continue;
    }
  }
  throw new Error('Deflate decompression not supported');
}

export async function extractZipEntries(buffer: ArrayBuffer): Promise<{ path: string; file: File }[]> {
  const bytes = new Uint8Array(buffer);
  const view = new DataView(buffer);
  const entries: { path: string; file: File }[] = [];

  // Find End of Central Directory record (search from end)
  let eocdOffset = -1;
  for (let i = bytes.length - 22; i >= Math.max(0, bytes.length - 65557); i--) {
    if (view.getUint32(i, true) === 0x06054b50) { eocdOffset = i; break; }
  }
  if (eocdOffset === -1) throw new Error('Invalid ZIP');

  const centralDirOffset = view.getUint32(eocdOffset + 16, true);
  const entryCount = view.getUint16(eocdOffset + 10, true);
  const decoder = new TextDecoder();

  let offset = centralDirOffset;
  for (let i = 0; i < entryCount; i++) {
    if (offset + 46 > bytes.length) break;
    if (view.getUint32(offset, true) !== 0x02014b50) break;

    const compressionMethod = view.getUint16(offset + 10, true);
    const compressedSize = view.getUint32(offset + 20, true);
    const nameLen = view.getUint16(offset + 28, true);
    const extraLen = view.getUint16(offset + 30, true);
    const commentLen = view.getUint16(offset + 32, true);
    const localHeaderOffset = view.getUint32(offset + 42, true);

    const nameBytes = bytes.slice(offset + 46, offset + 46 + nameLen);
    const fileName = decoder.decode(nameBytes);

    // Skip directories and empty files
    if (!fileName.endsWith('/') && compressedSize > 0) {
      try {
        // Read from local file header
        const localNameLen = view.getUint16(localHeaderOffset + 26, true);
        const localExtraLen = view.getUint16(localHeaderOffset + 28, true);
        const dataOffset = localHeaderOffset + 30 + localNameLen + localExtraLen;

        let fileData: Uint8Array;
        if (compressionMethod === 0) {
          // Stored (no compression)
          fileData = bytes.slice(dataOffset, dataOffset + compressedSize);
        } else if (compressionMethod === 8) {
          // Deflate
          const compressed = bytes.slice(dataOffset, dataOffset + compressedSize);
          fileData = await inflateRaw(compressed);
        } else {
          // Unsupported compression — skip
          offset += 46 + nameLen + extraLen + commentLen;
          continue;
        }

        const blob = new Blob([fileData.buffer as ArrayBuffer]);
        const baseName = fileName.split('/').pop() || fileName;
        const file = new File([blob], baseName, { type: 'application/octet-stream' });
        entries.push({ path: fileName, file });
      } catch {
        // Skip files that fail to decompress
      }
    }

    offset += 46 + nameLen + extraLen + commentLen;
  }

  return entries;
}

/**
 * Read a list of {path, file} entries, filter to COBOL files, and return their contents.
 * Skips hidden files, node_modules, .git, files > 1MB, and non-COBOL extensions.
 */
export async function processSourceFiles(
  entries: { path: string; file: File }[],
): Promise<{ files: { path: string; content: string }[]; totalScanned: number }> {
  let totalScanned = 0;
  const readPromises: Promise<{ path: string; content: string } | null>[] = [];

  for (const { path, file } of entries) {
    // Skip hidden files/dirs, node_modules, .git, etc.
    if (/\/(\.git|node_modules|__pycache__|\.DS_Store)(\/|$)/.test('/' + path)) continue;
    if (file.name.startsWith('.')) continue;
    if (file.size > 1024 * 1024) continue; // skip files > 1MB

    totalScanned++;

    // Only accept COBOL-relevant files
    if (!COBOL_RE.test(file.name)) continue;

    readPromises.push(
      new Promise((resolve) => {
        const reader = new FileReader();
        reader.onload = () => {
          if (typeof reader.result === 'string') {
            resolve({ path, content: reader.result });
          } else {
            resolve(null);
          }
        };
        reader.onerror = () => resolve(null);
        reader.readAsText(file);
      })
    );
  }

  const results = await Promise.all(readPromises);
  const files = results.filter((f): f is { path: string; content: string } => f !== null);
  return { files, totalScanned };
}
