import 'dart:typed_data';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'message.freezed.dart';

/// The author name the server gives a deleted account's messages (AUTH-10),
/// `DELETED_USER_NAME` in `functions/src/chat/service.ts`. It's a
/// placeholder, not a person's name, so it's never shortened.
const deletedUserName = 'Deleted user';

/// One chat message (ARCH §6.2 `messages`). The author fields are a snapshot
/// of the sender's membership when they posted.
@freezed
abstract class Message with _$Message {
  const factory({
    required String id,
    required GroupId groupId,
    required String authorId,
    required String authorName,
    required MessageType type,
    @Default('') String text,
    String? authorPhotoPath,

    /// The author's icon color when sent (SET-8), or null for the hashed
    /// one.
    AvatarColor? authorAvatarColor,

    /// "Emma #7, Liam #23" for a guardian, "#12" for a member who is a
    /// player (PLAYER-8).
    String? authorPlayerSummary,
    String? replyToId,

    /// The poll a poll message shows; it has the message's ID (POLL-1).
    String? pollId,

    /// The event an event card shows (CHAT-11, SCHED-3).
    String? eventId,

    /// A repeating series' card: its series, so the card can show the next
    /// event once [eventId] is gone (SCHED-3).
    String? seriesId,

    /// An event card posted again by hand as a reminder (SCHED-8).
    @Default(false) bool reminder,

    /// On the card a cancel posts (#171): how many events it canceled,
    /// the card's own first; 0 on every other message.
    @Default(0) int canceledCount,

    /// The quote a reply shows, written by the server (CHAT-13, D25).
    ReplyPreview? replyPreview,

    /// Photos, up to 10 (CHAT-3).
    @Default(<Attachment>[]) List<Attachment> attachments,

    /// A play posted from Plays: the saved play its picture opens
    /// (BOARD-5).
    String? playId,

    /// The people it names with @, by ID, up to 20 (CHAT-14).
    @Default(<String>[]) List<String> mentions,

    /// Their names when it was sent, by ID, so the chat shows the mention
    /// without reading the team's roster. Older messages have none.
    @Default(<String, String>{}) Map<String, String> mentionNames,

    /// An admin's @everyone (CHAT-14).
    @Default(false) bool mentionsEveryone,

    /// An admin's announcement, which notifies everyone (CHAT-15).
    @Default(false) bool announcement,
    @Default(<String, Reaction>{}) Map<String, Reaction> reactions,
    DateTime? deletedAt,

    /// Set when the author edited the text (CHAT-15); shows "edited".
    DateTime? editedAt,

    /// Who deleted it: the author ("This message was deleted") or an admin
    /// ("Removed by a team admin") (CHAT-8).
    String? deletedReason,

    /// Hidden by a team admin, or a reminder card that hid itself a day
    /// after its event (#190): kept as it is, left out for members, and
    /// shown to the team's admins and super admins marked hidden.
    @Default(false) bool hidden,

    /// When the one reminder to the people who hadn't seen it was sent
    /// (#50), for an announcement or a pinned message; null until then.
    /// Only the server writes it.
    DateTime? seenReminderAt,

    /// When the server stamped it. Null while a sent message is still local.
    /// An imported message keeps the time it was sent in the other app.
    DateTime? createdAt,

    /// The app it was imported from ('groupme'), with its author's name
    /// there; no BattlePlan account wrote it (SPEC IMPORT-9).
    String? importedFrom,

    /// True until the server has the message (CHAT-4 "sending").
    @Default(false) bool pending,
  }) = _Message;

  const new _();

  bool get isSystem => type == MessageType.system;

  /// Whether it names [uid] with @, or everyone (CHAT-14).
  bool mentionsMe(String? uid) =>
      mentionsEveryone || (uid != null && mentions.contains(uid));
}

/// Where a page of messages ends, for loading the next one (ARCH §5.3).
/// Opaque to screens; the data layer keeps whatever it needs inside.
class PageCursor {
  const new(this.handle);

  final Object handle;
}

/// A page of older or newer messages, newest first.
@freezed
abstract class MessagePage with _$MessagePage {
  const factory({
    required List<Message> messages,

    /// Continues the paging: older messages for the newest page and older
    /// pages, newer ones for a newer page. Null at the chat's start or end.
    PageCursor? next,

    /// For a newer page: continues older, before its oldest message.
    PageCursor? older,

    /// True when the page came from the offline cache rather than the
    /// server: the device is offline, or hasn't heard back yet (CHAT-4).
    @Default(false) bool fromCache,
  }) = _MessagePage;

  const new _();

  /// False once the start of the chat is reached.
  bool get hasMore => next != null;
}

/// A photo in a message, stored at `groups/{g}/messages/{id}/{n}.jpg`.
@freezed
abstract class Attachment with _$Attachment {
  const factory({
    required String path,
    @Default('image/jpeg') String contentType,
    @Default(0) int width,
    @Default(0) int height,
    @Default(0) int size,
  }) = _Attachment;

  const new _();

  /// Width over height, or 1 when unknown.
  double get aspectRatio => width > 0 && height > 0 ? width / height : 1;
}

/// A photo about to be sent, already resized.
typedef NewPhoto = ({Uint8List bytes, String contentType});

/// Photos already in Storage for a message that isn't posted yet.
typedef UploadedPhotos = ({String messageId, List<Attachment> attachments});

/// What a reply shows of the message it answers.
@freezed
abstract class ReplyPreview with _$ReplyPreview {
  const factory({
    required String authorName,
    required String text,
    @Default(MessageType.text) MessageType type,
    @Default(false) bool deleted,

    /// The original is hidden (#190): members see "Original message was
    /// hidden" instead of the quote, and can't jump to it.
    @Default(false) bool hidden,
  }) = _ReplyPreview;
}
