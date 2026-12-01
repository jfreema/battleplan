import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/plays/domain/play.dart';
import 'package:battleplan/features/plays/domain/play_repository.dart';
import 'package:battleplan/features/plays/domain/play_share.dart';
import 'package:battleplan/features/plays/domain/whiteboard_store.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'providers.g.dart';

@Riverpod(keepAlive: true)
PlayRepository playRepository(Ref ref) =>
    throw UnimplementedError('Wired in app/providers.dart');

/// The team's plays, most recently changed first (BOARD-4).
@riverpod
Stream<List<Play>> teamPlays(Ref ref, GroupId groupId) =>
    ref.watch(playRepositoryProvider).watchPlays(groupId);

/// One play, live; null once it's deleted.
@riverpod
Stream<Play?> play(Ref ref, PlayId id) =>
    ref.watch(playRepositoryProvider).watchPlay(id);

/// The play shared under [code] (BOARD-6, #141), read once: null when
/// there's none, or it's past its days.
@riverpod
Future<SharedPlay?> sharedPlay(Ref ref, String code) =>
    ref.watch(playRepositoryProvider).shared(code);

/// The whiteboard on this device (BOARD-2): kept until it's cleared.
@Riverpod(keepAlive: true)
WhiteboardStore whiteboardStore(Ref ref) => MemoryWhiteboardStore();

/// Counts the plays put on the whiteboard from elsewhere, so an open
/// whiteboard starts over with what's now kept.
@Riverpod(keepAlive: true)
class WhiteboardRevision extends _$WhiteboardRevision {
  @override
  int build() => 0;

  void bump() => state++;
}
