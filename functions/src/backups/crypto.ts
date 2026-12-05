// Sealing what goes to backup storage (ARCH §6.12, #162): AES-256-GCM with
// the key in the BACKUPS secret, so the storage company holds only data it
// can't read, and a changed byte fails to open rather than restoring wrong.
import { createCipheriv, createDecipheriv, createHash, randomBytes } from 'node:crypto';
import { gunzipSync, gzipSync } from 'node:zlib';

/** "BPB1": BattlePlan backup, format 1. */
const MAGIC = Buffer.from('BPB1');
const FLAG_GZIP = 1;
const IV_BYTES = 12;
const TAG_BYTES = 16;

/**
 * [plain] encrypted with [key]: the magic, a flags byte, the IV, the
 * ciphertext, then GCM's tag. The magic and flags are authenticated too.
 * [gzip] compresses first: worth it for JSON, not for photos.
 */
export function seal(plain: Buffer, key: Buffer, gzip = false): Buffer {
  const header = Buffer.concat([MAGIC, Buffer.from([gzip ? FLAG_GZIP : 0])]);
  const iv = randomBytes(IV_BYTES);
  const cipher = createCipheriv('aes-256-gcm', key, iv);
  cipher.setAAD(header);
  const body = Buffer.concat([cipher.update(gzip ? gzipSync(plain) : plain), cipher.final()]);
  return Buffer.concat([header, iv, body, cipher.getAuthTag()]);
}

/** What [seal] sealed, or throws when the key is wrong or a byte changed. */
export function open(sealed: Buffer, key: Buffer): Buffer {
  if (sealed.length < MAGIC.length + 1 + IV_BYTES + TAG_BYTES || !sealed.subarray(0, MAGIC.length).equals(MAGIC)) {
    throw new Error('not-a-backup');
  }
  const header = sealed.subarray(0, MAGIC.length + 1);
  const iv = sealed.subarray(header.length, header.length + IV_BYTES);
  const tag = sealed.subarray(sealed.length - TAG_BYTES);
  const decipher = createDecipheriv('aes-256-gcm', key, iv);
  decipher.setAAD(header);
  decipher.setAuthTag(tag);
  const body = Buffer.concat([decipher.update(sealed.subarray(header.length + IV_BYTES, sealed.length - TAG_BYTES)), decipher.final()]);
  return header[MAGIC.length] & FLAG_GZIP ? gunzipSync(body) : body;
}

/** [value] as gzipped JSON, sealed. */
export function sealJson(value: unknown, key: Buffer): Buffer {
  return seal(Buffer.from(JSON.stringify(value)), key, true);
}

/** What [sealJson] sealed. */
export function openJson<T>(sealed: Buffer, key: Buffer): T {
  return JSON.parse(open(sealed, key).toString('utf8')) as T;
}

/** MD5 in hex, as a backed-up file's name (Storage keeps each file's MD5). */
export function md5Hex(data: Buffer): string {
  return createHash('md5').update(data).digest('hex');
}
