// The mark a restore puts on what it writes (restore.ts, #162), on its own
// so the triggers that read it import nothing else of backups.

/** The field: the restore's ID while it runs, taken off at its end. */
export const RESTORE_MARK = 'restoring';

/**
 * Whether a write is a restore's: [after] carries the mark, or [before]
 * did and the restore is taking it off. Its triggers stay quiet: nobody is
 * told about old messages, events, documents, or names.
 */
export function restoreWrite(before: object | undefined, after: object | undefined): boolean {
  const marked = (data: object | undefined) => Boolean(data && (data as Record<string, unknown>)[RESTORE_MARK]);
  return marked(after) || marked(before);
}
