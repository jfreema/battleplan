// A small client for S3-compatible object storage (ARCH §6.12, #162): AWS
// S3, Wasabi, and Cloudflare R2 all speak the same API, signed with AWS
// Signature Version 4. Only the four calls the team backups make: put, get,
// list, and delete one object. Written here rather than taken from the AWS
// SDK, which would add about a hundred packages for these four requests.
import { createHash, createHmac } from 'node:crypto';

/** Where the backups go and the key that writes there (the BACKUPS secret, config.ts). */
export interface S3Location {
  /** https://s3.us-east-2.amazonaws.com, https://s3.us-east-1.wasabisys.com, https://<account>.r2.cloudflarestorage.com */
  endpoint: string;
  /** The bucket's region: us-east-2, us-east-1; R2's is "auto". */
  region: string;
  bucket: string;
  accessKeyId: string;
  secretAccessKey: string;
  /**
   * Whether the bucket goes in the path (https://host/bucket/key) rather
   * than the host name (https://bucket.host/key). AWS wants the host name;
   * Wasabi and R2 take either, and the path needs no wildcard certificate.
   */
  pathStyle?: boolean;
}

/** One object a list found. */
export interface ObjectInfo {
  key: string;
  size: number;
  lastModified: string;
}

/** What a list returned: the objects, and with a delimiter, the "folders" under the prefix. */
export interface ListResult {
  objects: ObjectInfo[];
  prefixes: string[];
}

/**
 * Where backups are kept (ARCH §6.12). The S3 client below in production;
 * the tests keep objects in memory.
 */
export interface ObjectStore {
  put(key: string, body: Buffer): Promise<void>;
  /** The object, or null when there's none. */
  get(key: string): Promise<Buffer | null>;
  /** Every object under [prefix]; with [delimiter], what's one level down only. */
  list(prefix: string, delimiter?: string): Promise<ListResult>;
  /** Deletes the object; one that's already gone is fine. */
  delete(key: string): Promise<void>;
}

const sha256Hex = (data: string | Buffer) => createHash('sha256').update(data).digest('hex');
const hmac = (key: string | Buffer, data: string) => createHmac('sha256', key).update(data).digest();

/** RFC 3986 encoding, as Signature Version 4 wants it: only A-Z a-z 0-9 - _ . ~ stay as they are. */
export function uriEncode(value: string, keepSlash = false): string {
  const encoded = encodeURIComponent(value).replace(/[!'()*]/g, (c) => `%${c.charCodeAt(0).toString(16).toUpperCase()}`);
  return keepSlash ? encoded.replace(/%2F/g, '/') : encoded;
}

/** 20130524T000000Z */
export function amzDate(at: Date): string {
  return at.toISOString().replace(/[-:]/g, '').replace(/\.\d{3}/, '');
}

export interface SignInput {
  method: string;
  url: URL;
  /** Headers to send and sign, beyond host, x-amz-date, and x-amz-content-sha256, which this adds. */
  headers?: Record<string, string>;
  body?: Buffer;
  region: string;
  accessKeyId: string;
  secretAccessKey: string;
  now?: Date;
  /** The payload's SHA-256 in hex, when it's already known (the tests' vectors). */
  payloadHash?: string;
}

/**
 * Signs a request with AWS Signature Version 4 for S3: returns the headers
 * to send, Authorization included. Every header given is signed.
 */
export function signRequest(input: SignInput): Record<string, string> {
  const now = input.now ?? new Date();
  const stamp = amzDate(now);
  const day = stamp.slice(0, 8);
  const payloadHash = input.payloadHash ?? sha256Hex(input.body ?? Buffer.alloc(0));
  const headers: Record<string, string> = {
    ...Object.fromEntries(Object.entries(input.headers ?? {}).map(([k, v]) => [k.toLowerCase(), v.trim()])),
    host: input.url.host,
    'x-amz-content-sha256': payloadHash,
    'x-amz-date': stamp,
  };
  const names = Object.keys(headers).sort();
  const canonicalHeaders = names.map((n) => `${n}:${headers[n]}\n`).join('');
  const signedHeaders = names.join(';');
  // The path as given, each segment encoded once (S3 doesn't encode twice).
  const path = uriEncode(decodeURIComponent(input.url.pathname), true) || '/';
  const query = [...input.url.searchParams.entries()]
    .map(([k, v]) => [uriEncode(k), uriEncode(v)])
    .sort(([a, x], [b, y]) => (a < b ? -1 : a > b ? 1 : x < y ? -1 : x > y ? 1 : 0))
    .map(([k, v]) => `${k}=${v}`)
    .join('&');
  const canonicalRequest = [input.method, path, query, canonicalHeaders, signedHeaders, payloadHash].join('\n');
  const scope = `${day}/${input.region}/s3/aws4_request`;
  const toSign = ['AWS4-HMAC-SHA256', stamp, scope, sha256Hex(canonicalRequest)].join('\n');
  const key = hmac(hmac(hmac(hmac(`AWS4${input.secretAccessKey}`, day), input.region), 's3'), 'aws4_request');
  const signature = createHmac('sha256', key).update(toSign).digest('hex');
  return {
    ...headers,
    authorization: `AWS4-HMAC-SHA256 Credential=${input.accessKeyId}/${scope}, SignedHeaders=${signedHeaders}, Signature=${signature}`,
  };
}

/** The text of an XML element, with its five entities read back. */
function xmlText(s: string): string {
  return s
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&apos;/g, "'")
    .replace(/&amp;/g, '&');
}

/** Every <[tag]> in [xml], in order, as text. */
function xmlAll(xml: string, tag: string): string[] {
  return [...xml.matchAll(new RegExp(`<${tag}>([\\s\\S]*?)</${tag}>`, 'g'))].map((m) => m[1]);
}

/** A ListObjectsV2 answer: the objects, the common prefixes, and the token for the next page. */
export function parseListResponse(xml: string): ListResult & { next: string | null } {
  const objects = xmlAll(xml, 'Contents').map((c) => ({
    key: xmlText(xmlAll(c, 'Key')[0] ?? ''),
    size: Number(xmlAll(c, 'Size')[0] ?? 0),
    lastModified: xmlAll(c, 'LastModified')[0] ?? '',
  }));
  const prefixes = xmlAll(xml, 'CommonPrefixes').map((p) => xmlText(xmlAll(p, 'Prefix')[0] ?? ''));
  const truncated = (xmlAll(xml, 'IsTruncated')[0] ?? '').trim() === 'true';
  const next = truncated ? xmlText(xmlAll(xml, 'NextContinuationToken')[0] ?? '') || null : null;
  return { objects, prefixes, next };
}

/** A failed S3 request: its status and S3's error code, never the key. */
export class S3Error extends Error {
  constructor(
    readonly status: number,
    readonly code: string,
  ) {
    super(`S3 ${status} ${code}`);
  }
}

/** An [ObjectStore] on S3-compatible storage. */
export class S3Store implements ObjectStore {
  constructor(
    private readonly at: S3Location,
    private readonly fetcher: typeof fetch = fetch,
    private readonly timeoutMs = 60_000,
  ) {}

  /** The URL for [key] (or the bucket, for a list), path style or host style. */
  url(key = ''): URL {
    const endpoint = new URL(this.at.endpoint);
    const path = key ? `/${uriEncode(key, true)}` : '/';
    if (this.pathStyle()) return new URL(`${endpoint.origin}/${this.at.bucket}${path}`);
    return new URL(`${endpoint.protocol}//${this.at.bucket}.${endpoint.host}${path}`);
  }

  private pathStyle(): boolean {
    if (this.at.pathStyle !== undefined) return this.at.pathStyle;
    // AWS wants the bucket in the host name; the others take the path.
    return !new URL(this.at.endpoint).hostname.endsWith('amazonaws.com');
  }

  private async send(method: string, url: URL, body?: Buffer): Promise<Response> {
    const headers = signRequest({
      method,
      url,
      body,
      region: this.at.region,
      accessKeyId: this.at.accessKeyId,
      secretAccessKey: this.at.secretAccessKey,
    });
    // fetch sets host itself.
    delete headers.host;
    return this.fetcher(url, {
      method,
      headers: body ? { ...headers, 'content-type': 'application/octet-stream' } : headers,
      body: body ? new Uint8Array(body) : undefined,
      signal: AbortSignal.timeout(this.timeoutMs),
    });
  }

  private static async fail(response: Response): Promise<never> {
    const text = await response.text().catch(() => '');
    throw new S3Error(response.status, xmlAll(text, 'Code')[0] ?? response.statusText);
  }

  async put(key: string, body: Buffer): Promise<void> {
    const response = await this.send('PUT', this.url(key), body);
    if (!response.ok) await S3Store.fail(response);
    await response.arrayBuffer();
  }

  async get(key: string): Promise<Buffer | null> {
    const response = await this.send('GET', this.url(key));
    if (response.status === 404) {
      await response.arrayBuffer();
      return null;
    }
    if (!response.ok) await S3Store.fail(response);
    return Buffer.from(await response.arrayBuffer());
  }

  async list(prefix: string, delimiter?: string): Promise<ListResult> {
    const out: ListResult = { objects: [], prefixes: [] };
    let token: string | null = null;
    do {
      const url = this.url();
      url.searchParams.set('list-type', '2');
      url.searchParams.set('prefix', prefix);
      if (delimiter) url.searchParams.set('delimiter', delimiter);
      if (token) url.searchParams.set('continuation-token', token);
      const response = await this.send('GET', url);
      if (!response.ok) await S3Store.fail(response);
      const page = parseListResponse(await response.text());
      out.objects.push(...page.objects);
      out.prefixes.push(...page.prefixes);
      token = page.next;
    } while (token);
    return out;
  }

  async delete(key: string): Promise<void> {
    const response = await this.send('DELETE', this.url(key));
    if (!response.ok && response.status !== 404) await S3Store.fail(response);
    await response.arrayBuffer();
  }
}
