// Team backups' pieces (#162, ARCH §6.12): sealing, Firestore values as
// JSON, the backup IDs, swapping IDs for a copy, the owner after a
// restore, the restore mark, and reading the BACKUPS secret.
import { randomBytes } from 'node:crypto';
import { GeoPoint, Timestamp } from 'firebase-admin/firestore';
import { afterEach, describe, expect, it } from 'vitest';
import { backupIdOf, looksLikeUid, mapLimit, parseBackupId } from '../../src/backups/backup.js';
import { decodeValue, encodeValue, mapStrings } from '../../src/backups/codec.js';
import { backupsFrom, BackupSettings, loadBackups, setBackupsForTests } from '../../src/backups/config.js';
import { md5Hex, open, openJson, seal, sealJson } from '../../src/backups/crypto.js';
import { restoreWrite } from '../../src/backups/mark.js';
import { remapper, settleOwner } from '../../src/backups/restore.js';
import { notifiesTeam } from '../../src/documents/service.js';
import { eventNeedsFollowUp } from '../../src/schedule/service.js';
import { db } from '../../src/shared/admin.js';

describe('sealing', () => {
  const key = randomBytes(32);

  it('opens what it sealed, with or without gzip', () => {
    const text = Buffer.from('Pizza after the game?'.repeat(50));
    expect(open(seal(text, key, true), key)).toEqual(text);
    expect(open(seal(text, key), key)).toEqual(text);
    expect(seal(text, key, true).length).toBeLessThan(seal(text, key).length);
    expect(openJson(sealJson({ a: [1, 'b'] }, key), key)).toEqual({ a: [1, 'b'] });
    // A fresh IV each time.
    expect(seal(text, key).equals(seal(text, key))).toBe(false);
  });

  it('refuses the wrong key, a changed byte, and what isn’t a backup', () => {
    const sealed = seal(Buffer.from('secret'), key);
    expect(() => open(sealed, randomBytes(32))).toThrow();
    const changed = Buffer.from(sealed);
    changed[changed.length - 20] ^= 1;
    expect(() => open(changed, key)).toThrow();
    // The gzip flag is authenticated too.
    const flagged = Buffer.from(sealed);
    flagged[4] = 1;
    expect(() => open(flagged, key)).toThrow();
    expect(() => open(Buffer.from('hello world, not a backup at all'), key)).toThrow('not-a-backup');
  });

  it('names a file by its MD5', () => {
    expect(md5Hex(Buffer.from('abc'))).toBe('900150983cd24fb0d6963f7d28e17f72');
    expect(md5Hex(Buffer.from(''))).toBe('d41d8cd98f00b204e9800998ecf8427e');
  });
});

describe('Firestore values as JSON', () => {
  it('writes back exactly what was read', () => {
    const value = {
      at: new Timestamp(1764921600, 123000000),
      where: new GeoPoint(30.45, -91.18),
      raw: Buffer.from([1, 2, 3]),
      ref: db().doc('groups/g1'),
      odd: [Number.NaN, Number.POSITIVE_INFINITY],
      nested: { list: [1, 'two', null, true], empty: {} },
      gone: undefined,
    };
    const json = JSON.parse(JSON.stringify(encodeValue(value)));
    const back = decodeValue(json) as Record<string, unknown>;
    expect((back.at as Timestamp).isEqual(value.at)).toBe(true);
    expect((back.where as GeoPoint).isEqual(value.where)).toBe(true);
    expect(back.raw).toEqual(Buffer.from([1, 2, 3]));
    expect((back.ref as FirebaseFirestore.DocumentReference).path).toBe('groups/g1');
    expect(back.odd).toEqual([Number.NaN, Number.POSITIVE_INFINITY]);
    expect(back.nested).toEqual({ list: [1, 'two', null, true], empty: {} });
    expect(back.gone).toBeNull();
    expect(() => encodeValue(() => 1)).toThrow("Can't back up a function");
  });

  it('maps strings and keys, and references’ paths, but no other tagged value', () => {
    const encoded = encodeValue({ id: 'a', keyed: { a: 'x' }, at: new Timestamp(1, 0), ref: db().doc('groups/a') });
    const mapped = mapStrings(encoded, (s) => (s === 'a' ? 'b' : s.replace('groups/a', 'groups/b'))) as Record<string, unknown>;
    expect(mapped.id).toBe('b');
    expect(mapped.keyed).toEqual({ b: 'x' });
    expect(mapped.at).toEqual({ __bp: 'ts', s: 1, n: 0 });
    expect(mapped.ref).toEqual({ __bp: 'ref', path: 'groups/b' });
  });
});

describe('backup IDs', () => {
  it('say when and why, and nothing else parses', () => {
    const at = Date.parse('2026-12-05T08:00:00.123Z');
    expect(backupIdOf(at, 'nightly')).toBe('20261205T080000123Z-nightly');
    expect(parseBackupId('20261205T080000123Z-nightly')).toEqual({ takenAt: at, reason: 'nightly' });
    expect(parseBackupId('20261205T080000123Z-before-restore')?.reason).toBe('before-restore');
    expect(parseBackupId('20261205T080000123Z-whenever')).toBeNull();
    expect(parseBackupId('../../etc/passwd')).toBeNull();
    expect(parseBackupId('20261399T999999999Z-manual')).toBeNull();
  });

  it('counts only what can be an account', () => {
    expect(looksLikeUid('Xy12abc')).toBe(true);
    expect(looksLikeUid('system')).toBe(false);
    expect(looksLikeUid('groupme:123')).toBe(false);
    expect(looksLikeUid('')).toBe(false);
    expect(looksLikeUid(7)).toBe(false);
  });

  it('runs work a few at a time, in order', async () => {
    let running = 0;
    let most = 0;
    const out = await mapLimit([1, 2, 3, 4, 5], 2, async (n) => {
      most = Math.max(most, ++running);
      await new Promise((r) => setTimeout(r, 5));
      running--;
      return n * 2;
    });
    expect(out).toEqual([2, 4, 6, 8, 10]);
    expect(most).toBe(2);
    expect(await mapLimit([], 4, async () => 1)).toEqual([]);
  });
});

describe('swapping IDs for a copy', () => {
  const ids = new Map([
    ['AbCdEfGhIjKlMnOpQrSt', 'NewEventId0000000001'],
    ['TeamId00000000000001', 'TeamId00000000000002'],
  ]);
  const remap = remapper(ids);

  it('swaps whole IDs, composite IDs, and paths', () => {
    expect(remap('AbCdEfGhIjKlMnOpQrSt')).toBe('NewEventId0000000001');
    expect(remap('AbCdEfGhIjKlMnOpQrSt_uid123')).toBe('NewEventId0000000001_uid123');
    expect(remap('groups/TeamId00000000000001/messages/AbCdEfGhIjKlMnOpQrSt/IMG-1.jpg')).toBe(
      'groups/TeamId00000000000002/messages/NewEventId0000000001/IMG-1.jpg',
    );
  });

  it("leaves people's words alone", () => {
    expect(remap('see AbCdEfGhIjKlMnOpQrSt here')).toBe('see AbCdEfGhIjKlMnOpQrSt here');
    expect(remap('Pizza?')).toBe('Pizza?');
    expect(remapper(new Map())('anything')).toBe('anything');
  });
});

describe('the owner after a restore', () => {
  const members = new Map([
    ['ann', 'member'],
    ['bo', 'admin'],
    ['cy', 'admin'],
  ]);

  it("is the backup's owner if they're still there, else today's, else an admin, else anyone", () => {
    expect(settleOwner('ann', 'bo', members)).toBe('ann');
    expect(settleOwner('gone', 'cy', members)).toBe('cy');
    expect(settleOwner('gone', 'gone2', members)).toBe('bo');
    expect(settleOwner(null, null, new Map([['zed', 'member']]))).toBe('zed');
    expect(settleOwner('gone', null, new Map())).toBeNull();
  });
});

describe('the restore mark', () => {
  it('quiets the triggers while a restore writes and as it takes the mark off', () => {
    expect(restoreWrite(undefined, { restoring: 'r1' })).toBe(true);
    expect(restoreWrite({ restoring: 'r1' }, {})).toBe(true);
    expect(restoreWrite({}, {})).toBe(false);
    expect(restoreWrite(undefined, undefined)).toBe(false);
    expect(notifiesTeam({ notifyTeam: true, restoring: 'r1' } as Parameters<typeof notifiesTeam>[0])).toBe(false);
    expect(notifiesTeam({ notifyTeam: true })).toBe(true);
  });

  it("doesn't wake the events trigger as the mark comes off", () => {
    const event = { groupId: 'g', title: 'Game', startAt: new Timestamp(10, 0) };
    expect(eventNeedsFollowUp({ ...event, restoring: 'r1' }, event)).toBe(false);
    expect(eventNeedsFollowUp(undefined, { ...event, restoring: 'r1' })).toBe(true);
  });
});

describe('the BACKUPS secret', () => {
  const settings = {
    provider: 'Wasabi',
    endpoint: 'https://s3.us-east-1.wasabisys.com',
    region: 'us-east-1',
    bucket: 'bp-backups',
    accessKeyId: 'AKID',
    secretAccessKey: 'SECRET',
    encryptionKey: randomBytes(32).toString('base64'),
  };

  afterEach(() => {
    delete process.env.BACKUPS_CONFIG;
    setBackupsForTests(undefined);
  });

  it('checks what it holds', () => {
    expect(BackupSettings.parse(settings).provider).toBe('Wasabi');
    expect(() => BackupSettings.parse({ ...settings, encryptionKey: 'short' })).toThrow();
    expect(() => BackupSettings.parse({ ...settings, endpoint: 'http://s3.example.com' })).toThrow();
    expect(() => BackupSettings.parse({ ...settings, bucket: 'Has.Dots' })).toThrow();
    const bare: Partial<typeof settings> = { ...settings };
    delete bare.provider;
    delete bare.region;
    expect(BackupSettings.parse(bare)).toMatchObject({ provider: 'S3', region: 'us-east-1' });
    const b = backupsFrom(BackupSettings.parse(settings));
    expect(b).toMatchObject({ provider: 'Wasabi', bucket: 'bp-backups', endpointHost: 's3.us-east-1.wasabisys.com' });
    expect(b.key).toHaveLength(32);
  });

  /** A fetch for the metadata server and Secret Manager, answering [secret] with [status]. */
  const fakeGoogle = (status: number, secret?: string) =>
    (async (input: URL | string) => {
      const url = String(input);
      if (url.startsWith('http://metadata.google.internal/')) return Response.json({ access_token: 'tok' });
      if (url.includes('secretmanager.googleapis.com') && url.includes('/secrets/BACKUPS/versions/latest:access')) {
        return status === 200
          ? Response.json({ payload: { data: Buffer.from(secret ?? '').toString('base64') } })
          : new Response('', { status });
      }
      throw new Error(`unexpected ${url}`);
    }) as typeof fetch;

  it('reads the secret through the metadata server, kept five minutes', async () => {
    const now = Date.parse('2026-12-05T00:00:00Z');
    const b = await loadBackups(fakeGoogle(200, JSON.stringify(settings)), now);
    expect(b?.bucket).toBe('bp-backups');
    // Cached: a broken fetch isn't asked.
    expect(await loadBackups(fakeGoogle(500), now + 60_000)).toBe(b);
  });

  it("is not set up while there's no secret, or this function can't read it", async () => {
    expect(await loadBackups(fakeGoogle(404), 1)).toBeNull();
    expect(await loadBackups(fakeGoogle(403), 10_000_000)).toBeNull();
    expect(await loadBackups(fakeGoogle(500), 20_000_000)).toBeNull();
    // Off Google Cloud (the emulators) there's no metadata server.
    const offline = (async () => {
      throw new Error('ENOTFOUND');
    }) as unknown as typeof fetch;
    expect(await loadBackups(offline, 30_000_000)).toBeNull();
  });

  it("logs a secret that doesn't read, never showing it", async () => {
    expect(await loadBackups(fakeGoogle(200, 'not json'), 40_000_000)).toBeNull();
    expect(await loadBackups(fakeGoogle(200, JSON.stringify({ ...settings, bucket: '' })), 50_000_000)).toBeNull();
  });

  it('takes BACKUPS_CONFIG on the emulators, and what tests set', async () => {
    process.env.BACKUPS_CONFIG = JSON.stringify(settings);
    expect((await loadBackups(fakeGoogle(404), 60_000_000))?.provider).toBe('Wasabi');
    setBackupsForTests(null);
    expect(await loadBackups()).toBeNull();
  });
});
