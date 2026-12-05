// The S3 client for team backups (#162, ARCH §6.12): Signature Version 4
// against AWS's own published examples, the URLs for AWS, Wasabi, and R2,
// and the four requests, with fetch faked.
import { describe, expect, it } from 'vitest';
import { amzDate, parseListResponse, S3Error, S3Store, signRequest, uriEncode } from '../../src/backups/s3.js';

// AWS's example credentials and day, from "Signature Calculations for the
// Authorization Header" in the Amazon S3 API reference.
const EXAMPLE = {
  region: 'us-east-1',
  accessKeyId: 'AKIAIOSFODNN7EXAMPLE',
  secretAccessKey: 'wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY',
  now: new Date('2013-05-24T00:00:00Z'),
};
const EMPTY_SHA = 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855';

const signatureOf = (headers: Record<string, string>) => /Signature=([0-9a-f]+)/.exec(headers.authorization)![1];

describe('Signature Version 4 (AWS examples)', () => {
  it('signs GET Object as AWS does', () => {
    const headers = signRequest({
      ...EXAMPLE,
      method: 'GET',
      url: new URL('https://examplebucket.s3.amazonaws.com/test.txt'),
      headers: { Range: 'bytes=0-9' },
    });
    expect(headers['x-amz-content-sha256']).toBe(EMPTY_SHA);
    expect(headers['x-amz-date']).toBe('20130524T000000Z');
    expect(headers.authorization).toBe(
      'AWS4-HMAC-SHA256 Credential=AKIAIOSFODNN7EXAMPLE/20130524/us-east-1/s3/aws4_request, ' +
        'SignedHeaders=host;range;x-amz-content-sha256;x-amz-date, ' +
        'Signature=f0e8bdb87c964420e857bd35b5d6ed310bd44f0170aba48dd91039c6036bdb41',
    );
  });

  it('signs PUT Object, encoding the key once', () => {
    const headers = signRequest({
      ...EXAMPLE,
      method: 'PUT',
      url: new URL(`https://examplebucket.s3.amazonaws.com/${uriEncode('test$file.text', true)}`),
      headers: { Date: 'Fri, 24 May 2013 00:00:00 GMT', 'x-amz-storage-class': 'REDUCED_REDUNDANCY' },
      body: Buffer.from('Welcome to Amazon S3.'),
    });
    expect(headers['x-amz-content-sha256']).toBe('44ce7dd67c959e0d3524ffac1771dfbba87d2b6b4b4e99e42034a8b803f8b072');
    expect(signatureOf(headers)).toBe('98ad721746da40c64f1a55b78f14c238d841ea1380cd77a1b5971af0ece108bd');
  });

  it('signs GET Bucket lifecycle, a query with no value', () => {
    const headers = signRequest({
      ...EXAMPLE,
      method: 'GET',
      url: new URL('https://examplebucket.s3.amazonaws.com/?lifecycle'),
    });
    expect(signatureOf(headers)).toBe('fea454ca298b7da1c68078a5d1bdbfbbe0d65c699e0f91ac7a200a0136783543');
  });

  it('signs GET Bucket (list objects), sorting the query', () => {
    const headers = signRequest({
      ...EXAMPLE,
      method: 'GET',
      url: new URL('https://examplebucket.s3.amazonaws.com/?prefix=J&max-keys=2'),
    });
    expect(signatureOf(headers)).toBe('34b48302e7b5fa45bde8084f4b7868a86f0a534bc59db6670ed5711ef69dc6f7');
  });

  it('encodes as RFC 3986 asks', () => {
    expect(uriEncode("a b!*'()~")).toBe('a%20b%21%2A%27%28%29~');
    expect(uriEncode('battleplan-prod/teams/g1/x.bpb', true)).toBe('battleplan-prod/teams/g1/x.bpb');
    expect(uriEncode('a/b')).toBe('a%2Fb');
    expect(amzDate(new Date('2026-12-05T22:07:00.123Z'))).toBe('20261205T220700Z');
  });
});

describe('list answers', () => {
  it('reads objects, prefixes, and the next page', () => {
    const xml = `<?xml version="1.0" encoding="UTF-8"?>
<ListBucketResult><IsTruncated>true</IsTruncated>
<Contents><Key>p/a&amp;b.bpb</Key><LastModified>2026-12-05T08:00:00.000Z</LastModified><Size>120</Size></Contents>
<Contents><Key>p/c.idx</Key><LastModified>2026-12-05T08:00:01.000Z</LastModified><Size>9</Size></Contents>
<CommonPrefixes><Prefix>p/teams/</Prefix></CommonPrefixes>
<NextContinuationToken>tok/en=</NextContinuationToken></ListBucketResult>`;
    expect(parseListResponse(xml)).toEqual({
      objects: [
        { key: 'p/a&b.bpb', size: 120, lastModified: '2026-12-05T08:00:00.000Z' },
        { key: 'p/c.idx', size: 9, lastModified: '2026-12-05T08:00:01.000Z' },
      ],
      prefixes: ['p/teams/'],
      next: 'tok/en=',
    });
    expect(parseListResponse('<ListBucketResult><IsTruncated>false</IsTruncated></ListBucketResult>')).toEqual({
      objects: [],
      prefixes: [],
      next: null,
    });
  });
});

describe('S3Store', () => {
  const at = { region: 'us-east-2', bucket: 'bp-backups', accessKeyId: 'AK', secretAccessKey: 'SK' };

  it('puts the bucket in the host on AWS and in the path elsewhere', () => {
    expect(new S3Store({ ...at, endpoint: 'https://s3.us-east-2.amazonaws.com' }).url('a/b.bpb').href).toBe(
      'https://bp-backups.s3.us-east-2.amazonaws.com/a/b.bpb',
    );
    expect(new S3Store({ ...at, endpoint: 'https://s3.us-east-1.wasabisys.com' }).url('a/b.bpb').href).toBe(
      'https://s3.us-east-1.wasabisys.com/bp-backups/a/b.bpb',
    );
    expect(new S3Store({ ...at, endpoint: 'https://acct.r2.cloudflarestorage.com', pathStyle: true }).url().href).toBe(
      'https://acct.r2.cloudflarestorage.com/bp-backups/',
    );
    expect(new S3Store({ ...at, endpoint: 'https://s3.us-east-2.amazonaws.com', pathStyle: true }).url('k').href).toBe(
      'https://s3.us-east-2.amazonaws.com/bp-backups/k',
    );
  });

  /** A fetch that answers from [objects] and records each request. */
  function fakeS3(objects: Map<string, Buffer>, status?: number) {
    const sent: { method: string; url: string; headers: Record<string, string> }[] = [];
    const fetcher = (async (input: URL | string, init?: RequestInit) => {
      const url = new URL(String(input));
      const method = init?.method ?? 'GET';
      sent.push({ method, url: url.href, headers: init?.headers as Record<string, string> });
      if (status) return new Response('<Error><Code>AccessDenied</Code></Error>', { status });
      const key = decodeURIComponent(url.pathname.replace(/^\/bp-backups\/?/, ''));
      if (method === 'PUT') {
        objects.set(key, Buffer.from(init!.body as Uint8Array));
        return new Response('');
      }
      if (method === 'DELETE') {
        const had = objects.delete(key);
        return had ? new Response(null, { status: 204 }) : new Response('', { status: 404 });
      }
      if (url.searchParams.get('list-type') === '2') {
        const prefix = url.searchParams.get('prefix') ?? '';
        const keys = [...objects.keys()].filter((k) => k.startsWith(prefix)).sort();
        // Two to a page, so paging is used.
        const start = Number(url.searchParams.get('continuation-token') ?? 0);
        const page = keys.slice(start, start + 2);
        const more = start + 2 < keys.length;
        return new Response(
          `<ListBucketResult><IsTruncated>${more}</IsTruncated>${page
            .map((k) => `<Contents><Key>${k}</Key><Size>${objects.get(k)!.length}</Size><LastModified>x</LastModified></Contents>`)
            .join('')}${more ? `<NextContinuationToken>${start + 2}</NextContinuationToken>` : ''}</ListBucketResult>`,
        );
      }
      const body = objects.get(key);
      return body ? new Response(new Uint8Array(body)) : new Response('<Error><Code>NoSuchKey</Code></Error>', { status: 404 });
    }) as typeof fetch;
    return { fetcher, sent };
  }

  it('puts, gets, lists across pages, and deletes', async () => {
    const objects = new Map<string, Buffer>();
    const { fetcher, sent } = fakeS3(objects);
    const store = new S3Store({ ...at, endpoint: 'https://s3.us-east-1.wasabisys.com' }, fetcher);
    await store.put('env/teams/g1/a.bpb', Buffer.from('one'));
    await store.put('env/teams/g1/b.bpb', Buffer.from('two'));
    await store.put('env/teams/g2/c.bpb', Buffer.from('three'));
    expect((await store.get('env/teams/g1/a.bpb'))?.toString()).toBe('one');
    expect(await store.get('env/teams/nope')).toBeNull();
    const listed = await store.list('env/teams/');
    expect(listed.objects.map((o) => o.key)).toEqual(['env/teams/g1/a.bpb', 'env/teams/g1/b.bpb', 'env/teams/g2/c.bpb']);
    expect(listed.objects[2].size).toBe(5);
    await store.delete('env/teams/g1/a.bpb');
    // One that's gone already is fine.
    await store.delete('env/teams/g1/a.bpb');
    expect([...objects.keys()]).toEqual(['env/teams/g1/b.bpb', 'env/teams/g2/c.bpb']);
    // Every request is signed, and none sends the host itself.
    for (const s of sent) {
      expect(s.headers.authorization).toMatch(/^AWS4-HMAC-SHA256 Credential=AK\/\d{8}\/us-east-2\/s3\/aws4_request/);
      expect(s.headers.host).toBeUndefined();
    }
  });

  it("throws S3's error code, never the key or the secret", async () => {
    const store = new S3Store({ ...at, endpoint: 'https://s3.us-east-2.amazonaws.com' }, fakeS3(new Map(), 403).fetcher);
    const failed = await store.put('k', Buffer.from('x')).catch((e: unknown) => e);
    expect(failed).toBeInstanceOf(S3Error);
    expect((failed as S3Error).message).toBe('S3 403 AccessDenied');
    await expect(store.get('k')).rejects.toThrow('S3 403');
    await expect(store.list('p/', '/')).rejects.toThrow('S3 403');
    await expect(store.delete('k')).rejects.toThrow('S3 403');
  });
});
