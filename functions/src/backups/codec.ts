// Firestore documents as plain JSON and back (#162): a backup is JSON, and
// Firestore has types JSON doesn't (timestamps, places, bytes, references,
// and numbers JSON can't write). Each becomes a small tagged object, so a
// restore writes back exactly what was read.
import { DocumentReference, GeoPoint, Timestamp } from 'firebase-admin/firestore';
import { db } from '../shared/admin.js';

/** The tag's key; no field of ours starts with "__". */
const TAG = '__bp';

type Json = null | boolean | number | string | Json[] | { [key: string]: Json };

/** [value], from a Firestore read, as JSON. */
export function encodeValue(value: unknown): Json {
  if (value === null || value === undefined) return null;
  if (typeof value === 'string' || typeof value === 'boolean') return value;
  if (typeof value === 'number') {
    return Number.isFinite(value) ? value : { [TAG]: 'num', v: String(value) };
  }
  if (value instanceof Timestamp) return { [TAG]: 'ts', s: value.seconds, n: value.nanoseconds };
  if (value instanceof GeoPoint) return { [TAG]: 'geo', lat: value.latitude, lng: value.longitude };
  if (value instanceof DocumentReference) return { [TAG]: 'ref', path: value.path };
  if (value instanceof Uint8Array) return { [TAG]: 'bytes', b64: Buffer.from(value).toString('base64') };
  if (Array.isArray(value)) return value.map(encodeValue);
  if (typeof value === 'object') {
    const out: { [key: string]: Json } = {};
    for (const [k, v] of Object.entries(value as Record<string, unknown>)) out[k] = encodeValue(v);
    return out;
  }
  throw new Error(`Can't back up a ${typeof value}`);
}

/** What [encodeValue] wrote, as Firestore writes it. */
export function decodeValue(value: unknown): unknown {
  if (value === null || typeof value !== 'object') return value;
  if (Array.isArray(value)) return value.map(decodeValue);
  const o = value as Record<string, unknown>;
  switch (o[TAG]) {
    case 'ts':
      return new Timestamp(Number(o.s), Number(o.n));
    case 'geo':
      return new GeoPoint(Number(o.lat), Number(o.lng));
    case 'ref':
      return db().doc(String(o.path));
    case 'bytes':
      return Buffer.from(String(o.b64), 'base64');
    case 'num':
      return Number(o.v);
    default: {
      const out: Record<string, unknown> = {};
      for (const [k, v] of Object.entries(o)) out[k] = decodeValue(v);
      return out;
    }
  }
}

/**
 * Applies [fn] to every string in encoded [value] and every key of its
 * maps; a reference's path counts as a string, other tagged values are
 * left as they are.
 */
export function mapStrings(value: unknown, fn: (s: string) => string): unknown {
  if (typeof value === 'string') return fn(value);
  if (value === null || typeof value !== 'object') return value;
  if (Array.isArray(value)) return value.map((v) => mapStrings(v, fn));
  const o = value as Record<string, unknown>;
  if (o[TAG] === 'ref') return { ...o, path: fn(String(o.path)) };
  if (typeof o[TAG] === 'string') return value;
  const out: Record<string, unknown> = {};
  for (const [k, v] of Object.entries(o)) out[fn(k)] = mapStrings(v, fn);
  return out;
}
