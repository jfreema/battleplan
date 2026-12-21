// What each plan has (#205, the owner 2026-12-21: "add a plans page to the
// super admin panel that lets me adjust limits and features on the
// different plans like free, pro, and premium."). A team's plan (#201) is
// `groups.plan`; what Free, Pro and Premium each have is kept in
// config/app.plans, which super admins change in the Super Admin Panel's
// Plans, so a plan changes for every team on it at once, with no release.
// Every signed-in app already reads config/app live (ADMIN-7), and the
// rules read it for Pester mode (firestore.rules hasPester).
//
// config/app.plans, by plan:
//   premium: {
//     specialSchemes: true,  special edition color schemes (#200) may be
//                            turned on for its teams
//     pesterMode: true,      its teams' admins may turn Pester mode on (#202)
//     storageMb: 2000,       each team's storage limit; absent is the
//                            platform default (ADMIN-7)
//     playersMax: 200,       players a team may have, up to the platform's 200
//     rsvpEmailsPerDay: 15,  RSVP emails a team may send a day (SCHED-14),
//                            Pester mode's among them
//   }
// A plan that isn't there is as the app ships (shippedPlan): its features
// on Premium only, and every plan's limits what every team had before
// plans. A field that isn't there, or isn't one this version takes, is as
// shipped too, so an older server or app reads a newer save safely.
import { FieldValue } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';
import { z } from 'zod';
import { db } from '../shared/admin.js';
import { chunk } from '../notify/service.js';
import { forEachPage } from '../shared/batch.js';
import {
  Collections,
  Limits,
  planFeatureValues,
  specialSchemeValues,
  teamPlanValues,
  type PlanFeature,
  type TeamPlan,
} from '../shared/constants.js';
import { defaultQuotaMbOf, followsDefaultQuota, MB, updateStorageAlert } from './storage.js';

/** Each feature a plan may have (#205): whether it does. */
export type PlanFeatures = Record<PlanFeature, boolean>;

/** What one plan has (#205): its features and its limits. */
export interface PlanSettings {
  features: PlanFeatures;
  /** Each team's storage limit in MB; null is the platform default (ADMIN-7). */
  storageMb: number | null;
  /** How many players a team may have. */
  playersMax: number;
  /** How many RSVP emails a team may send a day (SCHED-14, and Pester mode's, SCHED-16). */
  rsvpEmailsPerDay: number;
}

/** Every plan's settings. */
export type Plans = Record<TeamPlan, PlanSettings>;

/**
 * A team's plan (#201, the owner 2026-12-20: "I want tiers of plans that
 * are assigned to teams. Eventually this will be levels of paid plans but
 * for now they're all free and Im just testing them out ... Free is what
 * it is right now. Pro is next level, and then Premium is the highest
 * level."): `groups.plan`, which only a super admin sets, through
 * [setPlan]. A team with none, or with anything else there, is on Free.
 */
export function planOf(group: FirebaseFirestore.DocumentData | undefined): TeamPlan {
  const plan: unknown = group?.plan;
  return (teamPlanValues as readonly unknown[]).includes(plan) ? (plan as TeamPlan) : 'free';
}

/**
 * A plan as the app ships it (#205): the features on Premium only, as #201
 * made them, and the limits every team had before plans: the platform's
 * default storage, 200 players and 15 RSVP emails a day.
 */
export function shippedPlan(plan: TeamPlan): PlanSettings {
  return {
    features: Object.fromEntries(planFeatureValues.map((f) => [f, plan === 'premium'])) as PlanFeatures,
    storageMb: null,
    playersMax: Limits.playersPerGroupMax,
    rsvpEmailsPerDay: Limits.rsvpEmailsPerTeamPerDay,
  };
}

/** A whole number from [min] to [max], or [fallback]. */
function within<T>(value: unknown, min: number, max: number, fallback: T): number | T {
  return typeof value === 'number' && Number.isInteger(value) && value >= min && value <= max ? value : fallback;
}

/** One plan's settings from its saved entry, as shipped where there's none or a field is unreadable. */
function planFrom(entry: unknown, plan: TeamPlan): PlanSettings {
  const shipped = shippedPlan(plan);
  if (entry === null || typeof entry !== 'object') return shipped;
  const e = entry as Record<string, unknown>;
  return {
    features: Object.fromEntries(
      planFeatureValues.map((f) => [f, typeof e[f] === 'boolean' ? e[f] : shipped.features[f]]),
    ) as PlanFeatures,
    storageMb: within(e.storageMb, 1, Limits.storageQuotaMaxMb, null),
    playersMax: within(e.playersMax, 1, Limits.playersPerGroupMax, shipped.playersMax),
    rsvpEmailsPerDay: within(e.rsvpEmailsPerDay, 1, Limits.rsvpEmailsPerTeamPerDayMax, shipped.rsvpEmailsPerDay),
  };
}

/** Every plan's settings from config/app ([config]), each saved one over as shipped. */
export function plansOf(config: FirebaseFirestore.DocumentData | undefined): Plans {
  const saved = config?.plans as Record<string, unknown> | undefined;
  return Object.fromEntries(teamPlanValues.map((p) => [p, planFrom(saved?.[p], p)])) as Plans;
}

/** config/app as it is now, and every plan's settings in it. */
export async function readPlans(): Promise<{ plans: Plans; config: FirebaseFirestore.DocumentData | undefined }> {
  const config = (await db().collection(Collections.config).doc('app').get()).data();
  return { plans: plansOf(config), config };
}

/** The settings of the plan [group] is on (#205). */
export function teamPlanSettings(group: FirebaseFirestore.DocumentData | undefined, plans: Plans): PlanSettings {
  return plans[planOf(group)];
}

/** Whether the plan [group] is on has [feature] (#205). */
export function planHas(group: FirebaseFirestore.DocumentData | undefined, feature: PlanFeature, plans: Plans): boolean {
  return teamPlanSettings(group, plans).features[feature];
}

/**
 * How many players [group] may have (#205, PLAYER-1): its plan's limit,
 * 200 as the app ships. Pending players count toward it.
 */
export async function playersMaxOf(group: FirebaseFirestore.DocumentData | undefined): Promise<number> {
  return teamPlanSettings(group, (await readPlans()).plans).playersMax;
}

/**
 * The storage limit, in MB, of a team on [plan] that has none of its own
 * (STORE-1, #205): the plan's, else [platformMb], the platform default
 * (ADMIN-7), never over the largest limit.
 */
export function planQuotaMb(plan: TeamPlan, plans: Plans, platformMb: number): number {
  return Math.min(plans[plan].storageMb ?? platformMb, Limits.storageQuotaMaxMb);
}

/**
 * Whether a team follows its plan's own storage limit rather than the
 * platform default (#205): a team or basic group (a direct conversation
 * has its own, CHAT-19) whose plan has one. A change to the platform
 * default leaves it alone (applyDefaultQuota).
 */
export function hasPlanQuota(group: FirebaseFirestore.DocumentData | undefined, plans: Plans): boolean {
  return group?.kind !== 'direct' && teamPlanSettings(group, plans).storageMb !== null;
}

// ---- Changing a plan (#205) ----------------------------------------------------

export const SavePlanInput = z.object({
  plan: z.enum(teamPlanValues),
  // Every feature, on or off.
  features: z.record(z.enum(planFeatureValues), z.boolean()),
  // Null is the platform default (ADMIN-7).
  storageMb: z.number().int().min(1).max(Limits.storageQuotaMaxMb).nullable(),
  playersMax: z.number().int().min(1).max(Limits.playersPerGroupMax),
  rsvpEmailsPerDay: z.number().int().min(1).max(Limits.rsvpEmailsPerTeamPerDayMax),
});
export type SavePlanInput = z.infer<typeof SavePlanInput>;

/** What saving a plan did to the teams on it (#205). */
export interface PlanFollowed {
  /** The teams a feature was turned off for, by feature. */
  turnedOff: Record<PlanFeature, TurnedOff[]>;
  /** How many teams' storage limits changed. */
  storage: number;
}

/** [settings] as config/app.plans keeps it: flat, with no storageMb for the platform default. */
function planEntry(settings: PlanSettings): Record<string, unknown> {
  return {
    ...settings.features,
    ...(settings.storageMb === null ? {} : { storageMb: settings.storageMb }),
    playersMax: settings.playersMax,
    rsvpEmailsPerDay: settings.rsvpEmailsPerDay,
  };
}

/** Whether [a] and [b] are the same settings. */
export function samePlan(a: PlanSettings, b: PlanSettings): boolean {
  return JSON.stringify(planEntry(a)) === JSON.stringify(planEntry(b));
}

/**
 * Saves what [input]'s plan has (#205), in place of what was saved, or
 * takes its entry away when it's as the app ships. Then the teams on it
 * follow at once:
 * - a feature it no longer has is turned off on every team on it that has
 *   it on, as moving a team off the plan would ([setPlan]): the special
 *   edition scheme that's on (the team's colors go back, as with Turn
 *   off) and Pester mode (its days and hours kept). Turning the feature
 *   back on for the plan turns neither back on. This looks at what's on
 *   now, not at what the save changed, so a save after one that failed
 *   halfway finishes the job.
 * - a storage limit that changed is every team's on it without its own
 *   (STORE-6), as a change to the platform default is (applyDefaultQuota),
 *   and each one's storage warning follows.
 * Players and RSVP emails are read when they're used, so nothing else is
 * written. Returns the settings before and after and what the teams did.
 */
export async function savePlan(input: SavePlanInput): Promise<{
  before: PlanSettings;
  after: PlanSettings;
  followed: PlanFollowed;
}> {
  const { plan } = input;
  const after: PlanSettings = {
    features: Object.fromEntries(planFeatureValues.map((f) => [f, input.features[f] === true])) as PlanFeatures,
    storageMb: input.storageMb,
    playersMax: input.playersMax,
    rsvpEmailsPerDay: input.rsvpEmailsPerDay,
  };
  const ref = db().collection(Collections.config).doc('app');
  const { before, config } = await db().runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const before = plansOf(snap.data())[plan];
    const field = `plans.${plan}`;
    if (!samePlan(after, shippedPlan(plan))) {
      // Replaced whole, so a limit put back on the default goes.
      tx.set(ref, { plans: { [plan]: planEntry(after) }, updatedAt: FieldValue.serverTimestamp() }, { mergeFields: [field, 'updatedAt'] });
    } else if (snap.get(field) !== undefined) {
      tx.update(ref, { [field]: FieldValue.delete(), updatedAt: FieldValue.serverTimestamp() });
    }
    return { before, config: snap.data() };
  });
  const turnedOff = await turnOffMissing(plan, after);
  const platformMb = defaultQuotaMbOf(config);
  const beforeMb = before.storageMb ?? platformMb;
  const afterMb = after.storageMb ?? platformMb;
  const storage = beforeMb === afterMb ? 0 : await applyPlanQuota(plan, afterMb, beforeMb, platformMb);
  return { before, after, followed: { turnedOff, storage } };
}

/** A team a feature was turned off for (#205), for the audit log. */
export interface TurnedOff {
  id: string;
  name: string;
  /** The special edition scheme that was on. */
  was?: string;
}

/**
 * Turns off, on every team on [plan], each feature [settings] doesn't have
 * (#205): the special edition scheme that's on (deleted, so the team's
 * colors go back, as with Turn off) and Pester mode (false, its days and
 * hours kept). Each is found by what's on, a few hundred teams at most,
 * then kept to the plan's. Returns the teams each was turned off for.
 */
async function turnOffMissing(plan: TeamPlan, settings: PlanSettings): Promise<Record<PlanFeature, TurnedOff[]>> {
  const groups = db().collection(Collections.groups);
  const onPlan = (d: FirebaseFirestore.QueryDocumentSnapshot) => d.get('kind') !== 'direct' && planOf(d.data()) === plan;
  // What's on for each feature, and the write that turns it off.
  const features: Record<PlanFeature, { on: FirebaseFirestore.Query; off: Record<string, unknown> }> = {
    specialSchemes: {
      on: groups.where('specialScheme.scheme', 'in', [...specialSchemeValues]),
      off: { specialScheme: FieldValue.delete() },
    },
    pesterMode: { on: groups.where('pesterMode', '==', true), off: { pesterMode: false } },
  };
  const turnedOff = Object.fromEntries(planFeatureValues.map((f) => [f, [] as TurnedOff[]])) as Record<PlanFeature, TurnedOff[]>;
  for (const feature of planFeatureValues) {
    if (settings.features[feature]) continue;
    const teams = (await features[feature].on.get()).docs.filter(onPlan);
    for (const part of chunk(teams, 400)) {
      const batch = db().batch();
      for (const d of part) batch.update(d.ref, { ...features[feature].off, updatedAt: FieldValue.serverTimestamp() });
      await batch.commit();
    }
    turnedOff[feature] = teams.map((d) => ({
      id: d.id,
      name: String(d.get('name') ?? ''),
      ...(feature === 'specialSchemes' ? { was: String(d.get('specialScheme.scheme')) } : {}),
    }));
  }
  return turnedOff;
}

/**
 * Puts every team on [plan] without its own storage limit on [mb] (#205,
 * STORE-1): one whose limit is the plan's old one ([previousMb]), the
 * platform's ([platformMb]) or the old built-in default, as
 * applyDefaultQuota has it; any other, set before the mark existed, keeps
 * its limit and gets the mark. Free is no field, so every team is read, as
 * applyDefaultQuota reads them. Returns how many teams' limits changed.
 */
async function applyPlanQuota(plan: TeamPlan, mb: number, previousMb: number, platformMb: number): Promise<number> {
  const changed: string[] = [];
  await forEachPage(
    db().collection(Collections.groups).select('kind', 'plan', 'storageQuotaBytes', 'storageQuotaCustom'),
    (batch, team) => {
      // A direct conversation has its own limit (CHAT-19) and no plan.
      if (team.get('kind') === 'direct' || planOf(team.data()) !== plan) return;
      const follows = followsDefaultQuota(team.data(), [previousMb, platformMb, mb]);
      if (follows === 'custom') return;
      if (follows === 'mark') {
        batch.update(team.ref, { storageQuotaCustom: true });
        return;
      }
      if (team.get('storageQuotaBytes') === mb * MB) return;
      batch.update(team.ref, { storageQuotaBytes: mb * MB, updatedAt: FieldValue.serverTimestamp() });
      changed.push(team.id);
    },
  );
  for (const groupId of changed) await updateStorageAlert(groupId);
  if (changed.length) logger.info('plan_quota_applied', { plan, mb, teams: changed.length });
  return changed.length;
}

/**
 * How many teams and basic groups are on each plan (#205), for the Plans
 * page: Pro's and Premium's counted where `plan` says so, and Free the
 * rest. Archived and read-only ones count; direct conversations have no
 * plan.
 */
export async function planCounts(): Promise<Record<TeamPlan, number>> {
  const groups = db().collection(Collections.groups);
  const count = async (q: FirebaseFirestore.Query) => (await q.count().get()).data().count;
  const [all, direct, pro, premium] = await Promise.all([
    count(groups),
    count(groups.where('kind', '==', 'direct')),
    count(groups.where('plan', '==', 'pro')),
    count(groups.where('plan', '==', 'premium')),
  ]);
  return { free: Math.max(0, all - direct - pro - premium), pro, premium };
}
