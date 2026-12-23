import 'package:battleplan/core/ids.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'chat_queue_store.freezed.dart';

/// A text message waiting in the send queue (CHAT-4), with who wrote it
/// (#214), whom it names (CHAT-14) and whether it's an announcement
/// (CHAT-15).
@freezed
abstract class SavedText with _$SavedText {
  const factory({
    required String id,
    required String text,

    /// Who wrote it, so it's only ever sent as theirs (#214). Null when
    /// that isn't known: apps before 1.5.19 didn't save it.
    String? authorId,
    String? replyToId,
    @Default(<String>[]) List<String> mentions,
    @Default(<String, String>{}) Map<String, String> mentionNames,
    @Default(false) bool mentionsEveryone,
    @Default(false) bool announcement,
  }) = _SavedText;

  const new _();

  /// Whether it's in [uid]'s queue: one they wrote, or one whose writer
  /// isn't known, which whoever is here can send or delete.
  bool isFor(UserId? uid) => authorId == null || authorId == uid?.value;
}

/// Keeps the send queue on the device, so text messages typed offline
/// survive the app being closed and go out when it next opens the chat
/// (CHAT-4, SPEC §8.1 "Nothing is lost on flaky connections"). People can
/// share a device, so each person has their own queue in each team: a
/// message left unsent at sign-out waits for its writer, and whoever signs
/// in next neither sees it nor sends it (#214).
abstract interface class ChatQueueStore {
  /// What [uid] has waiting for a team ([SavedText.isFor]), oldest first.
  List<SavedText> load(GroupId groupId, UserId? uid);

  /// Replaces what [uid] has waiting for a team; empty clears it. What
  /// anyone else has waiting there stays as it is.
  Future<void> save(GroupId groupId, UserId? uid, List<SavedText> items);
}

/// Keeps the queue in memory only: for tests, and where nothing else is
/// wired.
class MemoryChatQueueStore implements ChatQueueStore {
  final Map<GroupId, List<SavedText>> _queues = {};

  @override
  List<SavedText> load(GroupId groupId, UserId? uid) => [
    for (final i in _queues[groupId] ?? const <SavedText>[])
      if (i.isFor(uid)) i,
  ];

  @override
  Future<void> save(GroupId groupId, UserId? uid, List<SavedText> items) async {
    _queues[groupId] = [
      for (final i in _queues[groupId] ?? const <SavedText>[])
        if (!i.isFor(uid)) i,
      ...items,
    ];
  }
}
