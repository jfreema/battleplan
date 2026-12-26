import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/notifications/domain/notification_item.dart';
import 'package:freezed_annotation/freezed_annotation.dart' show immutable;

/// Something I've just dealt with, and which of my notifications are about
/// it, so they leave the bell however I got there (NOTIF-11, #222): an
/// event I opened or answered, a request I approved, a poll I voted in.
///
/// It's matched on what the server says each item is about (its target,
/// ARCH §6.5), never on the item's words or its route.
@immutable
class BellTarget {
  /// Opening an event's page: everything about the event.
  new event(EventId id) : this._('event', id: id.value);

  /// Answering an event, on its page, its card in the chat, or Next up:
  /// everything about it but a "can't go" alert (#197). That one is news
  /// to a coach about somebody else's answer, and a coach answering for
  /// their own child hasn't read it; opening the event does clear it.
  new answered(EventId id)
    : this._('event', id: id.value, except: NotifyKind.playerNotGoing);

  /// Voting in a poll, or opening its votes: that it was posted, that it
  /// closed, and that someone replaced my vote. A poll and its message
  /// have the same ID.
  new poll(PollId id) : this._('message', id: id.value);

  /// Opening a document, a link's page included.
  new document(DocumentId id) : this._('document', id: id.value);

  /// Opening or deciding a request to join the roster (PLAYER-4): [from]'s
  /// about [player], and nobody else's about the same player.
  new request(PlayerId player, {UserId? from})
    : this._(
        'player',
        id: player.value,
        only: NotifyKind.guardianRequest,
        actorId: from?.value,
      );

  /// Opening a player's page: that my request for them was approved. A
  /// request still waiting stays until it's decided.
  new player(PlayerId id)
    : this._('player', id: id.value, only: NotifyKind.guardianApproved);

  /// Opening a team's Schedule: that my requests there were approved, for
  /// every player. It's what the notification opens (#227), and where the
  /// answers I can give now are.
  const new approvals(GroupId team)
    : this._('player', groupId: team, only: NotifyKind.guardianApproved);

  /// Opening a team's Reports, which lists every open one (SAFE-4).
  const new reports(GroupId team) : this._('report', groupId: team);

  /// Opening a team's Dues, which shows everything I or my players owe
  /// there: a due that was added, is due soon, or is past due, and a
  /// reminder about one (DUES-7, #231).
  const new dues(GroupId team) : this._('due', groupId: team);

  /// Opening a team's Media, where its storage is freed (STORE-5).
  new storage(GroupId team)
    : this._('group', id: team.value, only: NotifyKind.storageWarning);

  /// Opening a team: that I was added to it.
  new team(GroupId team)
    : this._('group', id: team.value, only: NotifyKind.addedToTeam);

  /// Opening Email problems, which lists every email that failed
  /// (ADMIN-14).
  const new emailFailures() : this._('emailFailure');

  const new _(
    this.type, {
    this.id,
    this.groupId,
    this.actorId,
    this.only,
    this.except,
  });

  /// The item's `targetType`.
  final String type;

  /// The item's `targetId`; null for every one of the [type].
  final String? id;

  /// Only this team's items; null for any team's.
  final GroupId? groupId;

  /// Only items this person caused; null for anyone's.
  final String? actorId;

  /// The one kind it clears, or null for every kind about the target, less
  /// [except].
  final NotifyKind? only;
  final NotifyKind? except;

  /// Whether [item] is about this.
  bool covers(NotificationItem item) =>
      item.targetType == type &&
      (id == null || item.targetId == id) &&
      (groupId == null || item.groupId == groupId) &&
      (actorId == null || item.actorId == actorId) &&
      (only == null || item.kind == only) &&
      (except == null || item.kind != except);

  (Object, Object?, Object?, Object?, Object?, Object?) get _key =>
      (type, id, groupId, actorId, only, except);

  @override
  bool operator ==(Object other) => other is BellTarget && other._key == _key;

  @override
  int get hashCode => _key.hashCode;
}

/// The kinds that reading the chat deals with (#222): each is about a
/// message, and there's nothing more to it than that message. A poll that
/// closed and a vote someone replaced are about what happened to an older
/// message since, which reading past it doesn't show, so those stay until
/// the poll is voted in or its votes are opened.
const Set<NotifyKind> _readInChatKinds = {
  NotifyKind.reply,
  NotifyKind.mention,
  NotifyKind.announcement,
  NotifyKind.pollCreated,
};

/// Whether reading a team's chat up to [upTo] has shown me what [item] is
/// about: its message was sent by then ([sentAt], null for one that isn't
/// loaded), or the item itself, which is written just after its message,
/// was.
bool readInChat(
  NotificationItem item, {
  required DateTime upTo,
  DateTime? sentAt,
}) {
  if (item.targetType != 'message' || !_readInChatKinds.contains(item.kind)) {
    return false;
  }
  final at = sentAt ?? item.createdAt;
  return at != null && !at.isAfter(upTo);
}
