// One callable for several actions (#54). Every deployed function makes each
// deploy slower and counts toward Google's limit on function updates, so a
// domain with many callables of one kind deploys one, which takes
// `{ op, data }` and runs that op with the data its own callable took.
import { logger } from 'firebase-functions/v2';
import { HttpsError } from 'firebase-functions/v2/https';
import { z } from 'zod';
import { parse } from './validate.js';

const OpCall = z.object({ op: z.string().min(1).max(64), data: z.unknown().optional() });

/**
 * Runs the op that [call] (`{ op, data }`) names in [ops], through [run]
 * with the op's data. An op [ops] doesn't have is `invalid-argument`
 * `unknown-op`. The ops share one function's logs, so each failure is
 * logged with [callable] and the op: a refusal (an HttpsError) as info,
 * anything else as an error, and then thrown on as it was.
 */
export async function runOp<Op>(
  callable: string,
  ops: Record<string, Op>,
  call: unknown,
  run: (op: Op, data: unknown) => Promise<unknown>,
): Promise<unknown> {
  const { op, data } = parse(OpCall, call);
  if (!Object.hasOwn(ops, op)) throw new HttpsError('invalid-argument', 'unknown-op');
  try {
    return await run(ops[op], data);
  } catch (e) {
    if (e instanceof HttpsError) {
      logger.info(`${callable}_op_refused`, { op, code: e.code, reason: e.message });
    } else {
      logger.error(`${callable}_op_failed`, { op, error: e instanceof Error ? (e.stack ?? e.message) : String(e) });
    }
    throw e;
  }
}
