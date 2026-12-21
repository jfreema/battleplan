import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter/foundation.dart';

// The Super Admin Panel's kill switches (#206, ADMIN-20; the owner
// 2026-12-21: "add a kill switch section to the super admin panel ... I
// would like individual kill switch toggles", and then "add kill switches
// for each login type supported, instead of a single disable logins switch
// (google, apple, internal)"). Each one a super admin turns on stops what
// it names for everyone at once, with no release, until it's turned off.
// They're kept in config/app.killSwitches, which every signed-in app reads
// live; the server enforces each one (functions/src/admin/kill_switches.ts),
// and the app says so before anyone tries.

/// One switch that's on: when, and by whom (a uid). Either may be missing
/// when it was written by hand, or came from Platform settings' older
/// "Anyone can create teams".
@immutable
class KillSwitchState {
  const new({this.since, this.by});

  final DateTime? since;
  final String? by;

  @override
  bool operator ==(Object other) =>
      other is KillSwitchState && other.since == since && other.by == by;

  @override
  int get hashCode => Object.hash(since, by);

  @override
  String toString() => 'KillSwitchState($since, $by)';
}

/// The switches that stop super admins too: what the server sends or pays
/// Google for, which nobody's role needs. The rest never stop a super
/// admin, so the people who turn them off can always sign in and check
/// the rest of the app.
const Set<KillSwitch> stopsEveryone = {
  KillSwitch.pushes,
  KillSwitch.emails,
  KillSwitch.maps,
};

/// Whether [which] is on in [on] and stops someone who is ([superAdmin]) or
/// isn't a super admin.
bool switchStops(
  Map<KillSwitch, KillSwitchState> on,
  KillSwitch which, {
  required bool superAdmin,
}) => on.containsKey(which) && (!superAdmin || stopsEveryone.contains(which));

/// The refusal code the server gives for each switch. Team creation keeps
/// createGroup's older `group-creation-off`, which it gives as
/// `permission-denied`; the rest come as `failed-precondition`.
const Map<KillSwitch, String> killSwitchCodes = {
  KillSwitch.pushes: 'pushes-off',
  KillSwitch.emails: 'emails-off',
  KillSwitch.teamCreation: 'group-creation-off',
  KillSwitch.privateMessages: 'private-messages-off',
  KillSwitch.signups: 'signups-off',
  KillSwitch.googleLogins: 'google-logins-off',
  KillSwitch.appleLogins: 'apple-logins-off',
  KillSwitch.emailLogins: 'email-logins-off',
  KillSwitch.teamJoins: 'joins-off',
  KillSwitch.uploads: 'uploads-off',
  KillSwitch.maps: 'maps-off',
};

/// The switch a server refusal's [code] names, or null for any other.
KillSwitch? killSwitchForCode(String? code) {
  for (final MapEntry(:key, :value) in killSwitchCodes.entries) {
    if (value == code) return key;
  }
  return null;
}

/// A callable's `failed-precondition` refusal as [SwitchedOff] when its
/// [message] is a switch's code, or null.
SwitchedOff? switchedOffFrom(String? message) {
  final which = killSwitchForCode(serverMessage(message));
  return which == null ? null : SwitchedOff(which, message);
}

/// The sign-in switch for a session that signed in with [provider] (the ID
/// token's sign_in_provider): Google, Apple, or email, which is a password
/// or an emailed sign-in link, BattlePlan's own accounts.
KillSwitch? loginSwitchFor(String? provider) => switch (provider) {
  'google.com' => KillSwitch.googleLogins,
  'apple.com' => KillSwitch.appleLogins,
  'password' || 'emailLink' => KillSwitch.emailLogins,
  _ => null,
};

/// The switches that are on in `config/app` ([raw], its `killSwitches`),
/// with [date] reading a stored time (a Timestamp, in the data layer).
/// Anything that isn't a switch this app knows, or isn't a map, is left
/// out. [allowUserGroupCreation] is Platform settings' older "Anyone can
/// create teams": false reads as team creation on, the switch it became.
Map<KillSwitch, KillSwitchState> killSwitchesFromConfig(
  Object? raw, {
  required DateTime? Function(Object?) date,
  Object? allowUserGroupCreation,
}) {
  final out = <KillSwitch, KillSwitchState>{};
  if (raw is Map) {
    for (final MapEntry(:key, :value) in raw.entries) {
      final which = KillSwitch.tryParse('$key');
      if (which == null || value is! Map) continue;
      out[which] = KillSwitchState(
        since: date(value['since']),
        by: value['by'] is String ? value['by'] as String : null,
      );
    }
  }
  if (allowUserGroupCreation == false) {
    out.putIfAbsent(KillSwitch.teamCreation, () => const KillSwitchState());
  }
  return out;
}

/// What someone who isn't a super admin is told when they reach something
/// a switch has turned off. It says it's for now, and never names a kill
/// switch.
String switchedOffText(AppLocalizations l10n, KillSwitch which) =>
    switch (which) {
      KillSwitch.pushes => l10n.switchedOffPushes,
      KillSwitch.emails => l10n.switchedOffEmails,
      KillSwitch.teamCreation => l10n.createTeamTurnedOff,
      KillSwitch.privateMessages => l10n.switchedOffPrivateMessages,
      KillSwitch.signups => l10n.switchedOffSignups,
      KillSwitch.googleLogins => l10n.switchedOffGoogleLogins,
      KillSwitch.appleLogins => l10n.switchedOffAppleLogins,
      KillSwitch.emailLogins => l10n.switchedOffEmailLogins,
      KillSwitch.teamJoins => l10n.switchedOffTeamJoins,
      KillSwitch.uploads => l10n.switchedOffUploads,
      KillSwitch.maps => l10n.switchedOffMaps,
    };
