import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/dues/domain/due.dart';
import 'package:battleplan/features/dues/domain/dues_repository.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/players/application/providers.dart';
import 'package:battleplan/features/schedule/domain/rsvp.dart' show Participant;
import 'package:battleplan/features/schedule/domain/schedule_rules.dart'
    show participantsFor;
import 'package:battleplan/features/settings/application/providers.dart'
    show localPrefsRepositoryProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'providers.g.dart';

/// Overridden in app/providers.dart.
@Riverpod(keepAlive: true)
DuesRepository duesRepository(Ref ref) =>
    throw UnimplementedError('Wired in app/providers.dart');

/// The teams where I'm a Dues Admin (DUES-6), from my own records. Empty
/// while signed out.
@Riverpod(keepAlive: true)
Stream<Set<GroupId>> myDuesAdminTeams(Ref ref) {
  final uid = ref.watch(authUserProvider.select((a) => a.value?.uid));
  if (uid == null) return Stream.value(const {});
  return ref.watch(duesRepositoryProvider).watchMyDuesAdmin(UserId(uid));
}

/// Whether I see and change every due on [groupId] (DUES-4, DUES-6): its
/// admins, the Dues Admins its owner makes, and super admins. A Dues
/// Admin's record counts only while they're on the team, as the rules
/// say.
@riverpod
bool canRunDues(Ref ref, GroupId groupId) {
  final me = ref.watch(myMembershipProvider(groupId));
  if (me?.isAdmin ?? false) return true;
  if (ref.watch(
    authUserProvider.select((a) => a.value?.isSuperAdmin ?? false),
  )) {
    return true;
  }
  if (me == null) return false;
  return ref.watch(
    myDuesAdminTeamsProvider.select((t) => t.value?.contains(groupId) ?? false),
  );
}

/// Whether I see the Dues Admins screen for [groupId] (DUES-6): its owner,
/// and super admins for support.
@riverpod
bool canManageDuesAdmins(Ref ref, GroupId groupId) {
  final owner = ref.watch(
    myMembershipProvider(groupId).select((m) => m?.role == MemberRole.owner),
  );
  return owner ||
      ref.watch(authUserProvider.select((a) => a.value?.isSuperAdmin ?? false));
}

/// The team's Dues Admins (DUES-6), for its owner.
@riverpod
Stream<List<UserId>> duesAdmins(Ref ref, GroupId groupId) =>
    ref.watch(duesRepositoryProvider).watchDuesAdmins(groupId);

/// The team's dues (admins, DUES-1).
@riverpod
Stream<List<Due>> teamDues(Ref ref, GroupId groupId) =>
    ref.watch(duesRepositoryProvider).watchDues(groupId);

/// Everyone's share of one due (admins, DUES-2).
@riverpod
Stream<List<DueCharge>> dueCharges(Ref ref, GroupId groupId, String dueId) =>
    ref.watch(duesRepositoryProvider).watchDueCharges(groupId, dueId);

/// Every share of every due on [groupId] (admins, DUES-5), for the totals
/// on Dues and Who owes what: each due's own shares ([dueCharges], the
/// same reads the due cards make), together. Loading until the dues and
/// every one's shares have loaded, and failing when any of them fails, so
/// a total is never shown short.
@riverpod
AsyncValue<List<DueCharge>> teamCharges(Ref ref, GroupId groupId) {
  final dues = ref.watch(teamDuesProvider(groupId));
  if (!dues.hasValue) return _pending(dues);
  final each = [
    for (final d in dues.requireValue)
      ref.watch(dueChargesProvider(groupId, d.id)),
  ];
  for (final c in each) {
    if (c.hasError && !c.hasValue) return _pending(c);
  }
  if (each.any((c) => !c.hasValue)) return const AsyncLoading();
  return AsyncData([for (final c in each) ...c.requireValue]);
}

/// Who I pay for on [groupId] (DUES-2): my players on a team, myself in a
/// group, the same people I answer RSVPs for ([participantsFor]). On a team
/// I'm also there myself, last, for any shares of mine from before it was
/// a group made a team (TEAM-14); there are none on other teams. Loading
/// until my membership, the team, and on a team its players and player
/// links have loaded, and failing when any of them fails, so nobody is told
/// they owe nothing before it's known whom they pay for.
@riverpod
AsyncValue<List<DuePayer>> myPayers(Ref ref, GroupId groupId) {
  final memberships = ref.watch(myMembershipsProvider);
  if (!memberships.hasValue) return _pending(memberships);
  final me = ref.watch(myMembershipProvider(groupId));
  if (me == null) return const AsyncData([]);
  return _payersOf(ref, groupId, me);
}

/// Who [me], a member of [groupId], pays for ([myPayers]).
AsyncValue<List<DuePayer>> _payersOf(Ref ref, GroupId groupId, Membership me) {
  final group = ref.watch(settledGroupProvider(groupId));
  if (!group.hasValue) return _pending(group);
  final List<Participant> people;
  if (group.value?.isGroup ?? false) {
    people = participantsFor(me: me, isTeam: false);
  } else {
    final players = ref.watch(playersProvider(groupId));
    if (!players.hasValue) return _pending(players);
    final links = ref.watch(guardianLinksProvider(groupId));
    if (!links.hasValue) return _pending(links);
    people = participantsFor(
      me: me,
      isTeam: true,
      players: players.requireValue,
      links: links.requireValue,
    );
  }
  return AsyncData([
    for (final p in people) (type: p.type, id: p.id, name: p.name),
    if (!(group.value?.isGroup ?? false))
      (type: ParticipantType.member, id: me.uid.value, name: me.displayName),
  ]);
}

/// A read that has no value yet, as [myPayers]' or [teamCharges]': its
/// error, or loading.
AsyncValue<T> _pending<T>(AsyncValue<Object?> v) => v.hasError
    ? AsyncError(v.error!, v.stackTrace ?? StackTrace.current)
    : AsyncLoading<T>();

/// What I owe on [groupId] (DUES-2): my own share, or my players'. Loading
/// until [myPayers] knows whom I pay for, and failing when it fails.
@riverpod
Stream<List<DueCharge>> myCharges(Ref ref, GroupId groupId) =>
    _chargesOf(ref, groupId, ref.watch(myPayersProvider(groupId)));

/// The shares of [payers] on [groupId] ([myCharges]).
Stream<List<DueCharge>> _chargesOf(
  Ref ref,
  GroupId groupId,
  AsyncValue<List<DuePayer>> payers,
) {
  if (payers.value case final list?) {
    return ref.watch(duesRepositoryProvider).watchMine(groupId, list);
  }
  if (payers.error case final e?) return Stream.error(e, payers.stackTrace);
  // Stays loading until the payers are known.
  return const Stream.empty();
}

/// Whom someone else on [groupId] pays for, for See as a family (DUES-8,
/// #237), worked out as my own are ([myPayers]), so the page is the one they
/// have: a member's players (in a group, the member), or with [type] a
/// player, just that player, whose family isn't on the app yet. Empty for
/// someone who's no longer there.
@riverpod
AsyncValue<List<DuePayer>> viewedPayers(
  Ref ref,
  GroupId groupId,
  ParticipantType type,
  String id,
) {
  if (type == ParticipantType.player) {
    final players = ref.watch(playersProvider(groupId));
    if (!players.hasValue) return _pending(players);
    return AsyncData([
      for (final p in players.requireValue)
        if (p.id.value == id && !p.isPending)
          (type: type, id: id, name: p.label),
    ]);
  }
  final member = ref.watch(memberProvider(groupId, UserId(id)));
  if (!member.hasValue) return _pending(member);
  final them = member.requireValue;
  return them == null ? const AsyncData([]) : _payersOf(ref, groupId, them);
}

/// What someone else on [groupId] owes, for See as a family ([viewedPayers]).
/// Only for whoever runs the dues: the rules refuse anyone else (DUES-4).
@riverpod
Stream<List<DueCharge>> viewedCharges(
  Ref ref,
  GroupId groupId,
  ParticipantType type,
  String id,
) => _chargesOf(
  ref,
  groupId,
  ref.watch(viewedPayersProvider(groupId, type, id)),
);

/// How to pay the team (DUES-3).
@riverpod
Stream<DuesPayments> duesPayments(Ref ref, GroupId groupId) =>
    ref.watch(duesRepositoryProvider).watchPayments(groupId);

/// Whether Add to ledger is checked on [groupId]'s dues share sheets
/// (LEDGER-5): checked to start, and unchecked from then on, on this
/// device, once someone unchecks it there.
@riverpod
class DuesAddToLedger extends _$DuesAddToLedger {
  @override
  bool build(GroupId groupId) => !ref
      .watch(localPrefsRepositoryProvider)
      .duesLedgerOffTeams
      .contains(groupId.value);

  Future<void> set({required bool value}) async {
    state = value;
    final prefs = ref.read(localPrefsRepositoryProvider);
    final off = {...prefs.duesLedgerOffTeams};
    if (value) {
      off.remove(groupId.value);
    } else {
      off.add(groupId.value);
    }
    await prefs.setDuesLedgerOffTeams(off);
  }
}
