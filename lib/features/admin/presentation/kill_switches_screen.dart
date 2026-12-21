import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/kill_switches.dart';
import 'package:battleplan/core/widgets/confirm_dialog.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/core/widgets/viewer_zone.dart';
import 'package:battleplan/features/admin/application/providers.dart';
import 'package:battleplan/features/admin/presentation/admin_widgets.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A switch's words: the owner's own, "Disable file uploads" (#206).
String killSwitchName(AppLocalizations l10n, KillSwitch which) =>
    switch (which) {
      KillSwitch.pushes => l10n.adminKillPushes,
      KillSwitch.emails => l10n.adminKillEmails,
      KillSwitch.teamCreation => l10n.adminKillTeamCreation,
      KillSwitch.privateMessages => l10n.adminKillPrivateMessages,
      KillSwitch.signups => l10n.adminKillSignups,
      KillSwitch.googleLogins => l10n.adminKillGoogleLogins,
      KillSwitch.appleLogins => l10n.adminKillAppleLogins,
      KillSwitch.emailLogins => l10n.adminKillEmailLogins,
      KillSwitch.teamJoins => l10n.adminKillTeamJoins,
      KillSwitch.uploads => l10n.adminKillUploads,
      KillSwitch.maps => l10n.adminKillMaps,
    };

/// What a switch stops, and whom, under its name.
String _help(AppLocalizations l10n, KillSwitch which) => switch (which) {
  KillSwitch.pushes => l10n.adminKillPushesHelp,
  KillSwitch.emails => l10n.adminKillEmailsHelp,
  KillSwitch.teamCreation => l10n.adminKillTeamCreationHelp,
  KillSwitch.privateMessages => l10n.adminKillPrivateMessagesHelp,
  KillSwitch.signups => l10n.adminKillSignupsHelp,
  KillSwitch.googleLogins => l10n.adminKillGoogleLoginsHelp,
  KillSwitch.appleLogins => l10n.adminKillAppleLoginsHelp,
  KillSwitch.emailLogins => l10n.adminKillEmailLoginsHelp,
  KillSwitch.teamJoins => l10n.adminKillTeamJoinsHelp,
  KillSwitch.uploads => l10n.adminKillUploadsHelp,
  KillSwitch.maps => l10n.adminKillMapsHelp,
};

/// The switches in three groups, in the order the owner listed them, the
/// three sign-in switches where "disable logins" was.
List<(String, List<KillSwitch>)> _groups(AppLocalizations l10n) => [
  (l10n.adminKillGroupSending, const [KillSwitch.pushes, KillSwitch.emails]),
  (
    l10n.adminKillGroupAccounts,
    const [
      KillSwitch.signups,
      KillSwitch.googleLogins,
      KillSwitch.appleLogins,
      KillSwitch.emailLogins,
    ],
  ),
  (
    l10n.adminKillGroupTeams,
    const [
      KillSwitch.teamCreation,
      KillSwitch.privateMessages,
      KillSwitch.teamJoins,
      KillSwitch.uploads,
      KillSwitch.maps,
    ],
  ),
];

/// The Super Admin Panel's Kill switches, at `/admin/kill-switches` (#206,
/// ADMIN-20; the owner 2026-12-21: "add a kill switch section to the super
/// admin panel that allows a super admin to disable push notifications
/// globally. I would like individual kill switch toggles for the
/// following", and then "add kill switches for each login type supported,
/// instead of a single disable logins switch (google, apple, internal)"):
/// a switch for each, which stops what it names for everyone at once, with
/// when and by whom it went on. Turning one on asks first; turning it off
/// doesn't. Each takes effect as it's flipped, with no Save.
class AdminKillSwitchesScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<AdminKillSwitchesScreen> createState() =>
      _AdminKillSwitchesScreenState();
}

class _AdminKillSwitchesScreenState
    extends ConsumerState<AdminKillSwitchesScreen> {
  /// The switches being saved, which wait for the server.
  final Set<KillSwitch> _saving = {};

  Future<void> _flip(KillSwitch which, {required bool on}) async {
    final l10n = AppLocalizations.of(context);
    final name = killSwitchName(l10n, which);
    if (on) {
      final ok = await showConfirmDialog(
        context,
        title: l10n.adminKillConfirmTitle(name),
        message: '${_help(l10n, which)}\n\n${l10n.adminKillConfirmBody}',
        confirmLabel: l10n.adminKillConfirm,
        cancelLabel: l10n.cancel,
        destructive: true,
      );
      if (!ok || !mounted) return;
    }
    setState(() => _saving.add(which));
    var teams = 0;
    final done = await runAdminAction(
      context,
      () async => teams = await ref
          .read(adminRepositoryProvider)
          .setKillSwitch(which, on: on),
    );
    if (!mounted) return;
    setState(() => _saving.remove(which));
    if (done) {
      showAppSnackBar(
        context,
        [
          if (on)
            l10n.adminKillTurnedOn(name)
          else
            l10n.adminKillTurnedOff(name),
          if (teams > 0) l10n.adminKillTeamsMarked(teams),
        ].join(' '),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final config = ref.watch(appConfigProvider);
    final on = config.value?.killSwitches ?? const {};
    return AdminScaffold(
      section: AdminSection.killSwitches,
      title: l10n.adminKillSwitches,
      body: config.value == null
          ? config.hasError
                ? LoadError(onRetry: () => ref.invalidate(appConfigProvider))
                : const Center(child: CircularProgressIndicator())
          : AdminBody(
              maxWidth: 720,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.lg),
                  child: Text(l10n.adminKillSwitchesIntro),
                ),
                for (final (title, switches) in _groups(l10n))
                  AdminSectionCard(
                    title: title,
                    children: [
                      for (final which in switches)
                        _SwitchTile(
                          which: which,
                          state: on[which],
                          saving: _saving.contains(which),
                          onChanged: (v) => _flip(which, on: v),
                        ),
                    ],
                  ),
              ],
            ),
    );
  }
}

/// One switch: its name, what it stops, and when and by whom it went on.
class _SwitchTile extends ConsumerWidget {
  const new({
    required this.which,
    required this.state,
    required this.saving,
    required this.onChanged,
  });

  final KillSwitch which;

  /// Null while it's off.
  final KillSwitchState? state;
  final bool saving;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final s = state;
    final by = s?.by;
    final me = ref.watch(authUserProvider.select((a) => a.value?.uid));
    // Their name, from their profile; theirs is "you".
    final who = by == null
        ? null
        : by == me
        ? l10n.adminKillByYou
        : ref.watch(adminPersonNameProvider(by)).value ?? by;
    final when = s?.since == null
        ? null
        : adminDateTime(l10n, s!.since, zone: ViewerZone.of(context));
    final status = s == null
        ? null
        : when == null
        ? l10n.adminKillOn
        : who == null
        ? l10n.adminKillOnSince(when)
        : l10n.adminKillOnSinceBy(when, who);
    return SwitchListTile(
      key: ValueKey('kill-${which.value}'),
      contentPadding: EdgeInsets.zero,
      title: Text(killSwitchName(l10n, which)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_help(l10n, which)),
          if (status != null)
            Padding(
              padding: const EdgeInsets.only(top: Space.xs),
              child: Text(
                status,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
      value: s != null,
      onChanged: saving ? null : onChanged,
    );
  }
}
