import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/logging.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/notifications/application/providers.dart';
import 'package:battleplan/features/notifications/domain/bell_target.dart';
import 'package:battleplan/features/notifications/domain/notification_item.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'bell_clearer.g.dart';

/// Kept alive, and to be taken from `ref` before awaiting: the screen is
/// often gone by the time what was done there is saved.
@Riverpod(keepAlive: true)
BellClearer bellClearer(Ref ref) => BellClearer(ref);

/// Clears from the bell what I've dealt with, wherever I did it (NOTIF-11,
/// #222): answering on Schedule, opening an event from the chat, approving
/// on the Team tab. Until then only a tap on the line in the bell's own
/// list, or on its push, did, so the count kept what was already done.
///
/// One read of my unread items about the thing, then a write for each, and
/// the bell is counted again only when something was cleared (ARCH §10.2).
/// Best effort: it never fails or holds up what the person did, and an
/// item it misses is still there to tap.
class BellClearer {
  new(this._ref);

  final Ref _ref;

  /// Clears what's about [target].
  Future<void> clear(BellTarget target) => _clear(
    target.covers,
    targetType: target.type,
    targetId: target.id,
    groupId: target.groupId,
  );

  /// Clears what reading [groupId]'s chat up to [upTo] has shown me:
  /// replies, mentions, announcements, and new polls. [sentAt] is when a
  /// loaded message was sent.
  Future<void> clearRead(
    GroupId groupId, {
    required DateTime upTo,
    required DateTime? Function(String messageId) sentAt,
  }) => _clear(
    (n) => readInChat(n, upTo: upTo, sentAt: sentAt(n.targetId)),
    targetType: 'message',
    groupId: groupId,
  );

  Future<void> _clear(
    bool Function(NotificationItem) covers, {
    required String targetType,
    String? targetId,
    GroupId? groupId,
  }) async {
    try {
      final uid = _ref.read(authUserProvider).value?.uid;
      if (uid == null) return;
      final repo = _ref.read(notificationRepositoryProvider);
      final unread = await repo.loadUnread(
        UserId(uid),
        targetType: targetType,
        targetId: targetId,
        groupId: groupId,
      );
      final ids = {
        for (final n in unread)
          if (covers(n)) n.id,
      };
      if (ids.isEmpty) return;
      await repo.markManyRead(ids);
      if (!_ref.mounted) return;
      _ref.invalidate(unreadNotificationCountProvider);
    } on Object catch (e) {
      Log.warn('Could not clear the bell', e);
    }
  }
}
