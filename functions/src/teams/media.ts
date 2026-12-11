// Media (STORE-5, ARCH §6.11): every file a team stores, matched to what
// uses it, and deleting one with whatever pointed at it fixed. Callers check
// that the caller is a team admin. The Storage trigger lowers storageBytes
// once a file is gone, which also clears the storage warning.
import { posix } from 'node:path';
import { FieldValue } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/v2/https';
import { photosOfMessages, removeAttachment } from '../chat/service.js';
import { deleteDocumentOfFile, documentsOfFiles } from '../documents/service.js';
import { ledgerLinesOfFiles, removeReceipt } from '../ledger/media.js';
import { db, storage } from '../shared/admin.js';
import { Collections } from '../shared/constants.js';
import { groupMemberId } from '../shared/ids.js';
import { quotaBytesOf } from './storage.js';

/**
 * What a team file is (ARCH §6.8 layout): a ledger line's receipt (#182)
 * too; 'other' is an orphan nothing uses.
 */
export type MediaKind = 'chatPhoto' | 'logo' | 'background' | 'document' | 'receipt' | 'other';

/** One file in Media, as listTeamMedia returns it. */
export interface MediaItem {
  path: string;
  size: number;
  contentType: string | null;
  /** ISO 8601, from the file's timeCreated. */
  createdAt: string | null;
  kind: MediaKind;
  /** Chat photos: the message the file was uploaded for. */
  messageId?: string;
  /**
   * Chat photos: who sent it, while the message still exists. Documents:
   * who added it. The logo and backgrounds: who uploaded it, from the
   * file's `uploadedBy` metadata (storage.rules keep it to the uploader).
   */
  authorName?: string;
  /** Documents: the groupDocuments record the file was uploaded for. */
  documentId?: string;
  /** Documents: the document's name, while its record still exists (DOC-1). */
  documentName?: string;
  /** Receipts: the ledger line the file was uploaded for (#182). */
  entryId?: string;
  /** Receipts: the line's title, while it still exists. */
  entryTitle?: string;
  /**
   * Whether it's still in use: the team's logo or background, a photo its
   * message still shows, or the file its document points at.
   */
  current?: boolean;
}

/**
 * The most files one listing returns: the largest, since those free the
 * most space. 500 MB holds roughly 500 to 1,500 chat photos (PLANS.md), so
 * this is every file of a team on the default limit.
 */
export const MEDIA_LIST_MAX = 2000;

/**
 * Whether [path] is a file of [groupId]'s and can't climb out of its folder.
 * Object names are literal (the Storage client encodes the whole name), so
 * `..` can't reach another team; still, a name is refused if resolving its
 * `.` and `..` would leave the team's folder. Anything else stays
 * deletable: storage.rules let members name chat files freely (`a..jpg`,
 * `messages/./x.jpg`), and an undeletable file would hold space for good.
 */
export function isTeamMediaPath(groupId: string, path: string): boolean {
  const prefix = `groups/${groupId}/`;
  const inside = (p: string) => p.startsWith(prefix) && p.length > prefix.length;
  return !groupId.includes('/') && inside(path) && inside(posix.normalize(path));
}

/**
 * Whether [id] can name a Firestore document. Storage rules let members
 * pick any message folder name, and one file under `messages/__x__/` must
 * not break Media for the whole team.
 */
function isDocId(id: string): boolean {
  return id !== '.' && id !== '..' && !/^__.*__$/.test(id) && Buffer.byteLength(id) <= 1500;
}

/**
 * What a file under `groups/{groupId}/` is, from its path alone (the
 * folders in storage.rules): a chat photo (with its message ID), the team
 * logo, a chat background, a document (with its document ID), or anything
 * else. A file in a message folder no message could have is an orphan
 * ('other').
 */
export function classifyMediaPath(
  groupId: string,
  path: string,
): { kind: MediaKind; messageId?: string; documentId?: string; entryId?: string } {
  if (!isTeamMediaPath(groupId, path)) return { kind: 'other' };
  const parts = path.slice(`groups/${groupId}/`.length).split('/');
  if (parts.some((p) => p === '')) return { kind: 'other' };
  const [folder] = parts;
  if (folder === 'messages' && parts.length >= 3 && isDocId(parts[1])) return { kind: 'chatPhoto', messageId: parts[1] };
  if (folder === 'avatar' && parts.length === 2) return { kind: 'logo' };
  if (folder === 'theme' && parts.length === 2) return { kind: 'background' };
  if (folder === 'documents' && parts.length === 3) {
    return isDocId(parts[1]) ? { kind: 'document', documentId: parts[1] } : { kind: 'document' };
  }
  if (folder === 'ledger' && parts.length === 3) {
    return isDocId(parts[1]) ? { kind: 'receipt', entryId: parts[1] } : { kind: 'receipt' };
  }
  return { kind: 'other' };
}

/**
 * The names of the people in [uids], for Media's "who added it" (STORE-5):
 * their name on the team, or their profile name for someone who isn't on
 * it (a super admin, or someone who left). Unknown people are left out.
 */
async function namesOf(groupId: string, uids: string[]): Promise<Map<string, string>> {
  const unique = [...new Set(uids.filter((u) => u && isDocId(u)))];
  const names = new Map<string, string>();
  if (unique.length === 0) return names;
  const members = await db().getAll(
    ...unique.map((u) => db().collection(Collections.groupMembers).doc(groupMemberId(groupId, u))),
  );
  members.forEach((m, i) => {
    const name = m.get('displayName') as unknown;
    if (typeof name === 'string' && name) names.set(unique[i], name);
  });
  const rest = unique.filter((u) => !names.has(u));
  if (rest.length > 0) {
    const users = await db().getAll(...rest.map((u) => db().collection(Collections.users).doc(u)));
    users.forEach((u, i) => {
      const name = u.get('displayName') as unknown;
      if (typeof name === 'string' && name) names.set(rest[i], name);
    });
  }
  return names;
}

function isoOrNull(value: unknown): string | null {
  if (typeof value !== 'string' || !value) return null;
  const date = new Date(value);
  return Number.isNaN(date.getTime()) ? null : date.toISOString();
}

/**
 * Every file the team stores, largest first, with what each belongs to,
 * plus the team's usage and limit (STORE-2, STORE-5). Lists the bucket
 * rather than Firestore, so orphans show up too. The whole folder is
 * scanned (as the daily recount does) so that, past MEDIA_LIST_MAX files,
 * the ones returned are the largest; `truncated` says some were left out.
 * Ledger receipts (#182) are listed only with [options.receipts] (the
 * caller sees the ledger); otherwise they're left out and counted, with
 * the space they take, in `hiddenReceipts`, so the total still adds up.
 * The app reads `items` (FunctionsMediaRepository).
 */
export async function listMedia(
  groupId: string,
  options: { receipts?: boolean } = {},
): Promise<{
  items: MediaItem[];
  truncated: boolean;
  storageBytes: number;
  storageQuotaBytes: number;
  hiddenReceipts: { count: number; bytes: number };
}> {
  const group = await db().collection(Collections.groups).doc(groupId).get();
  if (!group.exists) throw new HttpsError('not-found', 'No such team.');
  const [found] = await storage().bucket().getFiles({ prefix: `groups/${groupId}/` });
  const uploaders = new Map<string, string>();
  for (const f of found) {
    const by = f.metadata.metadata?.uploadedBy;
    if (typeof by === 'string' && by) uploaders.set(f.name, by);
  }
  const all: MediaItem[] = found.map((f) => ({
    path: f.name,
    size: Number(f.metadata.size ?? 0),
    contentType: f.metadata.contentType ?? null,
    createdAt: isoOrNull(f.metadata.timeCreated),
    ...classifyMediaPath(groupId, f.name),
  }));
  const hidden = options.receipts ? [] : all.filter((f) => f.kind === 'receipt');
  const shown = options.receipts ? all : all.filter((f) => f.kind !== 'receipt');
  const items = shown
    .sort((a, b) => b.size - a.size || a.path.localeCompare(b.path))
    .slice(0, MEDIA_LIST_MAX);

  const photos = await photosOfMessages(
    groupId,
    items.flatMap((f) => (f.kind === 'chatPhoto' && f.messageId ? [f.messageId] : [])),
  );
  // One getAll per 100 documents, for their names and uploaders (M7).
  const documents = await documentsOfFiles(
    groupId,
    items.flatMap((f) => (f.kind === 'document' && f.documentId ? [f.documentId] : [])),
  );
  const lines = await ledgerLinesOfFiles(
    groupId,
    items.flatMap((f) => (f.kind === 'receipt' && f.entryId ? [f.entryId] : [])),
  );
  const names = await namesOf(
    groupId,
    items.flatMap((f) => (f.kind === 'logo' || f.kind === 'background' ? [uploaders.get(f.path) ?? ''] : [])),
  );
  const logo = group.get('photoPath') as string | null | undefined;
  // A photo is the background in use only while Photo is picked: Chat look
  // keeps the path after switching to Pattern or Plain, so switching back
  // needs no new upload.
  const background =
    group.get('chatTheme.background') === 'photo'
      ? (group.get('chatTheme.backgroundPath') as string | null | undefined)
      : null;
  for (const f of items) {
    if (f.kind === 'chatPhoto') {
      const message = photos.get(f.messageId!);
      if (message) f.authorName = message.authorName;
      f.current = message?.paths.includes(f.path) ?? false;
    } else if (f.kind === 'logo' || f.kind === 'background') {
      f.current = f.path === (f.kind === 'logo' ? logo : background);
      const name = names.get(uploaders.get(f.path) ?? '');
      if (name) f.authorName = name;
    } else if (f.kind === 'document') {
      const doc = f.documentId ? documents.get(f.documentId) : undefined;
      if (doc) {
        f.documentName = doc.name;
        f.authorName = doc.uploaderName;
      }
      f.current = doc?.path === f.path;
    } else if (f.kind === 'receipt') {
      const line = f.entryId ? lines.get(f.entryId) : undefined;
      if (line) f.entryTitle = line.title;
      f.current = line?.paths.includes(f.path) ?? false;
    }
  }
  return {
    items,
    truncated: shown.length > items.length,
    hiddenReceipts: { count: hidden.length, bytes: hidden.reduce((sum, f) => sum + f.size, 0) },
    storageBytes: Number(group.get('storageBytes') ?? 0),
    storageQuotaBytes: quotaBytesOf(group.data()),
  };
}

/**
 * Clears the team's logo or chat background when [path] is the one in use
 * (STORE-5: "deleting the logo or background resets it"). Returns whether
 * it was.
 */
async function resetGroupImage(groupId: string, kind: 'logo' | 'background', path: string): Promise<boolean> {
  const ref = db().collection(Collections.groups).doc(groupId);
  return db().runTransaction(async (tx) => {
    const group = await tx.get(ref);
    if (!group.exists) return false;
    if (kind === 'logo' && group.get('photoPath') === path) {
      tx.update(ref, { photoPath: null, updatedAt: FieldValue.serverTimestamp() });
      return true;
    }
    if (kind === 'background' && group.get('chatTheme.backgroundPath') === path) {
      // Only a background showing this photo goes back to Plain; a kept
      // path behind Pattern or Plain is just cleared.
      const inUse = group.get('chatTheme.background') === 'photo';
      tx.update(ref, {
        ...(inUse ? { 'chatTheme.background': 'plain' } : {}),
        'chatTheme.backgroundPath': null,
        updatedAt: FieldValue.serverTimestamp(),
      });
      return inUse;
    }
    return false;
  });
}

/** What deleting one file did, for the audit log. */
export interface DeletedMedia {
  kind: MediaKind;
  /** Null when the file was already gone. */
  size: number | null;
  messageId?: string;
  documentId?: string;
  entryId?: string;
  /**
   * What pointed at it and was fixed: the photo's message, the logo or
   * background, the document, which was deleted with its file, or the
   * ledger line the receipt was taken off (#182).
   */
  fixed: 'removed' | 'erased' | 'reset' | 'deletedDocument' | 'receiptRemoved' | 'none';
}

/**
 * Deletes one team file and fixes what pointed at it (STORE-5): a chat
 * photo leaves its message (chat removes it, and erases a message left
 * empty), the logo or background in use is reset, a document's file
 * takes its document with it, and a receipt is taken off its ledger line
 * (#182), only by someone who sees the ledger ([options.receipts]; anyone
 * else is refused, `permission-denied`). An orphan is just deleted. Safe
 * to retry.
 */
export async function deleteMedia(
  groupId: string,
  path: string,
  actorUid: string,
  options: { receipts?: () => Promise<boolean> } = {},
): Promise<DeletedMedia> {
  if (!isTeamMediaPath(groupId, path)) throw new HttpsError('invalid-argument', 'bad-path');
  const where = classifyMediaPath(groupId, path);
  if (where.kind === 'receipt' && !(await options.receipts?.())) {
    throw new HttpsError('permission-denied', 'ledger-only');
  }
  const file = storage().bucket().file(path);
  const size = await file.getMetadata().then(
    ([meta]) => Number(meta.size ?? 0),
    (e: { code?: number }) => {
      if (e.code === 404) return null;
      throw e;
    },
  );
  const { kind, messageId, documentId, entryId } = where;
  let fixed: DeletedMedia['fixed'] = 'none';
  // References first, so nothing shows a missing file while it's deleted.
  if (kind === 'chatPhoto') {
    fixed = await removeAttachment(groupId, messageId!, path, actorUid);
  } else if (kind === 'logo' || kind === 'background') {
    fixed = (await resetGroupImage(groupId, kind, path)) ? 'reset' : 'none';
  } else if (kind === 'document' && documentId) {
    // STORE-5: the document goes too, so Documents never lists a missing
    // file. Its delete trigger also removes the folder and center items.
    fixed = (await deleteDocumentOfFile(groupId, documentId, path)) ? 'deletedDocument' : 'none';
  } else if (kind === 'receipt' && entryId) {
    fixed = (await removeReceipt(groupId, entryId, path, actorUid)) ? 'receiptRemoved' : 'none';
  }
  await file.delete({ ignoreNotFound: true });
  return {
    kind,
    size,
    fixed,
    ...(messageId ? { messageId } : {}),
    ...(documentId ? { documentId } : {}),
    ...(entryId ? { entryId } : {}),
  };
}
