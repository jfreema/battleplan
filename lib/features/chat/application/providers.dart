import 'dart:async';
import 'dart:math' as math;

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/chat/domain/chat_queue_store.dart';
import 'package:battleplan/features/chat/domain/mentions.dart';
import 'package:battleplan/features/chat/domain/message.dart';
import 'package:battleplan/features/chat/domain/message_repository.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/notifications/application/bell_clearer.dart';
import 'package:battleplan/features/polls/domain/poll.dart';
import 'package:battleplan/features/safety/application/providers.dart';
import 'package:battleplan/features/safety/domain/strong_language.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'providers.freezed.dart';
part 'providers.g.dart';

/// Overridden in app/providers.dart.
@Riverpod(keepAlive: true)
MessageRepository messageRepository(Ref ref) =>
    throw UnimplementedError('Wired in app/providers.dart');

/// Where the send queue is kept on the device (CHAT-4). In memory unless
/// app/providers.dart wires the stored one.
@Riverpod(keepAlive: true)
ChatQueueStore chatQueueStore(Ref ref) => MemoryChatQueueStore();

/// What the chat screen shows (CHAT-1).
@freezed
abstract class ChatState with _$ChatState {
  const factory({
    /// Every message loaded so far, newest first.
    @Default(<Message>[]) List<Message> messages,

    /// True until the newest page first arrives.
    @Default(true) bool loading,

    /// The live page failed (CHAT-1); the chat shows Retry.
    @Default(false) bool failed,
    @Default(false) bool loadingOlder,

    /// True once the first message of the chat is loaded.
    @Default(false) bool reachedStart,

    /// Opened at the first unread message with more unread than the newest
    /// page holds (CHAT-1): the newest message loaded below it, after which
    /// messages are missing until scrolling down loads them. Null when
    /// nothing is missing.
    String? gapAfter,
    @Default(false) bool loadingNewer,

    /// False while the newest page comes from the offline cache: photos
    /// wait for a connection (CHAT-4).
    @Default(true) bool online,

    /// Photo messages still uploading, oldest first (CHAT-3).
    @Default(<OutgoingPhotos>[]) List<OutgoingPhotos> outgoing,

    /// Text messages waiting their turn or refused, oldest first (CHAT-4).
    /// Each disappears once the server has it.
    @Default(<OutgoingText>[]) List<OutgoingText> queued,

    /// Polls waiting their turn in the send queue or refused (POLL-1), so a
    /// poll posted offline behind a queued text still shows as sending.
    @Default(<OutgoingPoll>[]) List<OutgoingPoll> polls,
  }) = _ChatState;
}

/// A poll not yet on the server.
@freezed
abstract class OutgoingPoll with _$OutgoingPoll {
  const factory({
    /// The ID its poll and message will have.
    required String id,
    required NewPoll poll,
    @Default(false) bool failed,
  }) = _OutgoingPoll;
}

/// A text message not yet on the server: waiting in the send queue (for
/// example while offline), or refused and waiting for Retry or Delete.
@freezed
abstract class OutgoingText with _$OutgoingText {
  const factory({
    /// The message ID it will have on the server.
    required String id,
    required String text,

    /// Who wrote it: it's sent only while they're signed in (#214). Null
    /// for one saved without its writer, by an app before 1.5.19.
    String? authorId,
    String? replyToId,

    /// Who it names with @, their names, and an admin's @everyone
    /// (CHAT-14).
    @Default(<String>[]) List<String> mentions,
    @Default(<String, String>{}) Map<String, String> mentionNames,
    @Default(false) bool mentionsEveryone,

    /// An admin's announcement (CHAT-15).
    @Default(false) bool announcement,
    @Default(false) bool failed,
  }) = _OutgoingText;
}

/// A photo message on its way up, shown in the chat with its progress.
@freezed
abstract class OutgoingPhotos with _$OutgoingPhotos {
  const factory({
    required int id,
    required List<NewPhoto> photos,
    @Default('') String caption,

    /// A posted play's saved play (BOARD-5).
    String? playId,
    @Default(0) double progress,
    @Default(false) bool failed,

    /// Offline: waiting for the connection to come back, then it uploads
    /// by itself (CHAT-4).
    @Default(false) bool waiting,
  }) = _OutgoingPhotos;
}

/// A photo in the tray above the message box (CHAT-3, #26): picked, taken,
/// pasted, or dropped, waiting for Send, and uploading meanwhile.
@freezed
abstract class TrayPhoto with _$TrayPhoto {
  const factory({
    required int key,
    required NewPhoto photo,

    /// 0 to 1 as it uploads.
    @Default(0) double progress,
    @Default(false) bool uploaded,

    /// Its upload failed (offline, say); Send uploads it again.
    @Default(false) bool failed,
  }) = _TrayPhoto;
}

/// What the tray sends (#26): the message its photos were uploaded for,
/// the photos, and their uploads, in order.
typedef PreparedPhotos = ({
  String messageId,
  List<NewPhoto> photos,
  List<Future<Attachment>> uploads,
});

/// The photos waiting above [groupId]'s message box (CHAT-3, #26): nothing
/// goes to the team until Send, with the box's text as the caption, so a
/// wrong photo can come out first. Each starts uploading as it's added, so
/// Send is quick; one taken out, or a tray never sent, leaves its file for
/// the daily cleanup (ARCH §6.4). Up to 10.
@riverpod
class PhotoTray extends _$PhotoTray {
  /// The message the tray's photos are uploaded for, made with the first.
  String? _messageId;
  int _next = 0;
  final Map<int, Future<Attachment>> _uploads = {};

  @override
  List<TrayPhoto> build(GroupId groupId) => const [];

  /// How many more fit: a message holds 10.
  int get room => Limits.messageAttachmentsMax - state.length;

  /// Adds [photos], as many as fit, and starts uploading each. Returns how
  /// many didn't fit.
  int add(List<NewPhoto> photos) {
    final fits = photos.take(math.max(0, room)).toList();
    if (fits.isEmpty) return photos.length;
    final repo = ref.read(messageRepositoryProvider);
    final id = _messageId ??= repo.newPhotoMessageId();
    final added = [
      for (final photo in fits) TrayPhoto(key: _next++, photo: photo),
    ];
    // In the tray first, so its upload's progress has somewhere to go.
    state = [...state, ...added];
    for (final t in added) {
      final key = t.key;
      final upload = repo.uploadPhoto(
        groupId,
        id,
        '$key',
        t.photo,
        onProgress: (p) => _update(key, (t) => t.copyWith(progress: p)),
      );
      _uploads[key] = upload;
      unawaited(
        upload.then(
          (_) => _update(key, (t) => t.copyWith(uploaded: true, progress: 1)),
          onError: (Object _) => _update(key, (t) => t.copyWith(failed: true)),
        ),
      );
    }
    return photos.length - fits.length;
  }

  /// Takes the photo [key] out; it's never sent.
  void remove(int key) {
    // Its upload carries on to the end; nothing waits for it.
    _uploads.remove(key)?.ignore();
    state = [
      for (final t in state)
        if (t.key != key) t,
    ];
    if (state.isEmpty) _messageId = null;
  }

  /// Empties the tray for Send: its message, photos, and uploads. A photo
  /// whose upload failed uploads again, into the same message. Null when
  /// it's empty.
  PreparedPhotos? take() {
    final id = _messageId;
    if (id == null || state.isEmpty) return null;
    final repo = ref.read(messageRepositoryProvider);
    final prepared = (
      messageId: id,
      photos: [for (final t in state) t.photo],
      uploads: [
        for (final t in state)
          if (t.failed)
            repo.uploadPhoto(groupId, id, '${t.key}r', t.photo)
          else
            _uploads[t.key]!,
      ],
    );
    state = const [];
    _uploads.clear();
    _messageId = null;
    return prepared;
  }

  void _update(int key, TrayPhoto Function(TrayPhoto) f) {
    if (!ref.mounted) return;
    state = [
      for (final t in state)
        if (t.key == key) f(t) else t,
    ];
  }
}

/// Whether I see [groupId]'s hidden messages (#190): its admins and super
/// admins do, marked hidden, with Unhide; members don't see them at all.
/// Nobody does in a direct conversation, which has no admins.
@riverpod
bool seesHiddenMessages(Ref ref, GroupId groupId) {
  if (ref.watch(
    groupProvider(groupId).select((g) => g.value?.isDirect ?? false),
  )) {
    return false;
  }
  return ref.watch(
        authUserProvider.select((a) => a.value?.isSuperAdmin ?? false),
      ) ||
      ref.watch(
        myMembershipProvider(groupId).select((m) => m?.isAdmin ?? false),
      );
}

/// Whether [m] shows in the chat for someone who [seesHidden] (#190).
bool shownInChat(Message m, {required bool seesHidden}) =>
    seesHidden || !m.hidden;

/// A team's unread message count for the switcher and the Chat tab, up to
/// 100 (CHAT-9). It only queries when the team's last message is newer
/// than the person's read marker, so a read team costs nothing.
@riverpod
Future<int> unreadCount(Ref ref, GroupId groupId) async {
  final last = ref.watch(
    groupProvider(groupId).select((g) => g.value?.lastMessageAt),
  );
  final membership = ref.watch(myMembershipProvider(groupId));
  if (last == null || membership == null) return 0;
  final read = membership.lastReadAt;
  if (read != null && !last.isAfter(read)) return 0;
  // Messages from people I blocked are collapsed, so they don't count
  // (CHAT-12); nor do system lines like "Sam joined".
  final blocked = ref.watch(blockedIdsProvider);
  // Nor, for a member, hidden ones (#190), which their chat leaves out:
  // counted only when one hidden may be after my marker, which is rare.
  final lastHidden = ref.watch(
    groupProvider(groupId).select((g) => g.value?.lastHiddenAt),
  );
  final skipHidden =
      lastHidden != null &&
      (read == null || lastHidden.isAfter(read)) &&
      !ref.watch(seesHiddenMessagesProvider(groupId));
  return await ref
      .read(messageRepositoryProvider)
      .countUnread(
        groupId,
        read ?? DateTime.fromMillisecondsSinceEpoch(0),
        skipAuthors: blocked,
        skipHidden: skipHidden,
      );
}

/// "1" to "99", then "99+" (CHAT-9).
String unreadLabel(int count) => count > 99 ? '99+' : '$count';

/// A URL to show a message photo.
@riverpod
Future<String?> attachmentUrl(Ref ref, String path) =>
    ref.watch(messageRepositoryProvider).attachmentUrl(path);

/// One team's chat: the live newest page plus any older pages loaded by
/// scrolling up, merged by message ID (ARCH §5.3). Messages that slide out
/// of the live page as new ones arrive are kept, so no gap opens between
/// the live page and the older ones. Hidden messages (#190) are left out
/// for anyone but the team's admins and super admins.
@riverpod
class ChatMessages extends _$ChatMessages {
  final Map<String, Message> _known = {};
  Set<String> _liveIds = {};
  PageCursor? _liveCursor;
  PageCursor? _olderCursor;
  bool _loadedOlder = false;

  /// Continues loading newer messages into the gap (CHAT-1).
  PageCursor? _newerCursor;
  bool _anchored = false;

  /// Set while [openAt] loads; older pages wait for it, since they then
  /// continue from the first unread message back.
  Future<void>? _anchoring;

  /// Texts saved on the device from an earlier run, sent once the newest
  /// page shows which of them the server or the offline cache already has.
  List<SavedText>? _restore;
  Timer? _photoRetry;

  /// Each send starts at least this long after the server confirmed the
  /// previous one. The server stamps a message before it confirms, so two
  /// stamps are always more than a second apart, which keeps everyone under
  /// the one-message-a-second rule without noticing (CHAT-4, SAFE-5).
  static const sendSpacing = Duration(milliseconds: 1050);
  Future<void> _sendQueue = Future.value();
  DateTime _lastSend = DateTime.fromMillisecondsSinceEpoch(0);

  /// Whether hidden messages show (#190): the team's admins. Listened to,
  /// not watched, so becoming an admin shows them without starting over.
  bool _seesHidden = false;

  /// Who's signed in: whose queue this is (#214).
  UserId? get _me => switch (ref.read(authUserProvider).value?.uid) {
    final uid? => UserId(uid),
    null => null,
  };

  @override
  ChatState build(GroupId groupId) {
    _seesHidden = ref.listen(seesHiddenMessagesProvider(groupId), (_, sees) {
      if (sees == _seesHidden) return;
      _seesHidden = sees;
      if (!state.loading) _publish();
    }).read();
    final saved = ref.read(chatQueueStoreProvider).load(groupId, _me);
    _restore = saved.isEmpty ? null : saved;
    final sub = ref
        .watch(messageRepositoryProvider)
        .watchNewest(groupId)
        .listen(
          (page) {
            final ids = {for (final m in page.messages) m.id};
            // A message that leaves the live page has either slid out as newer
            // ones arrived (keep it) or was a local write the server refused
            // (drop it; the send queue shows it as failed).
            for (final gone in _liveIds.difference(ids)) {
              if (_known[gone]?.pending ?? false) _known.remove(gone);
            }
            _liveIds = ids;
            for (final m in page.messages) {
              _known[m.id] = m;
            }
            _liveCursor = page.next;
            final wasOnline = state.online;
            _publish(
              reachedStart:
                  (!_loadedOlder && page.next == null) || state.reachedStart,
            );
            state = state.copyWith(online: !page.fromCache);
            // Back online: photos waiting for the connection go now.
            if (!wasOnline && state.online) _retryWaitingPhotos();
            _restoreQueue();
          },
          onError: (Object e, StackTrace stack) {
            // Without this the chat stays loading, or stops updating, for good.
            state = state.copyWith(loading: false, failed: true);
          },
        );
    // Leaving the chat sends a read marker still waiting its turn, so what
    // was read in the last few seconds doesn't stay unread.
    final members = ref.read(memberRepositoryProvider);
    final uid = ref.read(authUserProvider).value?.uid;
    final bell = ref.read(bellClearerProvider);
    ref.onDispose(() {
      unawaited(sub.cancel());
      if (_markAgain != null && uid != null) {
        unawaited(
          members
              .markRead(groupId, UserId(uid), upTo: _markUpTo)
              .catchError((Object _) {}),
        );
        _clearBell(bell, _markUpTo ?? _newestKnownAt);
      }
      _markAgain?.cancel();
      _photoRetry?.cancel();
    });
    return const ChatState();
  }

  /// Listens for the newest page again after it failed.
  void retry() => ref.invalidateSelf();

  /// Sends texts I left waiting in an earlier run (CHAT-4). One already in
  /// the chat (the server has it, or the offline cache will send it) is
  /// done. One saved without its writer, by an app before 1.5.19, may be
  /// someone else's who used this device, so it isn't sent by itself: it
  /// shows as "Not sent", for the person here to retry or delete (#214).
  void _restoreQueue() {
    final saved = _restore;
    if (saved == null) return;
    _restore = null;
    final items = [
      for (final s in saved)
        if (!_known.containsKey(s.id) && !state.queued.any((q) => q.id == s.id))
          OutgoingText(
            id: s.id,
            text: s.text,
            authorId: s.authorId,
            replyToId: s.replyToId,
            mentions: s.mentions,
            mentionNames: s.mentionNames,
            mentionsEveryone: s.mentionsEveryone,
            announcement: s.announcement,
            failed: s.authorId == null,
          ),
    ];
    state = state.copyWith(queued: [...state.queued, ...items]);
    _saveQueue();
    for (final item in items) {
      if (!item.failed) unawaited(_sendText(item));
    }
  }

  /// Keeps the queued texts on the device, so closing the app offline
  /// loses none of them (CHAT-4), each with its writer (#214).
  void _saveQueue() => unawaited(
    ref
        .read(chatQueueStoreProvider)
        .save(groupId, _me, [
          for (final q in state.queued)
            SavedText(
              id: q.id,
              text: q.text,
              authorId: q.authorId,
              replyToId: q.replyToId,
              mentions: q.mentions,
              mentionNames: q.mentionNames,
              mentionsEveryone: q.mentionsEveryone,
              announcement: q.announcement,
            ),
        ])
        .catchError((Object _) {}),
  );

  /// Opens the chat at the first unread message (CHAT-1, CHAT-9). When more
  /// arrived since [readAt] than the newest page holds, loads the 50 just
  /// after it; the rest load as the person scrolls down ([loadNewer]).
  Future<void> openAt(DateTime readAt) async {
    if (_anchored) return;
    _anchored = true;
    // The newest page holds the whole chat, or reaches back to the marker.
    if (_liveCursor == null) return;
    final live = [for (final id in _liveIds) ?_known[id]?.createdAt];
    if (live.isEmpty || live.any((at) => !at.isAfter(readAt))) return;
    final done = Completer<void>();
    _anchoring = done.future;
    state = state.copyWith(loadingNewer: true);
    try {
      final page = await ref
          .read(messageRepositoryProvider)
          .loadNewer(groupId, after: readAt);
      _addNewer(page);
      // Older pages now continue from the first unread message back.
      _loadedOlder = true;
      _olderCursor = page.older;
      _publish(reachedStart: page.older == null);
    } finally {
      _anchoring = null;
      done.complete();
      state = state.copyWith(loadingNewer: false);
    }
  }

  /// Opens the chat just after [after] instead, for jumping to a message
  /// older than everything loaded, such as a search result (CHAT-20): the
  /// 50 messages after [after] replace the older pages loaded so far, older
  /// ones load from there as the person scrolls up, and newer ones fill the
  /// gap up to the newest page as they scroll down, as when the chat opens
  /// at its first unread message ([openAt]). One page, however far back
  /// [after] is. False when the page couldn't be read; the chat stays as
  /// it was.
  Future<bool> anchorAt(DateTime after) async {
    if (_anchoring case final anchoring?) await anchoring;
    if (_newerLoad case final load?) await load.catchError((Object _) {});
    final done = Completer<void>();
    _anchoring = done.future;
    try {
      final page = await ref
          .read(messageRepositoryProvider)
          .loadNewer(groupId, after: after);
      if (!ref.mounted) return false;
      _anchored = true;
      // Only the live page stays: the page at [after] replaces the rest.
      _known.removeWhere((id, _) => !_liveIds.contains(id));
      _newerCursor = null;
      _addNewer(page);
      _loadedOlder = true;
      _olderCursor = page.older;
      _publish(reachedStart: page.older == null);
      return true;
    } on Object {
      return false;
    } finally {
      _anchoring = null;
      done.complete();
    }
  }

  /// The newer page loading now, so a second caller waits for it instead
  /// of returning before it's in ([loadUntil]).
  Future<void>? _newerLoad;

  /// Loads the next 50 newer messages into the gap below the first unread
  /// ones (scrolling down, CHAT-1), until it meets the newest page. While
  /// one is already loading, waits for that one.
  Future<void> loadNewer() {
    if (_newerLoad case final load?) return load;
    final cursor = _newerCursor;
    if (cursor == null || state.loadingNewer) return Future.value();
    return _newerLoad = _loadNewer(cursor)
        .whenComplete(() => _newerLoad = null);
  }

  Future<void> _loadNewer(PageCursor cursor) async {
    state = state.copyWith(loadingNewer: true);
    try {
      final page = await ref
          .read(messageRepositoryProvider)
          .loadNewer(groupId, cursor: cursor);
      _addNewer(page);
      _publish();
    } finally {
      state = state.copyWith(loadingNewer: false);
    }
  }

  /// Merges a newer page; the gap closes once it reaches the newest page.
  void _addNewer(MessagePage page) {
    for (final m in page.messages) {
      _known.putIfAbsent(m.id, () => m);
    }
    final joined =
        page.next == null ||
        page.messages.isEmpty ||
        page.messages.any((m) => _liveIds.contains(m.id));
    _newerCursor = joined ? null : page.next;
    state = state.copyWith(gapAfter: joined ? null : page.messages.first.id);
  }

  void _publish({bool? loadingOlder, bool? reachedStart}) {
    final sorted =
        [
          for (final m in _known.values)
            if (shownInChat(m, seesHidden: _seesHidden)) m,
        ]..sort((a, b) {
          final at = a.createdAt;
          final bt = b.createdAt;
          if (at == null || bt == null) return at == null ? -1 : 1;
          return bt.compareTo(at);
        });
    state = state.copyWith(
      messages: sorted,
      loading: false,
      loadingOlder: loadingOlder ?? state.loadingOlder,
      reachedStart: reachedStart ?? state.reachedStart,
    );
  }

  /// Loads the next 50 older messages (scrolling up).
  Future<void> loadOlder() async {
    if (_anchoring case final anchoring?) await anchoring;
    if (state.loadingOlder || state.reachedStart) return;
    final cursor = _loadedOlder ? _olderCursor : _liveCursor;
    if (cursor == null) {
      state = state.copyWith(reachedStart: true);
      return;
    }
    state = state.copyWith(loadingOlder: true);
    try {
      final page = await ref
          .read(messageRepositoryProvider)
          .loadOlder(groupId, cursor);
      for (final m in page.messages) {
        _known.putIfAbsent(m.id, () => m);
      }
      _loadedOlder = true;
      _olderCursor = page.next;
      _publish(loadingOlder: false, reachedStart: page.next == null);
    } on Object {
      state = state.copyWith(loadingOlder: false);
      rethrow;
    }
  }

  int _nextOutgoing = 0;

  /// Uploads already under way from the tray (#26), by outgoing item: used
  /// on its first try; a retry uploads the photos again.
  final Map<int, PreparedPhotos> _prepared = {};

  /// Uploads photos, then posts them as one message (CHAT-3). The chat shows
  /// them with progress meanwhile; a failed upload stays with Retry.
  /// [playId] posts a play's picture that opens that saved play (BOARD-5).
  /// [prepared] is the tray's (#26): its uploads started while the caption
  /// was typed, so it posts as soon as they're done.
  Future<void> sendPhotos(
    List<NewPhoto> photos, {
    String caption = '',
    String? playId,
    PreparedPhotos? prepared,
  }) {
    if (photos.isEmpty) return Future.value();
    final item = OutgoingPhotos(
      id: _nextOutgoing++,
      photos: photos.take(10).toList(),
      caption: _filtered(caption.trim()),
      playId: playId,
    );
    if (prepared != null) _prepared[item.id] = prepared;
    state = state.copyWith(outgoing: [...state.outgoing, item]);
    return _upload(item);
  }

  /// Tries a failed photo message again.
  Future<void> retryPhotos(int id) {
    final item = state.outgoing.where((o) => o.id == id).firstOrNull;
    if (item == null) return Future.value();
    _updateOutgoing(
      id,
      (o) => o.copyWith(failed: false, waiting: false, progress: 0),
    );
    return _upload(item, evenOffline: true);
  }

  /// Drops a failed photo message.
  void discardPhotos(int id) => state = state.copyWith(
    outgoing: state.outgoing.where((o) => o.id != id).toList(),
  );

  /// Photos wait for a connection (CHAT-4): uploads that stopped offline
  /// start again when the chat is back online, and every 30 seconds in
  /// case the chat doesn't notice.
  void _retryWaitingPhotos() {
    _photoRetry?.cancel();
    _photoRetry = null;
    for (final o in state.outgoing) {
      if (o.waiting) unawaited(retryPhotos(o.id));
    }
  }

  void _waitForConnection(int id) {
    _updateOutgoing(id, (o) => o.copyWith(waiting: true, progress: 0));
    _photoRetry ??= Timer(const Duration(seconds: 30), _retryWaitingPhotos);
  }

  void _updateOutgoing(int id, OutgoingPhotos Function(OutgoingPhotos) f) =>
      state = state.copyWith(
        outgoing: [
          for (final o in state.outgoing)
            if (o.id == id) f(o) else o,
        ],
      );

  /// Uploads right away, then joins the send queue only to post, so a slow
  /// upload never holds up text messages sent after it.
  Future<void> _upload(OutgoingPhotos item, {bool evenOffline = false}) async {
    final uid = ref.read(authUserProvider).value?.uid;
    if (uid == null) return;
    final repo = ref.read(messageRepositoryProvider);
    // Offline: wait for the connection instead of failing (CHAT-4).
    if (!state.online && !evenOffline) {
      _waitForConnection(item.id);
      return;
    }
    try {
      // The tray's uploads, once: if any failed, a retry starts over.
      final prepared = _prepared.remove(item.id);
      final UploadedPhotos uploaded;
      if (prepared != null) {
        var done = 0;
        uploaded = (
          messageId: prepared.messageId,
          attachments: await Future.wait([
            for (final upload in prepared.uploads)
              upload.then((a) {
                done++;
                _updateOutgoing(
                  item.id,
                  (o) => o.copyWith(progress: done / prepared.uploads.length),
                );
                return a;
              }),
          ]),
        );
      } else {
        uploaded = await repo.uploadPhotos(
          groupId,
          item.photos,
          onProgress: (p) =>
              _updateOutgoing(item.id, (o) => o.copyWith(progress: p)),
        );
      }
      await _enqueue(
        () => repo.sendPhotos(
          groupId,
          UserId(uid),
          uploaded,
          caption: item.caption,
          playId: item.playId,
        ),
      );
      discardPhotos(item.id);
    } on Offline {
      // The connection dropped mid-upload: wait for it, then go again.
      _waitForConnection(item.id);
    } on Object {
      // Shown in the chat with Retry and Delete; nothing else to report.
      _updateOutgoing(item.id, (o) => o.copyWith(failed: true));
    }
  }

  /// Sends a text message, spaced from the previous one (CHAT-2, CHAT-4).
  /// It shows as "sending" at once; offline, it waits in the queue and goes
  /// out when the connection returns. [mentions] and [mentionsEveryone] are
  /// who it names with @ (CHAT-14), and [announcement] makes it an admin's
  /// announcement (CHAT-15).
  Future<void> send(
    String text, {
    String? replyToId,
    List<String> mentions = const [],
    Map<String, String> mentionNames = const {},
    bool mentionsEveryone = false,
    bool announcement = false,
  }) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return Future.value();
    final item = OutgoingText(
      id: ref.read(messageRepositoryProvider).newMessageId(),
      text: _filtered(trimmed),
      authorId: _me?.value,
      replyToId: replyToId,
      mentions: mentions,
      mentionNames: mentionNames,
      mentionsEveryone: mentionsEveryone,
      announcement: announcement,
    );
    state = state.copyWith(queued: [...state.queued, item]);
    _saveQueue();
    return _sendText(item);
  }

  /// Posts a poll (POLL-1), spaced from other sends like a message. It
  /// shows as sending at once, even while it waits behind queued texts.
  /// Throws if the server refuses it; it then stays with Retry and Delete.
  Future<void> sendPoll(NewPoll poll) {
    final item = OutgoingPoll(
      id: ref.read(messageRepositoryProvider).newMessageId(),
      poll: poll.copyWith(
        question: _filtered(poll.question),
        options: [for (final o in poll.options) _filtered(o)],
      ),
    );
    state = state.copyWith(polls: [...state.polls, item]);
    return _sendPoll(item);
  }

  /// Tries a refused poll again.
  Future<void> retryPoll(String id) {
    final item = state.polls.where((p) => p.id == id).firstOrNull;
    if (item == null) return Future.value();
    _setPoll(id, failed: false);
    return _sendPoll(item);
  }

  /// Drops a refused poll.
  void discardPoll(String id) => state = state.copyWith(
    polls: state.polls.where((p) => p.id != id).toList(),
  );

  void _setPoll(String id, {required bool failed}) => state = state.copyWith(
    polls: [
      for (final p in state.polls)
        if (p.id == id) p.copyWith(failed: failed) else p,
    ],
  );

  Future<void> _sendPoll(OutgoingPoll item) async {
    final uid = ref.read(authUserProvider).value?.uid;
    if (uid == null) return;
    final repo = ref.read(messageRepositoryProvider);
    try {
      await _enqueue(
        () => repo.sendPoll(groupId, UserId(uid), item.poll, id: item.id),
      );
      discardPoll(item.id);
    } on Object {
      _setPoll(item.id, failed: true);
      rethrow;
    }
  }

  /// Tries a refused message again. One saved without its writer becomes
  /// mine, since I chose to send it (#214).
  Future<void> retryText(String id) {
    final item = state.queued.where((q) => q.id == id).firstOrNull;
    if (item == null) return Future.value();
    final again = item.copyWith(
      authorId: item.authorId ?? _me?.value,
      failed: false,
    );
    state = state.copyWith(
      queued: [
        for (final q in state.queued)
          if (q.id == id) again else q,
      ],
    );
    _saveQueue();
    return _sendText(again);
  }

  /// Drops a refused message.
  void discardText(String id) {
    state = state.copyWith(
      queued: state.queued.where((q) => q.id != id).toList(),
    );
    _saveQueue();
  }

  void _setFailed(String id) => state = state.copyWith(
    queued: [
      for (final q in state.queued)
        if (q.id == id) q.copyWith(failed: true) else q,
    ],
  );

  Future<void> _sendText(OutgoingText item) async {
    final me = _me;
    // Only ever as the person who wrote it (#214).
    if (me == null || item.authorId != me.value) return;
    final repo = ref.read(messageRepositoryProvider);
    try {
      await _enqueue(
        () => repo.sendText(
          groupId,
          me,
          item.text,
          id: item.id,
          replyToId: item.replyToId,
          mentions: item.mentions,
          mentionNames: item.mentionNames,
          mentionsEveryone: item.mentionsEveryone,
          announcement: item.announcement,
        ),
      );
      discardText(item.id);
    } on Object {
      // Shown in the chat as "Not sent" with Retry and Delete.
      _setFailed(item.id);
    }
  }

  /// Runs [send] after the previous send, spaced by [sendSpacing].
  Future<void> _enqueue(Future<void> Function() send) {
    final next = _sendQueue.then((_) async {
      final wait = sendSpacing - DateTime.now().difference(_lastSend);
      if (wait > Duration.zero) await Future<void>.delayed(wait);
      try {
        await send();
      } finally {
        _lastSend = DateTime.now();
      }
    });
    // One failed send doesn't stop the ones queued after it.
    _sendQueue = next.catchError((Object _) {});
    return next;
  }

  /// Picks a reaction for me (CHAT-6): the same one again removes it, a
  /// different one replaces mine.
  Future<void> react(Message message, Reaction reaction) async {
    final uid = ref.read(authUserProvider).value?.uid;
    if (uid == null) return;
    final current = message.reactions[uid];
    await ref
        .read(messageRepositoryProvider)
        .setReaction(
          message.id,
          UserId(uid),
          current == reaction ? null : reaction,
        );
  }

  /// Loads pages until [messageId] is loaded or the chat's start is
  /// reached, for jumping to a quoted message (CHAT-13): first the gap
  /// below the first unread messages, if any, then older pages. Gives up
  /// after [maxPages] pages (2,000 messages) each way, so a long gap never
  /// uses up the older pages a quote usually needs. A gap page already
  /// loading is waited for rather than skipped.
  Future<bool> loadUntil(String messageId, {int maxPages = 40}) async {
    for (var i = 0; i < maxPages; i++) {
      if (state.gapAfter == null || _known.containsKey(messageId)) break;
      await loadNewer();
    }
    for (var i = 0; i < maxPages; i++) {
      if (_known.containsKey(messageId)) return _shows(messageId);
      if (state.reachedStart) return false;
      await loadOlder();
    }
    return _shows(messageId);
  }

  /// Whether [messageId] is loaded and shows: a hidden one, for a member,
  /// is there but not to be scrolled to (#190).
  bool _shows(String messageId) => switch (_known[messageId]) {
    final m? => shownInChat(m, seesHidden: _seesHidden),
    null => false,
  };

  /// Deletes a message for everyone (CHAT-8).
  Future<void> delete(Message message) =>
      ref.read(messageRepositoryProvider).deleteMessage(message.id);

  /// How often the read marker is written at most (ARCH §10.2): every
  /// write is read by everyone listening to the team's memberships.
  static const readMarkerSpacing = Duration(seconds: 10);

  DateTime _lastMarked = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _markAgain;
  DateTime? _markUpTo;

  /// Whether the bell has been cleared of what was read here before this
  /// chat opened ([_clearBell]).
  bool _bellCleared = false;

  /// A direct conversation (CHAT-19), whose messages the bell never lists.
  bool _direct = false;

  /// When the newest message loaded was sent.
  DateTime? get _newestKnownAt {
    DateTime? newest;
    for (final m in _known.values) {
      final at = m.createdAt;
      if (at == null || m.pending) continue;
      if (newest == null || at.isAfter(newest)) newest = at;
    }
    return newest;
  }

  /// Reading the chat reads what the bell has about its messages (#222):
  /// replies to me, mentions, announcements, and new polls, up to [upTo].
  /// It goes with the read marker, so it reads no more often than that.
  void _clearBell(BellClearer bell, DateTime? upTo) {
    if (upTo == null || _direct) return;
    _bellCleared = true;
    unawaited(
      bell.clearRead(
        groupId,
        upTo: upTo,
        sentAt: (id) => _known[id]?.createdAt,
      ),
    );
  }

  /// Marks messages read as they come on screen (CHAT-9): all of them when
  /// the newest is on screen, or up to [upTo], the newest one on screen,
  /// while reading partway up. At most every [readMarkerSpacing], and only when it
  /// moves the marker forward. The bell's lines about them go with it.
  Future<void> markRead({DateTime? upTo}) async {
    final uid = ref.read(authUserProvider).value?.uid;
    final newest = state.messages.where((m) => !m.pending).firstOrNull;
    final newestAt = newest?.createdAt;
    if (uid == null || newestAt == null) return;
    // Up to the newest message is the same as all of it, and when there's
    // a gap below, the newest message isn't the last one: say so exactly.
    final partial = upTo != null && upTo.isBefore(newestAt) ? upTo : null;
    final read = ref.read(myMembershipProvider(groupId))?.lastReadAt;
    // All of it reaches the team's last message, which may be one hidden
    // from me (#190), so the switcher's dot goes when I've read the rest.
    final group = ref.read(groupProvider(groupId)).value;
    final last = group?.lastMessageAt;
    _direct = group?.isDirect ?? false;
    final all = last != null && last.isAfter(newestAt) ? last : newestAt;
    final bell = ref.read(bellClearerProvider);
    if (read != null && !(partial ?? all).isAfter(read)) {
      // Nothing new to read. The first time, the bell may still have what
      // was read in an app from before it cleared itself, or on another
      // device (#222).
      if (!_bellCleared) _clearBell(bell, read);
      return;
    }
    final since = DateTime.now().difference(_lastMarked);
    if (since < readMarkerSpacing) {
      // Try again once the time is up, so the last message counts.
      _markUpTo = partial;
      _markAgain ??= Timer(readMarkerSpacing - since, () {
        _markAgain = null;
        unawaited(markRead(upTo: _markUpTo).catchError((Object _) {}));
      });
      return;
    }
    _lastMarked = DateTime.now();
    _clearBell(bell, partial ?? all);
    await ref
        .read(memberRepositoryProvider)
        .markRead(groupId, UserId(uid), upTo: partial);
  }

  /// Edits my message's text (CHAT-15). Rules allow only the author.
  Future<void> edit(Message message, String text) => ref
      .read(messageRepositoryProvider)
      .editText(message.id, _filtered(text.trim()));

  /// [text] with strong language masked when the team filters it (SAFE-7),
  /// as the sender sees it at once; the server masks anything that gets
  /// past an older app.
  String _filtered(String text) =>
      ref.read(groupProvider(groupId)).value?.settings.filterLanguage ?? true
      ? maskStrongLanguage(text)
      : text;

  /// Pins or unpins a message on the bar at the top (CHAT-15). Admins.
  Future<void> setPinned(Message message, {required bool pinned}) =>
      ref.read(messageRepositoryProvider).setPinned(message.id, pinned: pinned);

  /// Hides a message from members, or shows it again (#190). Admins.
  Future<void> setHidden(Message message, {required bool hidden}) =>
      ref.read(messageRepositoryProvider).setHidden(message.id, hidden: hidden);
}

/// A pinned message, live, for the bar at the top of the chat (CHAT-15).
@riverpod
Stream<Message?> pinnedMessage(Ref ref, GroupId groupId, String messageId) =>
    ref.watch(messageRepositoryProvider).watchMessage(groupId, messageId);

/// The team's pinned messages, newest pin first (CHAT-15).
@riverpod
List<String> pinnedMessageIds(Ref ref, GroupId groupId) => [
  ...?ref
      .watch(groupProvider(groupId).select((g) => g.value?.pinnedMessageIds))
      ?.reversed,
];

/// Everyone's name on a team, by ID, read once while the chat is open
/// (CHAT-14), not live: a live roster is re-read on every member's read
/// marker. Read only when something needs it: typing @, an older message
/// with mentions but no names of its own, or opening an author's page.
/// The names on the phone come at once, and the server's replace them
/// (#54), so the first @ doesn't wait on the network.
@riverpod
Stream<Map<String, String>> teamNames(Ref ref, GroupId groupId) => ref
    .watch(memberRepositoryProvider)
    .fetchRosterCacheFirst(groupId)
    .map(
      (roster) => {
        for (final m in roster)
          if (m.displayName.trim().isNotEmpty)
            m.uid.value: m.displayName.trim(),
      },
    );

/// A team's members with their read markers, for who's seen an
/// announcement or a pinned message (#50). Read once from the server, not
/// live, for the same reason [teamNames] is: a live roster is re-read on
/// every member's read marker. The chat watches it only while it shows one
/// of those to an admin or its author, and reads it again when the Seen by
/// sheet closes.
@riverpod
Future<List<Membership>> seenRoster(Ref ref, GroupId groupId) =>
    ref.watch(memberRepositoryProvider).fetchRoster(groupId);

/// [teamNames], empty until it arrives.
@riverpod
Map<String, String> memberNames(Ref ref, GroupId groupId) =>
    ref.watch(teamNamesProvider(groupId)).value ?? const {};

/// Who can be named with @ in a team's chat (CHAT-14): everyone on the
/// team but me, by name.
@riverpod
List<MentionCandidate> mentionCandidates(Ref ref, GroupId groupId) {
  final me = ref.watch(authUserProvider).value?.uid;
  return [
    for (final e in ref.watch(memberNamesProvider(groupId)).entries)
      if (e.key != me) (uid: e.key, name: e.value),
  ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
}

/// One photo shared in a team's chat, and the message it came in (DOC-7).
typedef TeamPhoto = ({Message message, Attachment photo});

/// The Photos gallery (DOC-7).
@freezed
abstract class TeamPhotosState with _$TeamPhotosState {
  const factory({
    /// Every photo loaded so far, newest first.
    @Default(<TeamPhoto>[]) List<TeamPhoto> photos,
    @Default(true) bool loading,
    @Default(false) bool loadingMore,

    /// True once the team's first photo is loaded.
    @Default(false) bool reachedEnd,
    @Default(false) bool failed,
  }) = _TeamPhotosState;
}

/// Every photo shared in a team's chat, newest first (DOC-7), a page of
/// photo messages at a time, leaving out deleted messages, those from
/// people I blocked (SAFE-2), plays posted from Plays, which are drawings
/// rather than photos (BOARD-5), and for members hidden ones (#190).
@riverpod
class TeamPhotos extends _$TeamPhotos {
  PageCursor? _next;

  @override
  TeamPhotosState build(GroupId groupId) {
    unawaited(_load());
    return const TeamPhotosState();
  }

  /// The next page, unless one is loading or the first photo is in.
  Future<void> loadMore() async {
    if (state.loading || state.loadingMore || state.reachedEnd) return;
    state = state.copyWith(loadingMore: true, failed: false);
    await _load();
  }

  Future<void> _load() async {
    try {
      final page = await ref
          .read(messageRepositoryProvider)
          .photoMessages(groupId, before: _next);
      if (!ref.mounted) return;
      _next = page.next;
      final blocked = ref.read(blockedIdsProvider);
      // Hidden photos (#190) only for those who see hidden messages.
      final seesHidden = ref.read(seesHiddenMessagesProvider(groupId));
      state = state.copyWith(
        photos: [
          ...state.photos,
          for (final m in page.messages)
            if (m.deletedAt == null &&
                m.playId == null &&
                !blocked.contains(m.authorId) &&
                shownInChat(m, seesHidden: seesHidden))
              for (final a in m.attachments) (message: m, photo: a),
        ],
        loading: false,
        loadingMore: false,
        reachedEnd: page.next == null,
      );
    } on Object {
      if (!ref.mounted) return;
      state = state.copyWith(loading: false, loadingMore: false, failed: true);
    }
  }
}
