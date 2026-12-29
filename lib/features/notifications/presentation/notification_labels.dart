import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/services/time_zones.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// The global switches shown in Settings (NOTIF-4), Mentions included
/// (CHAT-14, NOTIF-12), and Direct messages (CHAT-19). Announcements have
/// no switch: they reach everyone who hasn't turned the team off (CHAT-15).
/// Players who can't go has one only for coaches and admins, so the
/// screen adds it itself (#197).
const List<NotificationPref> shownNotificationPrefs = [
  NotificationPref.messages,
  NotificationPref.directMessages,
  NotificationPref.replies,
  NotificationPref.mentions,
  NotificationPref.polls,
  NotificationPref.eventsNew,
  NotificationPref.eventsChanged,
  NotificationPref.reminders,
  NotificationPref.documents,
  NotificationPref.dues,
];

/// A kind of notification in words. [duesWord] is what my teams call dues
/// (#241): "dues", "fees", or "both" when they don't all say the same.
String notificationPrefLabel(
  AppLocalizations l10n,
  NotificationPref p, {
  String duesWord = 'dues',
}) => switch (p) {
  NotificationPref.messages => l10n.prefMessages,
  NotificationPref.directMessages => l10n.prefDirectMessages,
  NotificationPref.replies => l10n.prefReplies,
  NotificationPref.mentions => l10n.prefMentions,
  NotificationPref.polls => l10n.prefPolls,
  NotificationPref.eventsNew => l10n.prefEventsNew,
  NotificationPref.eventsChanged => l10n.prefEventsChanged,
  NotificationPref.reminders => l10n.prefReminders,
  NotificationPref.documents => l10n.prefDocuments,
  NotificationPref.playerNotGoing => l10n.prefPlayerNotGoing,
  NotificationPref.dues => l10n.prefDues(duesWord),
};

/// All activity, Important only, or Off (NOTIF-3).
String notificationLevelLabel(AppLocalizations l10n, NotificationLevel l) =>
    switch (l) {
      NotificationLevel.all => l10n.levelAll,
      NotificationLevel.important => l10n.levelImportant,
      NotificationLevel.none => l10n.levelOff,
    };

/// What a level does, in a group's words for a [group] (TEAM-14), with the
/// team's own word for dues (#241).
String notificationLevelHelp(
  AppLocalizations l10n,
  NotificationLevel l, {
  bool group = false,
  String duesWord = 'dues',
}) => switch (l) {
  NotificationLevel.all => group ? l10n.levelAllHelpGroup : l10n.levelAllHelp,
  NotificationLevel.important => l10n.levelImportantHelp(duesWord),
  NotificationLevel.none => group ? l10n.levelOffHelpGroup : l10n.levelOffHelp,
};

/// "Muted until 3:45 PM", "Muted until Tue, Oct 14 9:00 AM", "Muted until
/// you unmute", or null when not muted; in the viewer's [zone] (SET-7).
String? muteLabel(
  AppLocalizations l10n,
  Membership m,
  DateTime now, {
  String? zone,
}) {
  final until = m.mutedUntil;
  if (until == null || !m.isSnoozedAt(now)) return null;
  if (m.isMutedForever) return l10n.mutedUntilUnmuted;
  final local = wallClockIn(zone, until);
  final today = wallClockIn(zone, now);
  final sameDay =
      local.year == today.year &&
      local.month == today.month &&
      local.day == today.day;
  final format = sameDay
      ? DateFormat.jm(l10n.localeName)
      : DateFormat.MMMEd(l10n.localeName).add_jm();
  return l10n.mutedUntilTime(format.format(local));
}

/// The icon for a notification-center item (NOTIF-11).
IconData notificationIcon(NotifyKind? kind) => switch (kind) {
  NotifyKind.message || null => AppIcons.chat,
  NotifyKind.reply => AppIcons.reply,
  NotifyKind.addedToTeam => AppIcons.addedToTeam,
  NotifyKind.madeAdmin => AppIcons.admin,
  NotifyKind.guardianRequest ||
  NotifyKind.guardianApproved ||
  NotifyKind.playerAdded => AppIcons.family,
  NotifyKind.contentReported => AppIcons.report,
  NotifyKind.storageWarning => AppIcons.storage,
  NotifyKind.pollCreated ||
  NotifyKind.pollClosed ||
  NotifyKind.pollVoteReplaced => AppIcons.poll,
  NotifyKind.eventCreated || NotifyKind.eventChanged => AppIcons.event,
  NotifyKind.eventReminder => AppIcons.reminder,
  NotifyKind.playerNotGoing => AppIcons.rsvp,
  NotifyKind.documentAdded => AppIcons.document,
  NotifyKind.mention => AppIcons.mention,
  NotifyKind.announcement => AppIcons.announcement,
  NotifyKind.directMessage => AppIcons.directMessage,
  NotifyKind.emailFailed => AppIcons.email,
  NotifyKind.due => AppIcons.payments,
};

/// "now", "5m", "3h", "2d", then the date in the viewer's [zone] (SET-7):
/// short, for a list row.
String relativeTime(
  AppLocalizations l10n,
  DateTime at,
  DateTime now, {
  String? zone,
}) {
  final diff = now.difference(at);
  if (diff.inMinutes < 1) return l10n.timeNow;
  if (diff.inHours < 1) return l10n.timeMinutes(diff.inMinutes);
  if (diff.inDays < 1) return l10n.timeHours(diff.inHours);
  if (diff.inDays < 7) return l10n.timeDays(diff.inDays);
  final local = wallClockIn(zone, at);
  return local.year == wallClockIn(zone, now).year
      ? DateFormat.MMMd(l10n.localeName).format(local)
      : DateFormat.yMMMd(l10n.localeName).format(local);
}
