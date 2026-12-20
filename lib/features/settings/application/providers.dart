import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/schemes.dart' show TeamSchemeLook;
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/logging.dart';
import 'package:battleplan/core/scheme_defaults.dart';
import 'package:battleplan/core/theme_override.dart';
import 'package:battleplan/features/admin/application/providers.dart'
    show appConfigProvider, themeOverridesProvider;
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/domain/special_edition.dart';
import 'package:battleplan/features/settings/domain/local_prefs_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'providers.g.dart';

/// Overridden in app/providers.dart.
@Riverpod(keepAlive: true)
LocalPrefsRepository localPrefsRepository(Ref ref) =>
    throw UnimplementedError('Wired in app/providers.dart');

/// My default color scheme (SET-2): this device's copy at once, then the
/// account's, which wins (another device may have changed it), or for an
/// account that's picked none, the platform's (#142). The profile is
/// watched, not listened to, so a profile that loaded before this provider was
/// first read still counts.
@Riverpod(keepAlive: true)
class DefaultSchemeController extends _$DefaultSchemeController {
  @override
  TeamScheme build() {
    final uid = ref.watch(authUserProvider.select((a) => a.value?.uid));
    final prefs = ref.watch(localPrefsRepositoryProvider);
    final local = prefs.defaultScheme(uid: uid);
    // Only the signed-in account's profile: right after a switch, the
    // previous one may still be the last value.
    final (loaded, picked) = ref.watch(
      myProfileProvider.select((p) {
        final profile = p.value;
        return profile != null && profile.uid == uid
            ? (true, profile.pickedScheme)
            : (false, null);
      }),
    );
    // Someone who's picked none sees the platform's default (#142), set in
    // the Super Admin Panel, or the app's own when it sets none. Until the
    // settings load, this device's copy stands, so nothing flashes.
    var synced = picked;
    if (loaded && picked == null) {
      final (known, platform) = ref.watch(
        appConfigProvider.select((c) => (c.hasValue, c.value?.defaultScheme)),
      );
      if (known) synced = platform ?? defaultTeamScheme;
    }
    if (uid != null && synced != null && synced != local) {
      unawaited(prefs.setDefaultScheme(uid, synced));
    }
    return synced ?? local;
  }

  /// Applies at once, is remembered on this device, and syncs to
  /// users.colorScheme. The profile stream then carries the same value; if
  /// the write fails, the old value comes back and the error is rethrown.
  Future<void> set(TeamScheme value) async {
    final old = state;
    // Picking the one already showing still counts when it's only the
    // platform's default (#142): it's theirs from then on.
    final picked = ref.read(myProfileProvider).value?.pickedScheme;
    if (value == old && picked != null) return;
    state = value;
    final uid = ref.read(authUserProvider).value?.uid;
    if (uid == null) return;
    final prefs = ref.read(localPrefsRepositoryProvider);
    await prefs.setDefaultScheme(uid, value);
    try {
      await ref.read(userRepositoryProvider).setColorScheme(uid, value);
    } on Object catch (e) {
      Log.warn('Color scheme sync failed', e);
      if (ref.mounted) state = old;
      await prefs.setDefaultScheme(uid, old);
      rethrow;
    }
  }
}

/// The scheme outside a team: the default ([defaultTeamScheme], Black)
/// signed out, else my default.
@Riverpod(keepAlive: true)
TeamScheme appScheme(Ref ref) {
  // Watched always and first, so the controller exists from the first frame.
  final mine = usableDefault(ref);
  final auth = ref.watch(authUserProvider);
  // The default only once auth has loaded with nobody signed in. While it
  // restores, `mine` is the cached default, so a cold start doesn't flash.
  return auth.hasValue && auth.value == null ? defaultTeamScheme : mine;
}

/// My default ([DefaultSchemeController]), or Black while it's a saved
/// theme that isn't there (deleted, or not loaded yet, #82), as the Boot
/// Camp Mix scheme it's drawn in (#85: [TeamSchemeLook.look]).
TeamScheme usableDefault(Ref ref) =>
    (usableScheme(
              ref.watch(defaultSchemeControllerProvider),
              ref.watch(themeOverridesProvider),
            ) ??
            defaultTeamScheme)
        .look;

/// The scheme a member sees a team in (SET-2, owner's request 2026-11-08):
/// their own explicit [pick], else the team's [teamDefault] its admins set,
/// else their own default [mine]. While a [special] edition scheme is on
/// for the team (#200) it comes before the team's default, and before a
/// pick made before it was turned on: [pick] is then only a pick made
/// since (`SpecialEdition.pickOf`).
TeamScheme resolveTeamScheme({
  required TeamScheme? pick,
  required TeamScheme? teamDefault,
  required TeamScheme mine,
  TeamScheme? special,
}) => pick ?? special ?? teamDefault ?? mine;

/// The scheme I see [groupId] in ([resolveTeamScheme]): my pick on my
/// membership, else the team's special edition scheme while one is on
/// (#200), else the team's default, else my default. The team is read
/// only while I'm on it, through the read my teams already keep
/// (myTeams), so this provider (kept for the session) keeps no reads of a
/// team I've left or only viewed: a super admin viewing a team they
/// aren't on sees it in their default.
///
/// Always one of the Boot Camp Mix schemes (#85): a pick or default the app
/// no longer offers is drawn in its closest ([TeamSchemeLook.look]).
@Riverpod(keepAlive: true)
TeamScheme teamScheme(Ref ref, GroupId groupId) =>
    _teamScheme(ref, groupId).look;

TeamScheme _teamScheme(Ref ref, GroupId groupId) {
  final (loaded, mine) = ref.watch(
    myMembershipsProvider.select((a) {
      final list = a.value;
      if (list == null) return (false, null);
      final mine = list.where((m) => m.groupId == groupId).firstOrNull;
      // Only what decides the scheme: a membership changes with every
      // message read.
      return (
        true,
        mine == null
            ? null
            : (pick: mine.colorScheme, over: mine.colorSchemeOver),
      );
    }),
  );
  final fallback = usableDefault(ref);
  // A saved theme that isn't there (#82) counts as no pick or default.
  final themes = ref.watch(themeOverridesProvider);
  if (loaded && mine == null) return fallback;
  if (loaded) {
    final (teamLoaded, team) = ref.watch(
      groupProvider(groupId).select((a) {
        final g = a.value;
        // The team's default, and its special edition scheme while one is
        // on (#200), which comes before a pick from before it.
        return (
          a.hasValue,
          g == null
              ? null
              : (
                  teamDefault: g.colorScheme,
                  special: g.specialScheme,
                  pick: g.countedPick(mine?.pick, mine?.over),
                ),
        );
      }),
    );
    if (teamLoaded) {
      return resolveTeamScheme(
        pick: usableScheme(team?.pick, themes),
        special: team?.special,
        teamDefault: usableScheme(team?.teamDefault, themes),
        mine: fallback,
      );
    }
  }
  // Still loading: this device's last copy, so a cold start into a team
  // paints in the right scheme on its first frame; with no copy, my pick,
  // which is on my membership.
  final uid = ref.watch(authUserProvider.select((a) => a.value?.uid));
  return usableScheme(
        ref
            .watch(localPrefsRepositoryProvider)
            .teamScheme(groupId.value, uid: uid),
        themes,
      ) ??
      usableScheme(mine?.pick, themes) ??
      fallback;
}

/// Keeps this device's copy of how I see my teams current (for
/// [teamScheme] on a cold start): my pick, else the team's special edition
/// scheme while one is on (#200), else the team's default, for each team
/// that has one. A team whose own read hasn't come back yet
/// keeps its last copy, so a cold start into it doesn't flash my default
/// before its default arrives. Watched at the app root.
@Riverpod(keepAlive: true)
void teamSchemeCache(Ref ref) {
  // Written only when it changes: my teams change with every new message.
  Map<String, TeamScheme>? last;
  ref.listen(myTeamsProvider, (_, next) {
    final uid = ref.read(authUserProvider).value?.uid;
    final list = next.value;
    final memberships = ref.read(myMembershipsProvider).value;
    if (uid == null || list == null || memberships == null) return;
    final loaded = {for (final t in list) t.group.id: t.group};
    final prefs = ref.read(localPrefsRepositoryProvider);
    final schemes = {
      for (final m in memberships)
        m.groupId.value: ?switch (loaded[m.groupId]) {
          // A team still loading: its last copy, which may be its special
          // edition scheme (#200), else my pick.
          null => prefs.teamScheme(m.groupId.value, uid: uid) ?? m.colorScheme,
          // My pick that counts, else the special edition scheme while
          // one is on, else the team's default.
          final team => team.pickOf(m) ?? team.shownDefault,
        },
    };
    if (last != null && mapEquals(last, schemes)) return;
    last = schemes;
    unawaited(prefs.setTeamSchemes(uid, schemes));
  }, fireImmediately: true);
}
