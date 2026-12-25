// Thin entry points for the invites domain (ARCH §6.4): one callable,
// `invites`, whose ops are the invite actions (#54), and the old callable
// names, kept for the apps from before it.
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';
import { HttpsError, onRequest, type CallableRequest } from 'firebase-functions/v2/https';
import { z } from 'zod';
import { audit } from '../audit/service.js';
import { callerIsSuperAdmin, readKillSwitches, stops } from '../admin/kill_switches.js';
import { db } from '../shared/admin.js';
import { onCall } from '../shared/callable.js';
import { runOp } from '../shared/ops.js';
import { Collections, Limits } from '../shared/constants.js';
import { consumeRateLimit, consumeRateLimits } from '../shared/rate_limit.js';
import { joinedLine, postSystemMessage } from '../chat/service.js';
import { leaveKeepingReadOnly } from '../teams/read_only.js';
import { refreshMemberCount } from '../teams/service.js';
import { normalizeCode } from './codes.js';
import { requireAuth } from '../shared/guards.js';
import { refuseReadOnly, requireOpenTeam, requireTeamAdmin, roleOf, teamCountOf } from '../shared/roles.js';
import { parse } from '../shared/validate.js';
import { emailBlocked, isEmailBlocked, readEmailBlocks } from '../email/blocklist.js';
import { emailRoom } from '../email/budget.js';
import { resendApiKey, sendEmail } from '../email/service.js';
import { inviteEmail } from '../email/templates.js';
import { APP_PREFIX, joinUrl, linkHost } from '../links/service.js';
import { type InviteCard, invitePreviewPage, isPreviewFetcher } from './page.js';
import {
  activeTeamLink,
  createEmailInvite,
  createTeamLink,
  listEmailInvites as listInvites,
  previewInvite,
  redeem,
  revokeTeamLinks,
  teamLinkIsOff,
  updateTeamLink,
} from './service.js';

const LinkOptions = z.object({
  expiresInDays: z.union([z.literal(1), z.literal(7), z.literal(30)]).nullable().optional(),
  maxUses: z.number().int().min(1).max(1000).nullable().optional(),
});

/**
 * The team's invite link, creating one if needed (INV-1, INV-2). Members
 * see it only when the team lets members invite.
 */
async function getTeamInviteOp(request: CallableRequest) {
  const uid = requireAuth(request);
  const { groupId } = parse(z.object({ groupId: z.string().min(1) }), request.data);
  const superAdmin = request.auth?.token.superAdmin === true;
  await requireInviter(groupId, uid, superAdmin);
  // Nobody can join a suspended or archived team (redeem), so it gets no new link.
  await requireOpenTeam(groupId, superAdmin);
  const link = await activeTeamLink(groupId);
  if (link) return link;
  // An admin turned the link off (§3): no new one until they turn it on.
  if (await teamLinkIsOff(groupId)) throw new HttpsError('failed-precondition', 'link-off');
  return createTeamLink(groupId, uid);
}

/**
 * Sets an expiry and use limit on the team's current link, keeping its code
 * so the link and QR already shared still work (INV-2). Admins only.
 */
async function updateGroupInviteOp(request: CallableRequest) {
  const uid = requireAuth(request);
  const input = parse(LinkOptions.extend({ groupId: z.string().min(1) }), request.data);
  await requireTeamAdmin(input.groupId, uid, request.auth?.token.superAdmin === true);
  const link = await updateTeamLink(input.groupId, {
    expiresInDays: input.expiresInDays ?? null,
    maxUses: input.maxUses ?? null,
  });
  if (!link) throw new HttpsError('failed-precondition', 'link-off');
  await audit({
    actorId: uid,
    action: 'updateGroupInvite',
    groupId: input.groupId,
    targetType: 'invite',
    targetId: link.code,
    after: { expiresInDays: input.expiresInDays ?? null, maxUses: input.maxUses ?? null },
  });
  return link;
}

/**
 * Turns the team's link off without a new one (§3 "Reset or revoke invite
 * links"). Admins turn it back on with resetGroupInvite. Email invites
 * aren't affected. Admins only.
 */
async function revokeGroupInviteOp(request: CallableRequest) {
  const uid = requireAuth(request);
  const { groupId } = parse(z.object({ groupId: z.string().min(1) }), request.data);
  await requireTeamAdmin(groupId, uid, request.auth?.token.superAdmin === true, { allowArchived: true });
  await revokeTeamLinks(groupId, true);
  await audit({
    actorId: uid,
    action: 'revokeGroupInvite',
    groupId,
    targetType: 'group',
    targetId: groupId,
  });
  return { ok: true };
}

/**
 * Replaces the team's link, turning the old one off at once, with an
 * optional expiry and use limit (INV-2). Admins only.
 */
async function resetGroupInviteOp(request: CallableRequest) {
  const uid = requireAuth(request);
  const input = parse(LinkOptions.extend({ groupId: z.string().min(1) }), request.data);
  await requireTeamAdmin(input.groupId, uid, request.auth?.token.superAdmin === true);
  await revokeTeamLinks(input.groupId);
  const link = await createTeamLink(input.groupId, uid, input);
  await audit({
    actorId: uid,
    action: 'resetGroupInvite',
    groupId: input.groupId,
    targetType: 'invite',
    targetId: link.code,
    after: { expiresInDays: input.expiresInDays ?? null, maxUses: input.maxUses ?? null },
  });
  return link;
}

const CodeInput = z.object({ code: z.string().min(4).max(20) });

/**
 * The team behind an invite code, shown before sign-in (INV-5, INV-7).
 * Works signed out; limited to 60 lookups an hour per IP address.
 */
async function getInvitePreviewOp(request: CallableRequest) {
  const { code } = parse(CodeInput, request.data);
  const ip = request.rawRequest.ip ?? 'unknown';
  await consumeRateLimit(`ip-${ip.replace(/[^0-9a-fA-F.:]/g, '')}`, 'invitePreview', Limits.invitePreviewsPerIpPerHour, 'hour');
  const result = await previewInvite(normalizeCode(code));
  if (typeof result === 'string') throw new HttpsError('not-found', result);
  return result;
}

/**
 * `/join/<CODE>` (Hosting rewrites it here; ARCH §6.6). Link-preview
 * fetchers get a page whose tags show the team's name and logo (task 140);
 * everyone else goes straight on to the app's /join page with a 302, as the
 * Hosting redirect this replaces did. The team lookup shares
 * getInvitePreview's limit per IP address; past it, or for a code that
 * doesn't work, the preview is BattlePlan's own.
 */
export const joinPage = onRequest({ invoker: 'public' }, async (req, res) => {
  // The answer differs by who asks, so no cache may keep it for others.
  res.set('Cache-Control', 'no-store');
  res.set('Vary', 'User-Agent');
  res.set('X-Robots-Tag', 'noindex');
  const raw = req.path.replace(/^\/join\/?/, '').split('/')[0] ?? '';
  const query = req.originalUrl?.includes('?') ? req.originalUrl.slice(req.originalUrl.indexOf('?')) : '';
  const appJoinUrl = `${APP_PREFIX}/join${raw ? `/${encodeURIComponent(raw)}` : ''}${query}`;
  if (!isPreviewFetcher(req.get('user-agent'))) {
    res.redirect(302, appJoinUrl);
    return;
  }
  let card: InviteCard | null = null;
  if (CodeInput.safeParse({ code: raw }).success) {
    try {
      const ip = req.ip ?? 'unknown';
      await consumeRateLimit(`ip-${ip.replace(/[^0-9a-fA-F.:]/g, '')}`, 'invitePreview', Limits.invitePreviewsPerIpPerHour, 'hour');
      const preview = await previewInvite(normalizeCode(raw));
      if (typeof preview !== 'string') {
        card = { teamName: preview.name, logoUrl: preview.logoUrl, invitedBy: preview.invitedBy };
      }
    } catch (e) {
      if (!(e instanceof HttpsError)) logger.warn('join_page_lookup_failed', { error: String(e) });
    }
  }
  const html = invitePreviewPage(card, {
    joinUrl: joinUrl(raw),
    appJoinUrl: `https://${linkHost()}${appJoinUrl}`,
    siteImage: `https://${linkHost()}/images/og.jpg`,
    appStoreBadge: `https://${linkHost()}/images/app-store-badge.svg`,
  });
  res.status(200).type('text/html; charset=utf-8').send(req.method === 'HEAD' ? '' : html);
});

/** Joins the team behind an invite code (INV-5). 20 tries an hour per person. */
async function redeemInviteOp(request: CallableRequest) {
  const uid = requireAuth(request);
  const { code } = parse(CodeInput, request.data);
  await consumeRateLimit(uid, 'redeemInvite', Limits.inviteRedeemsPerUserPerHour, 'hour');
  const teams = await teamCountOf(uid);
  const profile = (await db().collection(Collections.users).doc(uid).get()).data();
  const result = await redeem(
    normalizeCode(code),
    uid,
    request.auth?.token.email ?? null,
    {
      displayName: (profile?.displayName as string | undefined) ?? 'New member',
      photoPath: (profile?.photoPath as string | null | undefined) ?? null,
      avatarColor: (profile?.avatarColor as string | null | undefined) ?? null,
    },
    // Nobody new joins while joins are off (#206), but a super admin.
    { joinsOff: stops(await readKillSwitches(), 'teamJoins', callerIsSuperAdmin(request)) },
  );
  if (typeof result === 'string') throw new HttpsError('not-found', result);
  if (!result.alreadyMember) {
    if (teams >= Limits.groupsPerUserMax) {
      // Undo: over the 100-team limit (TEAM-2). Someone who left this team
      // while read-only (#218) is still down as having left that way.
      await leaveKeepingReadOnly(result.groupId, uid);
      await refreshMemberCount(result.groupId);
      throw new HttpsError('failed-precondition', 'too-many-teams');
    }
    await refreshMemberCount(result.groupId);
    // Their name, or their Google or Apple name while their profile has
    // none yet (#101); "Someone" only when there's neither, until they
    // name themselves (nameJoinLines).
    const tokenName = request.auth?.token.name;
    const name = String(profile?.displayName ?? '').trim() || (typeof tokenName === 'string' ? tokenName : '');
    await postSystemMessage(result.groupId, 'joined', joinedLine(name), uid);
  }
  return result;
}

/**
 * Throws unless the caller may invite: admins, or members when the team
 * allows it, but for its read-only ones (#218). Callers that send invites
 * also check requireOpenTeam.
 */
async function requireInviter(groupId: string, uid: string, superAdmin: boolean): Promise<void> {
  if (superAdmin) return;
  const role = await roleOf(groupId, uid);
  if (!role) throw new HttpsError('permission-denied', 'Not a member.');
  if (role === 'member') {
    await refuseReadOnly(groupId, uid, superAdmin);
    const group = await db().collection(Collections.groups).doc(groupId).get();
    if (group.get('settings.membersCanInvite') !== true) {
      throw new HttpsError('permission-denied', 'invites-admins-only');
    }
  }
}

const SendInvitesInput = z.object({
  groupId: z.string().min(1),
  emails: z.array(z.string().trim().email().max(200)).min(1).max(Limits.emailInvitesPerBatchMax),
  note: z.string().trim().max(300).optional(),
});

/**
 * Emails single-use invites that expire in 14 days (INV-4). Needs a verified
 * email; 50 a day per person and 200 a day per team. Invites are bulk email
 * (#47): only as many as fit in today's room are made and sent, and the rest
 * come back in `notSent`, for the app to keep for tomorrow, uncounted. A
 * blocked address (#215) gets no invite, since the email with its link would
 * never go; those come back in `blocked`, uncounted too.
 */
async function sendEmailInvitesOp(request: CallableRequest) {
  const uid = requireAuth(request);
  const input = parse(SendInvitesInput, request.data);
  await requireInviter(input.groupId, uid, request.auth?.token.superAdmin === true);
  await requireOpenTeam(input.groupId, request.auth?.token.superAdmin === true);
  if (request.auth?.token.email_verified !== true) {
    throw new HttpsError('failed-precondition', 'email-not-verified');
  }
  const isBlocked = await readEmailBlocks();
  const asked = [...new Set(input.emails.map((e) => e.toLowerCase()))];
  const blocked = asked.filter(isBlocked);
  const all = asked.filter((e) => !isBlocked(e));
  // What today's email budget has room for (#47); the emulators send
  // nothing and count nothing, so they never run out.
  const room = process.env.FUNCTIONS_EMULATOR === 'true' ? all.length : await emailRoom('bulk');
  const emails = all.slice(0, room);
  const notSent = all.slice(room);
  if (!emails.length) return { invited: 0, sent: 0, notSent, blocked };
  await consumeRateLimits([
    { key: uid, action: 'emailInvite', max: Limits.emailInvitesPerUserPerDay, count: emails.length },
    { key: input.groupId, action: 'emailInvite', max: Limits.emailInvitesPerGroupPerDay, count: emails.length },
  ]);
  const group = await db().collection(Collections.groups).doc(input.groupId).get();
  const inviter = await db().collection(Collections.users).doc(uid).get();
  const inviterName = (inviter.get('displayName') as string | undefined) ?? 'A teammate';
  let sent = 0;
  for (const email of emails) {
    const code = await createEmailInvite(input.groupId, email, uid);
    const message = inviteEmail(email, group.get('name') as string, inviterName, joinUrl(code), input.note);
    const about = { groupId: input.groupId, teamName: group.get('name') as string, byUid: uid, byName: inviterName };
    if (await sendEmail(message, 'invite', about)) sent++;
  }
  return { invited: emails.length, sent, notSent, blocked };
}

/** The team's email invites with their state (INV-4). */
async function listEmailInvitesOp(request: CallableRequest) {
  const uid = requireAuth(request);
  const { groupId } = parse(z.object({ groupId: z.string().min(1) }), request.data);
  await requireInviter(groupId, uid, request.auth?.token.superAdmin === true);
  await requireOpenTeam(groupId, request.auth?.token.superAdmin === true, { allowArchived: true });
  return { invites: await listInvites(groupId) };
}

/**
 * Turns an invite off at once (INV-4 Revoke, ADMIN-3 Content). An email
 * invite: its inviter, a team admin, or a super admin. The team's link: a
 * team admin or a super admin, and it stays off the way revokeGroupInvite
 * leaves it (§3 "revoke"), so getTeamInvite makes no new one until an admin
 * turns one on with resetGroupInvite. Each revoke goes in the audit log
 * (ADMIN-6), as resetting the team link does.
 */
async function revokeInviteOp(request: CallableRequest) {
  const uid = requireAuth(request);
  const { code } = parse(z.object({ code: z.string().min(4) }), request.data);
  const ref = db().collection(Collections.invites).doc(normalizeCode(code));
  const invite = await ref.get();
  if (!invite.exists) return { ok: true };
  const groupId = invite.get('groupId') as string;
  const isLink = invite.get('type') === 'link';
  // Turning an invite off is fine on an archived team, not a suspended one.
  // The link belongs to the team, not the member who first opened it.
  if (isLink || invite.get('createdBy') !== uid) {
    await requireTeamAdmin(groupId, uid, request.auth?.token.superAdmin === true, { allowArchived: true });
  } else {
    await requireOpenTeam(groupId, request.auth?.token.superAdmin === true, { allowArchived: true });
    // Read-only since they sent it (#218): an admin turns it off.
    await refuseReadOnly(groupId, uid, request.auth?.token.superAdmin === true);
  }
  if (invite.get('revokedAt') != null) return { ok: true };
  if (isLink) {
    await revokeTeamLinks(groupId, true);
  } else {
    await ref.update({ revokedAt: FieldValue.serverTimestamp() });
  }
  await audit({
    actorId: uid,
    action: 'revokeInvite',
    groupId,
    targetType: 'invite',
    targetId: invite.id,
    before: {
      type: (invite.get('type') as string | undefined) ?? null,
      email: (invite.get('email') as string | null | undefined) ?? null,
      createdBy: (invite.get('createdBy') as string | undefined) ?? null,
    },
    after: { revoked: true },
  });
  return { ok: true };
}

/** Sends an email invite again with a fresh 14 days (INV-4 Resend). A blocked address (#215) gets none: `email-blocked`. */
async function resendEmailInviteOp(request: CallableRequest) {
  const uid = requireAuth(request);
  const { code } = parse(z.object({ code: z.string().min(4) }), request.data);
  const ref = db().collection(Collections.invites).doc(normalizeCode(code));
  const invite = await ref.get();
  if (!invite.exists || invite.get('type') !== 'email') throw new HttpsError('not-found', 'unknown');
  const groupId = invite.get('groupId') as string;
  await requireInviter(groupId, uid, request.auth?.token.superAdmin === true);
  await requireOpenTeam(groupId, request.auth?.token.superAdmin === true);
  if ((invite.get('useCount') ?? 0) >= 1) throw new HttpsError('failed-precondition', 'already-joined');
  if (await isEmailBlocked(String(invite.get('email')))) throw emailBlocked();
  // Today's email budget has no room for another invite (#47).
  if (process.env.FUNCTIONS_EMULATOR !== 'true' && (await emailRoom('bulk')) < 1) {
    throw new HttpsError('resource-exhausted', 'email-limit');
  }
  await consumeRateLimit(uid, 'emailInvite', Limits.emailInvitesPerUserPerDay);
  await ref.update({
    revokedAt: null,
    expiresAt: Timestamp.fromMillis(Date.now() + Limits.emailInviteExpiryDays * 86_400_000),
  });
  const group = await db().collection(Collections.groups).doc(groupId).get();
  const inviter = await db().collection(Collections.users).doc(uid).get();
  await sendEmail(
    inviteEmail(
      invite.get('email') as string,
      group.get('name') as string,
      (inviter.get('displayName') as string | undefined) ?? 'A teammate',
      joinUrl(invite.id),
    ),
    'invite',
    {
      groupId,
      teamName: group.get('name') as string,
      byUid: uid,
      byName: (inviter.get('displayName') as string | undefined) ?? null,
    },
  );
  return { ok: true };
}

// ---- The one callable, and the old names (#54) -------------------------------

/**
 * The invite actions, by the name the app sends as `op`: each was its own
 * callable until #54, and still is below, for older apps. Each takes the
 * request as its callable did, with the op's data as `data`, and checks the
 * caller itself: getInvitePreview works signed out, and keeps its limit of
 * lookups an hour per IP address.
 */
const INVITE_OPS: Record<string, (request: CallableRequest) => Promise<unknown>> = {
  getTeamInvite: getTeamInviteOp,
  updateGroupInvite: updateGroupInviteOp,
  revokeGroupInvite: revokeGroupInviteOp,
  resetGroupInvite: resetGroupInviteOp,
  getInvitePreview: getInvitePreviewOp,
  redeemInvite: redeemInviteOp,
  sendEmailInvites: sendEmailInvitesOp,
  listEmailInvites: listEmailInvitesOp,
  revokeInvite: revokeInviteOp,
  resendEmailInvite: resendEmailInviteOp,
};

/** The invites' one callable (#54): `{ op, data }`, op one of the names below. */
export const invites = onCall({ secrets: [resendApiKey] }, (request) =>
  runOp('invites', INVITE_OPS, request.data, (op, data) => op({ ...request, data })),
);

// The old names, which apps from before #54 call, around the same code.
// Remove them once Remote Config's min_supported_version is at or past the
// first app version that calls `invites` (TODO.md), and add their names to
// tools/delete_retired_functions.sh in the same commit.
export const getTeamInvite = onCall(getTeamInviteOp);
export const updateGroupInvite = onCall(updateGroupInviteOp);
export const revokeGroupInvite = onCall(revokeGroupInviteOp);
export const resetGroupInvite = onCall(resetGroupInviteOp);
export const getInvitePreview = onCall(getInvitePreviewOp);
export const redeemInvite = onCall(redeemInviteOp);
export const sendEmailInvites = onCall({ secrets: [resendApiKey] }, sendEmailInvitesOp);
export const listEmailInvites = onCall(listEmailInvitesOp);
export const revokeInvite = onCall(revokeInviteOp);
export const resendEmailInvite = onCall({ secrets: [resendApiKey] }, resendEmailInviteOp);
