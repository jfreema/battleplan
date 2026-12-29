import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/core/widgets/team_badge.dart';
import 'package:battleplan/core/widgets/viewer_zone.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/my_team.dart';
import 'package:battleplan/features/groups/groups.dart';
import 'package:battleplan/features/notifications/application/providers.dart';
import 'package:battleplan/features/notifications/application/push_registration.dart';
import 'package:battleplan/features/notifications/domain/push_repository.dart';
import 'package:battleplan/features/notifications/presentation/notification_labels.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Settings → Notifications (SET-3): whether this device may notify, with
/// how to turn it on (NOTIF-1, NOTIF-9); the global switches (NOTIF-4),
/// with Players who can't go for a coach or an admin (#197); and each
/// team's level, which opens that team's screen (NOTIF-3).
class NotificationSettingsScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends ConsumerState<NotificationSettingsScreen> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Coming back from the system settings may have changed the answer.
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.invalidate(pushPermissionProvider),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _turnOn() async {
    await ref.read(pushRegistrationProvider.notifier).requestAndRegister();
    if (mounted) ref.invalidate(pushPermissionProvider);
  }

  Future<void> _setPref(NotificationPref pref, {required bool enabled}) async {
    final l10n = AppLocalizations.of(context);
    final uid = ref.read(authUserProvider).value?.uid;
    if (uid == null) return;
    try {
      await ref
          .read(userRepositoryProvider)
          .setNotificationPref(uid, pref, enabled: enabled);
    } on Object {
      if (mounted) showAppSnackBar(context, l10n.notificationSaveFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final profile = ref.watch(myProfileProvider).value;
    final teams = ref.watch(myTeamsProvider).value ?? const <MyTeam>[];
    final now = DateTime.now();
    // Players who can't go is for coaches and admins (#197), so only
    // someone who is one, on a team with players that's still going, has
    // its switch.
    final coaches = teams.any(
      (t) =>
          t.group.hasPlayers &&
          t.group.archivedAt == null &&
          (t.membership.isAdmin || t.membership.isCoach),
    );

    // One switch for every team, so it says what my teams do: Dues, Fees,
    // or both (#241).
    final words = {
      for (final t in teams)
        if (t.group.has(TeamFeature.dues) && t.group.archivedAt == null)
          t.group.duesWord,
    };
    final duesWord = words.length > 1 ? 'both' : words.firstOrNull ?? 'dues';

    const headingGap = SizedBox(height: 10);
    const gap = SizedBox(height: 12);
    // The app's frame and Settings' rows, so the page reads as part of
    // Settings (#14, 2026-11-16; it had a plain bar and its own margins).
    return GumdropScaffold(
      maxWidth: 560,
      title: l10n.notificationSettings,
      // From Profile (#28), a bell's gear, or a team's notifications.
      backLabel: backLabelFrom(context, l10n.profile),
      body: PageList(
        children: [
          PageHeading(l10n.pushThisDevice),
          headingGap,
          SettingsCard(
            children: [_DeviceStatus(onTurnOn: () => unawaited(_turnOn()))],
          ),
          gap,
          PageHeading(l10n.notifyMeAbout),
          const SizedBox(height: 4),
          Text(
            l10n.notifyAllTeamsHelp,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          headingGap,
          SettingsCard(
            children: [
              for (final pref in shownNotificationPrefs)
                SwitchListTile(
                  title: Text(
                    notificationPrefLabel(l10n, pref, duesWord: duesWord),
                  ),
                  value: profile?.notifies(pref) ?? true,
                  onChanged: profile == null
                      ? null
                      : (v) => unawaited(_setPref(pref, enabled: v)),
                ),
              if (coaches)
                SwitchListTile(
                  title: Text(l10n.prefPlayerNotGoing),
                  subtitle: Text(l10n.prefPlayerNotGoingHelp),
                  value:
                      profile?.notifies(NotificationPref.playerNotGoing) ??
                      true,
                  onChanged: profile == null
                      ? null
                      : (v) => unawaited(
                          _setPref(NotificationPref.playerNotGoing, enabled: v),
                        ),
                ),
            ],
          ),
          if (teams.isNotEmpty) ...[
            gap,
            PageHeading(l10n.teamSwitcherTitle),
            headingGap,
            SettingsCard(
              children: [
                for (final t in teams)
                  ListTile(
                    leading: TeamBadge(
                      name: t.group.name,
                      color: t.group.color == null
                          ? null
                          : Color(t.group.color!),
                    ),
                    title: Text(t.group.name),
                    subtitle: Text(
                      [
                        notificationLevelLabel(
                          l10n,
                          t.membership.notificationLevel,
                        ),
                        ?muteLabel(
                          l10n,
                          t.membership,
                          now,
                          zone: ViewerZone.of(context),
                        ),
                      ].join(' · '),
                    ),
                    trailing: t.membership.isMutedAt(now)
                        ? const Icon(AppIcons.muted, size: 18)
                        : null,
                    onTap: () => context.push(
                      '/g/${t.group.id.value}/notifications',
                      // Its back says where it goes: here, not Team
                      // settings.
                      extra: BackLabel(l10n.notificationSettings),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// This device's permission, and how to turn notifications on.
class _DeviceStatus extends ConsumerWidget {
  const new({required this.onTurnOn});

  final VoidCallback onTurnOn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final status = ref.watch(pushPermissionProvider).value;
    final platform = ref.watch(pushRepositoryProvider).platform;
    final needsHomeScreen = ref.watch(browserInfoProvider).pushNeedsHomeScreen;
    final (icon, title, help, canAsk) = switch (status) {
      null => (AppIcons.notifications, '', null, false),
      _ when needsHomeScreen => (
        AppIcons.homeScreen,
        l10n.pushStatusUnavailable,
        l10n.pushHomeScreenBody,
        false,
      ),
      PushPermission.authorized => (
        AppIcons.notificationsOn,
        l10n.pushStatusOn,
        null,
        false,
      ),
      PushPermission.notDetermined => (
        AppIcons.muted,
        l10n.pushStatusOff,
        l10n.pushOffHelp,
        true,
      ),
      // Android can ask again after one "Don't allow"; iOS and browsers
      // answer at once without asking, so the help says where to go.
      PushPermission.denied => (
        AppIcons.muted,
        l10n.pushStatusBlocked,
        platform == DevicePlatform.web
            ? l10n.pushBlockedHelpWeb
            : l10n.pushBlockedHelpPhone,
        platform == DevicePlatform.android,
      ),
      PushPermission.unavailable => (
        AppIcons.muted,
        l10n.pushStatusUnavailable,
        null,
        false,
      ),
    };
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: help == null ? null : Text(help),
      trailing: canAsk
          ? FilledButton(onPressed: onTurnOn, child: Text(l10n.pushTurnOn))
          : null,
    );
  }
}
