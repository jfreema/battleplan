import 'package:battleplan/core/constants.g.dart';

/// The one failure type repositories return (ARCH §5.2 rule 5).
///
/// Firebase exceptions are mapped to these inside `data/` and never leave it.
sealed class AppFailure implements Exception {
  const new([this.message]);

  /// Optional detail for logs. Never shown to users as-is.
  final String? message;

  /// A stable name for logs (runtimeType names are minified on web).
  String get code;

  @override
  String toString() => message == null ? code : '$code: $message';
}

final class NotFound extends AppFailure {
  const new([super.message]);

  @override
  String get code => 'notFound';
}

final class PermissionDenied extends AppFailure {
  const new([super.message]);

  @override
  String get code => 'permissionDenied';
}

final class Offline extends AppFailure {
  const new([super.message]);

  @override
  String get code => 'offline';
}

final class RateLimited extends AppFailure {
  const new([super.message]);

  @override
  String get code => 'rateLimited';
}

final class InvalidInput extends AppFailure {
  const new([super.message]);

  @override
  String get code => 'invalidInput';
}

final class Unauthenticated extends AppFailure {
  const new([super.message]);

  @override
  String get code => 'unauthenticated';
}

/// The browser blocked a sign-in popup (AUTH-1 edge cases).
final class PopupBlocked extends AppFailure {
  const new([super.message]);

  @override
  String get code => 'popupBlocked';
}

/// The email already has an account that signs in another way. Linking it
/// safely arrives with AUTH-7 (M1).
final class AccountExistsWithOtherMethod extends AppFailure {
  const new([super.message]);

  @override
  String get code => 'accountExistsWithOtherMethod';
}

/// Creating an account with an email that already has one (AUTH-2).
final class EmailAlreadyInUse extends AppFailure {
  const new([super.message]);

  @override
  String get code => 'emailAlreadyInUse';
}

/// A password that doesn't meet the policy (8+ characters, AUTH-2).
final class WeakPassword extends AppFailure {
  const new([super.message]);

  @override
  String get code => 'weakPassword';
}

/// The action needs a fresh sign-in first (AUTH-7): linking, unlinking,
/// changing the email or password, and deleting the account.
final class RequiresRecentLogin extends AppFailure {
  const new([super.message]);

  @override
  String get code => 'requiresRecentLogin';
}

/// The sign-in method is already linked to another BattlePlan account.
/// Two accounts are never merged automatically (AUTH-7).
final class CredentialInUse extends AppFailure {
  const new([super.message]);

  @override
  String get code => 'credentialInUse';
}

/// The action needs a verified email first (AUTH-3): creating teams,
/// sending email invites, adding people by email.
final class EmailNotVerified extends AppFailure {
  const new([super.message]);

  @override
  String get code => 'emailNotVerified';
}

/// A person can be on up to 100 teams (TEAM-2).
final class TooManyTeams extends AppFailure {
  const new([super.message]);

  @override
  String get code => 'tooManyTeams';
}

/// The owner must hand the team to someone else before leaving (TEAM-8).
final class OwnerMustTransfer extends AppFailure {
  const new([super.message]);

  @override
  String get code => 'ownerMustTransfer';
}

/// An invite code that can't be used; [reason] is one of the INV-8 cases
/// (unknown, expired, revoked, used-up, wrong-email).
final class InviteUnusable extends AppFailure {
  const new(this.reason, [super.message]);

  final String reason;

  @override
  String get code => 'inviteUnusable';
}

final class UnknownFailure extends AppFailure {
  const new([super.message]);

  @override
  String get code => 'unknown';
}

/// The team's storage is full (STORE-4): no uploads and no new events.
final class StorageFull extends AppFailure {
  const new([super.message]);

  @override
  String get code => 'storageFull';
}

/// The person closed a sign-in the app asked for, so nothing was done.
final class SignInCanceled extends AppFailure {
  const new([super.message]);

  @override
  String get code => 'signInCanceled';
}

/// The person canceled an upload (DOC-2).
final class UploadCanceled extends AppFailure {
  const new([super.message]);

  @override
  String get code => 'uploadCanceled';
}

/// Removing super admin from the last one, or deleting them (ADMIN-4):
/// there must always be at least one.
final class LastSuperAdmin extends AppFailure {
  const new([super.message]);

  @override
  String get code => 'lastSuperAdmin';
}

/// An admin action the server refused for a stated [reason] (ADMIN-3,
/// ADMIN-4, ADMIN-5): `already-member`, `cannot-delete-self`,
/// `cannot-disable-self`, `name-mismatch`, `owner`, `nothing-to-delete`. Or
/// a resend to an address BattlePlan never emails: `email-blocked` (#215).
final class ActionRefused extends AppFailure {
  const new(this.reason, [super.message]);

  final String reason;

  @override
  String get code => 'actionRefused';
}

/// Something a super admin has turned off for now with a kill switch
/// (#206, ADMIN-20): [which] says what. The server refuses it with
/// `failed-precondition` and the switch's code (`killSwitchForCode`).
final class SwitchedOff extends AppFailure {
  const new(this.which, [super.message]);

  final KillSwitch which;

  @override
  String get code => 'switchedOff';
}

/// A callable's refusal as the server wrote it ("too-many-players"). The
/// web SDK adds the HTTP status (" [400]"), which would keep a message the
/// app matches on from matching; native SDKs don't.
String? serverMessage(String? message) =>
    message?.replaceFirst(RegExp(r'\s*\[\d{3}\]\s*$'), '').trim();
