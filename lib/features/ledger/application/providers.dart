import 'dart:async';
import 'dart:typed_data';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/chat/domain/message.dart' show PageCursor;
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/ledger/domain/ledger.dart';
import 'package:battleplan/features/ledger/domain/ledger_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'providers.freezed.dart';
part 'providers.g.dart';

/// Overridden in app/providers.dart.
@Riverpod(keepAlive: true)
LedgerRepository ledgerRepository(Ref ref) =>
    throw UnimplementedError('Wired in app/providers.dart');

/// The teams where I'm a treasurer, and at what level (LEDGER-2), from my
/// own records. Empty while signed out.
@Riverpod(keepAlive: true)
Stream<Map<GroupId, LedgerLevel>> myLedgerRecords(Ref ref) {
  final uid = ref.watch(authUserProvider.select((a) => a.value?.uid));
  if (uid == null) return Stream.value(const {});
  return ref.watch(ledgerRepositoryProvider).watchMyAccess(UserId(uid));
}

/// What I may do with [groupId]'s ledger (LEDGER-2): read and write as its
/// owner, as my treasurer record says, or read as a super admin; null when
/// I can't see it, while the team's ledger is turned off (TEAM-17), in a
/// direct conversation, or until my records load. So off, there's no
/// Ledger button and no Add to ledger in Dues, and the records stay.
@riverpod
LedgerLevel? myLedgerLevel(Ref ref, GroupId groupId) {
  final on = ref.watch(
    settledGroupProvider(groupId)
        .select((g) => g.value?.has(TeamFeature.ledger)),
  );
  if (!(on ?? false)) return null;
  final me = ref.watch(myMembershipProvider(groupId));
  final records = ref.watch(myLedgerRecordsProvider).value;
  final superAdmin = ref.watch(
    authUserProvider.select((a) => a.value?.isSuperAdmin ?? false),
  );
  return ledgerLevelOf(
    owner: me?.role == MemberRole.owner,
    record: me == null ? null : records?[groupId],
    superAdmin: superAdmin,
  );
}

/// Whether I add, edit, and remove lines on [groupId] (LEDGER-3): its owner
/// and Read and write treasurers, while the team is open (TEAM-9).
@riverpod
bool canWriteLedger(Ref ref, GroupId groupId) {
  final archived =
      ref.watch(
        settledGroupProvider(groupId).select((g) => g.value?.isArchived),
      ) ??
      true;
  final me = ref.watch(myMembershipProvider(groupId));
  return !archived &&
      me != null &&
      ref.watch(myLedgerLevelProvider(groupId)) == LedgerLevel.readWrite;
}

/// Whether I see the Treasurers screen for [groupId] (LEDGER-2): its owner,
/// and super admins for support.
@riverpod
bool canManageTreasurers(Ref ref, GroupId groupId) {
  final me = ref.watch(myMembershipProvider(groupId));
  final superAdmin = ref.watch(
    authUserProvider.select((a) => a.value?.isSuperAdmin ?? false),
  );
  return me?.role == MemberRole.owner || superAdmin;
}

/// The team's treasurers (LEDGER-2), for the owner.
@riverpod
Stream<List<LedgerTreasurer>> ledgerTreasurers(Ref ref, GroupId groupId) =>
    ref.watch(ledgerRepositoryProvider).watchTreasurers(groupId);

/// The balance, money in, and money out (LEDGER-1).
@riverpod
Stream<LedgerSummary?> ledgerSummary(Ref ref, GroupId groupId) =>
    ref.watch(ledgerRepositoryProvider).watchSummary(groupId);

/// One line, live (LEDGER-3); null once it can't be read.
@riverpod
Stream<LedgerEntry?> ledgerEntry(Ref ref, String id) =>
    ref.watch(ledgerRepositoryProvider).watchEntry(id);

/// The payments on share [chargeId] that are in the ledger (LEDGER-5).
@riverpod
Stream<Set<String>> duesLinePayments(
  Ref ref,
  GroupId groupId,
  String chargeId,
) => ref
    .watch(ledgerRepositoryProvider)
    .watchDuesLinePayments(groupId, chargeId);

/// A receipt's bytes, for the viewer and Share (LEDGER-4).
@riverpod
Future<Uint8List?> ledgerReceiptBytes(Ref ref, String path) =>
    ref.watch(ledgerRepositoryProvider).receiptBytes(path);

/// The Ledger's list (LEDGER-1).
@freezed
abstract class LedgerLinesState with _$LedgerLinesState {
  const factory({
    /// Newest first.
    @Default(<LedgerEntry>[]) List<LedgerEntry> entries,
    @Default(true) bool loading,
    @Default(false) bool loadingMore,

    /// True once there's nothing more to load.
    @Default(false) bool reachedEnd,
    @Default(false) bool failed,
  }) = _LedgerLinesState;
}

/// A team's lines, newest first: the newest 100 live, then pages of 100
/// (queries are capped at 100, ARCH §10.2), each line from a page followed
/// on its own so an edit or a removal shows at once.
@riverpod
class LedgerLines extends _$LedgerLines {
  final Map<String, LedgerEntry> _known = {};
  Set<String> _liveIds = {};
  PageCursor? _liveCursor;
  PageCursor? _moreCursor;
  bool _loadedMore = false;
  bool _arrived = false;
  final Map<String, StreamSubscription<LedgerEntry?>> _followed = {};

  @override
  LedgerLinesState build(GroupId groupId) {
    final repo = ref.watch(ledgerRepositoryProvider);
    final sub = repo.watchFirstPage(groupId).listen(
      (page) {
        final ids = {for (final e in page.entries) e.id};
        final gone = _liveIds.difference(ids);
        _liveIds = ids;
        _arrived = true;
        for (final e in page.entries) {
          _known[e.id] = e;
        }
        _liveCursor = page.next;
        if (_loadedMore) {
          // Pushed past the live page by newer lines: follow it.
          gone.forEach(_follow);
        } else {
          gone.forEach(_known.remove);
        }
        _publish(
          reachedEnd: _loadedMore ? _moreCursor == null : page.next == null,
          failed: false,
        );
      },
      // Kept, or "Couldn't load" with Try again while nothing shows
      // (#40); the list's next answer clears it.
      onError: (Object _) =>
          state = state.copyWith(loading: false, failed: true),
    );
    ref.onDispose(() {
      unawaited(sub.cancel());
      for (final s in _followed.values) {
        unawaited(s.cancel());
      }
      _followed.clear();
    });
    return const LedgerLinesState();
  }

  void _follow(String id) {
    if (_followed.containsKey(id)) return;
    _followed[id] = ref.read(ledgerRepositoryProvider).watchEntry(id).listen((
      now,
    ) {
      if (!ref.mounted) return;
      if (now == null) {
        _known.remove(id);
        unawaited(_followed.remove(id)?.cancel());
      } else if (!_liveIds.contains(id)) {
        _known[id] = now;
      }
      _publish();
    }, onError: (Object _) {});
  }

  void _publish({bool? loadingMore, bool? reachedEnd, bool? failed}) {
    state = state.copyWith(
      entries: _known.values.toList()..sort(compareLedgerEntries),
      loading: !_arrived,
      failed: failed ?? state.failed,
      loadingMore: loadingMore ?? state.loadingMore,
      reachedEnd: reachedEnd ?? state.reachedEnd,
    );
  }

  /// Loads the next 100.
  Future<void> loadMore() async {
    if (state.loadingMore || state.reachedEnd || state.loading) return;
    final cursor = _loadedMore ? _moreCursor : _liveCursor;
    if (cursor == null) {
      state = state.copyWith(reachedEnd: true);
      return;
    }
    state = state.copyWith(loadingMore: true);
    try {
      final page = await ref
          .read(ledgerRepositoryProvider)
          .loadMore(groupId, cursor);
      for (final e in page.entries) {
        _known.putIfAbsent(e.id, () => e);
        if (!_liveIds.contains(e.id)) _follow(e.id);
      }
      _loadedMore = true;
      _moreCursor = page.next;
      _publish(loadingMore: false, reachedEnd: page.next == null);
    } on Object {
      state = state.copyWith(loadingMore: false);
      rethrow;
    }
  }
}

/// The Ledger's filter chips and Show removed (LEDGER-1), kept while the
/// app runs, one per team.
@riverpod
class LedgerFilterOptions extends _$LedgerFilterOptions {
  @override
  LedgerFilter build(GroupId groupId) => const LedgerFilter();

  /// All, Money in, or Money out.
  void setDirection(LedgerDirection? direction) => state = LedgerFilter(
    direction: direction,
    showRemoved: state.showRemoved,
  );

  /// One category (null: all).
  void setCategory(LedgerCategory? category) =>
      state = LedgerFilter(category: category, showRemoved: state.showRemoved);

  void setShowRemoved({required bool value}) =>
      state = state.copyWith(showRemoved: value);
}
