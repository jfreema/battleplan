import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/text_lists.dart';
import 'package:battleplan/core/widgets/confirm_dialog.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/features/admin/application/providers.dart';
import 'package:battleplan/features/admin/presentation/admin_widgets.dart';
import 'package:battleplan/features/admin/presentation/team_plan_card.dart';
import 'package:battleplan/features/groups/domain/group.dart' show bytesPerMb;
import 'package:battleplan/features/groups/domain/plans.dart';
import 'package:battleplan/features/groups/groups.dart' show formatBytes;
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// What a feature does for a plan's teams, under its switch (#205).
String _featureHelp(AppLocalizations l10n, PlanFeature feature) =>
    switch (feature) {
      PlanFeature.specialSchemes => l10n.adminPlanSpecialSchemesHelp,
      PlanFeature.pesterMode => l10n.adminPlanPesterModeHelp,
    };

/// The Super Admin Panel's Plans, at `/admin/plans` (#205, the owner
/// 2026-12-21: "add a plans page to the super admin panel that lets me
/// adjust limits and features on the different plans like free, pro, and
/// premium."): Free, Pro and Premium, each with how many teams are on it,
/// its features and its limits, and a button to its own page, where
/// they're changed. Only super admins see it, as they alone see plans
/// (#201).
class AdminPlansScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final config = ref.watch(appConfigProvider);
    final plans = ref.watch(plansProvider);
    final counts = ref.watch(adminPlanCountsProvider).value;
    final platformMb = platformStorageMb(ref);
    return AdminScaffold(
      section: AdminSection.plans,
      title: l10n.adminPlans,
      body: config.value == null
          ? config.hasError
                ? LoadError(onRetry: () => ref.invalidate(appConfigProvider))
                : const Center(child: CircularProgressIndicator())
          : AdminBody(
              maxWidth: 720,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.lg),
                  child: Text(l10n.adminPlansIntro),
                ),
                for (final plan in TeamPlan.values)
                  _PlanSummary(
                    plan: plan,
                    settings: plans.of(plan),
                    count: counts?[plan],
                    platformMb: platformMb,
                  ),
              ],
            ),
    );
  }
}

/// One plan on the Plans page (#205): how many teams are on it, its
/// features and limits, and Change, to its page.
class _PlanSummary extends StatelessWidget {
  const new({
    required this.plan,
    required this.settings,
    required this.count,
    required this.platformMb,
  });

  final TeamPlan plan;
  final PlanSettings settings;

  /// Null until it's counted.
  final int? count;
  final int platformMb;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final name = planName(l10n, plan);
    final storage = formatBytes(settings.storageMbOr(platformMb) * bytesPerMb);
    return AdminSectionCard(
      key: ValueKey('plan-${plan.value}'),
      title: name,
      trailing: count == null
          ? null
          : Text(l10n.adminPlanTeams(count!), style: text.bodySmall),
      children: [
        Text(planFeaturesLine(l10n, settings)),
        const SizedBox(height: Space.xs),
        Text(
          settings.storageMb == null
              ? l10n.adminPlanStorageLineDefault(storage)
              : l10n.adminPlanStorageLine(storage),
          style: text.bodySmall,
        ),
        Text(
          l10n.adminPlanPlayersLine(settings.playersMax),
          style: text.bodySmall,
        ),
        Text(
          l10n.adminPlanRsvpEmailsLine(settings.rsvpEmailsPerDay),
          style: text.bodySmall,
        ),
        const SizedBox(height: Space.sm),
        Align(
          alignment: Alignment.centerRight,
          child: OutlinedButton(
            key: ValueKey('plan-change-${plan.value}'),
            onPressed: () =>
                unawaited(context.push('/admin/plans/${plan.value}')),
            child: Text(l10n.adminPlanChange(name)),
          ),
        ),
      ],
    );
  }
}

/// One plan's page, at `/admin/plans/<plan>` (#205): a switch for each
/// feature and a box for each limit, filled from what it has now, and
/// Save, which changes it for every team on it at once. Turning a feature
/// off asks first, since it turns it off for the teams on the plan that
/// have it on. Checked here before saving, and again by the server.
class AdminPlanScreen extends ConsumerStatefulWidget {
  const new({required this.plan, super.key});

  final TeamPlan plan;

  @override
  ConsumerState<AdminPlanScreen> createState() => _AdminPlanScreenState();
}

class _AdminPlanScreenState extends ConsumerState<AdminPlanScreen> {
  final _storage = TextEditingController();
  final _players = TextEditingController();
  final _rsvpEmails = TextEditingController();
  Set<PlanFeature> _features = const {};

  /// The platform default storage, rather than the plan's own.
  bool _storageDefault = true;

  /// Filled from the plan once the settings arrive.
  bool _loaded = false;
  bool _saving = false;
  Set<PlanProblem> _problems = const {};

  @override
  void dispose() {
    _storage.dispose();
    _players.dispose();
    _rsvpEmails.dispose();
    super.dispose();
  }

  void _load(PlanSettings s, int platformMb) {
    _loaded = true;
    _features = {...s.features};
    _storageDefault = s.storageMb == null;
    _storage.text = '${s.storageMbOr(platformMb)}';
    _players.text = '${s.playersMax}';
    _rsvpEmails.text = '${s.rsvpEmailsPerDay}';
  }

  PlanSettings _read() => PlanSettings(
    features: _features,
    storageMb: _storageDefault ? null : int.tryParse(_storage.text.trim()) ?? 0,
    playersMax: int.tryParse(_players.text.trim()) ?? 0,
    rsvpEmailsPerDay: int.tryParse(_rsvpEmails.text.trim()) ?? 0,
  );

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final plan = widget.plan;
    final name = planName(l10n, plan);
    final settings = _read();
    final problems = planProblems(settings);
    setState(() => _problems = problems);
    if (problems.isNotEmpty) return;
    // A feature turned off goes off for the plan's teams that have it on,
    // so that's asked first.
    final off = [
      for (final f in PlanFeature.values)
        if (!settings.has(f) && ref.read(plansProvider).of(plan).has(f))
          planFeatureInSentence(l10n, f),
    ];
    if (off.isNotEmpty) {
      final ok = await showConfirmDialog(
        context,
        title: l10n.adminPlanTurnOffTitle(joinAnd(l10n, off), name),
        message: l10n.adminPlanTurnOffBody(name),
        confirmLabel: l10n.adminPlanSaveAnyway,
        cancelLabel: l10n.cancel,
        destructive: true,
      );
      if (!ok || !mounted) return;
    }
    setState(() => _saving = true);
    PlanSaveResult? result;
    final saved = await runAdminAction(
      context,
      () async => result = await ref
          .read(adminRepositoryProvider)
          .savePlan(plan, settings),
    );
    if (saved && mounted && result != null) {
      showAppSnackBar(context, _savedText(l10n, name, result!));
    }
    if (mounted) setState(() => _saving = false);
  }

  /// "Saved Premium.", with what it did to the teams on it.
  String _savedText(AppLocalizations l10n, String name, PlanSaveResult r) => [
    l10n.adminPlanSaved(name),
    for (final MapEntry(:key, :value) in r.turnedOff.entries)
      if (value > 0)
        l10n.adminPlanSavedTurnedOff(planFeatureName(l10n, key), value),
    if (r.storage > 0) l10n.adminPlanSavedStorage(r.storage),
  ].join(' ');

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final plan = widget.plan;
    final name = planName(l10n, plan);
    final config = ref.watch(appConfigProvider);
    final platformMb = platformStorageMb(ref);
    if (!_loaded && config.value != null) {
      _load(ref.read(plansProvider).of(plan), platformMb);
    }
    final count = ref.watch(adminPlanCountsProvider).value?[plan];
    String? error(PlanProblem p, int max) =>
        _problems.contains(p) ? l10n.adminRangeError(1, max) : null;

    Widget number(
      TextEditingController c,
      String label,
      String help,
      String? errorText, {
      Key? key,
      bool enabled = true,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: Space.md),
      child: TextField(
        key: key,
        controller: c,
        enabled: enabled,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: label,
          helperText: help,
          helperMaxLines: 4,
          errorText: errorText,
          errorMaxLines: 3,
        ),
      ),
    );

    return AdminScaffold(
      section: AdminSection.plans,
      title: name,
      body: !_loaded
          ? config.hasError
                ? LoadError(onRetry: () => ref.invalidate(appConfigProvider))
                : const Center(child: CircularProgressIndicator())
          : AdminBody(
              maxWidth: 640,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.lg),
                  child: Text(
                    count == null
                        ? l10n.adminPlanPageIntro(name)
                        : '${l10n.adminPlanOnIt(count, name)} '
                              '${l10n.adminPlanPageIntro(name)}',
                  ),
                ),
                AdminSectionCard(
                  title: l10n.adminPlanFeatures,
                  children: [
                    for (final f in PlanFeature.values)
                      SwitchListTile(
                        key: ValueKey('feature-${f.value}'),
                        contentPadding: EdgeInsets.zero,
                        title: Text(planFeatureName(l10n, f)),
                        subtitle: Text(_featureHelp(l10n, f)),
                        value: _features.contains(f),
                        onChanged: (on) => setState(
                          () => _features = on
                              ? {..._features, f}
                              : ({..._features}..remove(f)),
                        ),
                      ),
                  ],
                ),
                AdminSectionCard(
                  title: l10n.adminPlanLimits,
                  children: [
                    // The platform default, which Platform settings sets,
                    // or the plan's own.
                    SwitchListTile(
                      key: const Key('storage-default'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.adminPlanStorageDefault),
                      subtitle: Text(
                        l10n.adminPlanStorageDefaultHelp(
                          formatBytes(platformMb * bytesPerMb),
                        ),
                      ),
                      value: _storageDefault,
                      onChanged: (on) => setState(() {
                        _storageDefault = on;
                        if (on) _storage.text = '$platformMb';
                      }),
                    ),
                    number(
                      _storage,
                      l10n.adminPlanStorage,
                      l10n.adminPlanStorageHelp(1, Limits.storageQuotaMaxMb),
                      _storageDefault
                          ? null
                          : error(
                              PlanProblem.storage,
                              Limits.storageQuotaMaxMb,
                            ),
                      key: const Key('storage'),
                      enabled: !_storageDefault,
                    ),
                    number(
                      _players,
                      l10n.adminPlanPlayers,
                      l10n.adminPlanPlayersHelp(1, Limits.playersPerGroupMax),
                      error(PlanProblem.players, Limits.playersPerGroupMax),
                      key: const Key('players'),
                    ),
                    number(
                      _rsvpEmails,
                      l10n.adminPlanRsvpEmails,
                      l10n.adminPlanRsvpEmailsHelp(
                        1,
                        Limits.rsvpEmailsPerTeamPerDayMax,
                      ),
                      error(
                        PlanProblem.rsvpEmails,
                        Limits.rsvpEmailsPerTeamPerDayMax,
                      ),
                      key: const Key('rsvpEmails'),
                    ),
                  ],
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    key: const Key('save-plan'),
                    onPressed: _saving ? null : () => unawaited(_save()),
                    child: Text(l10n.save),
                  ),
                ),
                const SizedBox(height: Space.lg),
              ],
            ),
    );
  }
}
