// What each plan has (#205, the owner 2026-12-21: "add a plans page to the
// super admin panel that lets me adjust limits and features on the
// different plans like free, pro, and premium."): config/app.plans read
// over as the app ships, what a super admin may save, and a team's plan's
// features and limits.
import { describe, expect, it } from 'vitest';
import { Limits, planFeatureValues, teamPlanValues } from '../../src/shared/constants.js';
import { followsDefaultQuota } from '../../src/teams/storage.js';
import {
  hasPlanQuota,
  planHas,
  planOf,
  planQuotaMb,
  plansOf,
  samePlan,
  SavePlanInput,
  shippedPlan,
  teamPlanSettings,
} from '../../src/teams/plans.js';

const ok = (input: unknown) => SavePlanInput.safeParse(input).success;

describe('plans as the app ships them (#205)', () => {
  it('has the two features, on Premium alone, and the limits every team had before plans', () => {
    expect(planFeatureValues).toEqual(['specialSchemes', 'pesterMode']);
    expect(shippedPlan('premium')).toEqual({
      features: { specialSchemes: true, pesterMode: true },
      storageMb: null,
      playersMax: 200,
      rsvpEmailsPerDay: 15,
    });
    for (const plan of ['free', 'pro'] as const) {
      expect(shippedPlan(plan).features).toEqual({ specialSchemes: false, pesterMode: false });
      expect(shippedPlan(plan)).toMatchObject({ storageMb: null, playersMax: Limits.playersPerGroupMax });
    }
    expect(Limits.rsvpEmailsPerTeamPerDayMax).toBe(100);
  });

  it('reads every plan as shipped with nothing saved', () => {
    for (const config of [undefined, {}, { plans: null }, { plans: 'x' }, { plans: {} }]) {
      const plans = plansOf(config);
      for (const plan of teamPlanValues) expect(plans[plan]).toEqual(shippedPlan(plan));
    }
  });
});

describe('config/app.plans (#205)', () => {
  it('reads a saved plan over as shipped, and leaves the others as shipped', () => {
    const plans = plansOf({
      plans: { pro: { specialSchemes: true, pesterMode: false, storageMb: 1000, playersMax: 30, rsvpEmailsPerDay: 40 } },
    });
    expect(plans.pro).toEqual({
      features: { specialSchemes: true, pesterMode: false },
      storageMb: 1000,
      playersMax: 30,
      rsvpEmailsPerDay: 40,
    });
    expect(plans.free).toEqual(shippedPlan('free'));
    expect(plans.premium).toEqual(shippedPlan('premium'));
  });

  it('reads anything it cannot as shipped, field by field', () => {
    const plans = plansOf({
      plans: {
        premium: { specialSchemes: 'no', pesterMode: false, storageMb: 0, playersMax: 201, rsvpEmailsPerDay: 2.5 },
        free: { storageMb: Limits.storageQuotaMaxMb + 1, playersMax: -1, rsvpEmailsPerDay: 101 },
        pro: 'premium',
        gold: { pesterMode: true },
      },
    });
    expect(plans.premium).toEqual({ ...shippedPlan('premium'), features: { specialSchemes: true, pesterMode: false } });
    expect(plans.free).toEqual(shippedPlan('free'));
    expect(plans.pro).toEqual(shippedPlan('pro'));
    expect(Object.keys(plans)).toEqual(['free', 'pro', 'premium']);
  });

  it('takes every feature on or off and each limit in its range, with null storage for the platform default', () => {
    const plan = {
      plan: 'pro',
      features: { specialSchemes: true, pesterMode: false },
      storageMb: null,
      playersMax: 200,
      rsvpEmailsPerDay: 100,
    };
    expect(ok(plan)).toBe(true);
    expect(ok({ ...plan, storageMb: 1 })).toBe(true);
    expect(ok({ ...plan, storageMb: Limits.storageQuotaMaxMb })).toBe(true);
    expect(ok({ ...plan, playersMax: 1, rsvpEmailsPerDay: 1 })).toBe(true);
    for (const bad of [
      { plan: 'gold' },
      { plan: undefined },
      { features: { specialSchemes: true } },
      { features: { specialSchemes: true, pesterMode: 'yes' } },
      { features: { specialSchemes: true, pesterMode: false, dues: true } },
      { storageMb: 0 },
      { storageMb: Limits.storageQuotaMaxMb + 1 },
      { storageMb: 2.5 },
      { storageMb: undefined },
      { playersMax: 0 },
      { playersMax: 201 },
      { rsvpEmailsPerDay: 0 },
      { rsvpEmailsPerDay: 101 },
    ]) {
      expect(ok({ ...plan, ...bad })).toBe(false);
    }
  });

  it('knows a plan saved as it ships', () => {
    expect(samePlan(shippedPlan('pro'), shippedPlan('pro'))).toBe(true);
    expect(samePlan(shippedPlan('pro'), shippedPlan('premium'))).toBe(false);
    expect(samePlan(shippedPlan('pro'), { ...shippedPlan('pro'), playersMax: 30 })).toBe(false);
    expect(samePlan(shippedPlan('pro'), { ...shippedPlan('pro'), storageMb: 200 })).toBe(false);
  });
});

describe("a team's plan (#201, #205)", () => {
  const plans = plansOf({
    plans: { pro: { specialSchemes: false, pesterMode: true, storageMb: 1000, playersMax: 30, rsvpEmailsPerDay: 15 } },
  });

  it('is Free for a team with none, or with anything it does not know', () => {
    for (const group of [undefined, {}, { plan: null }, { plan: 'free' }, { plan: 'gold' }, { plan: 'Premium' }, { plan: 2 }]) {
      expect(planOf(group)).toBe('free');
      expect(teamPlanSettings(group, plans)).toEqual(shippedPlan('free'));
    }
    expect(planOf({ plan: 'pro' })).toBe('pro');
    expect(planOf({ plan: 'premium' })).toBe('premium');
  });

  it("has its plan's features as they're saved", () => {
    expect(planHas({ plan: 'pro' }, 'pesterMode', plans)).toBe(true);
    expect(planHas({ plan: 'pro' }, 'specialSchemes', plans)).toBe(false);
    expect(planHas({ plan: 'premium' }, 'specialSchemes', plans)).toBe(true);
    expect(planHas({}, 'pesterMode', plans)).toBe(false);
  });

  it("has its plan's storage, else the platform default", () => {
    expect(planQuotaMb('pro', plans, 300)).toBe(1000);
    expect(planQuotaMb('free', plans, 300)).toBe(300);
    expect(planQuotaMb('premium', plans, Limits.storageQuotaMaxMb + 5)).toBe(Limits.storageQuotaMaxMb);
    // Only a team or group whose plan has its own follows it; a direct
    // conversation keeps its own.
    expect(hasPlanQuota({ plan: 'pro' }, plans)).toBe(true);
    expect(hasPlanQuota({ plan: 'pro', kind: 'direct' }, plans)).toBe(false);
    expect(hasPlanQuota({}, plans)).toBe(false);
  });

  it('follows a default storage limit unless it has its own', () => {
    const MB = 1024 * 1024;
    expect(followsDefaultQuota({}, [200])).toBe('follows');
    expect(followsDefaultQuota({ storageQuotaBytes: 200 * MB }, [200, 1000])).toBe('follows');
    expect(followsDefaultQuota({ storageQuotaBytes: 1000 * MB }, [200, 1000])).toBe('follows');
    // The old built-in 500 MB counts as a default.
    expect(followsDefaultQuota({ storageQuotaBytes: 500 * MB }, [200])).toBe('follows');
    expect(followsDefaultQuota({ storageQuotaBytes: 300 * MB }, [200, 1000])).toBe('mark');
    expect(followsDefaultQuota({ storageQuotaBytes: 200 * MB, storageQuotaCustom: true }, [200])).toBe('custom');
  });
});
