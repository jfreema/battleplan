import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:battleplan/core/camp_theme.dart';
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/kill_switches.dart';
import 'package:battleplan/core/services/browser_info.dart';
import 'package:battleplan/core/services/calendar.dart';
import 'package:battleplan/core/services/file_chooser.dart';
import 'package:battleplan/core/services/link_opener.dart';
import 'package:battleplan/core/services/photo_drops.dart';
import 'package:battleplan/core/services/photo_picker.dart';
import 'package:battleplan/core/services/photo_saver.dart';
import 'package:battleplan/core/services/sharer.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/admin/domain/admin_repository.dart';
import 'package:battleplan/features/admin/domain/min_versions.dart';
import 'package:battleplan/features/auth/domain/app_open.dart';
import 'package:battleplan/features/auth/domain/auth_repository.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/auth/domain/user_profile.dart';
import 'package:battleplan/features/auth/domain/user_repository.dart';
import 'package:battleplan/features/chat/domain/emoji.dart';
import 'package:battleplan/features/chat/domain/message.dart';
import 'package:battleplan/features/chat/domain/message_repository.dart';
import 'package:battleplan/features/chat/domain/search_words.dart';
import 'package:battleplan/features/documents/domain/document.dart';
import 'package:battleplan/features/documents/domain/document_repository.dart';
import 'package:battleplan/features/dues/domain/due.dart';
import 'package:battleplan/features/dues/domain/due_tags.dart';
import 'package:battleplan/features/dues/domain/dues_repository.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/group_repository.dart';
import 'package:battleplan/features/groups/domain/invite.dart';
import 'package:battleplan/features/groups/domain/invite_repository.dart';
import 'package:battleplan/features/groups/domain/media.dart';
import 'package:battleplan/features/groups/domain/media_repository.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/groups/domain/plans.dart';
import 'package:battleplan/features/groups/domain/season.dart';
import 'package:battleplan/features/imports/domain/chat_import.dart';
import 'package:battleplan/features/imports/domain/event_import.dart';
import 'package:battleplan/features/ledger/domain/ledger.dart';
import 'package:battleplan/features/ledger/domain/ledger_repository.dart';
import 'package:battleplan/features/notifications/domain/device_repository.dart';
import 'package:battleplan/features/notifications/domain/icon_number.dart';
import 'package:battleplan/features/notifications/domain/notification_item.dart';
import 'package:battleplan/features/notifications/domain/notification_repository.dart';
import 'package:battleplan/features/notifications/domain/push_repository.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/players/domain/player_details.dart';
import 'package:battleplan/features/players/domain/player_repository.dart';
import 'package:battleplan/features/plays/domain/play.dart';
import 'package:battleplan/features/plays/domain/play_repository.dart';
import 'package:battleplan/features/plays/domain/play_share.dart';
import 'package:battleplan/features/polls/domain/poll.dart';
import 'package:battleplan/features/polls/domain/poll_repository.dart';
import 'package:battleplan/features/safety/domain/safety.dart';
import 'package:battleplan/features/safety/domain/safety_repository.dart';
import 'package:battleplan/features/schedule/domain/assignment.dart';
import 'package:battleplan/features/schedule/domain/assignment_repository.dart';
import 'package:battleplan/features/schedule/domain/calendar_link.dart';
import 'package:battleplan/features/schedule/domain/device_location.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/event_draft.dart';
import 'package:battleplan/features/schedule/domain/event_plan.dart';
import 'package:battleplan/features/schedule/domain/event_plan_repository.dart';
import 'package:battleplan/features/schedule/domain/event_repository.dart';
import 'package:battleplan/features/schedule/domain/place_search_repository.dart';
import 'package:battleplan/features/schedule/domain/places.dart';
import 'package:battleplan/features/schedule/domain/recurrence.dart';
import 'package:battleplan/features/schedule/domain/rsvp.dart';
import 'package:battleplan/features/schedule/domain/rsvp_repository.dart';
import 'package:battleplan/features/settings/domain/local_prefs_repository.dart';

class FakeAuthRepository implements AuthRepository {
  new({AuthUser? user, List<String>? log}) : _user = user, log = log ?? [] {
    _controller.add(user);
  }

  /// Shared with other fakes to check the order of calls across them.
  final List<String> log;

  final _controller = StreamController<AuthUser?>.broadcast();
  AuthUser? _user;

  static const password = 'password';
  static const knownEmail = 'coach@example.com';

  @override
  AuthUser? get currentUser => _user;

  /// The session ends without the app signing out: a password change or
  /// Sign out everywhere on another device.
  void endSessionElsewhere() {
    _user = null;
    _controller.add(null);
  }

  /// Someone signs in on this device, whoever was here before.
  void signInAs(AuthUser user) {
    _user = user;
    _controller.add(user);
  }

  @override
  Stream<AuthUser?> watchUser() async* {
    yield _user;
    yield* _controller.stream;
  }

  @override
  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    if (email != knownEmail || password != FakeAuthRepository.password) {
      throw const InvalidInput();
    }
    _user = const AuthUser(
      uid: 'coach',
      email: knownEmail,
      emailVerified: true,
    );
    _controller.add(_user);
  }

  @override
  Future<void> createAccount({
    required String name,
    required String email,
    required String password,
  }) async {
    if (email == knownEmail) throw const EmailAlreadyInUse();
    _user = AuthUser(
      uid: 'new-user',
      email: email,
      displayName: name,
      emailVerified: false,
    );
    verificationEmailsSent++;
    _controller.add(_user);
  }

  /// Who Continue with Apple signs in.
  @override
  Future<void> signInWithApple() async {
    _user = const AuthUser(
      uid: 'coach',
      email: knownEmail,
      emailVerified: true,
      providerIds: ['apple.com'],
    );
    _controller.add(_user);
  }

  /// Set to make the next deleteAccount fail this way (the Apple apps'
  /// fresh Apple sign-in, closed: SignInCanceled).
  AppFailure? deleteFailsWith;

  final List<String> resetEmails = [];
  int verificationEmailsSent = 0;

  /// Set to make Resend fail this way (Firebase's limit: RateLimited).
  AppFailure? resendFailsWith;

  @override
  Future<void> sendEmailVerification() async {
    if (resendFailsWith case final failure?) throw failure;
    verificationEmailsSent++;
  }

  /// Set to make the next reload fail the way a revoked session does: the
  /// session ends, then the reload throws.
  bool reloadEndsSession = false;

  /// The verification link was opened: the next reload finds the email
  /// verified, as Firebase's does (AUTH-3).
  bool linkOpened = false;

  /// How many times the app checked with the server.
  int reloads = 0;

  @override
  Future<bool> reloadUser() async {
    reloads++;
    if (reloadEndsSession) {
      endSessionElsewhere();
      throw const Unauthenticated('user-token-expired');
    }
    final user = _user;
    if (linkOpened && user != null && !user.emailVerified) {
      _user = user.copyWith(emailVerified: true);
      _controller.add(_user);
    }
    return _user?.emailVerified ?? false;
  }

  @override
  Future<void> sendPasswordReset(String email) async => resetEmails.add(email);

  bool signedOutEverywhere = false;

  @override
  Future<void> signOutEverywhere() async {
    signedOutEverywhere = true;
    await signOut();
  }

  /// When true, method changes need a fresh sign-in first.
  bool needsRecentLogin = false;
  String? reauthedWith;
  String? emailChangeTo;

  void _requireRecent() {
    if (needsRecentLogin) throw const RequiresRecentLogin();
  }

  void _setProviders(List<String> ids) {
    _user = _user!.copyWith(providerIds: ids);
    _controller.add(_user);
  }

  /// When true, linking Google behaves as if the person closed the sheet.
  bool linkCancels = false;

  /// The method changes made without the app's own recent sign-in check
  /// (AUTH-6).
  final List<String> uncheckedChanges = [];

  @override
  Future<bool> linkGoogle({bool checkRecent = true}) async {
    if (checkRecent) {
      _requireRecent();
    } else {
      uncheckedChanges.add('google.com');
    }
    if (linkCancels) return false;
    _setProviders([..._user!.providerIds, 'google.com']);
    return true;
  }

  @override
  Future<bool> linkApple({bool checkRecent = true}) async {
    if (checkRecent) {
      _requireRecent();
    } else {
      uncheckedChanges.add('apple.com');
    }
    if (linkCancels) return false;
    _setProviders([..._user!.providerIds, 'apple.com']);
    return true;
  }

  @override
  Future<void> unlink(String providerId) async {
    _requireRecent();
    _setProviders([..._user!.providerIds]..remove(providerId));
  }

  @override
  Future<void> setPassword(
    String newPassword, {
    bool checkRecent = true,
  }) async {
    if (checkRecent) {
      _requireRecent();
    } else {
      uncheckedChanges.add('password');
    }
    if (!_user!.providerIds.contains('password')) {
      _setProviders([..._user!.providerIds, 'password']);
    }
  }

  @override
  Future<void> changeEmail(String newEmail) async {
    _requireRecent();
    emailChangeTo = newEmail;
  }

  @override
  Future<void> reauthenticateWithPassword(String password) async {
    if (password != FakeAuthRepository.password) throw const InvalidInput();
    reauthedWith = 'password';
    needsRecentLogin = false;
  }

  @override
  Future<void> reauthenticateWithProvider(String providerId) async {
    reauthedWith = providerId;
    needsRecentLogin = false;
  }

  bool deleted = false;
  Map<String, String>? deletedNewOwners;

  @override
  Future<void> deleteAccount({Map<String, String> newOwners = const {}}) async {
    if (deleteFailsWith case final failure?) {
      deleteFailsWith = null;
      throw failure;
    }
    _requireRecent();
    deleted = true;
    deletedNewOwners = newOwners;
    await signOut();
  }

  /// When true, Google sign-in behaves as if the person closed the sheet.
  bool googleCancels = false;

  @override
  Future<void> signInWithGoogle() async {
    if (googleCancels) return;
    _user = const AuthUser(
      uid: 'coach',
      email: knownEmail,
      emailVerified: true,
    );
    _controller.add(_user);
  }

  final List<String> sentLinks = [];

  @override
  Future<void> sendSignInLink(String email) async => sentLinks.add(email);

  @override
  bool isSignInLink(Uri link) => link.queryParameters['mode'] == 'signIn';

  @override
  Future<void> signInWithLink({
    required String email,
    required Uri link,
  }) async {
    _user = AuthUser(uid: 'coach', email: email, emailVerified: true);
    // Opening the link is a fresh sign-in (AUTH-7).
    needsRecentLogin = false;
    _controller.add(_user);
  }

  @override
  Future<void> signOut() async {
    log.add('auth signOut');
    _user = null;
    _controller.add(null);
  }
}

class FakeGroupRepository implements GroupRepository {
  new(this.groups);

  final Map<String, Group> groups;

  /// Where a new direct conversation's memberships go, and who's signed in
  /// to open it, as `openDirectChat` knows them (CHAT-19). pumpApp wires
  /// both.
  FakeMemberRepository? members;
  String? Function()? me;

  /// Set to refuse opening a conversation the way the server would.
  AppFailure? openDirectFailure;

  /// The people conversations were opened with, in order.
  final List<String> directOpened = [];

  /// The pair's conversation, the same whoever opens it, as on the server.
  static String directId(String a, String b) =>
      'dm-${([a, b]..sort()).join('-')}';

  @override
  Future<GroupId> openDirectChat(UserId other) async {
    final failure = openDirectFailure;
    if (failure != null) throw failure;
    final uid = me?.call() ?? 'me';
    directOpened.add(other.value);
    final id = directId(uid, other.value);
    if (!groups.containsKey(id)) {
      String nameOf(String u) =>
          members?.memberships
              .where((m) => m.uid.value == u && !m.isDirect)
              .firstOrNull
              ?.displayName ??
          u;
      setGroup(
        testDirectChat(id, {
          uid: nameOf(uid),
          other.value: nameOf(other.value),
        }),
      );
      members?.addDirectChat(GroupId(id), uid, other.value, nameOf);
    }
    return GroupId(id);
  }

  ChatTheme? savedTheme;

  @override
  Future<void> updateChatTheme(GroupId id, ChatTheme theme) async {
    savedTheme = theme;
    updates.add('chatTheme');
  }

  /// Sets the team's default scheme as the server would, or none (System
  /// default, #73), telling anyone watching (SET-2).
  @override
  Future<void> updateColorScheme(GroupId id, TeamScheme? scheme) async {
    updates.add('colorScheme ${scheme?.value ?? 'none'}');
    final g = groups[id.value];
    if (g != null) setGroup(g.copyWith(colorScheme: scheme));
  }

  @override
  Future<void> updateNewMemberNotificationLevel(
    GroupId id,
    NotificationLevel level,
  ) async {
    updates.add('newMemberNotificationLevel ${level.value}');
    final g = groups[id.value];
    if (g != null) setGroup(g.copyWith(newMemberNotificationLevel: level));
  }

  @override
  Future<void> setFeature(
    GroupId id,
    TeamFeature feature, {
    required bool on,
  }) async {
    updates.add('${feature.field} $on');
    final g = groups[id.value];
    if (g == null) return;
    setGroup(
      feature == TeamFeature.dues
          ? g.copyWith(duesEnabled: on)
          : g.copyWith(ledgerEnabled: on),
    );
  }

  @override
  Future<void> setDuesAsFees(GroupId id, {required bool on}) async {
    updates.add('duesAsFees $on');
    final g = groups[id.value];
    if (g != null) setGroup(g.copyWith(duesAsFees: on));
  }

  @override
  Future<void> setHidePastReminders(GroupId id, {required bool on}) async {
    updates.add('hidePastReminders $on');
    final g = groups[id.value];
    if (g != null) setGroup(g.copyWith(hidePastReminders: on));
  }

  /// The time the fake saves Coaches RSVP too's first turning on with.
  DateTime coachesRsvpNow = DateTime.utc(2026, 12, 19, 18);

  @override
  Future<void> setCoachesRsvp(GroupId id, {required bool on}) async {
    updates.add('coachesRsvp $on');
    final g = groups[id.value];
    if (g != null) {
      setGroup(
        g.copyWith(
          coachesRsvp: on,
          // Set the first time it's turned on, and kept after.
          coachesRsvpSince: g.coachesRsvpSince ?? (on ? coachesRsvpNow : null),
        ),
      );
    }
  }

  @override
  Future<void> setNotGoingAlertHours(GroupId id, int hours) async {
    updates.add('notGoingAlertHours $hours');
    final g = groups[id.value];
    if (g != null) setGroup(g.copyWith(notGoingAlertHours: hours));
  }

  /// What the next Pester mode write throws (#202), as the rules would
  /// refuse one from a team that isn't on the plan any more.
  AppFailure? pesterFailure;

  @override
  Future<void> setPesterMode(GroupId id, {required bool on}) async {
    if (pesterFailure != null) throw pesterFailure!;
    updates.add('pesterMode $on');
    final g = groups[id.value];
    if (g != null) setGroup(g.copyWith(pesterMode: on));
  }

  @override
  Future<void> setPesterDays(GroupId id, int days) async {
    if (pesterFailure != null) throw pesterFailure!;
    updates.add('pesterDays $days');
    final g = groups[id.value];
    if (g != null) setGroup(g.copyWith(pesterDays: days));
  }

  @override
  Future<void> setPesterHours(GroupId id, int hours) async {
    if (pesterFailure != null) throw pesterFailure!;
    updates.add('pesterHours $hours');
    final g = groups[id.value];
    if (g != null) setGroup(g.copyWith(pesterHours: hours));
  }

  /// What the next special edition scheme write throws (#208), as the
  /// server would refuse one from a team whose plan hasn't got them.
  AppFailure? specialSchemeFailure;

  /// The time the fake turns a special edition scheme on at (#208).
  DateTime specialSchemeNow = DateTime.utc(2026, 12, 21, 18);

  /// Turns a special edition scheme on or off (#208), as
  /// `setTeamSpecialScheme` would: on again changes nothing.
  @override
  Future<void> setSpecialScheme(GroupId id, TeamScheme? scheme) async {
    if (specialSchemeFailure != null) throw specialSchemeFailure!;
    updates.add('specialScheme ${scheme?.value}');
    final g = groups[id.value];
    if (g == null || g.specialScheme == scheme) return;
    setGroup(
      g.copyWith(
        specialScheme: scheme,
        specialSchemeSince: scheme == null ? null : specialSchemeNow,
      ),
    );
  }

  @override
  Future<String> uploadChatBackground(GroupId id, Uint8List jpegBytes) async =>
      'groups/${id.value}/theme/bg.jpg';

  final _changes = StreamController<String>.broadcast();

  /// Replaces a team and tells anyone watching it, like a server write.
  void setGroup(Group group) {
    groups[group.id.value] = group;
    _changes.add(group.id.value);
  }

  /// Pins or unpins a message as `pinMessage` would (CHAT-15).
  void setPinned(GroupId id, String messageId, {required bool pinned}) {
    final g = groups[id.value];
    if (g == null) return;
    final pins = [...g.pinnedMessageIds]..remove(messageId);
    setGroup(
      g.copyWith(pinnedMessageIds: pinned ? [...pins, messageId] : pins),
    );
  }

  @override
  Stream<Group?> watchGroup(GroupId id) async* {
    yield groups[id.value];
    await for (final changed in _changes.stream) {
      if (changed == id.value) yield groups[id.value];
    }
  }

  final List<String> updates = [];

  @override
  Future<void> updateGroup(
    GroupId id, {
    String? name,
    Sport? sport,
    String? color,
    String? description,
    String? timeZone,
    GroupSettings? settings,
  }) async {
    final g = groups[id.value]!;
    groups[id.value] = g.copyWith(
      name: name ?? g.name,
      description: description ?? g.description,
      timeZone: timeZone ?? g.timeZone,
      settings: settings ?? g.settings,
    );
    if (timeZone != null) updates.add('timeZone $timeZone');
    updates.add(switch ((settings, name, description)) {
      (_?, _, _) => 'settings',
      // The name and description save together (#32).
      (null, final n?, final d?) => 'name $n description $d',
      (null, final n?, null) => 'name $n',
      (null, null, final d?) => 'description $d',
      _ when color != null => 'color $color',
      _ => 'other',
    });
  }

  int logosUploaded = 0;

  @override
  Future<void> uploadLogo(GroupId id, Uint8List jpegBytes) async =>
      logosUploaded++;

  /// Logo files uploaded without being put on the team (a super admin's).
  final List<String> logoFiles = [];

  @override
  Future<String> uploadLogoFile(GroupId id, Uint8List jpegBytes) async {
    final path = 'groups/${id.value}/avatar/logo${logoFiles.length}.jpg';
    logoFiles.add(path);
    return path;
  }

  @override
  Future<void> setStorageQuota(GroupId id, int? quotaMb) async =>
      updates.add('quota ${id.value} ${quotaMb ?? 'default'}');

  @override
  Future<String?> photoUrl(String path) async => null;

  @override
  Future<void> transferOwnership(GroupId id, UserId newOwner) async =>
      updates.add('transfer ${newOwner.value}');

  /// Set to make leave() behave as if the caller owns the team.
  bool callerIsOwner = false;

  /// How long leaveGroup takes to answer once the membership has gone.
  Duration leaveTakes = const Duration(milliseconds: 300);

  @override
  Future<void> leave(GroupId id) async {
    if (callerIsOwner) throw const OwnerMustTransfer();
    updates.add('leave ${id.value}');
    // As leaveGroup does it: the caller's membership goes first, and the
    // app hears of that before the callable answers.
    final uid = me?.call();
    if (uid != null) members?.drop(id, UserId(uid));
    await Future<void>.delayed(leaveTakes);
  }

  @override
  Future<void> setArchived(GroupId id, {required bool archived}) async =>
      updates.add(archived ? 'archive' : 'restore');

  @override
  Future<void> convertToTeam(GroupId id, Sport sport) async {
    updates.add('convert ${sport.value}');
    final group = groups[id.value];
    if (group != null) {
      setGroup(group.copyWith(kind: GroupKind.team, sport: sport));
    }
  }

  @override
  Future<void> deleteGroup(GroupId id, String confirmName) async =>
      updates.add('delete $confirmName');

  /// Each new season started: from which team, its name, and what came
  /// (TEAM-16).
  final List<({String from, String name, SeasonChoices choices})> seasons = [];

  /// Set to refuse starting a season the way the server would.
  AppFailure? seasonFailure;

  /// How many people the next season can't bring (TEAM-2).
  int seasonLeftOut = 0;

  /// Makes the new team, the caller on it, and archives the old one
  /// pointing to it, as `startNewSeason` does (TEAM-16).
  @override
  Future<NewSeason> startNewSeason(
    GroupId id, {
    required String name,
    required SeasonChoices choices,
    String? requestId,
  }) async {
    final failure = seasonFailure;
    if (failure != null) throw failure;
    seasons.add((from: id.value, name: name, choices: choices));
    final made = GroupId('season${seasons.length}');
    final old = groups[id.value] ?? testGroup(id.value, name);
    setGroup(old.copyWith(id: made, name: name));
    setGroup(old.copyWith(archivedAt: DateTime(2026, 11), nextSeasonId: made));
    final uid = me?.call() ?? 'me';
    final mine = members?.memberships
        .where((m) => m.groupId == id && m.uid.value == uid)
        .firstOrNull;
    if (mine != null) members?.join(mine.copyWith(groupId: made));
    return (groupId: made, leftOut: seasonLeftOut);
  }

  final List<String> created = [];

  /// The color each created team was given, null for none (TEAM-1).
  final List<String?> createdColors = [];

  /// Each create's requestId; one seen before gets its team back, as the
  /// server does for a retry (TEAM-1).
  final Map<String, GroupId> createRequests = {};

  /// What each create made: a team or a group (TEAM-14).
  final List<GroupKind> createdKinds = [];

  /// The next create never answers, as a request stuck on a phone wouldn't.
  bool createHangs = false;

  @override
  Future<GroupId> createGroup({
    required String name,
    required Sport sport,
    required String timeZone,
    GroupKind kind = GroupKind.team,
    String? color,
    String? description,
    String? requestId,
  }) async {
    if (createHangs) {
      createHangs = false;
      return await Completer<GroupId>().future;
    }
    if (createRequests[requestId] case final made?) return made;
    created.add(name);
    createdColors.add(color);
    createdKinds.add(kind);
    final id = 'new${created.length}';
    groups[id] = testGroup(id, name).copyWith(kind: kind, sport: sport);
    if (requestId != null) createRequests[requestId] = GroupId(id);
    return GroupId(id);
  }
}

class FakeMemberRepository implements MemberRepository {
  new(this.memberships);

  final List<Membership> memberships;
  final _changes = StreamController<void>.broadcast();

  final List<String> calls = [];

  void _updateMine(
    GroupId groupId,
    UserId uid,
    Membership Function(Membership) f,
  ) {
    final i = memberships.indexWhere(
      (m) => m.groupId == groupId && m.uid == uid,
    );
    if (i < 0) return;
    memberships[i] = f(memberships[i]);
    _changes.add(null);
  }

  @override
  Future<void> setNotificationLevel(
    GroupId groupId,
    UserId uid,
    NotificationLevel level,
  ) async {
    calls.add('level ${groupId.value} ${level.value}');
    _updateMine(groupId, uid, (m) => m.copyWith(notificationLevel: level));
  }

  @override
  Future<void> setMyColorScheme(
    GroupId groupId,
    UserId uid,
    TeamScheme scheme, {
    DateTime? over,
  }) async {
    calls.add('scheme ${groupId.value} ${scheme.value}');
    _updateMine(
      groupId,
      uid,
      (m) => m.copyWith(
        colorScheme: scheme,
        // Over the team's special edition scheme (#200), while one is on.
        colorSchemeOver: over?.millisecondsSinceEpoch,
      ),
    );
  }

  @override
  Future<void> clearMyColorScheme(GroupId groupId, UserId uid) async {
    calls.add('scheme ${groupId.value} cleared');
    _updateMine(
      groupId,
      uid,
      (m) => m.copyWith(colorScheme: null, colorSchemeOver: null),
    );
  }

  /// What resetColorSchemes refuses with, if anything.
  AppFailure? resetSchemesFails;

  /// Takes back everyone's pick on the team, as `resetColorSchemes` would
  /// (#73), and says how many.
  @override
  Future<int> resetColorSchemes(GroupId groupId) async {
    calls.add('schemes ${groupId.value} reset');
    if (resetSchemesFails case final failure?) throw failure;
    var reset = 0;
    for (final (i, m) in memberships.indexed) {
      if (m.groupId != groupId || m.colorScheme == null) continue;
      memberships[i] = m.copyWith(colorScheme: null);
      reset++;
    }
    _changes.add(null);
    return reset;
  }

  @override
  Future<void> setMyHereFor(GroupId groupId, UserId uid, HereFor answer) async {
    calls.add('hereFor ${groupId.value} ${answer.value}');
    _updateMine(groupId, uid, (m) => m.copyWith(hereFor: answer));
  }

  @override
  Future<void> closeMySetup(GroupId groupId, UserId uid) async {
    calls.add('setupClosed ${groupId.value}');
    _updateMine(groupId, uid, (m) => m.copyWith(setupClosed: true));
  }

  DateTime? mutedUntil;

  @override
  Future<void> setMutedUntil(
    GroupId groupId,
    UserId uid,
    DateTime? until,
  ) async {
    calls.add('mute ${groupId.value} ${until == null ? 'off' : 'on'}');
    mutedUntil = until;
    _updateMine(groupId, uid, (m) => m.copyWith(mutedUntil: until));
  }

  @override
  Future<List<Membership>> fetchRoster(GroupId groupId) async {
    rosterFetches++;
    return memberships.where((m) => m.groupId == groupId).toList();
  }

  /// How many times the roster was read once (fetchRoster).
  int rosterFetches = 0;

  /// What the phone has of each team's roster before the server answers
  /// ([fetchRosterCacheFirst], #54), by team ID; nothing unless a test
  /// puts it there.
  final Map<String, List<Membership>> cachedRosters = {};

  /// Holds the server's roster back until it completes, so a test sees the
  /// phone's names first.
  Completer<void>? serverRoster;

  @override
  Stream<List<Membership>> fetchRosterCacheFirst(GroupId groupId) async* {
    final cached = cachedRosters[groupId.value];
    if (cached != null && cached.isNotEmpty) yield cached;
    await serverRoster?.future;
    yield await fetchRoster(groupId);
  }

  @override
  Stream<List<Membership>> watchRoster(GroupId groupId) async* {
    List<Membership> team() =>
        memberships.where((m) => m.groupId == groupId).toList();
    yield team();
    await for (final _ in _changes.stream) {
      yield team();
    }
  }

  /// Shared contact records (TEAM-10, #45), by `groupId_uid`.
  final Map<String, SharedContact> contacts = {};

  /// Shares or stops sharing my contact info (TEAM-10), as the rules let
  /// me write it: blank is not shared. It goes in its own record, and any
  /// my membership carried from before #45 is cleared.
  @override
  Future<void> setContact(
    GroupId groupId,
    UserId uid, {
    String? phone,
    String? email,
  }) async {
    String? shared(String? v) =>
        v == null || v.trim().isEmpty ? null : v.trim();
    calls.add('contact ${uid.value} ${shared(phone)} ${shared(email)}');
    final key = '${groupId.value}_${uid.value}';
    if (shared(phone) == null && shared(email) == null) {
      contacts.remove(key);
    } else {
      contacts[key] = (phone: shared(phone), email: shared(email));
    }
    _updateMine(
      groupId,
      uid,
      (m) => m.copyWith(contactPhone: null, contactEmail: null),
    );
    _changes.add(null);
  }

  @override
  Stream<SharedContact?> watchContact(GroupId groupId, UserId uid) async* {
    SharedContact? theirs() => contacts['${groupId.value}_${uid.value}'];
    yield theirs();
    await for (final _ in _changes.stream) {
      yield theirs();
    }
  }

  @override
  Future<void> updateMember(
    GroupId groupId,
    UserId uid, {
    MemberRole? role,
    String? title,
    bool clearTitle = false,
    bool? coach,
    bool? playMaker,
    bool? readOnly,
  }) async {
    if (coach != null) {
      calls.add('coach ${uid.value} $coach');
      _updateMine(groupId, uid, (m) => m.copyWith(coach: coach));
      return;
    }
    if (playMaker != null) {
      calls.add('playMaker ${uid.value} $playMaker');
      _updateMine(groupId, uid, (m) => m.copyWith(playMaker: playMaker));
      return;
    }
    if (readOnly != null) {
      calls.add('readOnly ${uid.value} $readOnly');
      // As the server does: Coach and Play maker go off with it on.
      _updateMine(
        groupId,
        uid,
        (m) => m.copyWith(
          readOnly: readOnly,
          coach: readOnly && m.coach == true ? false : m.coach,
          playMaker: !readOnly && m.playMaker,
        ),
      );
      return;
    }
    calls.add('update ${uid.value} ${role?.value ?? ''}'.trim());
  }

  @override
  Future<void> removeMember(GroupId groupId, UserId uid) async =>
      calls.add('remove ${uid.value}');

  @override
  Future<AddMembersResult> addByEmail(
    GroupId groupId,
    List<({String? name, String email})> entries,
  ) async {
    calls.add('add ${entries.map((e) => e.email).join(',')}');
    return AddMembersResult(
      added: 0,
      invited: entries.length,
      alreadyMembers: 0,
      invitedPeople: [
        for (final e in entries) (name: e.name ?? e.email, email: e.email),
      ],
      emailFailed: [
        for (final e in entries)
          if (emailFails.contains(e.email) || emailBlocks.contains(e.email))
            e.email,
      ],
      emailLimited: [
        for (final e in entries)
          if (emailFails.contains(e.email) && emailLimitReached) e.email,
      ],
      emailBlocked: [
        for (final e in entries)
          if (emailBlocks.contains(e.email)) e.email,
      ],
    );
  }

  /// Emails whose setup email doesn't send, as past the day's limit.
  final Set<String> emailFails = {};

  /// Those failures were the daily email limit (#47).
  bool emailLimitReached = false;

  /// Set to make resending a setup email fail, as past the day's limit.
  bool resendLimited = false;

  /// Addresses BattlePlan never emails (#215): someone added by one is on
  /// the team with no setup email.
  final Set<String> emailBlocks = {};

  /// Set to make resending a setup email fail as to one of those.
  bool resendBlocked = false;

  @override
  Future<void> resendSetupEmail(GroupId groupId, UserId uid) async {
    calls.add('resend ${uid.value}');
    if (resendLimited) throw const RateLimited('email-not-sent');
    if (resendBlocked) throw const ActionRefused('email-blocked');
  }

  /// Account emails and profile phones by uid (TEAM-3, tasks 621 and
  /// 622), as `memberAccountContact` gives them to a team's admins and
  /// coaches: none until a test sets them.
  final Map<String, String> accountEmails = {};
  final Map<String, String> accountPhones = {};

  /// Set to make asking for them fail, as for a member, or offline.
  AppFailure? accountContactFails;

  /// Whose were asked for, kept apart from [calls] since an admin's card
  /// asks each time it opens.
  final List<String> accountContactAsks = [];

  @override
  Future<AccountContact> accountContact(GroupId groupId, UserId uid) async {
    accountContactAsks.add(uid.value);
    if (accountContactFails case final failure?) throw failure;
    return (phone: accountPhones[uid.value], email: accountEmails[uid.value]);
  }

  @override
  Stream<List<Membership>> watchMyMemberships(UserId uid) async* {
    // Teams only, as the query asks for team roles (CHAT-19).
    List<Membership> mine() =>
        memberships.where((m) => m.uid == uid && !m.isDirect).toList();
    yield mine();
    await for (final _ in _changes.stream) {
      yield mine();
    }
  }

  @override
  Stream<List<Membership>> watchMyDirectChats(UserId uid) async* {
    // Conversations with messages, newest first, as Messages lists them.
    List<Membership> mine() => [
      for (final m in memberships)
        if (m.uid == uid && m.isDirect && m.lastMessageAt != null) m,
    ]..sort((a, b) => b.lastMessageAt!.compareTo(a.lastMessageAt!));
    yield mine();
    await for (final _ in _changes.stream) {
      yield mine();
    }
  }

  @override
  Stream<Membership?> watchMember(GroupId groupId, UserId uid) async* {
    Membership? theirs() => memberships
        .where((m) => m.groupId == groupId && m.uid == uid)
        .firstOrNull;
    yield theirs();
    await for (final _ in _changes.stream) {
      yield theirs();
    }
  }

  /// Someone is on a team now, as the server writes it.
  void join(Membership membership) {
    memberships.add(membership);
    _changes.add(null);
  }

  /// Someone is off a team now, as leaveGroup deletes their membership.
  void drop(GroupId groupId, UserId uid) {
    memberships.removeWhere((m) => m.groupId == groupId && m.uid == uid);
    _changes.add(null);
  }

  /// Both people's memberships of a new conversation, as openDirectChat
  /// writes them (CHAT-19).
  void addDirectChat(
    GroupId groupId,
    String me,
    String other,
    String Function(String uid) nameOf,
  ) {
    for (final (uid, otherUid) in [(me, other), (other, me)]) {
      memberships.add(
        Membership(
          groupId: groupId,
          uid: UserId(uid),
          role: MemberRole.participant,
          displayName: nameOf(uid),
          otherUid: otherUid,
        ),
      );
    }
    _changes.add(null);
  }

  /// A message landed in a conversation: both people's copies of when it
  /// last had one move, as the trigger writes them (CHAT-19).
  void touchDirectChat(GroupId groupId, DateTime at) {
    for (final (i, m) in memberships.indexed) {
      if (m.groupId == groupId) {
        memberships[i] = m.copyWith(lastMessageAt: at);
      }
    }
    _changes.add(null);
  }

  final List<String> reads = [];

  /// The marker each partial read set (CHAT-9), in order.
  final List<DateTime> readsUpTo = [];

  @override
  Future<void> markRead(GroupId groupId, UserId uid, {DateTime? upTo}) async {
    reads.add(groupId.value);
    if (upTo != null) readsUpTo.add(upTo);
  }

  /// My read marker as the server writes it back after a read, which
  /// everyone watching my membership sees.
  void echoRead(GroupId groupId, UserId uid, DateTime at) =>
      _updateMine(groupId, uid, (m) => m.copyWith(lastReadAt: at));
}

class FakeLocalPrefs implements LocalPrefsRepository {
  /// The default scheme on this device, and whose it is (null: anyone's).
  TeamScheme defaultSchemeValue = TeamScheme.army;
  String? defaultSchemeUid;

  /// Team picks on this device, and whose they are.
  Map<String, TeamScheme> teamSchemes = {};
  String? teamSchemesUid;

  @override
  TeamScheme defaultScheme({String? uid}) =>
      uid == null || defaultSchemeUid == null || defaultSchemeUid == uid
      ? defaultSchemeValue
      : TeamScheme.army;

  @override
  Future<void> setDefaultScheme(String uid, TeamScheme scheme) async {
    defaultSchemeUid = uid;
    defaultSchemeValue = scheme;
  }

  @override
  TeamScheme? teamScheme(String groupId, {String? uid}) =>
      uid != null && teamSchemesUid != null && teamSchemesUid != uid
      ? null
      : teamSchemes[groupId];

  @override
  Future<void> setTeamSchemes(
    String uid,
    Map<String, TeamScheme> schemes,
  ) async {
    teamSchemesUid = uid;
    teamSchemes = Map.of(schemes);
  }

  @override
  String? lastTeamRoute;

  @override
  String? pendingSignInEmail;

  @override
  Future<void> setPendingSignInEmail(String? email) async =>
      pendingSignInEmail = email;

  @override
  PendingLink? pendingLink;

  @override
  Future<void> setPendingLink(PendingLink? value) async => pendingLink = value;

  @override
  Future<void> setLastTeamRoute(String route) async => lastTeamRoute = route;

  final Set<String> passwordSetUids = {};

  @override
  bool passwordSet(String uid) => passwordSetUids.contains(uid);

  @override
  Future<void> setPasswordSet(String uid, {required bool value}) async =>
      value ? passwordSetUids.add(uid) : passwordSetUids.remove(uid);

  @override
  String installId = 'test-install-0000000000000';

  @override
  bool pushPrePromptShown = false;

  @override
  Future<void> setPushPrePromptShown() async => pushPrePromptShown = true;

  @override
  DeviceRegistration? deviceRegistration;

  @override
  Future<void> setDeviceRegistration(DeviceRegistration? value) async =>
      deviceRegistration = value;

  @override
  AppOpenRecord? appOpenRecord;

  @override
  Future<void> setAppOpenRecord(AppOpenRecord value) async =>
      appOpenRecord = value;

  @override
  List<String> recentEmojis = const [];

  @override
  Future<void> setRecentEmojis(List<String> value) async =>
      recentEmojis = List.of(value);

  @override
  Set<String> duesLedgerOffTeams = {};

  @override
  Future<void> setDuesLedgerOffTeams(Set<String> value) async =>
      duesLedgerOffTeams = {...value};
}

/// A short emoji list for the panel (#170): a few in each group, so a
/// test knows what's there.
final testEmojiCatalog = EmojiCatalog({
  EmojiCategory.smileys: [
    EmojiEntry.of('😀', 'Grinning Face', ['happy', 'smile']),
    EmojiEntry.of('😂', 'Face With Tears of Joy', ['laugh', 'lol']),
    EmojiEntry.of('👍', 'Thumbs Up', ['+1', 'yes']),
  ],
  EmojiCategory.animals: [
    EmojiEntry.of('🐶', 'Dog Face', ['pet', 'puppy']),
    EmojiEntry.of('🔥', 'Fire', ['flame', 'hot']),
  ],
  EmojiCategory.food: [
    EmojiEntry.of('🍕', 'Pizza', ['slice']),
    EmojiEntry.of('🍎', 'Red Apple', ['fruit']),
  ],
  EmojiCategory.activities: [
    EmojiEntry.of('⚽', 'Soccer Ball', ['football']),
    EmojiEntry.of('🏀', 'Basketball', ['ball', 'hoop']),
    EmojiEntry.of('⚾', 'Baseball', ['ball']),
    EmojiEntry.of('🏆', 'Trophy', ['prize', 'win']),
    EmojiEntry.of('🎉', 'Party Popper', ['celebrate']),
  ],
  EmojiCategory.travel: [
    EmojiEntry.of('🚒', 'Fire Engine', ['truck']),
    EmojiEntry.of('🚗', 'Automobile', ['car']),
  ],
  EmojiCategory.objects: [
    EmojiEntry.of('💡', 'Light Bulb', ['idea']),
    EmojiEntry.of('🧯', 'Fire Extinguisher', ['quench']),
  ],
  EmojiCategory.symbols: [
    EmojiEntry.of('❤️', 'Red Heart', ['love']),
    EmojiEntry.of('💯', 'Hundred Points', ['100', 'score']),
  ],
  EmojiCategory.flags: [
    EmojiEntry.of('🏁', 'Chequered Flag', ['finish', 'race']),
    EmojiEntry.of('🇺🇸', 'Flag: United States', ['usa']),
  ],
});

/// Where the emoji panel's list comes from, in memory (#170):
/// [testEmojiCatalog] unless a test brings its own.
class FakeEmojiRepository implements EmojiRepository {
  new({EmojiCatalog? catalog}) : catalog = catalog ?? testEmojiCatalog;

  final EmojiCatalog catalog;

  /// How many times the list was asked for.
  int loads = 0;

  @override
  Future<EmojiCatalog> load() async {
    loads++;
    return catalog;
  }
}

Group testGroup(String id, String name, {DateTime? lastMessageAt}) => Group(
  id: GroupId(id),
  name: name,
  sport: Sport.soccer,
  memberCount: 3,
  lastMessageAt: lastMessageAt,
);

Membership testMembership(
  String groupId,
  String uid, {
  MemberRole role = MemberRole.member,
  String? name,
}) => Membership(
  groupId: GroupId(groupId),
  uid: UserId(uid),
  role: role,
  displayName: name ?? uid,
);

/// A direct conversation between the two people in [people], by ID with
/// their names (CHAT-19).
Group testDirectChat(
  String id,
  Map<String, String> people, {
  DateTime? lastMessageAt,
  String? lastMessagePreview,
  DateTime? archivedAt,
}) => Group(
  id: GroupId(id),
  name: '',
  sport: Sport.other,
  memberCount: 2,
  kind: GroupKind.direct,
  uids: people.keys.toList()..sort(),
  people: {for (final e in people.entries) e.key: DirectPerson(name: e.value)},
  lastMessageAt: lastMessageAt,
  lastMessagePreview: lastMessagePreview,
  archivedAt: archivedAt,
  settings: const GroupSettings(
    membersCanCreatePolls: false,
    membersCanUploadDocs: false,
  ),
  storageQuotaBytes: Limits.directChatStorageQuotaMb * bytesPerMb,
  storageQuotaCustom: true,
);

/// One person's membership of a direct conversation (CHAT-19).
Membership testParticipant(
  String groupId,
  String uid,
  String otherUid, {
  String? name,
  DateTime? lastMessageAt,
  DateTime? lastReadAt,
}) => Membership(
  groupId: GroupId(groupId),
  uid: UserId(uid),
  role: MemberRole.participant,
  displayName: name ?? uid,
  otherUid: otherUid,
  lastMessageAt: lastMessageAt,
  lastReadAt: lastReadAt,
);

/// Profiles start set up unless [needsSetup] is true, like a returning user.
class FakeUserRepository implements UserRepository {
  new({this.needsSetup = false, this.status = UserStatus.active});

  bool needsSetup;

  /// The account's status; disabled shows only the disabled screen.
  UserStatus status;
  final _changes = StreamController<void>.broadcast();
  String? savedName;
  ThemePreference themeMode = ThemePreference.system;

  /// The picked time zone (SET-7); null is Automatic.
  String? timeZone;

  /// The phone number on the profile (#157); null is none.
  String? phone;

  /// The default color scheme (SET-2); null maps from [themeMode].
  TeamScheme? colorScheme;

  /// The icon's candy color (SET-8); null is the hashed one.
  AvatarColor? avatarColor;

  /// The profile photo's path; [removePhoto] clears it.
  String? photoPath;
  int photosUploaded = 0;
  int photosRemoved = 0;

  final Map<NotificationPref, bool> notificationPrefs = {};

  /// An added account that hasn't chosen how to sign in yet (AUTH-6).
  bool chooseSignIn = false;

  /// When "Sign out of all devices" last ran (AUTH-9).
  DateTime? sessionsRevokedAt;

  /// Shows a profile change made elsewhere (the server, another device).
  void changed() => _changes.add(null);

  /// Finishing setup fails with this, as a refused or offline save would.
  Exception? setupError;

  /// Finishing setup never answers, as a request stuck on its way would.
  bool setupHangs = false;

  /// No profile yet: the first-sign-in request hasn't reached the server.
  /// Finishing setup makes it (ensureUserProfile with the answers).
  bool profileMissing = false;

  UserProfile _profile(String uid) => UserProfile(
    uid: uid,
    displayName: savedName ?? 'Jordan Coach',
    status: status,
    chooseSignIn: chooseSignIn,
    sessionsRevokedAt: sessionsRevokedAt,
    adultConfirmedAt: needsSetup ? null : DateTime(2026),
    acceptedTermsAt: needsSetup ? null : DateTime(2026),
    themeMode: themeMode,
    colorScheme: colorScheme,
    avatarColor: avatarColor,
    photoPath: photoPath,
    timeZone: timeZone,
    phone: phone,
    notificationPrefs: {...notificationPrefs},
  );

  @override
  Future<void> setNotificationPref(
    String uid,
    NotificationPref pref, {
    required bool enabled,
  }) async {
    notificationPrefs[pref] = enabled;
    _changes.add(null);
  }

  @override
  Stream<UserProfile?> watchProfile(String uid) async* {
    yield profileMissing ? null : _profile(uid);
    await for (final _ in _changes.stream) {
      yield profileMissing ? null : _profile(uid);
    }
  }

  @override
  Future<void> updateDisplayName(String uid, String name) async {
    savedName = name;
    _changes.add(null);
  }

  /// How many times a color scheme was saved.
  int colorSchemeSaves = 0;

  @override
  Future<void> setColorScheme(String uid, TeamScheme scheme) async {
    colorSchemeSaves++;
    colorScheme = scheme;
    _changes.add(null);
  }

  @override
  Future<void> setAvatarColor(String uid, AvatarColor color) async {
    avatarColor = color;
    _changes.add(null);
  }

  @override
  Future<void> setTimeZone(String uid, String? zone) async {
    timeZone = zone;
    _changes.add(null);
  }

  @override
  Future<void> setPhone(String uid, String? phone) async {
    this.phone = phone == null || phone.trim().isEmpty ? null : phone.trim();
    _changes.add(null);
  }

  @override
  Future<void> uploadPhoto(String uid, Uint8List jpegBytes) async =>
      photosUploaded++;

  @override
  Future<void> removePhoto(String uid) async {
    photosRemoved++;
    photoPath = null;
    _changes.add(null);
  }

  @override
  Future<String?> photoUrl(String path) async => null;

  /// The server turns the session away with this (#206): a kill switch
  /// that stops new accounts, or this way of signing in.
  AppFailure? turnAway;

  @override
  Future<void> ensureProfile({
    String? displayName,
    bool finishSetup = false,
    bool signInChosen = false,
  }) async {
    if (turnAway case final failure?) throw failure;
    if (signInChosen) {
      chooseSignIn = false;
      _changes.add(null);
    }
    if (!finishSetup) return;
    if (setupHangs) await Completer<void>().future;
    if (setupError case final error?) throw error;
    savedName = displayName;
    needsSetup = false;
    profileMissing = false;
    _changes.add(null);
  }

  /// Each app open saved on the profile (#169), oldest first: whose, the
  /// install's key, and the app.
  final List<({String uid, String id, AppRelease app})> appOpens = [];

  /// Saving an app open fails with this, as an offline or refused write
  /// would.
  Exception? appOpenError;

  @override
  Future<void> recordAppOpen(
    String uid, {
    required String id,
    required AppRelease app,
  }) async {
    if (appOpenError case final error?) throw error;
    appOpens.add((uid: uid, id: id, app: app));
  }
}

/// Push on a pretend device. Permission starts granted with a token, so
/// the pre-prompt stays away unless a test sets [permission] to
/// notDetermined. [answer] is what the system prompt returns.
class FakePushRepository implements PushRepository {
  new({
    this.permission = PushPermission.authorized,
    this.answer = PushPermission.authorized,
    this.token = 'fcm-token-1',
    this.launchMessage,
    this.tokenAfterDelete,
    List<String>? log,
  }) : log = log ?? [];

  PushPermission permission;
  PushPermission answer;
  String? token;
  PushMessage? launchMessage;
  final List<String> log;

  /// A new token FCM reports right after the old one is deleted.
  String? tokenAfterDelete;

  int permissionRequests = 0;
  int tokensDeleted = 0;

  final foreground = StreamController<PushMessage>.broadcast();
  final opened = StreamController<PushMessage>.broadcast();
  final refreshes = StreamController<String>.broadcast();

  @override
  DevicePlatform get platform => DevicePlatform.android;

  @override
  Future<PushPermission> permissionStatus() async => permission;

  @override
  Future<PushPermission> requestPermission() async {
    permissionRequests++;
    return permission = answer;
  }

  @override
  Future<String?> currentToken() async =>
      permission == PushPermission.authorized ? token : null;

  @override
  Stream<String> tokenRefreshes() => refreshes.stream;

  @override
  Stream<PushMessage> foregroundMessages() => foreground.stream;

  @override
  Stream<PushMessage> openedMessages() => opened.stream;

  @override
  Future<PushMessage?> initialMessage() async => launchMessage;

  /// When true, deleting the token fails, as it does offline.
  bool deleteFails = false;

  @override
  Future<bool> deleteToken() async {
    log.add('push deleteToken');
    if (deleteFails) return false;
    tokensDeleted++;
    if (tokenAfterDelete case final next?) {
      token = next;
      refreshes.add(next);
    }
    return true;
  }
}

/// Device docs in memory, by install ID.
class FakeDeviceRepository implements DeviceRepository {
  new({List<String>? log}) : log = log ?? [];

  final List<String> log;
  final Map<String, ({String uid, String token, DevicePlatform platform})>
  docs = {};
  int writes = 0;

  @override
  Future<void> register(
    String installId, {
    required String uid,
    required String token,
    required DevicePlatform platform,
    required String appVersion,
  }) async {
    writes++;
    log.add('device register $installId');
    docs[installId] = (uid: uid, token: token, platform: platform);
  }

  @override
  Future<void> remove(String installId) async {
    log.add('device remove $installId');
    docs.remove(installId);
  }
}

/// The number on the app's icon (#228): an iPhone's unless [shown] is false.
class FakeIconNumber implements IconNumber {
  new({this.shown = true, this.count = 0});

  @override
  final bool shown;

  /// How many answers the server says are waiting.
  int count;

  /// Asking the server fails while this is set.
  bool fail = false;

  /// Holds the server's reply until it completes, when set.
  Completer<void>? hold;

  int starts = 0;
  int asked = 0;

  /// What's on the icon; null until something puts it there.
  int? number;

  @override
  Future<void> start() async => starts++;

  @override
  Future<int> waiting() async {
    asked++;
    await hold?.future;
    if (fail) throw const Offline();
    return count;
  }

  @override
  Future<void> show(int number) async => this.number = number;
}

/// The notification center on an in-memory list, newest first.
class FakeNotificationRepository implements NotificationRepository {
  new([List<NotificationItem>? items]) : items = items ?? [];

  final List<NotificationItem> items;
  final List<String> markedRead = [];
  int markAllCalls = 0;

  /// The team each "Mark all as read" was for; null for every team.
  final List<GroupId?> markAllGroups = [];
  int loadOlderCalls = 0;
  final _changes = StreamController<void>.broadcast();

  /// How long marking read takes, like a real network write.
  Duration writeDelay = Duration.zero;

  /// Loading older pages fails while this is set.
  bool failLoadOlder = false;

  /// What dealing with things cleared from the bell (#222), in order; a tap
  /// in the center is in [markedRead].
  final List<String> cleared = [];

  /// What was read to clear the bell, by the kind of thing.
  final List<String> unreadReads = [];

  /// Reading what's unread about one thing fails while this is set.
  bool failLoadUnread = false;

  /// A stale cached answer the live page sends before the server's, as
  /// Firestore does with persistence on.
  List<NotificationItem>? cachedFirst;

  /// Every item, or only [groupId]'s, as the queries filter.
  List<NotificationItem> _of(GroupId? groupId) => [
    for (final n in items)
      if (groupId == null || n.groupId == groupId) n,
  ];

  @override
  Stream<NotificationPage> watchNewest(
    UserId uid, {
    GroupId? groupId,
    int limit = Limits.notificationPageSize,
  }) async* {
    NotificationPage page() {
      final all = _of(groupId);
      return NotificationPage(
        items: all.take(limit).toList(),
        next: all.length > limit ? NotificationCursor(limit) : null,
      );
    }

    if (cachedFirst case final cached?) {
      yield NotificationPage(items: cached.take(limit).toList());
    }
    yield page();
    await for (final _ in _changes.stream) {
      yield page();
    }
  }

  @override
  Future<NotificationPage> loadOlder(
    UserId uid,
    NotificationCursor after, {
    GroupId? groupId,
    int limit = Limits.notificationPageSize,
  }) async {
    loadOlderCalls++;
    if (failLoadOlder) throw const Offline('test');
    final all = _of(groupId);
    final start = after.handle as int;
    final end = (start + limit).clamp(0, all.length);
    return NotificationPage(
      items: all.sublist(start, end),
      next: end < all.length ? NotificationCursor(end) : null,
    );
  }

  @override
  Future<int> countUnread(
    UserId uid, {
    GroupId? groupId,
    int cap = Limits.unreadCountCap,
  }) async => _of(groupId).where((n) => !n.read).take(cap).length;

  @override
  Future<void> markRead(String id) async {
    markedRead.add(id);
    if (writeDelay > Duration.zero) await Future<void>.delayed(writeDelay);
    final i = items.indexWhere((n) => n.id == id);
    if (i < 0) return;
    items[i] = items[i].copyWith(read: true);
    _changes.add(null);
  }

  @override
  Future<List<NotificationItem>> loadUnread(
    UserId uid, {
    required String targetType,
    String? targetId,
    GroupId? groupId,
  }) async {
    unreadReads.add(targetType);
    if (failLoadUnread) throw const Offline('test');
    return [
      for (final n in _of(groupId))
        if (!n.read &&
            n.targetType == targetType &&
            (targetId == null || n.targetId == targetId))
          n,
    ];
  }

  @override
  Future<void> markManyRead(Iterable<String> ids) async {
    for (final id in ids) {
      cleared.add(id);
      final i = items.indexWhere((n) => n.id == id);
      if (i >= 0) items[i] = items[i].copyWith(read: true);
    }
    _changes.add(null);
  }

  @override
  Future<void> markAllRead(UserId uid, {GroupId? groupId}) async {
    markAllCalls++;
    markAllGroups.add(groupId);
    for (var i = 0; i < items.length; i++) {
      if (groupId == null || items[i].groupId == groupId) {
        items[i] = items[i].copyWith(read: true);
      }
    }
    _changes.add(null);
  }
}

/// A browser that may need Add to Home Screen for push (NOTIF-9).
class FakeBrowserInfo implements BrowserInfo {
  const new({
    this.pushNeedsHomeScreen = false,
    this.isWeb = false,
    this.onPhone = false,
    this.onReload,
  });

  @override
  final bool pushNeedsHomeScreen;

  @override
  final bool isWeb;

  @override
  final bool onPhone;

  /// Called for each [reload], so a test can count them (#186).
  final void Function()? onReload;

  @override
  void reload() => onReload?.call();
}

class FakeInviteRepository implements InviteRepository {
  int resets = 0;
  String code = 'K7XPM2QR';

  TeamInvite _invite() => TeamInvite(
    code: code,
    display: '${code.substring(0, 4)}-${code.substring(4)}',
    url: Uri.parse('https://battleplan-dev-ecce4.web.app/join/$code'),
    useCount: 0,
  );

  /// The link's options, as the last update or reset set them.
  InviteExpiry expiry = InviteExpiry.never;
  int? maxUses;

  /// True after revokeTeamInvite, until resetTeamInvite (§3).
  bool linkOff = false;

  @override
  Future<TeamInvite> teamInvite(GroupId groupId) async {
    if (linkOff) throw const InviteUnusable('link-off');
    return _invite().copyWith(maxUses: maxUses);
  }

  @override
  Future<TeamInvite> updateTeamInvite(
    GroupId groupId, {
    InviteExpiry expiry = InviteExpiry.never,
    int? maxUses,
  }) async {
    if (linkOff) throw const InviteUnusable('link-off');
    this.expiry = expiry;
    this.maxUses = maxUses;
    return _invite().copyWith(maxUses: maxUses);
  }

  @override
  Future<void> revokeTeamInvite(GroupId groupId) async => linkOff = true;

  /// What [preview] returns for K7XPM2QR.
  InvitePreview previewed = const InvitePreview(
    groupId: 'a',
    name: 'Thunder',
    sport: Sport.softball,
    memberCount: 12,
    invitedBy: 'Alex Kim',
  );

  final List<String> redeemed = [];

  /// What [redeem] says about already being on the team.
  bool joinedAlready = false;

  @override
  Future<InvitePreview> preview(String code) async {
    if (code != 'K7XPM2QR') throw const InviteUnusable('unknown');
    return previewed;
  }

  @override
  Future<JoinResult> redeem(String code) async {
    redeemed.add(code);
    return JoinResult(groupId: 'a', alreadyMember: joinedAlready);
  }

  @override
  Future<TeamInvite> resetTeamInvite(
    GroupId groupId, {
    InviteExpiry expiry = InviteExpiry.never,
    int? maxUses,
  }) async {
    resets++;
    linkOff = false;
    this.expiry = expiry;
    this.maxUses = maxUses;
    code = 'NEWC0DE2'.replaceAll('0', 'Q');
    return _invite();
  }

  final List<EmailInvite> sent = [];

  /// How many more invites today's email limit has room for (#47); null
  /// is no limit.
  int? emailRoom;

  /// Addresses BattlePlan never emails (#215).
  final Set<String> emailBlocks = {};

  @override
  Future<EmailInvitesSent> sendEmailInvites(
    GroupId groupId,
    List<String> all, {
    String? note,
  }) async {
    // Addresses BattlePlan never emails (#215) aren't invited or counted.
    final blocked = all.where(emailBlocks.contains).toList();
    final rest = all.where((e) => !emailBlocks.contains(e)).toList();
    final room = emailRoom ?? rest.length;
    final emails = rest.take(room).toList();
    if (emailRoom != null) emailRoom = emailRoom! - emails.length;
    for (final (i, e) in emails.indexed) {
      sent.insert(
        0,
        EmailInvite(
          code: 'EMAIL00$i',
          email: e,
          status: EmailInviteStatus.pending,
        ),
      );
    }
    return (
      sent: emails.length,
      notSent: rest.skip(room).toList(),
      blocked: blocked,
    );
  }

  @override
  Future<List<EmailInvite>> emailInvites(GroupId groupId) async => [...sent];

  final List<String> resent = [];

  /// Thrown by resends, as when today's email limit is reached (#47).
  AppFailure? resendFails;

  @override
  Future<void> resendEmailInvite(String code) async {
    if (resendFails case final failure?) throw failure;
    resent.add(code);
  }

  @override
  Future<void> revokeInvite(String code) async {
    final i = sent.indexWhere((x) => x.code == code);
    if (i >= 0) sent[i] = sent[i].copyWith(status: EmailInviteStatus.revoked);
  }
}

class FakePlayerRepository implements PlayerRepository {
  new([List<Player>? players]) : players = players ?? [];

  /// Every player, active and pending; the watches split them.
  final List<Player> players;
  final List<List<NewPlayer>> added = [];

  @override
  Stream<List<Player>> watchPlayers(GroupId groupId) =>
      playersStream ??
      Stream.value(
        players.where((p) => p.groupId == groupId && !p.isPending).toList(),
      );

  /// Set to answer the roster's players from this instead, to hold them
  /// loading or make them fail.
  Stream<List<Player>>? playersStream;

  @override
  Stream<List<Player>> watchPendingPlayers(GroupId groupId) => Stream.value(
    players.where((p) => p.groupId == groupId && p.isPending).toList(),
  );

  @override
  Stream<List<Player>> watchMyPendingPlayers(GroupId groupId, UserId uid) =>
      Stream.value(
        players
            .where(
              (p) =>
                  p.groupId == groupId &&
                  p.isPending &&
                  p.proposedBy == uid.value,
            )
            .toList(),
      );

  @override
  Stream<List<GuardianLink>> watchGuardianLinks(GroupId groupId) =>
      linksStream ??
      Stream.value(links.where((l) => l.groupId == groupId).toList());

  /// Set to answer link reads from this instead, to hold them loading or
  /// make them fail.
  Stream<List<GuardianLink>>? linksStream;

  final List<GuardianLink> links = [];

  @override
  Future<int> addPlayers(GroupId groupId, List<NewPlayer> players) async {
    added.add(players);
    await adding?.future;
    return players.length;
  }

  /// Set to hold [addPlayers] until it completes, as the server takes a
  /// while over a long list.
  Completer<void>? adding;

  @override
  Future<void> updatePlayer(
    PlayerId id, {
    required String name,
    String? jerseyNumber,
    String? walkUpSong,
  }) async {
    if (updateFailure case final failure?) throw failure;
    calls.add('update ${id.value} $name');
    walkUpSongs[id.value] = walkUpSong;
    jerseyNumbers[id.value] = jerseyNumber;
  }

  /// Set to refuse the next edits, as the server would.
  AppFailure? updateFailure;

  /// The number each player was last saved with.
  final Map<String, String?> jerseyNumbers = {};

  /// The walk-up song each player was last saved with (PLAYER-2).
  final Map<String, String?> walkUpSongs = {};

  @override
  Future<void> removePlayer(GroupId groupId, PlayerId id) async {}

  final List<GuardianRequest> requests = [];
  final List<String> calls = [];

  @override
  Stream<List<GuardianRequest>> watchPendingRequests(GroupId groupId) =>
      Stream.value(
        requests
            .where(
              (r) =>
                  r.groupId == groupId &&
                  r.status == GuardianRequestStatus.pending,
            )
            .toList(),
      );

  @override
  Stream<List<GuardianRequest>> watchMyRequests(
    GroupId groupId,
    UserId uid,
  ) async* {
    List<GuardianRequest> mine() =>
        requests.where((r) => r.groupId == groupId && r.uid == uid).toList();
    yield mine();
    await for (final _ in _claimed.stream) {
      yield mine();
    }
  }

  /// What [claimPlayer] answers: linked at once, as for an admin.
  ClaimOutcome claimOutcome = ClaimOutcome.requested;

  /// Set to the signed-in person's uid to keep their claims: [claimPlayer]
  /// then adds a pending one, and [watchMyRequests] tells it, as the server
  /// does. Unset, a claim is only recorded in [calls].
  String? claimsAs;
  final _claimed = StreamController<void>.broadcast();

  /// Claims wait for this before the server answers, while it's set.
  Completer<void>? claimGate;

  /// Refuses a claim of this player, as the server would (#227).
  ({String player, AppFailure failure})? claimRefused;

  @override
  Future<ClaimOutcome> claimPlayer(
    GroupId groupId,
    PlayerId playerId,
    PlayerRelation relation, {
    GuardianTitle title = GuardianTitle.guardian,
  }) async {
    // A parent's claim says so (#95); a guardian's reads as it always did.
    calls.add(
      'claim ${playerId.value} ${relation.value}'
      '${title == GuardianTitle.parent ? ' as parent' : ''}',
    );
    await claimGate?.future;
    if (claimRefused case (:final player, :final failure)
        when player == playerId.value) {
      throw failure;
    }
    if (claimsAs case final uid? when claimOutcome == ClaimOutcome.requested) {
      requests.add(
        GuardianRequest(
          playerId: playerId,
          groupId: groupId,
          uid: UserId(uid),
          status: GuardianRequestStatus.pending,
          relation: relation,
          title: title,
        ),
      );
      _claimed.add(null);
    }
    return claimOutcome;
  }

  @override
  Future<void> resolvePlayerClaim(
    GroupId groupId,
    PlayerId playerId,
    UserId uid, {
    required bool approve,
  }) async => calls.add(
    '${approve ? 'approve' : 'decline'} ${playerId.value} ${uid.value}',
  );

  /// What [proposePlayer] answers.
  PlayerStatus proposedStatus = PlayerStatus.pending;

  @override
  Future<PlayerStatus> proposePlayer(
    GroupId groupId, {
    required String name,
    required PlayerRelation relation,
    GuardianTitle title = GuardianTitle.guardian,
    String? jerseyNumber,
    String? dateOfBirth,
  }) async {
    calls.add(
      'propose $name #${jerseyNumber ?? ''} '
      '${relation.value}${dateOfBirth == null ? '' : ' born $dateOfBirth'}'
      '${title == GuardianTitle.parent ? ' as parent' : ''}',
    );
    return proposedStatus;
  }

  /// Whether an approved player's proposer gets linked (PLAYER-4).
  bool proposerLinked = true;

  @override
  Future<bool> resolvePendingPlayer(
    GroupId groupId,
    PlayerId playerId, {
    required bool approve,
  }) async {
    calls.add(
      '${approve ? 'approvePlayer' : 'declinePlayer'} ${playerId.value}',
    );
    return approve && proposerLinked;
  }

  @override
  Future<GuardianInvite> inviteGuardian(
    GroupId groupId,
    PlayerId playerId, {
    required String email,
    String? name,
  }) async {
    calls.add('inviteGuardian ${playerId.value} $email');
    return guardianInvite;
  }

  /// How the next inviteGuardian goes.
  GuardianInvite guardianInvite = GuardianInvite.invited;

  @override
  Future<void> addTeamMemberAsGuardian(
    GroupId groupId,
    PlayerId playerId,
    UserId uid,
  ) async {
    calls.add('addTeamMemberAsGuardian ${playerId.value} ${uid.value}');
  }

  @override
  Future<void> removeGuardian(
    GroupId groupId,
    PlayerId playerId,
    UserId uid,
  ) async => calls.add('removeGuardian ${playerId.value} ${uid.value}');

  /// Set to refuse the next title change (#95), as the server would.
  AppFailure? titleFailure;

  @override
  Future<void> setGuardianTitle(
    GroupId groupId,
    PlayerId playerId,
    GuardianTitle title,
  ) async {
    if (titleFailure case final failure?) throw failure;
    calls.add('title ${playerId.value} ${title.value}');
  }

  /// Players' details by player ID (PLAYER-12). Saves and deletes change
  /// them, and the watches update, as Firestore's would.
  final Map<PlayerId, PlayerDetails> details = {};

  /// The details asked for, `player <id>` and `team <id>`, so a test can
  /// check that nobody else's app asks (PLAYER-12).
  final List<String> detailsReads = [];

  final _detailsChanges = StreamController<void>.broadcast();

  @override
  Stream<PlayerDetails?> watchPlayerDetails(PlayerId playerId) async* {
    detailsReads.add('player ${playerId.value}');
    yield details[playerId];
    await for (final _ in _detailsChanges.stream) {
      yield details[playerId];
    }
  }

  @override
  Stream<List<PlayerDetails>> watchTeamPlayerDetails(GroupId groupId) async* {
    detailsReads.add('team ${groupId.value}');
    List<PlayerDetails> team() => [
      for (final d in details.values)
        if (d.groupId == groupId) d,
    ];
    yield team();
    await for (final _ in _detailsChanges.stream) {
      yield team();
    }
  }

  /// Saves as the Firestore repository does: cleaned, logged in [calls]
  /// as `saveDetails <id>`.
  @override
  Future<void> savePlayerDetails(
    PlayerDetails details, {
    required UserId by,
  }) async {
    final d = details.cleaned;
    this.details[d.playerId] = d.copyWith(
      updatedBy: by.value,
      updatedAt: DateTime.now(),
    );
    calls.add('saveDetails ${d.playerId.value}');
    _detailsChanges.add(null);
  }

  @override
  Future<void> deletePlayerDetails(PlayerId playerId) async {
    details.remove(playerId);
    calls.add('deleteDetails ${playerId.value}');
    _detailsChanges.add(null);
  }
}

/// Chat on an in-memory list. [sent] records what was sent; each send also
/// appears in the chat, as Firestore's local write would.
class FakeMessageRepository implements MessageRepository {
  new([List<Message>? messages]) : messages = messages ?? [];

  /// Thrown by the next watchNewest.
  Error? watchError;

  /// Newest first.
  final List<Message> messages;
  final List<String> sent = [];
  final _changes = StreamController<void>.broadcast();

  /// Pages as if offline, from the cache (CHAT-4); [refresh] to apply.
  bool offline = false;

  /// Sends the live page again, as a change on the server would.
  void refresh() => _changes.add(null);

  /// Every older page read, by its cursor.
  final List<Object> olderReads = [];

  @override
  Stream<MessagePage> watchNewest(GroupId groupId, {int limit = 50}) async* {
    // Set to make the next live page fail, as a message that can't be read once did.
    if (watchError case final error?) {
      watchError = null;
      throw error;
    }
    MessagePage page() {
      final all = messages.where((m) => m.groupId == groupId).toList();
      return MessagePage(
        messages: all.take(limit).toList(),
        next: all.length > limit ? PageCursor(limit) : null,
        fromCache: offline,
      );
    }

    yield page();
    await for (final _ in _changes.stream) {
      yield page();
    }
  }

  @override
  Future<MessagePage> loadOlder(
    GroupId groupId,
    PageCursor before, {
    int limit = 50,
  }) async {
    olderReads.add(before.handle);
    final all = messages.where((m) => m.groupId == groupId).toList();
    final start = before.handle as int;
    final end = (start + limit).clamp(0, all.length);
    return MessagePage(
      messages: all.sublist(start, end),
      next: end < all.length ? PageCursor(end) : null,
    );
  }

  @override
  Future<MessagePage> photoMessages(
    GroupId groupId, {
    PageCursor? before,
    int limit = 30,
  }) async {
    final all = [
      for (final m in messages)
        if (m.groupId == groupId && m.type == MessageType.image) m,
    ];
    final start = (before?.handle as int?) ?? 0;
    final end = (start + limit).clamp(0, all.length);
    return MessagePage(
      messages: all.sublist(start, end),
      next: end < all.length ? PageCursor(end) : null,
    );
  }

  /// Every search, by its words (CHAT-20), in the order asked.
  final List<List<String>> searches = [];

  /// When set, searches fail with this, as offline with nothing cached.
  AppFailure? failSearch;

  @override
  Future<MessagePage> searchMessages(
    GroupId groupId,
    List<String> terms, {
    PageCursor? after,
    int limit = Limits.searchPageSize,
  }) async {
    searches.add(terms);
    if (failSearch case final error?) throw error;
    final all = [
      for (final m in messages)
        if (m.groupId == groupId &&
            m.deletedAt == null &&
            hasSearchWords(m.text, terms))
          m,
    ];
    final start = (after?.handle as int?) ?? 0;
    final end = (start + limit).clamp(0, all.length);
    return MessagePage(
      messages: all.sublist(start, end),
      next: end < all.length ? PageCursor(end) : null,
      fromCache: offline,
    );
  }

  final List<int> photoBatches = [];

  /// Where posted polls go; pumpApp links it to the fake poll repository.
  FakePollRepository polls = FakePollRepository();

  /// Set to make posting a poll fail, as a refusal would.
  bool failPolls = false;

  @override
  Future<void> sendPoll(
    GroupId groupId,
    UserId uid,
    NewPoll poll, {
    String? id,
  }) async {
    if (failPolls) throw const PermissionDenied('poll');
    final p = poll.tidy;
    id ??= 'poll${polls.polls.length}';
    polls.put(
      Poll(
        id: PollId(id),
        groupId: groupId,
        createdBy: uid.value,
        question: p.question,
        options: [
          for (final (i, text) in p.options.indexed)
            PollOption(id: '$i', text: text),
        ],
        allowMultiple: p.allowMultiple,
        anonymous: p.anonymous,
        perPlayer: p.perPlayer,
        ranked: p.ranked,
        closesAt: p.closesAt,
      ),
    );
    messages.insert(
      0,
      Message(
        id: id,
        groupId: groupId,
        authorId: uid.value,
        authorName: uid.value,
        type: MessageType.poll,
        text: p.question,
        pollId: id,
        createdAt: DateTime.now(),
      ),
    );
    _changes.add(null);
  }

  /// How many uploads fail, as if offline, before they work again.
  int failUploads = 0;

  @override
  Future<UploadedPhotos> uploadPhotos(
    GroupId groupId,
    List<NewPhoto> photos, {
    void Function(double progress)? onProgress,
  }) async {
    if (failUploads > 0) {
      failUploads--;
      throw const Offline('upload');
    }
    onProgress?.call(1);
    final id = 'photos${photoBatches.length}';
    return (
      messageId: id,
      attachments: [
        for (var i = 0; i < photos.length; i++)
          Attachment(path: 'groups/${groupId.value}/messages/$id/$i.jpg'),
      ],
    );
  }

  int _photoMessages = 0;

  @override
  String newPhotoMessageId() => 'tray${_photoMessages++}';

  /// Each photo uploaded ahead of its message (#26): its path.
  final List<String> preUploads = [];

  /// Set to hold the next photo uploads until [releaseUploads].
  Completer<void>? holdUploads;

  void releaseUploads() => holdUploads?.complete();

  @override
  Future<Attachment> uploadPhoto(
    GroupId groupId,
    String messageId,
    String name,
    NewPhoto photo, {
    void Function(double progress)? onProgress,
  }) async {
    onProgress?.call(0.2);
    if (holdUploads case final hold?) await hold.future;
    if (failUploads > 0) {
      failUploads--;
      throw const Offline('upload');
    }
    final path = 'groups/${groupId.value}/messages/$messageId/$name.jpg';
    preUploads.add(path);
    onProgress?.call(1);
    return Attachment(path: path, size: photo.bytes.length);
  }

  @override
  Future<void> sendPhotos(
    GroupId groupId,
    UserId uid,
    UploadedPhotos photos, {
    String caption = '',
    String? replyToId,
    String? playId,
  }) async {
    photoBatches.add(photos.attachments.length);
    messages.insert(
      0,
      Message(
        id: photos.messageId,
        groupId: groupId,
        authorId: uid.value,
        authorName: uid.value,
        type: MessageType.image,
        text: caption,
        attachments: photos.attachments,
        playId: playId,
        createdAt: DateTime.now(),
      ),
    );
    _changes.add(null);
  }

  @override
  Future<int> countUnread(
    GroupId groupId,
    DateTime since, {
    int cap = 100,
    Set<String> skipAuthors = const {},
    bool skipHidden = false,
  }) async => messages
      .where(
        (m) =>
            m.groupId == groupId &&
            (m.createdAt?.isAfter(since) ?? false) &&
            !m.isSystem &&
            !skipAuthors.contains(m.authorId) &&
            !(skipHidden && m.hidden),
      )
      .take(cap)
      .length;

  /// Every newer page read, by its `after` time or cursor (CHAT-1).
  final List<Object?> newerReads = [];

  /// While set, newer pages wait for it, as a slow connection would.
  Completer<void>? holdNewer;

  @override
  Future<MessagePage> loadNewer(
    GroupId groupId, {
    DateTime? after,
    PageCursor? cursor,
    int limit = 50,
  }) async {
    newerReads.add(cursor?.handle ?? after);
    if (holdNewer case final hold?) await hold.future;
    final all = messages.where((m) => m.groupId == groupId).toList();
    // Indexes into the newest-first list: [start, end) are the page.
    final end = cursor != null
        ? cursor.handle as int
        : switch (all.indexWhere(
            (m) => !(m.createdAt?.isAfter(after!) ?? true),
          )) {
            -1 => all.length,
            final i => i,
          };
    final start = (end - limit).clamp(0, end);
    return MessagePage(
      messages: all.sublist(start, end),
      next: start > 0 ? PageCursor(start) : null,
      older: end < all.length ? PageCursor(end) : null,
    );
  }

  final List<String> deleted = [];

  @override
  Future<void> deleteMessage(String messageId) async {
    deleted.add(messageId);
    final i = messages.indexWhere((m) => m.id == messageId);
    if (i < 0) return;
    messages[i] = messages[i].copyWith(
      text: '',
      attachments: const [],
      reactions: const {},
      deletedAt: DateTime.now(),
      deletedReason: 'author',
    );
    _changes.add(null);
  }

  final List<String> edits = [];

  @override
  Future<void> editText(String messageId, String text) async {
    edits.add('$messageId $text');
    final i = messages.indexWhere((m) => m.id == messageId);
    if (i < 0) return;
    messages[i] = messages[i].copyWith(text: text, editedAt: DateTime.now());
    _changes.add(null);
  }

  @override
  Future<void> setReaction(
    String messageId,
    UserId uid,
    Reaction? reaction,
  ) async {
    final i = messages.indexWhere((m) => m.id == messageId);
    if (i < 0) return;
    final reactions = {...messages[i].reactions}..remove(uid.value);
    if (reaction != null) reactions[uid.value] = reaction;
    messages[i] = messages[i].copyWith(reactions: reactions);
    _changes.add(null);
  }

  @override
  Future<String?> attachmentUrl(String path) async => null;

  /// What every message photo downloads as; null fails like a missing file.
  Uint8List? photoBytes;

  @override
  Future<Uint8List?> attachmentBytes(String path) async => photoBytes;

  int _ids = 0;

  @override
  String newMessageId() => 'new${_ids++}';

  /// When set, sends fail with this, as a server refusal would.
  AppFailure? failSends;

  /// While set, texts wait for it before they reach the chat, as a write
  /// made with no connection does.
  Completer<void>? holdSends;

  /// What each sent text named with @, and whether it was an
  /// announcement (CHAT-14, CHAT-15), in the order sent.
  final List<({List<String> mentions, bool everyone, bool announcement})>
  sentDetails = [];

  @override
  Future<void> sendText(
    GroupId groupId,
    UserId uid,
    String text, {
    String? id,
    String? replyToId,
    List<String> mentions = const [],
    Map<String, String> mentionNames = const {},
    bool mentionsEveryone = false,
    bool announcement = false,
  }) async {
    if (failSends case final error?) throw error;
    if (holdSends case final hold?) await hold.future;
    sent.add(text);
    sentDetails.add((
      mentions: mentions,
      everyone: mentionsEveryone,
      announcement: announcement,
    ));
    messages.insert(
      0,
      Message(
        id: id ?? 'sent${sent.length}',
        groupId: groupId,
        authorId: uid.value,
        authorName: uid.value,
        type: MessageType.text,
        text: text,
        replyToId: replyToId,
        replyPreview: replyToId == null ? null : _previewOf(replyToId),
        mentions: mentions,
        mentionNames: mentionNames,
        mentionsEveryone: mentionsEveryone,
        announcement: announcement,
        createdAt: DateTime.now(),
      ),
    );
    _changes.add(null);
  }

  @override
  Stream<Message?> watchMessage(GroupId groupId, String messageId) async* {
    Message? find() => messages
        .where((m) => m.id == messageId && m.groupId == groupId)
        .firstOrNull;
    yield find();
    await for (final _ in _changes.stream) {
      yield find();
    }
  }

  /// Every pin and unpin asked for, as "id pinned" or "id unpinned".
  final List<String> pins = [];

  /// Where pins land, as the server's would: the group's pinned IDs.
  FakeGroupRepository? groups;

  /// When set, pinning fails with this, as a full bar would.
  AppFailure? failPins;

  @override
  Future<void> setPinned(String messageId, {required bool pinned}) async {
    if (failPins case final error?) throw error;
    pins.add('$messageId ${pinned ? 'pinned' : 'unpinned'}');
    final m = messages.where((m) => m.id == messageId).firstOrNull;
    if (m != null) groups?.setPinned(m.groupId, messageId, pinned: pinned);
  }

  /// Every reminder to who hasn't seen a message asked for (#50), by its
  /// message's ID.
  final List<String> reminders = [];

  /// How many people a reminder says it went to.
  int reminded = 1;

  /// When set, reminding fails with this, as a second ask would.
  AppFailure? failReminders;

  @override
  Future<int> remindUnseen(String messageId) async {
    if (failReminders case final error?) throw error;
    reminders.add(messageId);
    final i = messages.indexWhere((m) => m.id == messageId);
    // The server stamps the message, which the live page then shows.
    if (i >= 0 && reminded > 0) {
      messages[i] = messages[i].copyWith(seenReminderAt: DateTime.now());
      _changes.add(null);
    }
    return reminded;
  }

  /// Every hide and show asked for, as "id hidden" or "id shown" (#190).
  final List<String> hides = [];

  /// When set, hiding fails with this.
  AppFailure? failHides;

  @override
  Future<void> setHidden(String messageId, {required bool hidden}) async {
    if (failHides case final error?) throw error;
    hides.add('$messageId ${hidden ? 'hidden' : 'shown'}');
    final i = messages.indexWhere((m) => m.id == messageId);
    if (i < 0) return;
    messages[i] = messages[i].copyWith(hidden: hidden);
    // Replies' quotes follow, as the server's would.
    for (final (j, r) in messages.indexed) {
      if (r.replyToId == messageId && r.replyPreview != null) {
        messages[j] = r.copyWith(
          replyPreview: r.replyPreview!.copyWith(hidden: hidden),
        );
      }
    }
    _changes.add(null);
  }

  /// What the server's trigger would write.
  ReplyPreview _previewOf(String id) {
    final o = messages.where((m) => m.id == id).firstOrNull;
    return o == null || o.deletedAt != null
        ? const ReplyPreview(authorName: '', text: '', deleted: true)
        : ReplyPreview(
            authorName: o.authorName,
            text: o.text.split('\n').first,
            type: o.type,
            hidden: o.hidden,
          );
  }
}

/// A valid 1×1 PNG, for photos the app decodes.
final tinyPng = Uint8List.fromList(const [
  137,
  80,
  78,
  71,
  13,
  10,
  26,
  10,
  0,
  0,
  0,
  13,
  73,
  72,
  68,
  82,
  0,
  0,
  0, //
  1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137, 0, 0, 0, 13, 73, 68, 65,
  84, 120, 156, 99, 248, 15, 4, 0, 9, 251, 3, 253, 227, 85, 242, 156, 0,
  0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130,
]);

/// Returns [photos] when asked for chat photos.
class FakePhotoPicker implements PhotoPicker {
  new([this.photos = const []]);

  final List<PickedPhoto> photos;

  /// How many times a picker opened, to check full storage stops it.
  int opened = 0;

  /// Runs while the picker is open, e.g. to fill storage before the pick
  /// returns.
  void Function()? whilePicking;

  /// What a profile photo or logo pick returns; none by default.
  Uint8List? profilePhoto;

  @override
  Future<Uint8List?> pickProfilePhoto() async {
    opened++;
    return profilePhoto;
  }

  @override
  Future<List<PickedPhoto>> pickChatPhotos({int limit = 10}) async {
    opened++;
    whilePicking?.call();
    await Future<void>.delayed(Duration.zero);
    return photos.take(limit).toList();
  }

  /// What the camera takes; with one, the camera is offered.
  PickedPhoto? cameraPhoto;

  @override
  Future<PickedPhoto?> takeChatPhoto() async => cameraPhoto;

  @override
  bool get canUseCamera => cameraPhoto != null;
}

/// Blocks and reports in memory.
class FakeSafetyRepository implements SafetyRepository {
  final List<BlockedPerson> blocks = [];
  final List<String> reports = [];
  final List<String> resolved = [];
  final List<Report> open = [];
  final _changes = StreamController<void>.broadcast();

  @override
  Stream<List<BlockedPerson>> watchBlocked(UserId uid) async* {
    yield [...blocks];
    await for (final _ in _changes.stream) {
      yield [...blocks];
    }
  }

  @override
  Future<void> block(UserId uid, UserId blocked, {required String name}) async {
    blocks.add(BlockedPerson(uid: blocked, name: name));
    _changes.add(null);
  }

  @override
  Future<void> unblock(UserId uid, UserId blocked) async {
    blocks.removeWhere((b) => b.uid == blocked);
    _changes.add(null);
  }

  @override
  Future<void> report(
    GroupId groupId, {
    required ReportTargetType targetType,
    required String targetId,
    required ReportReason reason,
    String? details,
  }) async => reports.add('${targetType.name} $targetId ${reason.value}');

  @override
  Stream<List<Report>> watchOpenReports(GroupId groupId) async* {
    yield open.where((r) => r.groupId == groupId).toList();
    await for (final _ in _changes.stream) {
      yield open.where((r) => r.groupId == groupId).toList();
    }
  }

  @override
  Future<void> resolveReport(
    String reportId, {
    required bool actioned,
    ReportResolution resolution = ReportResolution.none,
  }) async {
    resolved.add('$reportId ${resolution.name}');
    open.removeWhere((r) => r.id == reportId);
    _changes.add(null);
  }
}

/// A team's stored files in memory. [lists] counts reads, so tests can see
/// the list refresh; [deleted] records deleted paths.
class FakeMediaRepository implements MediaRepository {
  new([List<MediaItem>? items]) : items = items ?? [];

  final List<MediaItem> items;
  final List<String> deleted = [];
  int lists = 0;
  int storageQuotaBytes = 500 * bytesPerMb;
  bool truncated = false;

  /// Ledger receipts the server leaves out for someone who doesn't see the
  /// ledger (LEDGER-4): how many, and their bytes.
  ({int count, int bytes}) hiddenReceipts = (count: 0, bytes: 0);

  @override
  Future<TeamMedia> list(GroupId groupId) async {
    lists++;
    final sorted = [...items]..sort((a, b) => b.size.compareTo(a.size));
    return TeamMedia(
      items: sorted,
      storageBytes: items.fold(0, (n, i) => n + i.size) + hiddenReceipts.bytes,
      storageQuotaBytes: storageQuotaBytes,
      truncated: truncated,
      hiddenReceipts: hiddenReceipts.count,
      hiddenReceiptBytes: hiddenReceipts.bytes,
    );
  }

  @override
  Future<void> delete(GroupId groupId, String path) async {
    deleted.add(path);
    items.removeWhere((i) => i.path == path);
  }
}

/// Polls and votes in memory. Votes recount the poll at once, as the
/// server's trigger does a moment later.
class FakePollRepository implements PollRepository {
  final Map<String, Poll> polls = {};

  /// Votes by poll ID, then uid, in the order kept: the poll's, or on a
  /// ranked poll (#178) the voter's ranking, 1st place first.
  final Map<String, Map<String, List<String>>> votes = {};
  final List<String> closed = [];
  final _changes = StreamController<void>.broadcast();

  /// Makes votes fail as the rules refuse them once the server closed the
  /// poll, while this device still shows it open.
  bool refuseVotes = false;

  /// Makes closing fail, as offline would.
  bool failClose = false;

  /// Adds or replaces a poll, and tells anyone watching.
  void put(Poll poll) {
    polls[poll.id.value] = poll;
    _changes.add(null);
  }

  Stream<T> _live<T>(T Function() read) async* {
    yield read();
    await for (final _ in _changes.stream) {
      yield read();
    }
  }

  @override
  Stream<Poll?> watchPoll(PollId pollId) => _live(() => polls[pollId.value]);

  @override
  Stream<List<String>> watchMyVote(PollId pollId, UserId uid) =>
      _live(() => votes[pollId.value]?[uid.value] ?? const []);

  @override
  Future<void> setVote(
    Poll poll,
    UserId uid,
    Iterable<String> optionIds,
  ) async {
    final current = polls[poll.id.value]!;
    if (refuseVotes || current.isClosedAt(DateTime.now())) {
      throw const PermissionDenied('closed');
    }
    final byUid = votes.putIfAbsent(poll.id.value, () => {});
    if (optionIds.isEmpty) {
      byUid.remove(uid.value);
    } else {
      byUid[uid.value] = current.ranked
          ? [...optionIds]
          : [
              for (final o in current.options)
                if (optionIds.contains(o.id)) o.id,
            ];
    }
    put(_counted(current, byUid.values));
  }

  /// [poll] with its counts from [votes], as the server's recount does: on
  /// a ranked poll (#178), first places, and points for each place.
  static Poll _counted(Poll poll, Iterable<List<String>> votes) {
    final n = poll.options.length;
    return poll.copyWith(
      voteCounts: {
        for (final o in poll.options)
          o.id: poll.ranked
              ? votes.where((v) => v.firstOrNull == o.id).length
              : votes.where((v) => v.contains(o.id)).length,
      },
      voterCount: votes.where((v) => v.isNotEmpty).length,
      points: poll.ranked
          ? {
              for (final o in poll.options)
                o.id: votes.fold(
                  0,
                  (sum, v) => v.contains(o.id)
                      ? sum + placePoints(v.indexOf(o.id) + 1, n)
                      : sum,
                ),
            }
          : const {},
    );
  }

  @override
  Future<List<PollVote>> loadVotes(PollId pollId) async => [
    for (final e in (votes[pollId.value] ?? const {}).entries)
      PollVote(uid: e.key, optionIds: e.value.toSet(), ranking: e.value),
  ];

  @override
  Future<void> closePoll(PollId pollId) async {
    if (failClose) throw const Offline('close');
    closed.add(pollId.value);
    put(polls[pollId.value]!.copyWith(closedAt: DateTime.now()));
  }

  /// One-vote-per-player votes (#96), by poll ID, then player.
  final Map<String, Map<PlayerId, PlayerPollVote>> playerVotes = {};

  /// Who [setPlayerVotes] votes as: the signed-in person, as the server
  /// takes it from the call.
  String playerVoter = 'coach';

  /// What [setPlayerVotes] was sent: `pollId player=0,1` per player, in
  /// order on a ranked poll (#178).
  final List<String> playerVoteCalls = [];

  /// Set to fail the next player votes, as offline would.
  AppFailure? playerVoteFailure;

  /// Set to hold [setPlayerVotes] until it completes, to see the card
  /// before the server answers.
  Completer<void>? holdPlayerVotes;

  @override
  Stream<Map<PlayerId, PlayerPollVote>> watchPlayerVotes(
    PollId pollId,
    List<PlayerId> playerIds,
  ) => _live(
    () => {for (final id in playerIds) id: ?playerVotes[pollId.value]?[id]},
  );

  @override
  Future<List<PlayerPollVote>> loadPlayerVotes(PollId pollId) async => [
    ...?playerVotes[pollId.value]?.values,
  ];

  @override
  Future<int> setPlayerVotes(
    Poll poll,
    Map<PlayerId, Iterable<String>> votes,
  ) async {
    String sent(Iterable<String> ids) =>
        (poll.ranked ? ids.toList() : (ids.toList()..sort())).join(',');
    playerVoteCalls.add(
      '${poll.id.value} '
      '${[for (final e in votes.entries) '${e.key.value}=${sent(e.value)}'].join(' ')}',
    );
    if (holdPlayerVotes case final hold?) await hold.future;
    if (playerVoteFailure case final failure?) throw failure;
    final current = polls[poll.id.value]!;
    if (refuseVotes || current.isClosedAt(DateTime.now())) {
      throw const PermissionDenied('poll-closed');
    }
    final byPlayer = playerVotes.putIfAbsent(poll.id.value, () => {});
    var replaced = 0;
    for (final MapEntry(key: player, value: given) in votes.entries) {
      final choices = given.toSet();
      final before = byPlayer[player];
      if (before != null &&
          (current.ranked
              ? sameRanking(before.ranking, [...given])
              : before.optionIds.length == choices.length &&
                    before.optionIds.containsAll(choices))) {
        continue;
      }
      if (before != null &&
          before.uid != playerVoter &&
          before.optionIds.isNotEmpty) {
        replaced++;
      }
      if (choices.isEmpty) {
        byPlayer.remove(player);
      } else {
        byPlayer[player] = PlayerPollVote(
          playerId: player,
          optionIds: choices,
          uid: playerVoter,
          ranking: current.ranked
              ? [...given]
              : [
                  for (final o in current.options)
                    if (choices.contains(o.id)) o.id,
                ],
        );
      }
    }
    put(
      _counted(current, [
        for (final v in byPlayer.values)
          if (v.ranking.isNotEmpty) v.ranking else [...v.optionIds],
      ]),
    );
    return replaced;
  }
}

/// Events and series in memory. Series calls are recorded, and do to the
/// events what the server's `saveEventSeries` does.
class FakeEventRepository implements EventRepository {
  new([List<Event>? events]) {
    for (final e in events ?? const <Event>[]) {
      this.events[e.id.value] = e;
    }
  }

  final Map<String, Event> events = {};
  final Map<String, EventSeries> series = {};

  /// What was asked of the repository, in order.
  final List<String> calls = [];

  /// The last template sent to a series call.
  EventTemplate? lastTemplate;

  /// What dry runs report (the confirmation's counts).
  SeriesResult dryRunResult = const SeriesResult();
  final _changes = StreamController<void>.broadcast();
  int _next = 0;

  /// Adds or replaces an event, and tells anyone watching.
  void put(Event e) {
    events[e.id.value] = e;
    _changes.add(null);
  }

  Stream<T> _live<T>(T Function() read) async* {
    yield read();
    await for (final _ in _changes.stream) {
      yield read();
    }
  }

  List<Event> _team(GroupId g) => [
    for (final e in events.values)
      if (e.groupId == g) e,
  ];

  @override
  Stream<EventPage> watchUpcoming(
    GroupId groupId,
    DateTime from, {
    int limit = 50,
  }) => _live(() {
    final list = [
      for (final e in _team(groupId))
        if (!e.startAt.isBefore(from)) e,
    ]..sort((a, b) => a.startAt.compareTo(b.startAt));
    return (events: list.take(limit).toList(), next: null);
  });

  @override
  Stream<EventPage> watchPast(
    GroupId groupId,
    DateTime before, {
    int limit = 50,
  }) => _live(() {
    final list = [
      for (final e in _team(groupId))
        if (e.startAt.isBefore(before)) e,
    ]..sort((a, b) => b.startAt.compareTo(a.startAt));
    return (events: list.take(limit).toList(), next: null);
  });

  @override
  Future<EventPage> loadMore(
    GroupId groupId,
    PageCursor cursor, {
    required bool past,
    int limit = 50,
  }) async => (events: const <Event>[], next: null);

  @override
  Stream<List<Event>> watchRange(
    GroupId groupId,
    DateTime from,
    DateTime until,
  ) => _live(
    () => [
      for (final e in _team(groupId))
        if (!e.startAt.isBefore(from) && e.startAt.isBefore(until)) e,
    ]..sort((a, b) => a.startAt.compareTo(b.startAt)),
  );

  /// Every range a player's RSVP history read (PLAYER-11).
  final List<({DateTime from, DateTime until})> ranges = [];

  @override
  Future<List<Event>> eventsBetween(
    GroupId groupId,
    DateTime from,
    DateTime until,
  ) async {
    ranges.add((from: from, until: until));
    return [
      for (final e in _team(groupId))
        if (!e.startAt.isBefore(from) && e.startAt.isBefore(until)) e,
    ]..sort((a, b) => a.startAt.compareTo(b.startAt));
  }

  /// Events that can't be read, as one the phone hasn't kept can't be with
  /// no connection.
  final Set<EventId> unreadable = {};

  @override
  Stream<Event?> watchEvent(EventId id) => unreadable.contains(id)
      ? Stream.error(const Offline('unavailable'))
      : _live(() => events[id.value]);

  @override
  Stream<Event?> watchNextInSeries(
    GroupId groupId,
    String seriesId,
    DateTime from,
  ) => _live(
    () => ([
      for (final e in _team(groupId))
        if (e.seriesId == seriesId && !e.startAt.isBefore(from)) e,
    ]..sort((a, b) => a.startAt.compareTo(b.startAt))).firstOrNull,
  );

  @override
  Stream<EventSeries?> watchSeries(String seriesId) =>
      _live(() => series[seriesId]);

  Event _fromDraft(
    String id,
    GroupId groupId,
    EventDraft d, {
    required String createdBy,
  }) {
    final t = d.template;
    return Event(
      id: EventId(id),
      groupId: groupId,
      type: t.type,
      title: t.title,
      description: t.description,
      location: t.location,
      website: t.website,
      allDay: t.allDay,
      startAt: d.startAt!,
      endAt: d.endAt!,
      startDate: d.allDay ? dateKey(d.date!) : null,
      endDate: d.allDay ? dateKey(d.lastDay!) : null,
      timeZone: t.timeZone,
      arriveMinutesBefore: t.arriveMinutesBefore,
      opponent: t.opponent,
      homeAway: t.homeAway,
      rsvpEnabled: t.rsvpEnabled,
      rsvpDeadline: d.deadline,
      reminderOffsets: t.reminderOffsets,
      notifyTeam: t.notifyTeam,
      postToChat: t.postToChat,
      createdBy: createdBy,
    );
  }

  @override
  Future<EventId> createEvent(
    GroupId groupId,
    EventDraft draft, {
    required UserId createdBy,
    EventId? addedWith,
    bool more = false,
  }) async {
    await createGate?.future;
    if (createFailure case final failure?) throw failure;
    final id = 'new${_next++}';
    calls.add('create');
    created.add((addedWith: addedWith?.value, more: more));
    put(_fromDraft(id, groupId, draft, createdBy: createdBy.value));
    return EventId(id);
  }

  /// How each new event said it was added (#224): with which one before
  /// it, and whether more were coming.
  final List<({String? addedWith, bool more})> created = [];

  /// Holds [createEvent] until it completes, as a slow connection does.
  Completer<void>? createGate;

  /// What [createEvent] fails with, when set.
  AppFailure? createFailure;

  @override
  Future<void> finishAdding(EventId last) async =>
      calls.add('finish ${last.value}');

  /// Whether the last edit asked to tell the team (#179), and whose it was
  /// (#222).
  bool? lastNotify;
  UserId? lastEditBy;

  @override
  Future<void> updateEvent(
    Event event,
    EventDraft draft, {
    required UserId by,
    bool notify = true,
  }) async {
    lastNotify = notify;
    lastEditBy = by;
    calls.add('update ${event.id.value}');
    put(
      _fromDraft(
        event.id.value,
        event.groupId,
        draft,
        createdBy: event.createdBy,
      ).copyWith(rsvpCounts: event.rsvpCounts),
    );
  }

  /// How the last cancel asked to be done (#171).
  CancelOptions? lastCancel;

  @override
  Future<void> cancelEvent(
    Event event,
    UserId by, {
    CancelOptions options = const CancelOptions(),
  }) async {
    calls.add('cancel ${event.id.value}');
    lastCancel = options;
    put(
      events[event.id.value]!.copyWith(
        canceledAt: DateTime.now(),
        canceledBy: by.value,
        cancelNote: cleanCancelNote(options.note),
      ),
    );
  }

  @override
  Future<void> deleteEvent(Event event) async {
    calls.add('delete ${event.id.value}');
    events.remove(event.id.value);
    _changes.add(null);
  }

  /// Makes a reminder fail as the hourly limit does.
  bool repostLimited = false;

  /// Makes a reminder fail as the server does once answers close, with
  /// its reason ('deadline-passed', #161).
  String? repostRefused;

  @override
  Future<void> repostToChat(
    EventId eventId, {
    ReminderAudience audience = ReminderAudience.everyone,
  }) async {
    if (repostLimited) throw const RateLimited('Slow down, try again later.');
    if (repostRefused case final why?) throw InvalidInput(why);
    calls.add('repost ${eventId.value} ${audience.value}');
  }

  /// What emailRsvpReminder counts and sends (SCHED-14).
  RsvpEmailCount rsvpEmailCount = (
    people: 0,
    players: 0,
    unreachable: 0,
    failed: 0,
    skipped: 0,
  );

  /// Set to refuse the next RSVP email, counting too, the way the server
  /// does: 'emailed-this-week' or 'email-limit'.
  String? rsvpEmailLimited;

  @override
  Future<RsvpEmailCount> emailRsvpReminder(
    EventId eventId, {
    bool dryRun = false,
  }) async {
    calls.add('${dryRun ? 'count' : 'email'} rsvps ${eventId.value}');
    if (rsvpEmailLimited case final limit?) throw RateLimited(limit);
    return rsvpEmailCount;
  }

  /// Set to make series calls fail as full storage does (STORE-4).
  bool storageFull = false;

  @override
  Future<SeriesResult> createSeries(
    GroupId groupId,
    Recurrence recurrence,
    EventTemplate template, {
    bool dryRun = false,
  }) async {
    if (storageFull) throw const StorageFull();
    lastTemplate = template;
    final dates = expandRecurrence(recurrence).dates;
    calls.add('createSeries ${dates.length}${dryRun ? ' dry' : ''}');
    if (dryRun) return SeriesResult(created: dates.length);
    final seriesId = 's${_next++}';
    series[seriesId] = EventSeries(
      id: seriesId,
      groupId: groupId,
      timeZone: template.timeZone,
      recurrence: recurrence,
      createdBy: 'coach',
    );
    for (final key in dates) {
      int minutes(String? hhmm) => hhmm == null
          ? 0
          : int.parse(hhmm.split(':')[0]) * 60 + int.parse(hhmm.split(':')[1]);
      final draft = EventDraft(
        timeZone: template.timeZone,
        type: template.type,
        title: template.title,
        allDay: template.allDay,
        date: parseDateKey(key),
        startMinutes: minutes(template.startTime),
        endMinutes: minutes(template.endTime),
      );
      events['$seriesId-$key'] = Event(
        id: EventId('$seriesId-$key'),
        groupId: groupId,
        type: template.type,
        title: template.title,
        startAt: draft.startAt!,
        endAt: draft.endAt!,
        timeZone: template.timeZone,
        createdBy: 'coach',
        seriesId: seriesId,
        seriesDate: key,
      );
    }
    _changes.add(null);
    return SeriesResult(seriesId: seriesId, created: dates.length);
  }

  Iterable<Event> _scope(EventId id, SeriesScope scope) {
    final e = events[id.value]!;
    if (scope == SeriesScope.thisEvent) return [e];
    return [
      for (final x in events.values)
        if (x.seriesId == e.seriesId && !x.startAt.isBefore(e.startAt)) x,
    ];
  }

  @override
  Future<SeriesResult> updateSeries(
    EventId eventId,
    SeriesScope scope,
    EventTemplate template, {
    Recurrence? recurrence,
    String? date,
    bool notify = true,
    bool dryRun = false,
  }) async {
    lastTemplate = template;
    if (!dryRun) lastNotify = notify;
    calls.add('updateSeries ${scope.value}${dryRun ? ' dry' : ''}');
    if (dryRun) return dryRunResult;
    for (final e in _scope(eventId, scope).toList()) {
      put(e.copyWith(title: template.title));
    }
    return const SeriesResult(updated: 1);
  }

  @override
  Future<SeriesResult> cancelSeries(
    EventId eventId,
    SeriesScope scope, {
    CancelOptions options = const CancelOptions(),
    bool dryRun = false,
  }) async {
    calls.add('cancelSeries ${scope.value}${dryRun ? ' dry' : ''}');
    if (dryRun) return dryRunResult;
    lastCancel = options;
    final list = _scope(eventId, scope).toList();
    for (final e in list) {
      put(
        e.copyWith(
          canceledAt: DateTime.now(),
          cancelNote: cleanCancelNote(options.note),
        ),
      );
    }
    return SeriesResult(canceled: list.length);
  }

  @override
  Future<SeriesResult> deleteSeries(
    EventId eventId,
    SeriesScope scope, {
    bool dryRun = false,
  }) async {
    calls.add('deleteSeries ${scope.value}${dryRun ? ' dry' : ''}');
    if (dryRun) return dryRunResult;
    final list = _scope(eventId, scope).toList();
    for (final e in list) {
      events.remove(e.id.value);
    }
    _changes.add(null);
    return SeriesResult(removed: list.length);
  }
}

/// RSVPs in memory. Each answer recounts its event at once, as the
/// server's trigger does a moment later.
/// Event assignments in memory (SCHED-15), with the rules' refusals:
/// taking a task someone already has fails, as the rules refuse it.
class FakeAssignmentRepository implements AssignmentRepository {
  new([List<Assignment> initial = const []]) : assignments = [...initial];

  final List<Assignment> assignments;
  final _changes = StreamController<void>.broadcast();
  var _next = 0;

  /// Makes every write fail as the rules refuse it.
  bool refuse = false;

  Stream<T> _live<T>(T Function() read) async* {
    yield read();
    await for (final _ in _changes.stream) {
      yield read();
    }
  }

  void _check() {
    if (refuse) throw const PermissionDenied('permission-denied');
  }

  void _replace(Assignment a, Assignment Function(Assignment) change) {
    final i = assignments.indexWhere((x) => x.id == a.id);
    if (i < 0) throw const NotFound();
    assignments[i] = change(assignments[i]);
    _changes.add(null);
  }

  @override
  Stream<List<Assignment>> watchForEvent(GroupId groupId, EventId eventId) =>
      _live(
        () => [
          for (final a in assignments)
            if (a.groupId == groupId && a.eventId == eventId) a,
        ],
      );

  @override
  Future<void> add(
    Event event, {
    required AssignmentKind kind,
    required UserId by,
    String? label,
    UserId? assignee,
  }) async {
    _check();
    assignments.add(
      Assignment(
        id: 'as${_next++}',
        groupId: event.groupId,
        eventId: event.id,
        kind: kind,
        label: label,
        assigneeUid: assignee?.value,
        assignedBy: assignee == null ? null : by.value,
        createdBy: by.value,
        createdAt: DateTime.now(),
      ),
    );
    _changes.add(null);
  }

  @override
  Future<void> edit(
    Assignment assignment, {
    required AssignmentKind kind,
    String? label,
  }) async {
    _check();
    _replace(assignment, (a) => a.copyWith(kind: kind, label: label));
  }

  @override
  Future<void> volunteer(Assignment assignment, UserId me) async {
    _check();
    _replace(assignment, (a) {
      if (!a.isOpen) throw const PermissionDenied('permission-denied');
      return a.copyWith(assigneeUid: me.value, assignedBy: me.value);
    });
  }

  @override
  Future<void> giveUp(Assignment assignment) async {
    _check();
    _replace(
      assignment,
      (a) => a.copyWith(assigneeUid: null, assignedBy: null),
    );
  }

  @override
  Future<void> assign(
    Assignment assignment,
    UserId? assignee, {
    required UserId by,
  }) async {
    _check();
    _replace(
      assignment,
      (a) => a.copyWith(
        assigneeUid: assignee?.value,
        assignedBy: assignee == null ? null : by.value,
      ),
    );
  }

  @override
  Future<void> remove(Assignment assignment) async {
    _check();
    assignments.removeWhere((a) => a.id == assignment.id);
    _changes.add(null);
  }
}

/// The coaches' plans in memory (SCHED-17), kept part by part as the
/// server's merges are, and gone once there's nothing in them.
class FakeEventPlanRepository implements EventPlanRepository {
  new([Iterable<EventPlan> initial = const []])
    : plans = {for (final p in initial) p.eventId: p};

  final Map<EventId, EventPlan> plans;

  /// Each save: the parts it wrote.
  final List<Set<PlanPart>> saves = [];

  /// The events whose plan was asked for: only a coach's app ever asks.
  final List<EventId> asked = [];
  final _changes = StreamController<void>.broadcast();

  /// Makes every write fail as the rules refuse it: shown first, then taken
  /// back, before the refusal is told with [rollBackFirst], else after.
  bool refuse = false;
  bool rollBackFirst = false;

  /// Makes [watch] and [recent] fail, as a lost connection does.
  bool failReads = false;

  /// Keeps each write to itself, shown but never answered, as Firestore does
  /// with no connection.
  bool offline = false;

  /// Adds or replaces a plan, as another coach's change arrives.
  void put(EventPlan plan) {
    plans[plan.eventId] = plan;
    _changes.add(null);
  }

  @override
  Stream<EventPlan?> watch(EventId eventId) async* {
    asked.add(eventId);
    if (failReads) throw const Offline('unavailable');
    yield plans[eventId];
    await for (final _ in _changes.stream) {
      yield plans[eventId];
    }
  }

  @override
  Future<List<EventPlan>> recent(GroupId groupId) async {
    if (failReads) throw const Offline('unavailable');
    return [
      for (final p in plans.values)
        if (p.groupId == groupId) p,
    ];
  }

  @override
  Future<void> save(
    EventPlan plan, {
    required Set<PlanPart> parts,
    required UserId by,
  }) async {
    final was = plans[plan.eventId];
    final from = was ?? EventPlan(groupId: plan.groupId, eventId: plan.eventId);
    plans[plan.eventId] = from.copyWith(
      activities: parts.contains(PlanPart.activities)
          ? plan.activities
          : from.activities,
      lineup: parts.contains(PlanPart.lineup) ? plan.lineup : from.lineup,
      notes: parts.contains(PlanPart.notes) ? plan.notes : from.notes,
      updatedBy: by.value,
    );
    if (refuse) {
      // Shown at once, then taken back, before or after the refusal is told.
      _changes.add(null);
      await Future<void>.delayed(Duration.zero);
      if (was == null) {
        plans.remove(plan.eventId);
      } else {
        plans[plan.eventId] = was;
      }
      if (rollBackFirst) {
        _changes.add(null);
        await Future<void>.delayed(Duration.zero);
      } else {
        scheduleMicrotask(() => _changes.add(null));
      }
      throw const PermissionDenied('permission-denied');
    }
    saves.add(parts);
    _changes.add(null);
    if (offline) await Completer<void>().future;
  }
}

class FakeRsvpRepository implements RsvpRepository {
  new(this.events);

  final FakeEventRepository events;
  final List<Rsvp> rsvps = [];
  final _changes = StreamController<void>.broadcast();

  /// Makes answers fail as the rules refuse them (after the deadline).
  bool refuse = false;

  Stream<T> _live<T>(T Function() read) async* {
    yield read();
    await for (final _ in _changes.stream) {
      yield read();
    }
  }

  /// The windows "My RSVPs" was asked for, in order.
  final List<({DateTime? from, DateTime? until})> windows = [];

  /// The event an answer is on starts in [from, until), as the real query
  /// filters on `eventStartAt`.
  bool _inWindow(Rsvp r, DateTime? from, DateTime? until) {
    final start = r.eventStartAt ?? events.events[r.eventId.value]?.startAt;
    if (start == null) return true;
    return (from == null || !start.isBefore(from)) &&
        (until == null || start.isBefore(until));
  }

  @override
  Stream<List<Rsvp>> watchMine(
    GroupId groupId,
    List<String> participantIds, {
    DateTime? from,
    DateTime? until,
  }) {
    windows.add((from: from, until: until));
    return _live(
      () => [
        for (final r in rsvps)
          if (r.groupId == groupId &&
              participantIds.contains(r.participantId) &&
              _inWindow(r, from, until))
            r,
      ],
    );
  }

  @override
  Stream<List<Rsvp>> watchForEvent(GroupId groupId, EventId eventId) => _live(
    () => [
      for (final r in rsvps)
        if (r.eventId == eventId) r,
    ],
  );

  /// Adds an answer as if someone gave it earlier.
  void put(Rsvp r) {
    rsvps
      ..removeWhere(
        (x) => x.eventId == r.eventId && x.participantId == r.participantId,
      )
      ..add(r);
    _recount(r.eventId);
    _changes.add(null);
  }

  /// The event's counts from its answers, as the server's trigger keeps
  /// them.
  void _recount(EventId eventId) {
    final e = events.events[eventId.value];
    if (e != null) {
      RsvpCounts count({required bool staff}) {
        final list = [
          for (final x in rsvps)
            // Players apart from everyone answering for themselves
            // (PLAYER-6), as the server counts them.
            if (x.eventId == e.id &&
                (x.participantType == ParticipantType.member) == staff)
              x,
        ];
        int n(RsvpStatus s) => list.where((x) => x.status == s).length;
        return RsvpCounts(
          going: n(RsvpStatus.going),
          maybe: n(RsvpStatus.maybe),
          notGoing: n(RsvpStatus.notGoing),
        );
      }

      events.put(
        e.copyWith(
          rsvpCounts: count(staff: false),
          staffCounts: count(staff: true),
        ),
      );
    }
  }

  /// Participants whose answers were cleared, in order.
  final List<String> cleared = [];

  @override
  Future<void> clearRsvp(Event event, Participant participant) async {
    final current = events.events[event.id.value];
    if (refuse || current == null || current.isCanceled) {
      throw const PermissionDenied('closed');
    }
    cleared.add(participant.id);
    rsvps.removeWhere(
      (x) => x.eventId == event.id && x.participantId == participant.id,
    );
    _recount(event.id);
    _changes.add(null);
  }

  @override
  Future<void> setRsvp(
    Event event,
    RsvpAnswer answer, {
    required UserId by,
  }) async {
    final current = events.events[event.id.value];
    if (refuse || current == null || current.isCanceled) {
      throw const PermissionDenied('closed');
    }
    put(
      Rsvp(
        eventId: event.id,
        groupId: event.groupId,
        participantType: answer.participant.type,
        participantId: answer.participant.id,
        participantName: answer.participant.name,
        status: answer.status,
        respondedBy: by.value,
        eventStartAt: event.startAt,
      ),
    );
  }

  /// Notes on answers (#198), in memory. The fake doesn't hold the rules:
  /// [noteAsks] records whose notes each read asked for (null: everyone's),
  /// so a test can check that the app asks only for what it may read.
  final List<RsvpNote> notes = [];
  final List<List<String>?> noteAsks = [];

  /// Makes notes fail, as a lost connection does.
  bool failNotes = false;

  bool _noteFor(RsvpNote n, GroupId groupId, List<String>? ids) =>
      n.groupId == groupId && (ids == null || ids.contains(n.participantId));

  @override
  Stream<List<RsvpNote>> watchNotesForEvent(
    GroupId groupId,
    EventId eventId, {
    List<String>? participantIds,
  }) {
    noteAsks.add(participantIds);
    return _live(
      () => [
        for (final n in notes)
          if (n.eventId == eventId && _noteFor(n, groupId, participantIds)) n,
      ],
    );
  }

  @override
  Stream<List<RsvpNote>> watchNotes(
    GroupId groupId, {
    List<String>? participantIds,
    DateTime? from,
    DateTime? until,
  }) {
    noteAsks.add(participantIds);
    bool inWindow(RsvpNote n) {
      final start = events.events[n.eventId.value]?.startAt;
      if (start == null) return true;
      return (from == null || !start.isBefore(from)) &&
          (until == null || start.isBefore(until));
    }

    return _live(
      () => [
        for (final n in notes)
          if (_noteFor(n, groupId, participantIds) && inWindow(n)) n,
      ],
    );
  }

  /// Adds a note as if someone wrote it earlier.
  void putNote(RsvpNote n) {
    notes
      ..removeWhere(
        (x) => x.eventId == n.eventId && x.participantId == n.participantId,
      )
      ..add(n);
    _changes.add(null);
  }

  @override
  Future<void> setNote(
    Event event,
    Participant participant,
    String note, {
    required UserId by,
  }) async {
    final current = events.events[event.id.value];
    if (refuse || current == null || current.isCanceled) {
      throw const PermissionDenied('closed');
    }
    if (failNotes) throw const Offline('unavailable');
    final text = note.trim();
    if (text.isEmpty) {
      notes.removeWhere(
        (x) => x.eventId == event.id && x.participantId == participant.id,
      );
      _changes.add(null);
      return;
    }
    putNote(
      RsvpNote(
        eventId: event.id,
        groupId: event.groupId,
        participantType: participant.type,
        participantId: participant.id,
        note: text,
        updatedBy: by.value,
      ),
    );
  }
}

/// Records what was added to the calendar.
/// Calendar links in memory (SCHED-11), as setCalendarLink keeps them:
/// one per team and one for all teams; make returns the one there is,
/// reset swaps it for a new token, and off removes it. Each call is logged
/// in [calls]; set [failWith] to make the next one throw.
class FakeCalendarLinkRepository implements CalendarLinkRepository {
  new({List<CalendarLink> links = const []}) : _links = [...links];

  final List<CalendarLink> _links;
  final _changes = StreamController<List<CalendarLink>>.broadcast();
  final List<String> calls = [];
  AppFailure? failWith;
  var _made = 0;

  List<CalendarLink> get links => List.unmodifiable(_links);

  @override
  Stream<List<CalendarLink>> watchMine(UserId uid) async* {
    yield links;
    yield* _changes.stream;
  }

  @override
  Future<String?> set(GroupId? groupId, CalendarLinkAction action) async {
    calls.add('${action.name} ${groupId?.value ?? 'all'}');
    if (failWith case final failure?) {
      failWith = null;
      throw failure;
    }
    final at = _links.indexWhere((l) => l.groupId == groupId);
    if (action == CalendarLinkAction.make && at >= 0) return _links[at].token;
    if (at >= 0) _links.removeAt(at);
    String? token;
    if (action != CalendarLinkAction.off) {
      token = 'token${_made++}'.padRight(43, 'x');
      _links.add(CalendarLink(token: token, groupId: groupId));
    }
    _changes.add(links);
    return token;
  }
}

class FakeCalendarAdder implements CalendarAdder {
  final List<CalendarEntry> added = [];

  @override
  Future<bool> add(CalendarEntry entry) async {
    added.add(entry);
    return true;
  }
}

/// Documents and their files in memory (DOC-1 to DOC-5). Pages are slices
/// of the team's documents in the query's order, as Firestore returns them
/// (pinned ones aren't first there; the app puts them first).
class FakeDocumentRepository implements DocumentRepository {
  new([List<Document> docs = const []]) {
    docs.forEach(put);
  }

  final Map<String, Document> docs = {};

  /// Stored files' bytes by path.
  final Map<String, Uint8List> files = {};
  final List<String> deleted = [];
  final _changes = StreamController<void>.broadcast();
  int _nextId = 0;

  /// The upload under way, for tests to move along, finish, or fail.
  FakeDocumentUpload? upload;

  /// Makes writes fail as the rules refuse them.
  bool refuseWrites = false;

  /// Adds or replaces a document, and tells anyone watching.
  void put(Document doc) {
    docs[doc.id.value] = doc;
    _changes.add(null);
  }

  Stream<T> _live<T>(T Function() read) async* {
    yield read();
    await for (final _ in _changes.stream) {
      yield read();
    }
  }

  List<Document> _ordered(GroupId groupId, DocumentSort sort) {
    final team = [
      for (final d in docs.values)
        if (d.groupId == groupId) d.copyWith(pinned: false),
    ];
    final order = arrangeDocuments(team, sort: sort);
    // Back to the stored pinned values, in the query's order.
    return [for (final d in order) docs[d.id.value]!];
  }

  DocumentPage _page(List<Document> all, int start, int limit) {
    final end = (start + limit).clamp(0, all.length);
    return (
      documents: all.sublist(start.clamp(0, all.length), end),
      next: end - start < limit ? null : PageCursor(end),
    );
  }

  @override
  Stream<DocumentPage> watchFirstPage(
    GroupId groupId,
    DocumentSort sort, {
    int limit = Limits.queryLimitMax,
  }) => _live(() => _page(_ordered(groupId, sort), 0, limit));

  @override
  Future<DocumentPage> loadMore(
    GroupId groupId,
    DocumentSort sort,
    PageCursor cursor, {
    int limit = Limits.queryLimitMax,
  }) async => _page(_ordered(groupId, sort), cursor.handle as int, limit);

  @override
  Stream<List<Document>> watchPinned(GroupId groupId) => _live(
    () => [
      for (final d in docs.values)
        if (d.groupId == groupId && d.pinned) d,
    ],
  );

  @override
  Stream<Document?> watchDocument(DocumentId id) => _live(() => docs[id.value]);

  @override
  DocumentId newDocumentId() => DocumentId('new${_nextId++}');

  @override
  DocumentUpload uploadFile(
    GroupId groupId,
    DocumentId id, {
    required String fileName,
    required Uint8List bytes,
    required String contentType,
  }) {
    final path = 'groups/${groupId.value}/documents/${id.value}/$fileName';
    final up = FakeDocumentUpload(path, bytes);
    upload = up;
    // The file is stored once the upload finishes.
    unawaited(
      up.done.then((_) => files[path] = bytes, onError: (Object _) => null),
    );
    return up;
  }

  @override
  Future<void> createFile(
    GroupId groupId,
    DocumentId id,
    UserId uid, {
    required String name,
    required String description,
    required String path,
    required String contentType,
    required int size,
    required bool notifyTeam,
  }) async {
    if (refuseWrites) throw const PermissionDenied('create');
    put(
      Document(
        id: id,
        groupId: groupId,
        kind: DocumentKind.file,
        name: name,
        description: description,
        path: path,
        contentType: contentType,
        size: size,
        uploadedBy: uid.value,
        uploaderName: uid.value,
        createdAt: DateTime.now(),
      ),
    );
    notified[id.value] = notifyTeam;
  }

  /// Each new document's Notify team choice, by ID.
  final Map<String, bool> notified = {};

  @override
  Future<DocumentId> createLink(
    GroupId groupId,
    UserId uid, {
    required String name,
    required Uri url,
    required String description,
    required bool notifyTeam,
  }) async {
    if (refuseWrites) throw const PermissionDenied('create');
    final id = newDocumentId();
    put(
      Document(
        id: id,
        groupId: groupId,
        kind: DocumentKind.link,
        name: name,
        description: description,
        url: url.toString(),
        uploadedBy: uid.value,
        uploaderName: uid.value,
        createdAt: DateTime.now(),
      ),
    );
    notified[id.value] = notifyTeam;
    return id;
  }

  @override
  Future<void> update(
    Document doc, {
    required String name,
    required String description,
  }) async {
    if (refuseWrites) throw const PermissionDenied('update');
    put(docs[doc.id.value]!.copyWith(name: name, description: description));
  }

  @override
  Future<void> setPinned(Document doc, {required bool pinned}) async {
    if (refuseWrites) throw const PermissionDenied('pin');
    put(docs[doc.id.value]!.copyWith(pinned: pinned));
  }

  @override
  Future<void> delete(Document doc) async {
    if (refuseWrites) throw const PermissionDenied('delete');
    deleted.add(doc.id.value);
    docs.remove(doc.id.value);
    _changes.add(null);
  }

  @override
  Future<String?> fileUrl(String path) async =>
      files.containsKey(path) ? 'https://files.test/$path' : null;

  @override
  Future<Uint8List?> fileBytes(String path) async => files[path];
}

/// An upload the test moves along: [report] progress, then [finish] or
/// [fail]. Cancel fails it as Storage does.
class FakeDocumentUpload implements DocumentUpload {
  new(this.path, this.bytes);

  final String path;
  final Uint8List bytes;
  final _progress = StreamController<double>.broadcast();
  final _done = Completer<String>();
  bool canceled = false;

  void report(double p) => _progress.add(p);

  void finish() {
    if (!_done.isCompleted) _done.complete(path);
  }

  void fail(AppFailure failure) {
    if (!_done.isCompleted) _done.completeError(failure);
  }

  @override
  Stream<double> get progress => _progress.stream;

  @override
  Future<String> get done => _done.future;

  @override
  Future<void> cancel() async {
    canceled = true;
    fail(const UploadCanceled('canceled'));
  }
}

/// Hands out [next] when a file is picked, and records saved files.
class FakeFileChooser implements FileChooser {
  new({this.next, this.web = false});

  PickedFile? next;
  final bool web;
  final List<String> saved = [];

  /// The extensions the last pick allowed.
  List<String> extensions = const [];

  @override
  Future<PickedFile?> pickFile({required List<String> extensions}) async {
    this.extensions = extensions;
    return next;
  }

  /// What the next multiple pick returns.
  List<PickedFile> nextMany = const [];

  @override
  Future<List<PickedFile>> pickFiles({required List<String> extensions}) async {
    this.extensions = extensions;
    return nextMany;
  }

  @override
  Future<bool> saveFile(
    Uint8List bytes, {
    required String name,
    required String mimeType,
  }) async {
    saved.add(name);
    return true;
  }

  /// Files handed to the default app, as "name type" (DOC-4).
  final List<String> opened = [];

  /// False: no app on the phone takes the file.
  bool appOpens = true;

  @override
  Future<bool> openFile(
    Uint8List bytes, {
    required String name,
    required String mimeType,
  }) async {
    opened.add('$name $mimeType');
    return appOpens;
  }

  @override
  bool get downloadsInsteadOfOpening => web;
}

/// A picked file of [size] bytes (its bytes are that many zeros).
PickedFile pickedFile(String name, int size) =>
    (name: name, size: size, readBytes: () async => Uint8List(size));

/// Records what was shared.
class FakeSharer implements Sharer {
  final List<String> shared = [];

  /// False for a browser without Web Share: links aren't shared, so the
  /// caller copies them (SPEC §4.2).
  bool linksShare = true;

  /// A share sheet that says it can share a link, then doesn't (#16).
  bool linksFail = false;

  @override
  Future<bool> shareLink(Uri uri, {String? subject}) async {
    if (!linksShare || linksFail) return false;
    shared.add('link $uri');
    return true;
  }

  @override
  bool canShareLink(Uri uri) => linksShare;

  @override
  Future<bool> shareImage(Uint8List bytes, {required String name}) async {
    shared.add('image $name');
    return true;
  }

  /// The files shared, byte for byte.
  final List<Uint8List> files = [];

  @override
  Future<bool> shareFile(
    Uint8List bytes, {
    required String name,
    required String mimeType,
  }) async {
    shared.add('file $name $mimeType');
    files.add(bytes);
    return true;
  }
}

/// Records the links opened outside the app.
class FakeLinkOpener implements LinkOpener {
  final List<Uri> opened = [];

  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return true;
  }
}

/// The admin callables and `config/app` in memory (ADMIN). Lists page by
/// [pageSize]; actions are logged in [calls] and change what's stored, as
/// the server would. Set [failWith] to make the next action throw.
class FakeAdminRepository implements AdminRepository {
  new({
    this.totalsValue = const AdminTotals(),
    List<AdminTeamRow>? teams,
    Map<String, AdminTeamDetail>? teamDetails,
    List<AdminUserRow>? users,
    Map<String, AdminUserDetail>? userDetails,
    List<AdminReport>? reports,
    List<AuditEntry>? audit,
    List<EmailFailure>? emailProblems,
    this._config = const AppConfig(),
    this.pageSize = 50,
    this.teamScan,
  }) : teams = teams ?? [],
       emailProblems = emailProblems ?? [],
       teamDetails = teamDetails ?? {},
       users = users ?? [],
       userDetails = userDetails ?? {},
       reports = reports ?? [],
       audit = audit ?? [];

  AdminTotals totalsValue;
  final List<AdminTeamRow> teams;
  final Map<String, AdminTeamDetail> teamDetails;
  final List<AdminUserRow> users;
  final Map<String, AdminUserDetail> userDetails;
  final List<AdminReport> reports;
  final List<AuditEntry> audit;

  /// Every email that failed (ADMIN-14), newest first; a page of them is
  /// [emailFailurePageSize], whatever [pageSize] is.
  final List<EmailFailure> emailProblems;

  /// Set to keep Email problems loading until it's completed.
  Completer<void>? emailProblemsGate;
  final int pageSize;

  /// Set to look through only this many teams per page when filtering by
  /// status, as the server does (`TEAM_SCAN_MAX`): a page can come back
  /// short, even empty, with a cursor to keep looking.
  final int? teamScan;

  /// Every action, e.g. `suspend g1 true`, in order.
  final List<String> calls = [];

  /// The queries the lists were read with, newest last.
  final List<AdminTeamQuery> teamQueries = [];
  final List<AuditFilter> auditFilters = [];

  /// Thrown by the next action instead of doing it.
  AppFailure? failWith;

  /// The next this many reads (totals, lists, a team) fail, as offline
  /// (#42).
  int readFailures = 0;

  /// How many reads were made.
  int reads = 0;

  void _read() {
    reads++;
    if (readFailures > 0) {
      readFailures--;
      throw const Offline();
    }
  }

  Future<void> _act(String call) async {
    final failure = failWith;
    if (failure != null) {
      failWith = null;
      throw failure;
    }
    calls.add(call);
  }

  AdminPage<T> _page<T>(List<T> all, PageCursor? after) {
    final start = after == null ? 0 : after.handle as int;
    final end = (start + pageSize).clamp(0, all.length);
    return (
      items: all.sublist(start, end),
      next: end < all.length ? PageCursor(end) : null,
    );
  }

  @override
  Future<AdminTotals> totals() async {
    _read();
    return totalsValue;
  }

  @override
  Future<AdminPage<AdminTeamRow>> listTeams(
    AdminTeamQuery query, {
    PageCursor? after,
    int limit = adminPageSize,
  }) async {
    _read();
    teamQueries.add(query);
    final q = query.query.trim().toLowerCase();
    final scan = teamScan;
    final tag = query.tag?.toLowerCase();
    final matching = [
      for (final t in teams)
        if (t.name.toLowerCase().startsWith(q) &&
            (scan != null ||
                query.status == null ||
                t.status == query.status) &&
            (tag == null || t.tags.any((x) => x.toLowerCase() == tag)))
          t,
    ];
    // Sorted as adminListTeams sorts: missing values last, ties by name.
    Comparable<Object>? key(AdminTeamRow t) => switch (query.sort) {
      AdminTeamSort.name => t.name.toLowerCase(),
      AdminTeamSort.sport => t.sport.name,
      AdminTeamSort.owner =>
        t.ownerName.isEmpty ? null : t.ownerName.toLowerCase(),
      AdminTeamSort.members => t.memberCount,
      AdminTeamSort.activity => t.lastMessageAt?.millisecondsSinceEpoch,
      AdminTeamSort.storage => t.storageBytes,
      AdminTeamSort.status => t.status.index,
      AdminTeamSort.created => t.createdAt?.millisecondsSinceEpoch,
      // Untagged last, as the server sorts them (#203).
      AdminTeamSort.tags =>
        t.tags.isEmpty ? null : t.tags.map((x) => x.toLowerCase()).join(','),
      // Free, Pro, Premium (#204).
      AdminTeamSort.plan => t.plan.index,
    };
    matching.sort(
      (a, b) => _byKey(key(a), key(b), ascending: query.ascending) != 0
          ? _byKey(key(a), key(b), ascending: query.ascending)
          : a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    if (scan != null && query.status != null) {
      final start = after == null ? 0 : after.handle as int;
      final end = (start + scan).clamp(0, matching.length);
      return (
        items: [
          for (final t in matching.sublist(start, end))
            if (t.status == query.status) t,
        ],
        next: end < matching.length ? PageCursor(end) : null,
      );
    }
    return _page(matching, after);
  }

  @override
  Future<AdminTeamDetail> team(GroupId id) async {
    _read();
    return teamDetails[id.value] ?? AdminTeamDetail(id: id);
  }

  /// Teams whose View team was recorded, in order.
  final List<String> opened = [];

  @override
  Future<void> openGroup(GroupId id) async => opened.add(id.value);

  @override
  Future<void> setGroupSuspended(
    GroupId id, {
    required bool suspended,
    String? note,
  }) => _act('suspend ${id.value} $suspended ${note ?? ''}'.trim());

  @override
  Future<void> setGroupArchived(GroupId id, {required bool archived}) =>
      _act('archive ${id.value} $archived');

  /// Archives a team from the panel or restores it (#203), as
  /// `hide t1 true`: its row's status follows, and so does the team in
  /// [groups] when a scene has one.
  @override
  Future<void> setGroupHidden(GroupId id, {required bool hidden}) async {
    await _act('hide ${id.value} $hidden');
    for (var i = 0; i < teams.length; i++) {
      if (teams[i].id != id) continue;
      teams[i] = teams[i].copyWith(
        status: hidden
            ? TeamStatus.hidden
            : teams[i].status == TeamStatus.hidden
            ? TeamStatus.active
            : teams[i].status,
      );
    }
    final g = groups?.groups[id.value];
    if (g != null) {
      groups!.setGroup(
        g.copyWith(hiddenAt: hidden ? DateTime(2026, 12, 20, 10) : null),
      );
    }
  }

  /// Each team's owner's email for Copy owners' emails (#203), by team id;
  /// a team that isn't here has its detail's, else none.
  final Map<String, String?> ownerEmailOf = {};

  @override
  Future<List<AdminOwnerEmail>> ownerEmails(List<GroupId> ids) async {
    await _act('ownerEmails ${ids.map((i) => i.value).join(',')}');
    return [
      for (final id in ids)
        AdminOwnerEmail(
          groupId: id,
          name: teams.where((t) => t.id == id).firstOrNull?.name ?? id.value,
          ownerName:
              teams.where((t) => t.id == id).firstOrNull?.ownerName ?? '',
          email: ownerEmailOf.containsKey(id.value)
              ? ownerEmailOf[id.value]
              : teamDetails[id.value]?.ownerEmail,
        ),
    ];
  }

  /// Every tag on [teams] or [users] (#203), A to Z, with how many have it.
  @override
  Future<List<AdminTag>> tags(AdminTagKind kind) async {
    _read();
    final rows = kind == AdminTagKind.team
        ? [for (final t in teams) t.tags]
        : [for (final u in users) u.tags];
    final counts = <String, AdminTag>{};
    for (final tags in rows) {
      for (final tag in tags) {
        final k = tag.toLowerCase();
        counts[k] = AdminTag(
          tag: counts[k]?.tag ?? tag,
          count: (counts[k]?.count ?? 0) + 1,
        );
      }
    }
    return [for (final k in counts.keys.toList()..sort()) counts[k]!];
  }

  /// Puts tags on and takes them off rows of [teams] or [users] (#203),
  /// and their details, as `tags team t1,t2 +school -test`, case aside as
  /// the server does. Returns how many changed.
  @override
  Future<int> editTags(
    AdminTagKind kind,
    List<String> ids, {
    List<String> add = const [],
    List<String> remove = const [],
  }) async {
    await _act(
      [
        'tags ${kind.name} ${ids.join(',')}',
        for (final a in add) '+$a',
        for (final r in remove) '-$r',
      ].join(' '),
    );
    List<String> merged(List<String> current) {
      final out = <String, String>{for (final t in current) t.toLowerCase(): t};
      for (final r in remove) {
        out.remove(r.toLowerCase());
      }
      for (final a in add) {
        out.putIfAbsent(a.toLowerCase(), () => a);
      }
      if (out.length > adminTagsPerItemMax) {
        throw const ActionRefused('too-many-tags');
      }
      return [for (final k in out.keys.toList()..sort()) out[k]!];
    }

    var changed = 0;
    if (kind == AdminTagKind.team) {
      for (var i = 0; i < teams.length; i++) {
        if (!ids.contains(teams[i].id.value)) continue;
        final after = merged(teams[i].tags);
        if (after.join('\n') != teams[i].tags.join('\n')) changed++;
        teams[i] = teams[i].copyWith(tags: after);
      }
      for (final id in ids) {
        final d = teamDetails[id];
        if (d == null) continue;
        final after = merged(d.tags);
        if (!teams.any((t) => t.id.value == id) &&
            after.join('\n') != d.tags.join('\n')) {
          changed++;
        }
        teamDetails[id] = d.copyWith(tags: after);
      }
    } else {
      for (var i = 0; i < users.length; i++) {
        if (!ids.contains(users[i].uid.value)) continue;
        final after = merged(users[i].tags);
        if (after.join('\n') != users[i].tags.join('\n')) changed++;
        users[i] = users[i].copyWith(tags: after);
      }
      for (final id in ids) {
        final d = userDetails[id];
        if (d == null) continue;
        final after = merged(d.user.tags);
        if (!users.any((u) => u.uid.value == id) &&
            after.join('\n') != d.user.tags.join('\n')) {
          changed++;
        }
        userDetails[id] = d.copyWith(user: d.user.copyWith(tags: after));
      }
    }
    return changed;
  }

  /// The teams with a special edition scheme on (#200), as the server
  /// lists them; [setSpecialScheme] keeps it, naming a team from [teams].
  final List<AdminSpecialTeam> special = [];

  /// The teams' own repository, when a scene has one: a special edition
  /// scheme turned on or off here reaches the team there too, as the
  /// server's write would.
  FakeGroupRepository? groups;

  @override
  Future<void> setSpecialScheme(GroupId id, TeamScheme? scheme) async {
    await _act('special ${id.value} ${scheme?.value ?? 'off'}');
    special.removeWhere((t) => t.id == id);
    final since = DateTime(2026, 12, 20, 9);
    if (scheme != null) {
      special.add(
        AdminSpecialTeam(
          id: id,
          name:
              teams.where((t) => t.id == id).firstOrNull?.name ??
              groups?.groups[id.value]?.name ??
              id.value,
          scheme: scheme,
          since: since,
        ),
      );
    }
    final g = groups?.groups[id.value];
    if (g != null) {
      groups!.setGroup(
        g.copyWith(
          specialScheme: scheme,
          specialSchemeSince: scheme == null ? null : since,
        ),
      );
    }
  }

  @override
  Future<List<AdminSpecialTeam>> specialTeams() async {
    _read();
    return [...special]..sort((a, b) => a.name.compareTo(b.name));
  }

  /// Puts a team on a plan (#201), as `plan t1 premium`. A plan without
  /// special edition themes or Pester mode (#205) turns off the one
  /// that's on, as the server does.
  @override
  Future<void> setPlan(GroupId id, TeamPlan plan) async {
    await _act('plan ${id.value} ${plan.value}');
    for (var i = 0; i < teams.length; i++) {
      if (teams[i].id == id) teams[i] = teams[i].copyWith(plan: plan);
    }
    final g = groups?.groups[id.value];
    if (g == null) return;
    final to = _config.plans.of(plan);
    final noSpecial = !to.has(PlanFeature.specialSchemes);
    if (noSpecial) special.removeWhere((t) => t.id == id);
    groups!.setGroup(
      g.copyWith(
        plan: plan,
        specialScheme: noSpecial ? null : g.specialScheme,
        specialSchemeSince: noSpecial ? null : g.specialSchemeSince,
        pesterMode: to.has(PlanFeature.pesterMode) && g.pesterMode,
      ),
    );
  }

  /// What [savePlan] says it did to the teams on the plan (#205).
  PlanSaveResult saveResult = (turnedOff: const {}, storage: 0);

  /// The plans saved, in order (#205).
  final List<(TeamPlan, PlanSettings)> savedPlans = [];

  /// Saves what a plan has (#205), as `savePlan premium`, into `config/app`
  /// for everyone watching, as the server does.
  @override
  Future<PlanSaveResult> savePlan(TeamPlan plan, PlanSettings settings) async {
    await _act('savePlan ${plan.value}');
    savedPlans.add((plan, settings));
    config = _config.copyWith(
      plans: Plans(saved: {..._config.plans.saved, plan: settings}),
    );
    return saveResult;
  }

  /// How many teams [setKillSwitch] says it marked (#206).
  int killSwitchTeams = 0;

  /// Who turns a switch on: the scenes' super admin.
  String killSwitchBy = 'boss';

  /// Turns a kill switch on or off (#206), as `killSwitch uploads on`, in
  /// `config/app` for everyone watching, as the server does: one that's on
  /// keeps its time.
  @override
  Future<int> setKillSwitch(KillSwitch which, {required bool on}) async {
    await _act('killSwitch ${which.value} ${on ? 'on' : 'off'}');
    final now = {..._config.killSwitches};
    if (on) {
      now.putIfAbsent(
        which,
        () => KillSwitchState(since: DateTime.now(), by: killSwitchBy),
      );
    } else {
      now.remove(which);
    }
    config = _config.copyWith(killSwitches: now);
    return killSwitchTeams;
  }

  /// How many teams are on each plan (#205).
  Map<TeamPlan, int> planCountsValue = const {};

  @override
  Future<Map<TeamPlan, int>> planCounts() async {
    _read();
    return planCountsValue;
  }

  /// `delete t1 Thunder`, with ` (no email)` for one of a delete of
  /// several (#203).
  @override
  Future<void> deleteGroup(
    GroupId id,
    String confirmName, {
    bool alert = true,
  }) => _act('delete ${id.value} $confirmName${alert ? '' : ' (no email)'}');

  /// The one email for a delete of several (#203), as
  /// `alertDeleted t1,t2`.
  @override
  Future<void> alertTeamsDeleted(List<GroupId> ids) =>
      _act('alertDeleted ${ids.map((i) => i.value).join(',')}');

  /// Team edits through `adminUpdateGroup`, as `team t1 name=Storm`.
  @override
  Future<void> updateGroup(
    GroupId id, {
    String? name,
    String? description,
    String? color,
    Sport? sport,
    String? timeZone,
    GroupSettings? settings,
    ChatTheme? chatTheme,
    TeamScheme? colorScheme,
    bool clearColorScheme = false,
    NotificationLevel? newMemberNotificationLevel,
    bool? duesEnabled,
    bool? ledgerEnabled,
    bool? duesAsFees,
    bool? hidePastReminders,
    int? notGoingAlertHours,
    bool? coachesRsvp,
    bool? pesterMode,
    int? pesterDays,
    int? pesterHours,
    String? photoPath,
  }) => _act(
    [
      'team ${id.value}',
      if (name != null) 'name=$name',
      if (description != null) 'description=$description',
      if (color != null) 'color=$color',
      if (sport != null) 'sport=${sport.value}',
      if (timeZone != null) 'timeZone=$timeZone',
      if (settings != null) 'settings',
      if (chatTheme != null) 'chatTheme=${_theme(chatTheme)}',
      if (colorScheme != null) 'colorScheme=${colorScheme.value}',
      if (clearColorScheme) 'colorScheme=none',
      if (newMemberNotificationLevel != null)
        'newMemberNotificationLevel=${newMemberNotificationLevel.value}',
      if (duesEnabled != null) 'duesEnabled=$duesEnabled',
      if (ledgerEnabled != null) 'ledgerEnabled=$ledgerEnabled',
      if (duesAsFees != null) 'duesAsFees=$duesAsFees',
      if (hidePastReminders != null) 'hidePastReminders=$hidePastReminders',
      if (notGoingAlertHours != null) 'notGoingAlertHours=$notGoingAlertHours',
      if (coachesRsvp != null) 'coachesRsvp=$coachesRsvp',
      if (pesterMode != null) 'pesterMode=$pesterMode',
      if (pesterDays != null) 'pesterDays=$pesterDays',
      if (pesterHours != null) 'pesterHours=$pesterHours',
      if (photoPath != null) 'photoPath=$photoPath',
    ].join(' '),
  );

  static String _theme(ChatTheme t) =>
      [t.background.name, ?t.backgroundPath].join(':');

  @override
  Future<void> updatePlayer(
    PlayerId id, {
    required String name,
    String? jerseyNumber,
    String? walkUpSong,
  }) => _act('player ${id.value} $name #${jerseyNumber ?? ''}');

  @override
  Future<AdminPage<AdminUserRow>> listUsers(
    AdminUserQuery query, {
    PageCursor? after,
    int limit = adminPageSize,
  }) async {
    _read();
    final q = query.query.trim().toLowerCase();
    bool matches(AdminUserRow u) => switch (query.filter) {
      null => true,
      AdminUserFilter.added => u.status == UserStatus.provisioned,
      AdminUserFilter.active => u.status == UserStatus.active,
      AdminUserFilter.disabled => u.status == UserStatus.disabled,
      AdminUserFilter.superAdmin => u.superAdmin,
      AdminUserFilter.ios => u.app?.platform == DevicePlatform.ios,
      AdminUserFilter.android => u.app?.platform == DevicePlatform.android,
      AdminUserFilter.web => u.app?.platform == DevicePlatform.web,
    };
    final tag = query.tag?.toLowerCase();
    // Sorted as adminListUsers sorts: missing values last, ties by name.
    Comparable<Object>? key(AdminUserRow u) => switch (query.sort) {
      AdminUserSort.name => u.displayName.toLowerCase(),
      AdminUserSort.email => u.email?.toLowerCase(),
      AdminUserSort.status => switch (u.status) {
        UserStatus.active => 0,
        UserStatus.provisioned => 1,
        UserStatus.disabled => 2,
      },
      AdminUserSort.joined => u.createdAt?.millisecondsSinceEpoch,
      AdminUserSort.lastActive => u.lastActiveAt?.millisecondsSinceEpoch,
      // Android, iOS, then Web, and versions and builds as numbers (#169).
      AdminUserSort.app => switch (u.app) {
        null => null,
        final app => [
          const {
            DevicePlatform.android: '0',
            DevicePlatform.ios: '1',
            DevicePlatform.web: '2',
          }[app.platform]!,
          ...[
            ...app.version.split('.'),
            '0',
            '0',
            '0',
          ].take(4).map((p) => p.padLeft(6, '0')),
          app.build.padLeft(10, '0'),
        ].join(),
      },
      // Untagged last, as the server sorts them (#203).
      AdminUserSort.tags =>
        u.tags.isEmpty ? null : u.tags.map((x) => x.toLowerCase()).join(','),
    };
    int compare(AdminUserRow a, AdminUserRow b) {
      final byKey = _byKey(key(a), key(b), ascending: query.ascending);
      return byKey != 0
          ? byKey
          : a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
    }

    return _page(
      [
        for (final u in users)
          if ((u.displayName.toLowerCase().startsWith(q) ||
                  (u.email ?? '').toLowerCase().startsWith(q)) &&
              matches(u) &&
              (tag == null || u.tags.any((x) => x.toLowerCase() == tag)))
            u,
      ]..sort(compare),
      after,
    );
  }

  @override
  Future<AdminUserDetail> user(UserId uid) async {
    final known = userDetails[uid.value];
    if (known != null) return known;
    final row = users.where((u) => u.uid == uid).firstOrNull;
    if (row == null) throw const NotFound();
    return AdminUserDetail(user: row);
  }

  void _updateUser(UserId uid, AdminUserRow Function(AdminUserRow) f) {
    final i = users.indexWhere((u) => u.uid == uid);
    if (i >= 0) users[i] = f(users[i]);
    final d = userDetails[uid.value];
    if (d != null) userDetails[uid.value] = d.copyWith(user: f(d.user));
  }

  @override
  Future<({UserId uid, bool emailBlocked})> createUser({
    required String email,
    required String displayName,
    GroupId? groupId,
    MemberRole? role,
  }) async {
    await _act(
      'create $email $displayName ${groupId?.value ?? ''} ${role?.value ?? ''}'
          .trim(),
    );
    final uid = UserId('new-${users.length}');
    users.add(
      AdminUserRow(
        uid: uid,
        displayName: displayName,
        email: email,
        status: UserStatus.provisioned,
      ),
    );
    return (
      uid: uid,
      emailBlocked: blocked.entries.any((e) => e.pattern == email),
    );
  }

  @override
  Future<void> renameUser(UserId uid, String displayName) async {
    await _act('rename ${uid.value} $displayName');
    _updateUser(uid, (u) => u.copyWith(displayName: displayName));
  }

  @override
  Future<void> addUserToGroup(UserId uid, GroupId groupId, MemberRole role) =>
      _act('addToTeam ${uid.value} ${groupId.value} ${role.value}');

  @override
  Future<void> setUserDisabled(UserId uid, {required bool disabled}) async {
    await _act('disable ${uid.value} $disabled');
    _updateUser(
      uid,
      (u) => u.copyWith(
        status: disabled ? UserStatus.disabled : UserStatus.active,
      ),
    );
  }

  @override
  Future<void> revokeSessions(UserId uid) => _act('signOut ${uid.value}');

  @override
  Future<void> sendPasswordReset(UserId uid) => _act('reset ${uid.value}');

  @override
  Future<void> deleteUser(UserId uid) async {
    await _act('deleteUser ${uid.value}');
    // Gone from the list, as the server's delete takes the account away.
    users.removeWhere((u) => u.uid == uid);
    userDetails.remove(uid.value);
  }

  @override
  Future<void> setSuperAdmin(UserId uid, {required bool superAdmin}) async {
    await _act('superAdmin ${uid.value} $superAdmin');
    _updateUser(uid, (u) => u.copyWith(superAdmin: superAdmin));
  }

  @override
  Future<AdminPage<AdminReport>> listReports(
    ReportStatus status, {
    PageCursor? after,
    int limit = adminPageSize,
  }) async {
    _read();
    return _page([
      for (final r in reports)
        if (r.status == status) r,
    ], after);
  }

  @override
  Future<void> resolveReport(
    String reportId,
    AdminReportAction action,
    String note,
  ) async {
    await _act('resolve $reportId ${action.name} $note');
    final i = reports.indexWhere((r) => r.id == reportId);
    if (i >= 0) {
      reports[i] = reports[i].copyWith(
        status: action == AdminReportAction.dismiss
            ? ReportStatus.dismissed
            : ReportStatus.actioned,
        note: note,
      );
    }
  }

  @override
  Future<AdminPage<AuditEntry>> auditLog(
    AuditFilter filter, {
    PageCursor? after,
    int limit = adminPageSize,
  }) async {
    _read();
    auditFilters.add(filter);
    // Sorted as adminListAudit sorts (Who by uid here); ties newest first.
    Comparable<Object>? key(AuditEntry e) => switch (filter.sort) {
      AuditSort.when => e.createdAt?.millisecondsSinceEpoch,
      AuditSort.who => e.actorId.toLowerCase(),
      AuditSort.action => e.action.toLowerCase(),
      AuditSort.team => e.groupId?.value.toLowerCase(),
      AuditSort.target => '${e.targetType} ${e.targetId}'.toLowerCase(),
    };
    int newest(AuditEntry a, AuditEntry b) => (b.createdAt ?? DateTime(2000))
        .compareTo(a.createdAt ?? DateTime(2000));
    return _page(
      [
        for (final e in audit)
          if ((filter.actorId == null || e.actorId == filter.actorId) &&
              (filter.action == null || e.action == filter.action) &&
              (filter.groupId == null || e.groupId == filter.groupId))
            e,
      ]..sort((a, b) {
        final byKey = _byKey(key(a), key(b), ascending: filter.ascending);
        return byKey != 0 ? byKey : newest(a, b);
      }),
      after,
    );
  }

  @override
  Future<AdminPage<EmailFailure>> emailFailures({
    PageCursor? after,
    int limit = emailFailurePageSize,
  }) async {
    _read();
    await emailProblemsGate?.future;
    final start = after == null ? 0 : after.handle as int;
    final end = (start + limit).clamp(0, emailProblems.length);
    return (
      items: emailProblems.sublist(start, end),
      next: end < emailProblems.length ? PageCursor(end) : null,
    );
  }

  /// The addresses never emailed (ADMIN-21, #215), as the server keeps
  /// them: super admins' own, newest first, and what's always blocked.
  BlockedEmails blocked = const BlockedEmails(
    always: [
      BlockedEmail(pattern: '*example.com'),
      BlockedEmail(pattern: '*test'),
    ],
  );

  /// Set to have the next entry asked about first, as `common-domain`.
  bool blockAsks = false;

  @override
  Future<BlockedEmails> blockedEmails() async {
    _read();
    return blocked;
  }

  /// Blocks [typed] as it is, as `block *@rival.com`, or `block! gmail.com`
  /// once they're [sure]. The server is what reads and checks it: set
  /// [failWith] to have it refused.
  @override
  Future<({String pattern, BlockedEmails list})> blockEmail(
    String typed, {
    bool sure = false,
  }) async {
    if (blockAsks && !sure) throw const ActionRefused('common-domain');
    await _act('block${sure ? '!' : ''} $typed');
    blocked = blocked.copyWith(
      entries: [
        BlockedEmail(
          pattern: typed,
          by: UserId(killSwitchBy),
          at: DateTime.now(),
        ),
        ...blocked.entries,
      ],
    );
    return (pattern: typed, list: blocked);
  }

  @override
  Future<BlockedEmails> unblockEmail(String pattern) async {
    await _act('unblock $pattern');
    return blocked = blocked.copyWith(
      entries: [
        for (final e in blocked.entries)
          if (e.pattern != pattern) e,
      ],
    );
  }

  @override
  Future<EmailFailure?> emailFailure(String id) async {
    _read();
    return emailProblems.where((f) => f.id == id).firstOrNull;
  }

  AppConfig _config;
  final _configChanges = StreamController<AppConfig>.broadcast();

  /// Replaces `config/app` and tells anyone watching, like a server write.
  set config(AppConfig value) {
    _config = value;
    _configChanges.add(value);
  }

  AppConfig get config => _config;

  @override
  Stream<AppConfig> watchConfig() async* {
    yield _config;
    yield* _configChanges.stream;
  }

  /// The settings saved, in order.
  final List<AppConfig> savedConfigs = [];

  /// How many teams a save moves to the storage default.
  int teamsMoved = 0;

  @override
  Future<int> updateConfig(AppConfig config) async {
    await _act('updateConfig');
    savedConfigs.add(config);
    this.config = config;
    return teamsMoved;
  }

  /// The Boot Camp Mix changes saved, as (scheme, theme), in order (#88).
  final List<(TeamScheme, CampTheme)> savedCampThemes = [];

  @override
  Future<void> saveCampTheme(TeamScheme scheme, CampTheme theme) async {
    await _act('saveCampTheme');
    savedCampThemes.add((scheme, theme));
    config = _config.copyWith(
      campThemes: {..._config.campThemes, scheme: theme},
    );
  }

  /// The Boot Camp Mix schemes put back as they ship, in order (#88).
  final List<TeamScheme> resetCampThemes = [];

  @override
  Future<void> resetCampTheme(TeamScheme scheme) async {
    await _act('resetCampTheme');
    resetCampThemes.add(scheme);
    config = _config.copyWith(
      campThemes: {..._config.campThemes}..remove(scheme),
    );
  }

  /// The minimum app versions and what each may be set to (ADMIN-13).
  MinVersionSettings minVersionsValue = const MinVersionSettings();

  /// Every save of the minimum versions, in order.
  final List<Map<DevicePlatform, String>> savedMinVersions = [];

  @override
  Future<MinVersionSettings> minVersions() async {
    _read();
    return minVersionsValue;
  }

  @override
  Future<MinVersionSettings> setMinVersions(
    Map<DevicePlatform, String> versions,
  ) async {
    await _act('setMinVersions');
    savedMinVersions.add(versions);
    return minVersionsValue = minVersionsValue.copyWith(versions: versions);
  }

  /// The dues tags saved, in order (#176).
  final List<DueTagSettings> savedDueTags = [];

  @override
  Future<void> saveDueTags(DueTagSettings tags) async {
    await _act('saveDueTags');
    savedDueTags.add(tags);
    config = _config.copyWith(dueTags: tags);
  }

  /// Every save of a scheme's custom colors, in order (#128).
  final List<(TeamScheme, CampCustomColors)> savedCustomColors = [];

  @override
  Future<void> saveCampCustomColors(
    TeamScheme scheme,
    CampCustomColors colors,
  ) async {
    await _act('saveCampCustomColors');
    savedCustomColors.add((scheme, List.of(colors)));
    config = _config.copyWith(
      campCustomColors: {
        ..._config.campCustomColors,
        scheme: List.unmodifiable(colors),
      }..removeWhere((_, slots) => slots.every((c) => c == null)),
    );
  }
}

/// Google sign-in that fails offline the first time, then works (AUTH
/// edge cases: Retry).
class OfflineOnceAuth extends FakeAuthRepository {
  int googleAttempts = 0;

  @override
  Future<void> signInWithGoogle() async {
    if (++googleAttempts == 1) throw const Offline('network-request-failed');
    await super.signInWithGoogle();
  }
}

/// Every sign-in is refused: the account is disabled (AUTH-11).
class DisabledAuth extends FakeAuthRepository {
  @override
  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async => throw const PermissionDenied('user-disabled');
}

/// Google finds an existing account for the same email, so a sign-in
/// link goes out instead of merging (AUTH-7).
class ExistingAccountAuth extends FakeAuthRepository {
  @override
  Future<void> signInWithGoogle() async {
    await sendSignInLink(FakeAuthRepository.knownEmail);
    throw const AccountExistsWithOtherMethod(FakeAuthRepository.knownEmail);
  }
}

/// The phone's photo library (CHAT-3): what was saved, by name.
class FakePhotoSaver implements PhotoSaver {
  final List<String> saved = [];

  /// What was saved, byte for byte.
  final List<Uint8List> bytes = [];

  @override
  bool get available => true;

  @override
  Future<bool> saveImage(Uint8List bytes, {required String name}) async {
    saved.add(name);
    this.bytes.add(bytes);
    return true;
  }
}

/// Players whose adds by email are refused with [failure] (SAFE-5).
class RefusingPlayerRepository extends FakePlayerRepository {
  new(this.failure, [super.players]);

  final AppFailure failure;

  @override
  Future<int> addPlayers(GroupId groupId, List<NewPlayer> players) async =>
      throw failure;

  @override
  Future<GuardianInvite> inviteGuardian(
    GroupId groupId,
    PlayerId playerId, {
    required String email,
    String? name,
  }) async => throw failure;

  @override
  Future<void> addTeamMemberAsGuardian(
    GroupId groupId,
    PlayerId playerId,
    UserId uid,
  ) async => throw failure;

  @override
  Future<ClaimOutcome> claimPlayer(
    GroupId groupId,
    PlayerId playerId,
    PlayerRelation relation, {
    GuardianTitle title = GuardianTitle.guardian,
  }) async => throw failure;

  @override
  Future<PlayerStatus> proposePlayer(
    GroupId groupId, {
    required String name,
    required PlayerRelation relation,
    GuardianTitle title = GuardianTitle.guardian,
    String? jerseyNumber,
    String? dateOfBirth,
  }) async => throw failure;

  @override
  Future<void> resolvePlayerClaim(
    GroupId groupId,
    PlayerId playerId,
    UserId uid, {
    required bool approve,
  }) async => throw failure;

  @override
  Future<bool> resolvePendingPlayer(
    GroupId groupId,
    PlayerId playerId, {
    required bool approve,
  }) async => throw failure;
}

/// Records each claim and pending-player decision at once, as the fake
/// does, but holds its answer until [release], the way a server's cold
/// start does (PLAYER-4).
class HeldPlayerRepository extends FakePlayerRepository {
  new([super.players]);

  final _held = Completer<void>();

  /// Answers the decisions held so far, and every one after.
  void release() => _held.complete();

  @override
  Future<void> resolvePlayerClaim(
    GroupId groupId,
    PlayerId playerId,
    UserId uid, {
    required bool approve,
  }) async {
    await super.resolvePlayerClaim(groupId, playerId, uid, approve: approve);
    await _held.future;
  }

  @override
  Future<bool> resolvePendingPlayer(
    GroupId groupId,
    PlayerId playerId, {
    required bool approve,
  }) async {
    final linked = await super.resolvePendingPlayer(
      groupId,
      playerId,
      approve: approve,
    );
    await _held.future;
    return linked;
  }
}

/// Photos pasted or dropped onto the page (CHAT-2, SPEC §4.2), sent by the
/// test.
class FakePhotoDrops implements PhotoDrops {
  final _photos = StreamController<List<PickedPhoto>>.broadcast();
  final _dragging = StreamController<bool>.broadcast();

  @override
  Stream<List<PickedPhoto>> get photos => _photos.stream;

  @override
  Stream<bool> get dragging => _dragging.stream;

  /// Pastes or drops [list].
  void drop(List<PickedPhoto> list) => _photos.add(list);

  /// Files start or stop being dragged over the page.
  void drag({required bool on}) => _dragging.add(on);
}

/// Imports in memory (SPEC §6.15): answers previews with [preview] and
/// imports with [imported], or fails with [failure]; records each call.
class FakeImportRepository implements ImportRepository {
  new({EventImportResult? preview, EventImportResult? imported, this.failure})
    : preview = preview ?? sampleImport,
      imported = imported ?? (preview ?? sampleImport);

  EventImportResult preview;
  EventImportResult imported;
  AppFailure? failure;

  /// "preview link webcal://x past=false", "import file 120 chars
  /// past=true", "teamreach preview link …", "google preview link …",
  /// "import groupme events 3 past=false", "check messages 250", "import
  /// documents 2".
  final List<String> calls = [];

  /// What the server holds, by source ID: messages and documents imported.
  final Map<String, ChatImportMessage> messages = {};
  final Map<String, ChatImportDocument> documents = {};

  /// Files uploaded: path → size.
  final Map<String, int> uploads = {};

  /// The team's free space for uploads; null for plenty.
  int? roomBytes;

  @override
  Future<EventImportResult> importEvents(
    GroupId groupId, {
    required ImportSource source,
    required bool includePast,
    required bool dryRun,
    String? url,
    String? ics,
    List<ListedEvent>? events,
  }) async {
    final from = url != null
        ? 'link $url'
        : ics != null
        ? 'file ${ics.length} chars'
        : 'groupme events ${events!.length}';
    // Calendar apps other than GameChanger say which they are.
    final app = switch (source) {
      ImportSource.teamreach ||
      ImportSource.google ||
      ImportSource.teamsnap => '${source.value} ',
      _ => '',
    };
    calls.add('$app${dryRun ? 'preview' : 'import'} $from past=$includePast');
    if (failure case final f?) throw f;
    return dryRun ? preview : imported;
  }

  @override
  Future<ChatImportResult> importMessages(
    GroupId groupId, {
    required ImportSource source,
    required List<ChatImportMessage> messages,
    bool check = false,
  }) async {
    calls.add('${check ? 'check' : 'import'} messages ${messages.length}');
    if (failure case final f?) throw f;
    final existing = {
      for (final m in messages)
        if (this.messages.containsKey(m.sourceId)) m.sourceId,
    };
    if (check) {
      return ChatImportResult(
        added: messages.length - existing.length,
        alreadyImported: existing.length,
        existing: existing,
      );
    }
    var added = 0;
    var missing = 0;
    for (final m in messages) {
      if (existing.contains(m.sourceId)) continue;
      missing += m.photos.where((p) => !uploads.containsKey(p.path)).length;
      this.messages[m.sourceId] = m;
      added++;
    }
    return ChatImportResult(
      added: added,
      alreadyImported: existing.length,
      missing: missing,
    );
  }

  @override
  Future<ChatImportResult> importDocuments(
    GroupId groupId, {
    required ImportSource source,
    required List<ChatImportDocument> documents,
    bool check = false,
  }) async {
    calls.add('${check ? 'check' : 'import'} documents ${documents.length}');
    if (failure case final f?) throw f;
    final existing = {
      for (final d in documents)
        if (this.documents.containsKey(d.sourceId)) d.sourceId,
    };
    if (check) {
      return ChatImportResult(
        added: documents.length - existing.length,
        alreadyImported: existing.length,
        existing: existing,
      );
    }
    var added = 0;
    var missing = 0;
    for (final d in documents) {
      if (existing.contains(d.sourceId)) continue;
      if (!uploads.containsKey(d.path)) {
        missing++;
        continue;
      }
      this.documents[d.sourceId] = d;
      added++;
    }
    return ChatImportResult(
      added: added,
      alreadyImported: existing.length,
      missing: missing,
    );
  }

  @override
  Future<void> upload(String path, Uint8List bytes, String contentType) async {
    final used = uploads.values.fold(0, (a, b) => a + b);
    if (roomBytes case final room? when used + bytes.length > room) {
      throw const StorageFull('upload-refused');
    }
    uploads[path] = bytes.length;
  }

  @override
  Future<({int width, int height})> imageSize(Uint8List bytes) async =>
      (width: 4, height: 3);
}

/// A preview of a short GameChanger season.
final sampleImport = EventImportResult(
  added: 3,
  alreadyImported: 1,
  past: 2,
  skippedCount: 1,
  first: DateTime.utc(2030, 10, 14, 23),
  last: DateTime.utc(2030, 10, 24, 16),
  skipped: const [
    SkippedImport(title: 'vs. Hawks', reason: ImportSkipReason.canceled),
  ],
  sample: [
    ImportedEventSample(
      title: 'Practice',
      type: EventType.practice,
      allDay: false,
      start: DateTime.utc(2030, 10, 14, 23),
      timeZone: 'America/Chicago',
      place: '123 Main St',
    ),
    ImportedEventSample(
      title: 'vs. Eagles',
      type: EventType.game,
      allDay: false,
      start: DateTime.utc(2030, 10, 17, 15),
      timeZone: 'America/Chicago',
      place: 'Riverside Park, 100 River Rd',
    ),
    ImportedEventSample(
      title: 'Season kickoff BBQ',
      type: EventType.social,
      allDay: true,
      start: DateTime.utc(2030, 10, 26, 5),
      startDate: '2030-10-26',
      timeZone: 'America/Chicago',
      place: '',
    ),
  ],
);

/// Plays kept in memory, live, as Firestore keeps them (SPEC §6.16).
class FakePlayRepository implements PlayRepository {
  new([List<Play>? plays]) : plays = plays ?? [];

  final List<Play> plays;
  final _changes = StreamController<void>.broadcast();
  int _next = 1;

  /// "create Bunt defense", "update p1 Squeeze", "delete p1".
  final List<String> calls = [];

  AppFailure? failure;

  Stream<T> _live<T>(T Function() read) async* {
    yield read();
    await for (final _ in _changes.stream) {
      yield read();
    }
  }

  @override
  Stream<List<Play>> watchPlays(GroupId groupId) => _live(
    () => plays.where((p) => p.groupId == groupId).toList()
      ..sort(
        (a, b) =>
            (b.updatedAt ?? DateTime(0)).compareTo(a.updatedAt ?? DateTime(0)),
      ),
  );

  @override
  Stream<Play?> watchPlay(PlayId id) =>
      _live(() => plays.where((p) => p.id == id).firstOrNull);

  @override
  Future<PlayId> create(GroupId groupId, UserId uid, PlayDraft draft) async {
    calls.add('create ${draft.title}');
    if (failure case final f?) throw f;
    final id = PlayId('p${_next++}');
    plays.add(
      Play(
        id: id,
        groupId: groupId,
        board: draft.board,
        variant: draft.variant,
        title: draft.title,
        note: draft.note,
        steps: draft.steps,
        createdBy: uid.value,
        updatedAt: DateTime.now(),
      ),
    );
    _changes.add(null);
    return id;
  }

  @override
  Future<void> update(PlayId id, PlayDraft draft) async {
    calls.add('update ${id.value} ${draft.title}');
    if (failure case final f?) throw f;
    final i = plays.indexWhere((p) => p.id == id);
    plays[i] = plays[i].copyWith(
      title: draft.title,
      note: draft.note,
      steps: draft.steps,
      updatedAt: DateTime.now(),
    );
    _changes.add(null);
  }

  @override
  Future<void> delete(PlayId id) async {
    calls.add('delete ${id.value}');
    plays.removeWhere((p) => p.id == id);
    _changes.add(null);
  }

  /// Plays shared with other teams (#141), by code. A test adds one to
  /// stand for another coach's, or a null one for a code that's past its
  /// days.
  final Map<String, SharedPlay?> shares = {};

  /// The code the next share gets.
  String nextCode = 'ABCDE23456';

  @override
  Future<String> share(Play play, UserId uid, String byName) async {
    calls.add('share ${play.id.value} by $byName');
    if (failure case final f?) throw f;
    shares[nextCode] = (
      code: nextCode,
      play: shareablePlay(play),
      sharedByName: byName,
      expiresAt: DateTime.now().add(const Duration(days: Limits.playShareDays)),
    );
    return nextCode;
  }

  @override
  Future<SharedPlay?> shared(String code) async {
    calls.add('shared $code');
    if (failure case final f?) throw f;
    return shares[code];
  }
}

/// Google's place search in memory (#145, #164): answers every search
/// with [places] (a search for addresses, with the street addresses
/// among them), or with [failure], and notes what was typed, where it was
/// asked near, and which were for addresses.
class FakePlaceSearchRepository implements PlaceSearchRepository {
  new([List<FoundPlace>? places]) : places = places ?? [];

  List<FoundPlace> places;
  AppFailure? failure;

  @override
  bool canSearch = true;

  /// What was typed, search by search.
  final List<String> asked = [];

  /// Where each search was asked near.
  final List<Near?> nears = [];

  /// What was typed in each search for addresses.
  final List<String> askedAddresses = [];

  @override
  Future<List<FoundPlace>> search(
    String typed, {
    Near? near,
    bool addresses = false,
  }) async {
    asked.add(typed);
    nears.add(near);
    if (addresses) askedAddresses.add(typed);
    if (failure case final f?) throw f;
    return [
      for (final p in places)
        if (!addresses || p.isAddress) p,
    ];
  }

  /// The address Google has for each place ID (#165); none for the rest.
  final Map<String, PlaceAddress> addresses = {};

  /// Set to fail the address lookups.
  AppFailure? addressFailure;

  /// The place IDs whose address was asked for, lookup by lookup.
  final List<String> lookedUp = [];

  @override
  Future<PlaceAddress?> addressOf(String placeId) async {
    lookedUp.add(placeId);
    if (addressFailure case final f?) throw f;
    return addresses[placeId];
  }
}

/// The device's location in memory (#164): [access] says whether it may
/// be asked, [at] is where it is once allowed, and [asks] counts the
/// system's question. Allowing sets [access] to allowed, as the system
/// does.
class FakeDeviceLocation implements DeviceLocation {
  new({this.granted = LocationAccess.canAsk, this.at, this.allows = true});

  LocationAccess granted;

  /// Where the device is; null when it can't be found.
  Near? at;

  /// Whether the person says yes when asked.
  bool allows;
  int asks = 0;

  @override
  Future<LocationAccess> access() async => granted;

  @override
  Future<Near?> ask() async {
    if (granted == LocationAccess.no) return null;
    if (granted == LocationAccess.canAsk) {
      asks++;
      if (!allows) return null;
      granted = LocationAccess.allowed;
    }
    return at;
  }

  @override
  Future<Near?> where() async => granted == LocationAccess.allowed ? at : null;
}

/// Dues in memory (DUES-1 to DUES-3), live, as Firestore would stream them;
/// it records each write. watchMine returns only the payers' own charges,
/// as the rules let a member read.
class FakeDuesRepository implements DuesRepository {
  final List<Due> dues = [];
  final List<DueCharge> charges = [];
  DuesPayments payments = const DuesPayments();
  final List<String> calls = [];

  /// Each create's requestId, in order.
  final List<String?> requestIds = [];

  /// Set to hold how to pay loading, or to make it fail, until it emits.
  Stream<DuesPayments>? paymentsStream;

  /// Set to refuse writes, as the rules or the callables would.
  AppFailure? failWrites;

  /// Set to make the reads fail, as when offline or refused.
  bool failReads = false;
  final _changes = StreamController<void>.broadcast();
  int _next = 0;

  void _changed() => _changes.add(null);

  Stream<T> _live<T>(T Function() read) async* {
    if (failReads) throw const PermissionDenied('reads');
    yield read();
    await for (final _ in _changes.stream) {
      yield read();
    }
  }

  @override
  Stream<List<Due>> watchDues(GroupId groupId) => _live(
    () => [
      for (final d in dues.reversed)
        if (d.groupId == groupId) d,
    ],
  );

  @override
  Stream<List<DueCharge>> watchDueCharges(GroupId groupId, String dueId) =>
      _live(
        () => [
          for (final c in charges)
            if (c.groupId == groupId && c.dueId == dueId) c,
        ],
      );

  @override
  Stream<List<DueCharge>> watchMine(GroupId groupId, List<DuePayer> payers) =>
      _live(
        () => [
          for (final c in charges)
            if (c.groupId == groupId &&
                payers.any(
                  (p) => p.id == c.participantId && p.type == c.participantType,
                ))
              c,
        ],
      );

  @override
  Stream<DuesPayments> watchPayments(GroupId groupId) =>
      paymentsStream ?? _live(() => payments);

  void _check() {
    final f = failWrites;
    if (f != null) throw f;
  }

  @override
  Future<void> create(
    GroupId groupId, {
    required String title,
    required int amountCents,
    required String? dueOn,
    required String note,
    required List<DuePayer> payers,
    String? requestId,
  }) async {
    // Every try, the ones that fail too.
    requestIds.add(requestId);
    _check();
    final id = 'd${_next++}';
    calls.add('create $title $amountCents ${payers.length}');
    dues.add(
      Due(
        id: id,
        groupId: groupId,
        title: title.trim(),
        amountCents: amountCents,
        dueOn: dueOn,
        note: note.trim(),
        createdBy: 'coach',
      ),
    );
    for (final p in payers) {
      charges.add(
        DueCharge(
          id: '${id}_${p.id}',
          groupId: groupId,
          dueId: id,
          title: title.trim(),
          amountCents: amountCents,
          dueOn: dueOn,
          note: note.trim(),
          participantType: p.type,
          participantId: p.id,
          participantName: p.name,
        ),
      );
    }
    _changed();
  }

  @override
  Future<void> edit(
    Due due, {
    required String title,
    required int amountCents,
    required String? dueOn,
    required String note,
    List<DuePayer> add = const [],
  }) async {
    _check();
    calls.add(
      'edit ${due.id} $title $amountCents'
      '${add.isEmpty ? '' : ' +${[for (final p in add) p.id].join(',')}'}',
    );
    // As the server does: each share's amount is the due's less what was
    // waived for them (#175), never below what they paid or nothing.
    if (charges.any(
      (c) =>
          c.dueId == due.id &&
          amountCents - c.waivedCents < math.max(c.paidCents, 1),
    )) {
      throw const InvalidInput('due-amount-below-paid');
    }
    final i = dues.indexWhere((d) => d.id == due.id);
    dues[i] = due.copyWith(
      title: title.trim(),
      amountCents: amountCents,
      dueOn: dueOn,
      note: note.trim(),
    );
    for (var j = 0; j < charges.length; j++) {
      final c = charges[j];
      if (c.dueId == due.id) {
        charges[j] = c.copyWith(
          title: title.trim(),
          amountCents: amountCents - c.waivedCents,
          dueOn: dueOn,
          note: note.trim(),
        );
      }
    }
    for (final p in add) {
      if (charges.any((c) => c.dueId == due.id && c.participantId == p.id)) {
        continue;
      }
      charges.add(
        DueCharge(
          id: '${due.id}_${p.id}',
          groupId: due.groupId,
          dueId: due.id,
          title: title.trim(),
          amountCents: amountCents,
          dueOn: dueOn,
          note: note.trim(),
          participantType: p.type,
          participantId: p.id,
          participantName: p.name,
        ),
      );
    }
    _changed();
  }

  @override
  Future<void> remove(Due due) async {
    _check();
    calls.add('remove ${due.id}');
    dues.removeWhere((d) => d.id == due.id);
    charges.removeWhere((c) => c.dueId == due.id);
    _changed();
  }

  /// How many people the next [remind] says it told.
  int reminds = 1;

  /// The day [remind] marks, as the server does.
  String remindDay = '2026-11-10';

  @override
  Future<int> remind(Due due) async {
    calls.add('remind ${due.id}');
    _check();
    final i = dues.indexWhere((d) => d.id == due.id);
    if (dues[i].remindedOn == remindDay) {
      throw const InvalidInput('already-reminded');
    }
    if (reminds == 0) return 0;
    dues[i] = dues[i].copyWith(remindedOn: remindDay);
    _changed();
    return reminds;
  }

  /// Changes the charge [charge] names, as it is now, the way the app's
  /// transaction does: a refusal throws [InvalidInput] naming it.
  void _change(DueCharge charge, DueCharge Function(DueCharge now) change) {
    final i = charges.indexWhere((c) => c.id == charge.id);
    if (i < 0) throw const NotFound();
    try {
      charges[i] = change(charges[i]);
    } on DuePaymentRefusal catch (e) {
      throw InvalidInput(e.name);
    }
    _changed();
  }

  static DueCharge _applied(DueCharge now, DueChargePayments next) =>
      now.copyWith(
        payments: next.payments,
        recordedCents: next.paidCents,
        status: next.status,
        paidAt: next.status == DueStatus.paid
            ? (now.paidAt ?? DateTime(2026, 11, 6))
            : null,
      );

  @override
  Future<void> recordPayment(
    DueCharge charge, {
    required String id,
    required String paidOn,
    required UserId by,
    int? amountCents,
    String note = '',
    bool ledger = false,
  }) async {
    _check();
    calls.add(
      'pay ${charge.id} ${amountCents ?? 'rest'}'
      '${note.isEmpty ? '' : ' $note'}'
      '${ledger ? ' +ledger' : ''}',
    );
    _change(
      charge,
      (now) => _applied(
        now,
        addDuePayment(
          now,
          DuePayment(
            id: id,
            amountCents: amountCents ?? now.owedCents,
            paidOn: paidOn,
            by: by.value,
            note: note.trim(),
          ),
        ),
      ),
    );
  }

  @override
  Future<void> addToLedger(
    DueCharge charge,
    String paymentId, {
    required UserId by,
  }) async {
    _check();
    calls.add('ledger ${charge.id} $paymentId');
  }

  @override
  Future<void> undoPayment(
    DueCharge charge,
    String paymentId, {
    required UserId by,
  }) async {
    _check();
    calls.add('undo ${charge.id} $paymentId');
    _change(charge, (now) => _applied(now, removeDuePayment(now, paymentId)));
  }

  static DueCharge _waived(DueCharge now, DueChargeWaivers next) =>
      now.copyWith(
        waivers: next.waivers,
        waivedCents: next.waivedCents,
        amountCents: next.amountCents,
        status: next.status,
        paidAt: next.status == DueStatus.paid ? now.paidAt : null,
      );

  @override
  Future<void> waivePart(
    DueCharge charge, {
    required String id,
    required int amountCents,
    required String waivedOn,
    required UserId by,
    String note = '',
  }) async {
    _check();
    calls.add(
      'waive part ${charge.id} $amountCents'
      '${note.isEmpty ? '' : ' $note'}',
    );
    _change(
      charge,
      (now) => _waived(
        now,
        addDueWaiver(
          now,
          DueWaiver(
            id: id,
            amountCents: amountCents,
            waivedOn: waivedOn,
            by: by.value,
            note: note.trim(),
          ),
        ),
      ),
    );
  }

  @override
  Future<void> undoWaiver(
    DueCharge charge,
    String waiverId, {
    required UserId by,
  }) async {
    _check();
    calls.add('undo waiver ${charge.id} $waiverId');
    _change(charge, (now) => _waived(now, removeDueWaiver(now, waiverId)));
  }

  @override
  Future<void> setStatus(
    DueCharge charge,
    DueStatus status, {
    required UserId by,
  }) async {
    _check();
    calls.add('status ${charge.id} ${status.value}');
    _change(charge, (now) {
      final next = status == DueStatus.owed && now.status == DueStatus.waived
          ? unwaivedStatus(now)
          : status;
      return now.copyWith(
        status: next,
        paidAt: next == DueStatus.paid ? DateTime(2026, 11, 6) : null,
      );
    });
  }

  @override
  Future<void> savePayments(
    GroupId groupId,
    DuesPayments payments, {
    required UserId by,
  }) async {
    _check();
    calls.add('payments');
    this.payments = payments.copyWith(updatedBy: by.value);
    _changed();
  }

  /// Each team's Dues Admins (DUES-6); a person's own teams are the ones
  /// that list them.
  final Map<GroupId, List<UserId>> duesAdmins = {};

  @override
  Stream<Set<GroupId>> watchMyDuesAdmin(UserId uid) => _live(
    () => {
      for (final MapEntry(:key, :value) in duesAdmins.entries)
        if (value.contains(uid)) key,
    },
  );

  @override
  Stream<List<UserId>> watchDuesAdmins(GroupId groupId) =>
      _live(() => List.of(duesAdmins[groupId] ?? const []));

  @override
  Future<void> setDuesAdmin(
    GroupId groupId,
    UserId uid, {
    required bool on,
  }) async {
    _check();
    calls.add('duesAdmin ${uid.value} $on');
    final list = duesAdmins.putIfAbsent(groupId, () => [])..remove(uid);
    if (on) list.add(uid);
    _changed();
  }
}

/// How the admin lists compare one column's values, as the server does:
/// missing values last either way.
int _byKey(
  Comparable<Object>? a,
  Comparable<Object>? b, {
  required bool ascending,
}) => a == null || b == null
    ? (a == null ? (b == null ? 0 : 1) : -1)
    : a.compareTo(b) * (ascending ? 1 : -1);

/// The ledger in memory (LEDGER-1 to LEDGER-6): lines, treasurers, my own
/// records, and receipts' bytes, with each write in [calls].
class FakeLedgerRepository implements LedgerRepository {
  final List<LedgerEntry> entries = [];

  /// The team's treasurers, by team.
  final Map<GroupId, List<LedgerTreasurer>> treasurers = {};

  /// My own records: where I'm a treasurer.
  Map<GroupId, LedgerLevel> mine = {};

  /// The server's summaries, by team; one is made from [entries] when a
  /// team has none here.
  final Map<GroupId, LedgerSummary> summaries = {};

  /// What's unpaid across a team's dues, kept beside the balance (DUES-6,
  /// LEDGER-1), for a summary made from [entries].
  final Map<GroupId, int> duesUnpaid = {};

  /// The payments in the ledger, by share.
  final Map<String, Set<String>> duesLines = {};
  final Map<String, Uint8List> files = {};
  final List<String> calls = [];

  /// Set to refuse writes, as the rules or the callable would.
  AppFailure? failWrites;

  /// Set to make the reads fail.
  bool failReads = false;
  final _changes = StreamController<void>.broadcast();
  int _next = 0;

  void _changed() => _changes.add(null);

  Stream<T> _live<T>(T Function() read) async* {
    if (failReads) throw const PermissionDenied('reads');
    yield read();
    await for (final _ in _changes.stream) {
      yield read();
    }
  }

  void _check() {
    if (failWrites case final f?) throw f;
  }

  @override
  Stream<Map<GroupId, LedgerLevel>> watchMyAccess(UserId uid) =>
      _live(() => Map.of(mine));

  @override
  Stream<List<LedgerTreasurer>> watchTreasurers(GroupId groupId) =>
      _live(() => List.of(treasurers[groupId] ?? const []));

  @override
  Future<void> setAccess(
    GroupId groupId,
    UserId uid,
    LedgerLevel? level,
  ) async {
    _check();
    calls.add('access ${uid.value} ${level?.value}');
    final list = treasurers.putIfAbsent(groupId, () => [])
      ..removeWhere((t) => t.uid == uid);
    if (level != null) list.add((uid: uid, level: level));
    _changed();
  }

  @override
  Stream<LedgerSummary?> watchSummary(GroupId groupId) => _live(() {
    if (summaries[groupId] case final s?) return s;
    final mine = entries.where((e) => e.groupId == groupId);
    final unpaid = duesUnpaid[groupId];
    if (mine.isEmpty && unpaid == null) return null;
    final t = ledgerTotals(mine);
    return LedgerSummary(
      inCents: t.inCents,
      outCents: t.outCents,
      balanceCents: t.inCents - t.outCents,
      entryCount: mine.where((e) => !e.removed).length,
      duesUnpaidCents: unpaid,
    );
  });

  List<LedgerEntry> _team(GroupId groupId) =>
      entries.where((e) => e.groupId == groupId).toList()
        ..sort(compareLedgerEntries);

  @override
  Stream<LedgerPage> watchFirstPage(GroupId groupId) => _live(() {
    final all = _team(groupId);
    final page = all.take(Limits.queryLimitMax).toList();
    return (
      entries: page,
      next: all.length > page.length ? PageCursor(page.length) : null,
    );
  });

  @override
  Future<LedgerPage> loadMore(GroupId groupId, PageCursor cursor) async {
    final all = _team(groupId);
    final from = cursor.handle as int;
    final page = all.skip(from).take(Limits.queryLimitMax).toList();
    final end = from + page.length;
    return (entries: page, next: all.length > end ? PageCursor(end) : null);
  }

  @override
  Future<List<LedgerEntry>> loadAll(GroupId groupId) async {
    if (failReads) throw const PermissionDenied('reads');
    return _team(groupId);
  }

  @override
  Stream<LedgerEntry?> watchEntry(String id) =>
      _live(() => entries.where((e) => e.id == id).firstOrNull);

  @override
  Stream<Set<String>> watchDuesLinePayments(GroupId groupId, String chargeId) =>
      _live(() => {...?duesLines[chargeId]});

  @override
  String newEntryId() => 'line${++_next}';

  @override
  Future<LedgerReceipt> uploadReceipt(
    GroupId groupId,
    String entryId, {
    required String fileName,
    required Uint8List bytes,
    required String contentType,
  }) async {
    _check();
    final path = 'groups/${groupId.value}/ledger/$entryId/$fileName';
    files[path] = bytes;
    calls.add('upload $path');
    return LedgerReceipt(
      path: path,
      name: fileName,
      contentType: contentType,
      sizeBytes: bytes.length,
    );
  }

  @override
  Future<Uint8List?> receiptBytes(String path) async => files[path];

  @override
  Future<void> add(LedgerEntry entry, {required UserId by}) async {
    _check();
    calls.add('add ${entry.title} ${entry.amountCents}');
    final now = DateTime(2026, 12, 3, 9);
    entries.add(
      entry.copyWith(
        createdBy: by.value,
        createdAt: now,
        updatedBy: by.value,
        updatedAt: now,
      ),
    );
    _changed();
  }

  @override
  Future<void> edit(LedgerEntry entry, {required UserId by}) async {
    _check();
    calls.add('edit ${entry.id} ${entry.title} ${entry.amountCents}');
    final i = entries.indexWhere((e) => e.id == entry.id);
    if (i < 0) throw const NotFound();
    final was = entries[i];
    entries[i] = entry.copyWith(
      source: was.source,
      createdBy: was.createdBy,
      createdAt: was.createdAt,
      updatedBy: by.value,
      updatedAt: (was.createdAt ?? DateTime(2026, 12)).add(
        const Duration(days: 2),
      ),
    );
    _changed();
  }

  @override
  Future<void> remove(LedgerEntry entry, {required UserId by}) async {
    _check();
    calls.add('remove ${entry.id}');
    final i = entries.indexWhere((e) => e.id == entry.id);
    if (i < 0) throw const NotFound();
    entries[i] = entries[i].copyWith(
      removedAt: DateTime(2026, 12, 6),
      removedBy: by.value,
    );
    _changed();
  }
}
