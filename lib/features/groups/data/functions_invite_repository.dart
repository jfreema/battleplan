import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/kill_switches.dart';
import 'package:battleplan/features/groups/domain/invite.dart';
import 'package:battleplan/features/groups/domain/invite_repository.dart';
import 'package:battleplan/features/groups/domain/team_palette.dart';
import 'package:cloud_functions/cloud_functions.dart';

/// Invites through the ops of the server's one `invites` callable
/// (`getTeamInvite`, `redeemInvite`, `sendEmailInvites`, and the rest, #54),
/// each named as the callable it was until then.
class FunctionsInviteRepository implements InviteRepository {
  new(this._functions);

  final FirebaseFunctions _functions;

  @override
  Future<TeamInvite> teamInvite(GroupId groupId) =>
      _call('getTeamInvite', {'groupId': groupId.value});

  @override
  Future<InvitePreview> preview(String code) async {
    final d = await _raw('getInvitePreview', {'code': code});
    return InvitePreview(
      groupId: d['groupId'] as String,
      name: d['name'] as String,
      sport: Sport.tryParse(d['sport'] as String?) ?? Sport.other,
      kind: GroupKind.tryParse(d['kind'] as String?) ?? GroupKind.team,
      memberCount: (d['memberCount'] as num?)?.toInt() ?? 0,
      color: _color(d['color'] as String?),
      logoUrl: d['logoUrl'] as String?,
      invitedBy: d['invitedBy'] as String?,
    );
  }

  @override
  Future<JoinResult> redeem(String code) async {
    final d = await _raw('redeemInvite', {'code': code});
    return JoinResult(
      groupId: d['groupId'] as String,
      alreadyMember: d['alreadyMember'] as bool? ?? false,
    );
  }

  @override
  Future<TeamInvite> resetTeamInvite(
    GroupId groupId, {
    InviteExpiry expiry = InviteExpiry.never,
    int? maxUses,
  }) => _call('resetGroupInvite', {
    'groupId': groupId.value,
    'expiresInDays': expiry.days,
    'maxUses': maxUses,
  });

  @override
  Future<TeamInvite> updateTeamInvite(
    GroupId groupId, {
    InviteExpiry expiry = InviteExpiry.never,
    int? maxUses,
  }) => _call('updateGroupInvite', {
    'groupId': groupId.value,
    'expiresInDays': expiry.days,
    'maxUses': maxUses,
  });

  @override
  Future<void> revokeTeamInvite(GroupId groupId) =>
      _raw('revokeGroupInvite', {'groupId': groupId.value});

  @override
  Future<EmailInvitesSent> sendEmailInvites(
    GroupId groupId,
    List<String> emails, {
    String? note,
  }) async {
    final d = await _raw('sendEmailInvites', {
      'groupId': groupId.value,
      'emails': emails,
      if (note != null && note.isNotEmpty) 'note': note,
    });
    return (
      // The ones made: a send the provider refused can be resent.
      sent: (d['invited'] as num?)?.toInt() ?? 0,
      notSent: [for (final e in (d['notSent'] as List?) ?? const []) '$e'],
      blocked: [for (final e in (d['blocked'] as List?) ?? const []) '$e'],
    );
  }

  @override
  Future<List<EmailInvite>> emailInvites(GroupId groupId) async {
    final d = await _raw('listEmailInvites', {'groupId': groupId.value});
    return [
      for (final x in (d['invites'] as List).cast<Map<Object?, Object?>>())
        EmailInvite(
          code: x['code']! as String,
          email: x['email']! as String,
          status: EmailInviteStatus.values.byName(x['status']! as String),
          createdAt: x['createdAt'] == null
              ? null
              : DateTime.parse(x['createdAt']! as String),
        ),
    ];
  }

  @override
  Future<void> resendEmailInvite(String code) =>
      _raw('resendEmailInvite', {'code': code});

  @override
  Future<void> revokeInvite(String code) =>
      _raw('revokeInvite', {'code': code});

  Future<TeamInvite> _call(String op, Map<String, Object?> data) async =>
      _invite(await _raw(op, data));

  /// Runs [op] of the `invites` callable with [data] (#54).
  Future<Map<String, dynamic>> _raw(
    String op,
    Map<String, Object?> data,
  ) async {
    try {
      final result = await _functions
          .httpsCallable('invites')
          .call<Map<String, dynamic>>({'op': op, 'data': data});
      return result.data;
    } on FirebaseFunctionsException catch (e) {
      // A kill switch a super admin turned on (#206).
      if (e.code == 'failed-precondition') {
        if (switchedOffFrom(e.message) case final off?) throw off;
      }
      final message = serverMessage(e.message);
      throw switch ((e.code, message)) {
        ('not-found', final reason?) => InviteUnusable(reason),
        // An admin turned the team's link off (§3).
        ('failed-precondition', 'link-off') => const InviteUnusable('link-off'),
        ('failed-precondition', 'too-many-teams') => TooManyTeams(message),
        ('failed-precondition', 'email-not-verified') => EmailNotVerified(
          message,
        ),
        // A resend to an address BattlePlan never emails (#215).
        ('failed-precondition', 'email-blocked') => const ActionRefused(
          'email-blocked',
        ),
        ('resource-exhausted', _) => RateLimited(message),
        ('permission-denied', _) => PermissionDenied(message),
        ('invalid-argument', _) => const InviteUnusable('unknown'),
        ('unavailable' || 'deadline-exceeded', _) => Offline(message),
        _ => UnknownFailure('${e.code}: $message'),
      };
    }
  }
}

TeamInvite _invite(Map<String, dynamic> d) => TeamInvite(
  code: d['code'] as String,
  display: d['display'] as String,
  url: Uri.parse(d['url'] as String),
  useCount: (d['useCount'] as num?)?.toInt() ?? 0,
  expiresAt: d['expiresAt'] == null
      ? null
      : DateTime.parse(d['expiresAt'] as String),
  maxUses: (d['maxUses'] as num?)?.toInt(),
);

int? _color(String? hex) {
  if (hex == null || hex.length != 7) return null;
  final rgb = int.tryParse(hex.substring(1), radix: 16);
  return rgb == null ? null : currentTeamColor(0xFF000000 | rgb);
}
