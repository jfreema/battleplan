import 'dart:typed_data';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/admin/domain/admin_repository.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/group_repository.dart';

/// Saves edits to a team's profile, settings, logo, chat look, default
/// color scheme, and new members' notification level (TEAM-5, CHAT-18,
/// SET-2, NOTIF-3). Its admins write the team
/// directly. The rules let only them, so a super admin who isn't one goes through `adminUpdateGroup` instead,
/// which checks the claim, applies the same limits, and audits the change
/// (ADMIN-3, ADMIN-8). Logo and background files upload the same way for
/// both; only where the path is saved differs.
class TeamEditor {
  const new(this._groups, this._admin, {required this.asSuperAdmin});

  final GroupRepository _groups;
  final AdminRepository _admin;

  /// True for a super admin who isn't an admin of this team.
  final bool asSuperAdmin;

  /// Edits the profile and settings (TEAM-5).
  Future<void> update(
    GroupId id, {
    String? name,
    Sport? sport,
    String? color,
    String? description,
    String? timeZone,
    GroupSettings? settings,
  }) => asSuperAdmin
      ? _admin.updateGroup(
          id,
          name: name,
          sport: sport,
          color: color,
          description: description,
          timeZone: timeZone,
          settings: settings,
        )
      : _groups.updateGroup(
          id,
          name: name,
          sport: sport,
          color: color,
          description: description,
          timeZone: timeZone,
          settings: settings,
        );

  /// Uploads and sets a new logo (TEAM-5).
  Future<void> uploadLogo(GroupId id, Uint8List jpegBytes) async {
    if (!asSuperAdmin) {
      await _groups.uploadLogo(id, jpegBytes);
      return;
    }
    final path = await _groups.uploadLogoFile(id, jpegBytes);
    await _admin.updateGroup(id, photoPath: path);
  }

  /// Saves the chat look (CHAT-18).
  Future<void> updateChatTheme(GroupId id, ChatTheme theme) => asSuperAdmin
      ? _admin.updateGroup(id, chatTheme: theme)
      : _groups.updateChatTheme(id, theme);

  /// Sets the team's default color scheme (SET-2), or with null System
  /// default (#73): none, so each member sees their own default.
  Future<void> updateColorScheme(GroupId id, TeamScheme? scheme) => asSuperAdmin
      ? _admin.updateGroup(
          id,
          colorScheme: scheme,
          clearColorScheme: scheme == null,
        )
      : _groups.updateColorScheme(id, scheme);

  /// Sets where team notifications start for people who join (TEAM-5,
  /// NOTIF-3).
  Future<void> updateNewMemberNotificationLevel(
    GroupId id,
    NotificationLevel level,
  ) => asSuperAdmin
      ? _admin.updateGroup(id, newMemberNotificationLevel: level)
      : _groups.updateNewMemberNotificationLevel(id, level);

  /// Uploads a chat background photo and returns its path, for
  /// [updateChatTheme] to save (CHAT-18).
  /// Turns a feature on or off (TEAM-17); a super admin who isn't one of
  /// the team's admins through the audited callable (ADMIN-3).
  Future<void> setFeature(
    GroupId id,
    TeamFeature feature, {
    required bool on,
  }) => asSuperAdmin
      ? _admin.updateGroup(
          id,
          duesEnabled: feature == TeamFeature.dues ? on : null,
          ledgerEnabled: feature == TeamFeature.ledger ? on : null,
        )
      : _groups.setFeature(id, feature, on: on);

  /// Says Fees instead of Dues on the team, or Dues again (#241); a super
  /// admin who isn't one of the team's admins through the audited callable.
  Future<void> setDuesAsFees(GroupId id, {required bool on}) => asSuperAdmin
      ? _admin.updateGroup(id, duesAsFees: on)
      : _groups.setDuesAsFees(id, on: on);

  /// Turns Hide past event reminders on or off (#190); a super admin who
  /// isn't one of the team's admins through the audited callable.
  Future<void> setHidePastReminders(GroupId id, {required bool on}) =>
      asSuperAdmin
      ? _admin.updateGroup(id, hidePastReminders: on)
      : _groups.setHidePastReminders(id, on: on);

  /// Sets how close to an event a player's Can't go tells the coaches and
  /// admins (#197); a super admin who isn't one of the team's admins
  /// through the audited callable.
  Future<void> setNotGoingAlertHours(GroupId id, int hours) => asSuperAdmin
      ? _admin.updateGroup(id, notGoingAlertHours: hours)
      : _groups.setNotGoingAlertHours(id, hours);

  /// Turns Coaches RSVP too on or off (#199); a super admin who isn't one
  /// of the team's admins through the audited callable.
  Future<void> setCoachesRsvp(GroupId id, {required bool on}) => asSuperAdmin
      ? _admin.updateGroup(id, coachesRsvp: on)
      : _groups.setCoachesRsvp(id, on: on);

  /// Turns Pester mode on or off (#202); a super admin who isn't one of
  /// the team's admins through the audited callable.
  Future<void> setPesterMode(GroupId id, {required bool on}) => asSuperAdmin
      ? _admin.updateGroup(id, pesterMode: on)
      : _groups.setPesterMode(id, on: on);

  /// Sets how many days before an event Pester mode's daily reminders
  /// start (#202), the same two ways.
  Future<void> setPesterDays(GroupId id, int days) => asSuperAdmin
      ? _admin.updateGroup(id, pesterDays: days)
      : _groups.setPesterDays(id, days);

  /// Sets how many hours before an event Pester mode's hourly pushes and
  /// emails start (#202, #207), the same two ways.
  Future<void> setPesterHours(GroupId id, int hours) => asSuperAdmin
      ? _admin.updateGroup(id, pesterHours: hours)
      : _groups.setPesterHours(id, hours);

  /// Turns a special edition color scheme on for the team, or off with
  /// null (#208): its admins through `setTeamSpecialScheme`, and a super
  /// admin who isn't one of them through the panel's own op (#200). Both
  /// are audited.
  Future<void> setSpecialScheme(GroupId id, TeamScheme? scheme) => asSuperAdmin
      ? _admin.setSpecialScheme(id, scheme)
      : _groups.setSpecialScheme(id, scheme);

  Future<String> uploadChatBackground(GroupId id, Uint8List jpegBytes) =>
      _groups.uploadChatBackground(id, jpegBytes);
}
