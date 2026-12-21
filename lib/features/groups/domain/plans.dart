import 'package:battleplan/core/constants.g.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'plans.freezed.dart';

// What each plan has (#205, the owner 2026-12-21: "add a plans page to the
// super admin panel that lets me adjust limits and features on the
// different plans like free, pro, and premium."). A team's plan (#201) is
// `Group.plan`; what Free, Pro and Premium each have is kept in
// `config/app.plans`, which every signed-in app already reads live
// (ADMIN-7), so a super admin's change in the Super Admin Panel's Plans
// reaches every team on the plan at once, with no release. Anything not
// set is as the app ships ([PlanSettings.shipped]), so an app from before
// #205, which never reads it, has Premium's features on Premium alone.
// Only the Super Admin Panel ever names a plan: a team's admins just have
// what their plan has (a Pester mode switch, a players limit).

/// What one plan has (#205): its features and its limits, as super admins
/// set them in the Super Admin Panel's Plans.
@freezed
abstract class PlanSettings with _$PlanSettings {
  const factory({
    /// The features its teams have: special edition color schemes (#200),
    /// which a super admin may then turn on for one, and Pester mode
    /// (#202), which its teams' admins may then turn on.
    @Default(<PlanFeature>{}) Set<PlanFeature> features,

    /// Each team's storage limit in MB (STORE-1), unless a super admin gave
    /// it its own (STORE-6); null is the platform default (ADMIN-7).
    int? storageMb,

    /// How many players a team may have, up to the platform's
    /// [Limits.playersPerGroupMax].
    @Default(Limits.playersPerGroupMax) int playersMax,

    /// How many RSVP emails a team may send a day (SCHED-14), Pester mode's
    /// among them (SCHED-16).
    @Default(Limits.rsvpEmailsPerTeamPerDay) int rsvpEmailsPerDay,
  }) = _PlanSettings;

  const new _();

  /// [plan] as the app ships it: every feature on Premium alone, as #201
  /// made them, and every plan with the limits every team had before
  /// plans.
  factory shipped(TeamPlan plan) => PlanSettings(
    features: plan == TeamPlan.premium
        ? PlanFeature.values.toSet()
        : const <PlanFeature>{},
  );

  /// Whether it has [feature].
  bool has(PlanFeature feature) => features.contains(feature);

  /// Each team's storage limit in MB: [storageMb], else [platformMb], the
  /// platform default.
  int storageMbOr(int platformMb) => storageMb ?? platformMb;
}

/// Every plan's settings (#205): each saved one, else as the app ships.
@freezed
abstract class Plans with _$Plans {
  const factory({
    @Default(<TeamPlan, PlanSettings>{}) Map<TeamPlan, PlanSettings> saved,
  }) = _Plans;

  const new _();

  /// What [plan] has now.
  PlanSettings of(TeamPlan plan) => saved[plan] ?? PlanSettings.shipped(plan);

  /// The plans that have [feature], Free first.
  List<TeamPlan> withFeature(PlanFeature feature) => [
    for (final plan in TeamPlan.values)
      if (of(plan).has(feature)) plan,
  ];
}

/// What's wrong with a plan's form (#205), checked before saving; the
/// server checks the same ranges.
enum PlanProblem {
  /// 1 to [Limits.storageQuotaMaxMb] MB.
  storage,

  /// 1 to [Limits.playersPerGroupMax].
  players,

  /// 1 to [Limits.rsvpEmailsPerTeamPerDayMax].
  rsvpEmails,
}

/// The problems with [settings], none when it can be saved.
Set<PlanProblem> planProblems(PlanSettings settings) => {
  if (settings.storageMb case final mb?
      when mb < 1 || mb > Limits.storageQuotaMaxMb)
    PlanProblem.storage,
  if (settings.playersMax < 1 ||
      settings.playersMax > Limits.playersPerGroupMax)
    PlanProblem.players,
  if (settings.rsvpEmailsPerDay < 1 ||
      settings.rsvpEmailsPerDay > Limits.rsvpEmailsPerTeamPerDayMax)
    PlanProblem.rsvpEmails,
};

/// `config/app.plans` as the app reads it (#205): each plan's entry over
/// as it ships. A plan this app doesn't know is left out, and a feature
/// that isn't true or false or a limit that's out of range or not a whole
/// number reads as shipped. Never throws: a bad value saved by hand can't
/// break a screen.
Plans plansFromConfig(Object? value) {
  if (value is! Map) return const Plans();
  int? whole(Object? v, int max) =>
      v is num && v == v.roundToDouble() && v >= 1 && v <= max
      ? v.toInt()
      : null;
  return Plans(
    saved: {
      for (final MapEntry(:key, value: entry) in value.entries)
        if (key is String ? TeamPlan.tryParse(key) : null case final plan?)
          if (entry is Map)
            plan: () {
              final shipped = PlanSettings.shipped(plan);
              return PlanSettings(
                features: {
                  for (final feature in PlanFeature.values)
                    if (entry[feature.value] is bool
                        ? entry[feature.value] == true
                        : shipped.has(feature))
                      feature,
                },
                storageMb: whole(entry['storageMb'], Limits.storageQuotaMaxMb),
                playersMax:
                    whole(entry['playersMax'], Limits.playersPerGroupMax) ??
                    shipped.playersMax,
                rsvpEmailsPerDay:
                    whole(
                      entry['rsvpEmailsPerDay'],
                      Limits.rsvpEmailsPerTeamPerDayMax,
                    ) ??
                    shipped.rsvpEmailsPerDay,
              );
            }(),
    },
  );
}

/// [settings] for [plan] as the server's savePlan takes them (#205):
/// every feature on or off, and the limits, with a null storageMb for the
/// platform default.
Map<String, Object?> planToCallable(TeamPlan plan, PlanSettings settings) => {
  'plan': plan.value,
  'features': {
    for (final feature in PlanFeature.values)
      feature.value: settings.has(feature),
  },
  'storageMb': settings.storageMb,
  'playersMax': settings.playersMax,
  'rsvpEmailsPerDay': settings.rsvpEmailsPerDay,
};

/// What saving a plan did to the teams on it (#205): how many teams each
/// feature it no longer has was turned off for, and how many teams'
/// storage limits followed its new one.
typedef PlanSaveResult = ({Map<PlanFeature, int> turnedOff, int storage});
