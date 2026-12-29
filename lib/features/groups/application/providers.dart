import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/admin/application/providers.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/groups/application/team_editor.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/group_repository.dart';
import 'package:battleplan/features/groups/domain/invite.dart';
import 'package:battleplan/features/groups/domain/invite_repository.dart';
import 'package:battleplan/features/groups/domain/media.dart';
import 'package:battleplan/features/groups/domain/media_repository.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/groups/domain/my_team.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'providers.g.dart';

/// Overridden in app/providers.dart.
@Riverpod(keepAlive: true)
GroupRepository groupRepository(Ref ref) =>
    throw UnimplementedError('Wired in app/providers.dart');

/// Overridden in app/providers.dart.
@Riverpod(keepAlive: true)
MemberRepository memberRepository(Ref ref) =>
    throw UnimplementedError('Wired in app/providers.dart');

/// My teams' memberships, live. A team archived from the Super Admin Panel
/// (#203, ADMIN-17) is left out, by its memberships' `teamHidden` mark, so
/// it's gone from Teams, the switcher and everything that lists my teams,
/// and its address says I'm not on it, as a deleted team's does. A super
/// admin on it can still open it from the panel, as a team they aren't on.
@Riverpod(keepAlive: true)
Stream<List<Membership>> myMemberships(Ref ref) {
  final user = ref.watch(authUserProvider).value;
  if (user == null) return Stream.value(const []);
  return ref
      .watch(memberRepositoryProvider)
      .watchMyMemberships(UserId(user.uid))
      .map(
        (all) => [
          for (final m in all)
            if (!m.teamHidden) m,
        ],
      );
}

/// My direct conversations that have messages, newest first (CHAT-19):
/// my memberships of them, one query. Enough for the Messages badge; the
/// list reads each conversation too.
@Riverpod(keepAlive: true)
Stream<List<Membership>> myDirectMemberships(Ref ref) {
  final user = ref.watch(authUserProvider).value;
  if (user == null) return Stream.value(const []);
  return ref
      .watch(memberRepositoryProvider)
      .watchMyDirectChats(UserId(user.uid));
}

/// Someone's membership of a team I'm on, live, or null when they aren't
/// on it (the person page, TEAM-15); or mine of a direct conversation.
@riverpod
Stream<Membership?> member(Ref ref, GroupId groupId, UserId uid) =>
    ref.watch(memberRepositoryProvider).watchMember(groupId, uid);

/// What someone shares with a team (TEAM-10), live, or null when nothing
/// is shared or it's hidden from me (#45).
@riverpod
Stream<SharedContact?> memberContact(Ref ref, GroupId groupId, UserId uid) =>
    ref.watch(memberRepositoryProvider).watchContact(groupId, uid);

/// How to reach someone through their account, for their card (TEAM-3,
/// ROADMAP tasks 621 and 622): their profile's number and their account's
/// email, or null. The card asks only when I'm one of the team's admins or
/// coaches or a super admin, the only people the server tells
/// (`memberAccountContact`). Null too when the server can't say, offline or
/// from before it had `memberAccountContact`, so the card just leaves the
/// rows out rather than showing an error.
@riverpod
Future<AccountContact?> memberAccountContact(
  Ref ref,
  GroupId groupId,
  UserId uid,
) async {
  try {
    return await ref
        .watch(memberRepositoryProvider)
        .accountContact(groupId, uid);
  } on AppFailure {
    return null;
  }
}

/// A team, live. One you can't read (removed, deleted, or suspended)
/// reads as null, and its read ends there. A suspension can be lifted with
/// nothing to tell its members, so while it's null the read starts over:
/// after [groupRetryFirst], doubling to [groupRetryMax], and whenever the
/// app comes back to the foreground (ADMIN-3). It also starts over when
/// someone else signs in.
@riverpod
Stream<Group?> group(Ref ref, GroupId id) {
  final repo = ref.watch(groupRepositoryProvider);
  // Whose read this is. Signing out ends it as unreadable (the rules
  // refuse a signed-out read), and a provider kept for the session can
  // still hold this one then (teamScheme does, until it's next read), so
  // the next person to sign in on this device got that answer for a team
  // they're on until the retry below: a parent who joined on the phone a
  // coach had just signed out of waited 30 seconds for the team (found by
  // the end-to-end test, 2026-11-16).
  ref.watch(authUserProvider.select((a) => a.value?.uid));
  final out = StreamController<Group?>();
  StreamSubscription<Group?>? sub;
  Timer? retry;
  var wait = groupRetryFirst;
  var gone = false;
  void open() {
    retry?.cancel();
    unawaited(sub?.cancel());
    sub = repo.watchGroup(id).listen((group) {
      out.add(group);
      retry?.cancel();
      gone = group == null;
      if (!gone) {
        wait = groupRetryFirst;
        return;
      }
      retry = Timer(wait, open);
      wait = wait * 2 > groupRetryMax ? groupRetryMax : wait * 2;
    }, onError: out.addError);
  }

  open();
  final lifecycle = AppLifecycleListener(
    onResume: () {
      if (gone) open();
    },
  );
  ref.onDispose(() {
    retry?.cancel();
    lifecycle.dispose();
    unawaited(sub?.cancel());
    unawaited(out.close());
  });
  return out.stream;
}

/// The first wait before reading an unreadable team again; it doubles up
/// to [groupRetryMax].
const groupRetryFirst = Duration(seconds: 30);

/// The longest wait between reads of an unreadable team.
const groupRetryMax = Duration(minutes: 10);

/// [group] without what each chat message changes (#54): the team doc gets
/// a new newest message with every message, and a screen watching the
/// whole of it was drawn again for each. Watch this where the screen
/// doesn't show the newest message, or select the fields it does show; the
/// rest of the team, and whether it's loading or gone, are as [group]'s.
@riverpod
AsyncValue<Group?> settledGroup(Ref ref, GroupId id) => ref.watch(
  groupProvider(id).select((g) => g.whenData((g) => g?.withoutNewestMessage())),
);

/// [id]'s word for what people owe it (#241), "dues" or "fees", for the
/// strings with a `word`. Dues until the team's read.
@riverpod
String duesWord(Ref ref, GroupId id) =>
    ref.watch(groupProvider(id).select((g) => g.value?.duesWord)) ?? 'dues';

/// The most players [id] can have (#205): its plan's limit, which the
/// server holds it to, so "A team can have up to 150 players." says the
/// one that stopped it. [Limits.playersPerGroupMax] until the team's read.
@riverpod
int teamPlayersMax(Ref ref, GroupId id) =>
    ref
        .watch(settledGroupProvider(id))
        .value
        ?.playersMax(ref.watch(plansProvider)) ??
    Limits.playersPerGroupMax;

/// The switcher's list: one group read per membership (ARCH §6.2 query
/// table), most recent activity first, archived teams last.
@Riverpod(keepAlive: true)
AsyncValue<List<MyTeam>> myTeams(Ref ref) {
  final memberships = ref.watch(myMembershipsProvider);
  return memberships.whenData((list) {
    final teams = <MyTeam>[];
    for (final m in list) {
      // The whole team, newest message included: the list is in order of
      // it, and shows its preview (#54 keeps the full watch here).
      final group = ref.watch(groupProvider(m.groupId)).value;
      if (group != null) teams.add(MyTeam(group: group, membership: m));
    }
    teams.sort((a, b) {
      if (a.group.isArchived != b.group.isArchived) {
        return a.group.isArchived ? 1 : -1;
      }
      final x = a.lastActivity ?? DateTime(2000);
      final y = b.lastActivity ?? DateTime(2000);
      return y.compareTo(x);
    });
    return teams;
  });
}

/// How the roster lists its players (TEAM-10).
enum RosterOrder {
  /// By jersey number, players without one last, then by name. The default.
  number,

  /// By name.
  name,
}

/// The roster's order (TEAM-10), kept while the app runs.
@Riverpod(keepAlive: true)
class RosterView extends _$RosterView {
  @override
  RosterOrder build() => RosterOrder.number;

  RosterOrder get order => state;
  set order(RosterOrder value) => state = value;
}

/// A team's roster, sorted by name (TEAM-3).
@riverpod
Stream<List<Membership>> roster(Ref ref, GroupId groupId) => ref
    .watch(memberRepositoryProvider)
    .watchRoster(groupId)
    .map(
      (list) => [...list]
        ..sort(
          (a, b) => a.displayName.toLowerCase().compareTo(
            b.displayName.toLowerCase(),
          ),
        ),
    );

/// The signed-in person's membership on [groupId], if any: of a team, or
/// of a direct conversation (CHAT-19), which isn't among my teams and is
/// read on its own, only once the conversation shows it's one.
@riverpod
Membership? myMembership(Ref ref, GroupId groupId) {
  final team = ref
      .watch(myMembershipsProvider)
      .value
      ?.where((m) => m.groupId == groupId)
      .firstOrNull;
  if (team != null) return team;
  if (!(ref.watch(groupProvider(groupId).select((g) => g.value?.isDirect)) ??
      false)) {
    return null;
  }
  final me = ref.watch(authUserProvider).value?.uid;
  if (me == null) return null;
  return ref.watch(memberProvider(groupId, UserId(me))).value;
}

/// Whether the signed-in person is a read-only member of [groupId]
/// (TEAM-18): they see it all and can't post, vote, answer, or change
/// anything there. Only that, as the membership changes with every message
/// read. A super admin who's one is held to it where only someone on the
/// team acts, such as the chat; their powers on any team stay.
@riverpod
bool readOnlyHere(Ref ref, GroupId groupId) => ref.watch(
  myMembershipProvider(groupId).select((m) => m?.isReadOnly ?? false),
);

/// Where I last was in each team this run, by its tab's route (SPEC §5.2),
/// so Teams opens a team where I left it. The router keeps it.
@Riverpod(keepAlive: true)
class LastTeamTabs extends _$LastTeamTabs {
  @override
  Map<GroupId, String> build() => const {};

  void remember(GroupId groupId, String route) {
    if (state[groupId] != route) state = {...state, groupId: route};
  }
}

/// True while a super admin looks at a team they aren't on (ADMIN-3 View
/// team): its tabs, read-only, with the "Viewing as super admin" banner and
/// moderation. False until their memberships have loaded.
@riverpod
bool viewingAsSuperAdmin(Ref ref, GroupId groupId) {
  final superAdmin = ref.watch(
    authUserProvider.select((a) => a.value?.isSuperAdmin ?? false),
  );
  if (!superAdmin) return false;
  // Right after sign-in the list still holds the previous one.
  final memberships = ref.watch(myMembershipsProvider);
  if (!memberships.hasValue || memberships.isLoading) return false;
  if (memberships.value!.any((m) => m.groupId == groupId)) return false;
  // My own direct conversation (CHAT-19) isn't among my teams.
  return !(ref.watch(groupProvider(groupId).select((g) => g.value?.isDirect)) ??
      false);
}

/// Saves edits to [groupId] (TEAM-5, CHAT-18): directly for its admins,
/// through the audited admin callable for a super admin who isn't one
/// (ADMIN-3).
@riverpod
TeamEditor teamEditor(Ref ref, GroupId groupId) {
  final teamAdmin = ref.watch(myMembershipProvider(groupId))?.isAdmin ?? false;
  final superAdmin = ref.watch(
    authUserProvider.select((a) => a.value?.isSuperAdmin ?? false),
  );
  return TeamEditor(
    ref.watch(groupRepositoryProvider),
    ref.watch(adminRepositoryProvider),
    asSuperAdmin: superAdmin && !teamAdmin,
  );
}

/// A URL for a stored team file (the logo, the chat background, or a Media
/// preview), or null.
@riverpod
Future<String?> teamPhotoUrl(Ref ref, String path) =>
    ref.watch(groupRepositoryProvider).photoUrl(path);

/// Overridden in app/providers.dart.
@Riverpod(keepAlive: true)
MediaRepository mediaRepository(Ref ref) =>
    throw UnimplementedError('Wired in app/providers.dart');

/// The team's files, largest first, for Media (STORE-5). Read once per
/// visit (it lists the bucket); invalidate to refresh after a delete.
@riverpod
Future<TeamMedia> teamMedia(Ref ref, GroupId groupId) =>
    ref.watch(mediaRepositoryProvider).list(groupId);

/// Storage banners dismissed this session, by team and level (STORE-3,
/// STORE-4). Each level is its own, so filling up after dismissing the 90%
/// warning still shows the full banner. A new sign-in starts over.
@Riverpod(keepAlive: true)
class DismissedStorageBanners extends _$DismissedStorageBanners {
  @override
  Set<(GroupId, StorageLevel)> build() {
    ref.watch(authUserProvider.select((a) => a.value?.uid));
    return const {};
  }

  void dismiss(GroupId groupId, StorageLevel level) =>
      state = {...state, (groupId, level)};
}

/// Overridden in app/providers.dart.
@Riverpod(keepAlive: true)
InviteRepository inviteRepository(Ref ref) =>
    throw UnimplementedError('Wired in app/providers.dart');

/// The team's invite link (INV-1).
@riverpod
Future<TeamInvite> teamInvite(Ref ref, GroupId groupId) =>
    ref.watch(inviteRepositoryProvider).teamInvite(groupId);

/// The team's email invites with their state (INV-4).
@riverpod
Future<List<EmailInvite>> emailInvites(Ref ref, GroupId groupId) =>
    ref.watch(inviteRepositoryProvider).emailInvites(groupId);
