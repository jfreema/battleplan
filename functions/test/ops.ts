// Callables that run one of several ops, `{ op, data }` (#54, shared/ops.ts).
// A test runs an op as it ran the op's own callable before:
//   adminOp('getTeam').run({ data: { groupId }, auth, rawRequest })
import { admin } from '../src/admin/handlers.js';
import { invites } from '../src/invites/handlers.js';

type Request = { data?: unknown };

/** The Super Admin Panel's [op] of the `admin` callable, whose run() takes the op's own data. */
export const adminOp = (op: string) => ({
  run: (request: Request) => admin.run({ ...request, data: { op, data: request.data } } as never),
});

/** The invites' [op] of the `invites` callable, whose run() takes the op's own data. */
export const inviteOp = (op: string) => ({
  run: (request: Request) => invites.run({ ...request, data: { op, data: request.data } } as never),
});
