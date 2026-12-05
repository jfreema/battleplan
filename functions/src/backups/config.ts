// Where team backups go, and the key that seals them (ARCH §6.12, #162).
// One secret, BACKUPS, holds both, as JSON written by
// tools/setup_backups.sh. It's read when a backup runs, not declared on
// the functions: a declared secret that doesn't exist yet stops every
// deploy, and backups start only once the owner has made the bucket. Until
// then the Super Admin Panel says they aren't set up, and the nightly job
// does nothing.
import { logger } from 'firebase-functions/v2';
import { z } from 'zod';
import { projectId } from '../shared/project.js';
import { type ObjectStore, S3Store } from './s3.js';

/** The secret's name in Secret Manager, in each project. */
export const BACKUPS_SECRET = 'BACKUPS';

export const BackupSettings = z.object({
  /** What the panel calls it: "Amazon S3", "Wasabi", "Cloudflare R2". */
  provider: z.string().max(40).default('S3'),
  endpoint: z.url().refine((u) => u.startsWith('https://') || u.startsWith('http://127.0.0.1') || u.startsWith('http://localhost'), {
    message: 'https only',
  }),
  region: z.string().min(1).max(40).default('us-east-1'),
  bucket: z.string().regex(/^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$/),
  accessKeyId: z.string().min(1).max(200),
  secretAccessKey: z.string().min(1).max(200),
  pathStyle: z.boolean().optional(),
  /** AES-256 key, base64: 32 random bytes. The same in every environment that restores another's backups. */
  encryptionKey: z
    .string()
    .refine((k) => Buffer.from(k, 'base64').length === 32, { message: 'encryptionKey must be 32 bytes, base64' }),
});
export type BackupSettings = z.infer<typeof BackupSettings>;

/** What backups run with: the store, the key, and what the panel shows. */
export interface Backups {
  store: ObjectStore;
  key: Buffer;
  provider: string;
  bucket: string;
  endpointHost: string;
}

let override: Backups | null | undefined;
let cached: { at: number; value: Backups | null } | null = null;
const CACHE_MS = 5 * 60_000;
/** Not set up yet: asked again a minute later, so setting it up shows soon. */
const MISSING_CACHE_MS = 60_000;

/** For tests: backups to use, or null for "not set up"; undefined goes back to the secret. */
export function setBackupsForTests(value: Backups | null | undefined): void {
  override = value;
  cached = null;
}

/** [settings] as backups run with them. */
export function backupsFrom(settings: BackupSettings, fetcher: typeof fetch = fetch): Backups {
  return {
    store: new S3Store(settings, fetcher),
    key: Buffer.from(settings.encryptionKey, 'base64'),
    provider: settings.provider,
    bucket: settings.bucket,
    endpointHost: new URL(settings.endpoint).host,
  };
}

/**
 * The secret's JSON, or null when there's none (or this function may not
 * read it). The access token comes from the metadata server, as on any
 * Google Cloud runtime; the emulators have none, so locally the
 * `BACKUPS_CONFIG` environment variable stands in.
 */
async function readSecret(fetcher: typeof fetch): Promise<string | null> {
  if (process.env.BACKUPS_CONFIG) return process.env.BACKUPS_CONFIG;
  try {
    const token = await fetcher('http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token', {
      headers: { 'Metadata-Flavor': 'Google' },
      signal: AbortSignal.timeout(5000),
    });
    if (!token.ok) return null;
    const { access_token: accessToken } = (await token.json()) as { access_token: string };
    const response = await fetcher(
      `https://secretmanager.googleapis.com/v1/projects/${projectId()}/secrets/${BACKUPS_SECRET}/versions/latest:access`,
      { headers: { authorization: `Bearer ${accessToken}` }, signal: AbortSignal.timeout(10_000) },
    );
    // 404: no secret yet; 403: the functions' account can't read it yet.
    if (response.status === 404 || response.status === 403) {
      await response.arrayBuffer();
      return null;
    }
    if (!response.ok) throw new Error(`Secret Manager ${response.status}`);
    const body = (await response.json()) as { payload?: { data?: string } };
    return Buffer.from(body.payload?.data ?? '', 'base64').toString('utf8');
  } catch (e) {
    logger.warn('backups_secret_unreadable', { error: String(e) });
    return null;
  }
}

/**
 * The backups this project runs, or null when they aren't set up. Kept
 * five minutes in the instance (a minute when missing). A secret that
 * doesn't parse is logged, never shown: it holds keys.
 */
export async function loadBackups(fetcher: typeof fetch = fetch, now = Date.now()): Promise<Backups | null> {
  if (override !== undefined) return override;
  if (cached && now - cached.at < (cached.value ? CACHE_MS : MISSING_CACHE_MS)) return cached.value;
  const raw = await readSecret(fetcher);
  let value: Backups | null = null;
  if (raw) {
    try {
      value = backupsFrom(BackupSettings.parse(JSON.parse(raw)), fetcher);
    } catch (e) {
      const issues = e instanceof z.ZodError ? e.issues.map((i) => i.path.join('.')) : ['not JSON'];
      logger.error('backups_secret_invalid', { fields: issues });
    }
  }
  cached = { at: now, value };
  return value;
}
