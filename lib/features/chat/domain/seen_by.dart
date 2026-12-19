import 'package:battleplan/features/chat/domain/message.dart';
import 'package:battleplan/features/groups/domain/membership.dart';

/// Who on a team has seen a message and who hasn't (#50): everyone but
/// its author, the people who haven't seen it by name.
typedef SeenBy = ({List<Membership> seen, List<Membership> unseen});

/// Whether [message] shows who's seen it (#50): an admin's announcement
/// (CHAT-15) or one of the team's [pinned] messages, that members can read
/// and the server has. Ordinary messages have no read receipts.
bool showsSeenBy(Message message, {required bool pinned}) =>
    (message.announcement || pinned) &&
    !message.pending &&
    !message.isSystem &&
    !message.hidden &&
    message.deletedAt == null &&
    message.createdAt != null;

/// Whether a read marker (CHAT-9) is at or past a message sent at
/// [createdAt]: its reader has seen it. By the millisecond, as the server
/// counts it for the reminder: reading up to a message writes that
/// message's time as the app holds it, which a browser cuts to the
/// millisecond.
bool hasSeen(DateTime? lastReadAt, DateTime createdAt) =>
    lastReadAt != null &&
    lastReadAt.millisecondsSinceEpoch >= createdAt.millisecondsSinceEpoch;

/// Splits a team's [roster] into who has seen [message] and who hasn't
/// (#50), by each person's read marker. Its author isn't counted, having
/// written it; [viewer] has seen it, looking at it now, whatever their
/// marker says yet; someone who hasn't joined or never opened the chat
/// hasn't. A message the server doesn't have yet has been seen by nobody.
SeenBy seenBy(Message message, Iterable<Membership> roster, {String? viewer}) {
  final sent = message.createdAt;
  final seen = <Membership>[];
  final unseen = <Membership>[];
  for (final m in roster) {
    if (m.uid.value == message.authorId) continue;
    final has =
        m.uid.value == viewer || (sent != null && hasSeen(m.lastReadAt, sent));
    (has ? seen : unseen).add(m);
  }
  int byName(Membership a, Membership b) =>
      a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
  return (seen: seen..sort(byName), unseen: unseen..sort(byName));
}
