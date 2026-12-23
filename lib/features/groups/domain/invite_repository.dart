import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/groups/domain/invite.dart';

/// Owns `invites`, which only Functions read and write (ARCH §5.2).
abstract interface class InviteRepository {
  /// The team's current link, created if needed. Members get it only when
  /// the team lets members invite.
  Future<TeamInvite> teamInvite(GroupId groupId);

  /// The team behind [code], readable signed out (INV-7). Throws
  /// InviteUnusable or RateLimited.
  Future<InvitePreview> preview(String code);

  /// Joins the team behind [code] (INV-5).
  Future<JoinResult> redeem(String code);

  /// Replaces the link, turning the old one off at once (admins).
  Future<TeamInvite> resetTeamInvite(
    GroupId groupId, {
    InviteExpiry expiry = InviteExpiry.never,
    int? maxUses,
  });

  /// Sets the current link's expiry and use limit, keeping its code so the
  /// link and QR already shared still work (INV-2). Admins. Throws
  /// InviteUnusable('link-off') when the link is turned off.
  Future<TeamInvite> updateTeamInvite(
    GroupId groupId, {
    InviteExpiry expiry = InviteExpiry.never,
    int? maxUses,
  });

  /// Turns the team's link off with no new one (§3 "revoke"). Admins turn
  /// a new one on with [resetTeamInvite]. Until then [teamInvite] throws
  /// InviteUnusable('link-off').
  Future<void> revokeTeamInvite(GroupId groupId);

  /// Emails single-use invites that expire in 14 days (INV-4). Returns how
  /// many were sent, and the addresses today's email limit had no room for
  /// (#47), which weren't invited, to try again tomorrow, and those it
  /// never emails (#215). Throws EmailNotVerified or RateLimited.
  Future<EmailInvitesSent> sendEmailInvites(
    GroupId groupId,
    List<String> emails, {
    String? note,
  });

  /// The team's email invites, newest first (INV-4).
  Future<List<EmailInvite>> emailInvites(GroupId groupId);

  /// Sends an email invite again with a fresh 14 days. Throws
  /// RateLimited('email-limit') when today's email limit is reached (#47).
  Future<void> resendEmailInvite(String code);

  /// Turns an invite off at once.
  Future<void> revokeInvite(String code);
}

/// What sending email invites did (INV-4, #47): how many went out, and the
/// addresses left for another day because today's email limit was reached,
/// and the ones BattlePlan never emails (#215), which got no invite.
typedef EmailInvitesSent = ({
  int sent,
  List<String> notSent,
  List<String> blocked,
});
