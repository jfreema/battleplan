import 'package:battleplan/core/camp_theme.dart';
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/kill_switches.dart';
import 'package:battleplan/core/theme_override.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/admin/domain/admin_repository.dart';
import 'package:battleplan/features/admin/domain/min_versions.dart';
import 'package:battleplan/features/chat/domain/message.dart' show PageCursor;
import 'package:battleplan/features/dues/domain/due_tags.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/groups/domain/plans.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/safety/domain/safety.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

/// The Super Admin Panel's actions, each an op of the server's one `admin`
/// callable (`functions/src/admin`, #54), plus the two collections the app
/// reads directly: `auditLogs` (super admins, ADMIN-6) and `config/app`
/// (everyone signed in, ADMIN-7). The ops send dates as ISO 8601 and page
/// with the last row's ID (`nextCursor`).
class FunctionsAdminRepository implements AdminRepository {
  new(this._db, this._functions);

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  DocumentReference<Map<String, dynamic>> get _config =>
      _db.collection(Collections.config).doc('app');

  /// Runs [op] of the `admin` callable with [data] (#54).
  Future<Map<String, dynamic>> _call(
    String op, [
    Map<String, Object?> data = const {},
    Duration? timeout,
  ]) async {
    try {
      final r = await _functions
          .httpsCallable(
            'admin',
            options: timeout == null
                ? null
                : HttpsCallableOptions(timeout: timeout),
          )
          .call<Object?>({'op': op, 'data': data});
      return _map(r.data);
    } on FirebaseFunctionsException catch (e) {
      final message = serverMessage(e.message);
      throw switch ((e.code, message)) {
        ('failed-precondition', 'last-super-admin') => LastSuperAdmin(message),
        ('failed-precondition', 'owner-must-transfer') => OwnerMustTransfer(
          message,
        ),
        ('failed-precondition', final reason?) => ActionRefused(reason),
        ('invalid-argument' || 'failed-precondition', _) => InvalidInput(
          message,
        ),
        ('permission-denied', _) => PermissionDenied(message),
        ('not-found', _) => NotFound(message),
        ('already-exists', _) => EmailAlreadyInUse(message),
        ('resource-exhausted', _) => RateLimited(message),
        ('unavailable' || 'deadline-exceeded', _) => Offline(message),
        _ => UnknownFailure('${e.code}: $message'),
      };
    }
  }

  /// A list op's rows and the cursor for the next page.
  Future<AdminPage<T>> _page<T>(
    String op,
    Map<String, Object?> data,
    T Function(Map<String, dynamic>) read, {
    PageCursor? after,
  }) async {
    final r = await _call(op, {
      ...data,
      if (after != null) 'cursor': after.handle,
    });
    final next = r['nextCursor'];
    return (
      items: [for (final row in _list(r['rows'])) read(_map(row))],
      next: next is String && next.isNotEmpty ? PageCursor(next) : null,
    );
  }

  @override
  Future<AdminPage<EmailFailure>> emailFailures({
    PageCursor? after,
    int limit = emailFailurePageSize,
  }) async {
    // Read straight from Firestore, as the audit log is: the rules let
    // only super admins list them, a page at a time.
    var q = _db
        .collection(Collections.emailFailures)
        .orderBy('createdAt', descending: true);
    if (after != null) {
      q = q.startAfterDocument(after.handle as DocumentSnapshot<Object?>);
    }
    try {
      final snap = await q.limit(limit).get();
      return (
        items: [for (final d in snap.docs) _emailFailure(d.id, d.data())],
        next: snap.docs.length < limit ? null : PageCursor(snap.docs.last),
      );
    } on FirebaseException catch (e) {
      throw _readFailure(e);
    }
  }

  @override
  Future<EmailFailure?> emailFailure(String id) async {
    try {
      final doc = await _db.collection(Collections.emailFailures).doc(id).get();
      final data = doc.data();
      return data == null ? null : _emailFailure(doc.id, data);
    } on FirebaseException catch (e) {
      throw _readFailure(e);
    }
  }

  /// A direct read's failure, as the callables' are told.
  static AppFailure _readFailure(FirebaseException e) => switch (e.code) {
    'permission-denied' => PermissionDenied(e.code),
    'unavailable' => Offline(e.code),
    _ => UnknownFailure('${e.code}: ${e.message}'),
  };

  static EmailFailure _emailFailure(String id, Map<String, dynamic> d) {
    // '' and null both mean its sender didn't know.
    String? text(Object? v) => v is String && v.isNotEmpty ? v : null;
    final uid = text(d['uid']);
    final groupId = text(d['groupId']);
    final byUid = text(d['byUid']);
    final at = d['createdAt'];
    return EmailFailure(
      id: id,
      kind: EmailFailureKind.parse(d['kind'] as String?),
      to: _str(d['to']),
      uid: uid == null ? null : UserId(uid),
      name: text(d['name']),
      groupId: groupId == null ? null : GroupId(groupId),
      teamName: text(d['teamName']),
      byUid: byUid == null ? null : UserId(byUid),
      byName: text(d['byName']),
      plain: _str(d['plain']),
      code: _str(d['code']),
      message: _str(d['message']),
      createdAt: at is Timestamp ? at.toDate() : null,
    );
  }

  @override
  Future<AdminTotals> totals() async {
    final r = await _call('dashboard');
    return AdminTotals(
      users: _int(r['users']),
      teams: _int(r['teams']),
      newTeams: _int(r['newTeams']),
      activeTeams: _int(r['activeTeams']),
      messages: _int(r['messages']),
      storageBytes: _int(r['storageBytes']),
      openReports: _int(r['openReports']),
      emailProblems: _int(r['emailProblems']),
      emailsToday: _int(r['emailsToday']),
      emailBudget: _int(r['emailBudget']),
      emailBulkLimit: _int(r['emailBulkLimit']),
      placeLookups: _int(r['placeLookups']),
      placeLookupsMax: _int(r['placeLookupsMax']),
      placeSearches: r['placeSearches'] is num
          ? _int(r['placeSearches'])
          : null,
      placeSearchesMax: _int(r['placeSearchesMax']),
      versions: r['versions'] is List
          ? [
              for (final v in _list(r['versions']))
                if (_platform(_map(v)['platform']) case final platform?)
                  AdminVersionCount(
                    platform: platform,
                    version: _str(_map(v)['version']),
                    build: _str(_map(v)['build']),
                    people: _int(_map(v)['people']),
                  ),
            ]
          : null,
    );
  }

  @override
  Future<AdminPage<AdminTeamRow>> listTeams(
    AdminTeamQuery query, {
    PageCursor? after,
    int limit = adminPageSize,
  }) => _page(
    'listTeams',
    {
      if (query.query.trim().isNotEmpty) 'query': query.query.trim(),
      'sort': query.sort.name,
      'direction': query.ascending ? 'asc' : 'desc',
      'status': ?query.status?.name,
      'tag': ?query.tag,
      'limit': limit,
    },
    _teamRow,
    after: after,
  );

  @override
  Future<AdminTeamDetail> team(GroupId id) async {
    final r = await _call('getTeam', {'groupId': id.value});
    final team = _map(r['team']);
    final counts = _map(r['counts']);
    return AdminTeamDetail(
      id: id,
      ownerName: _str(r['ownerName'] ?? team['ownerName']),
      ownerEmail: switch (r['ownerEmail']) {
        final String e when e.isNotEmpty => e,
        _ => null,
      },
      status: _teamStatus(r['status'] ?? team['status']),
      createdAt: _date(team['createdAt']),
      tags: _strings(r['tags']),
      members: [for (final m in _list(r['members'])) _member(id, _map(m))],
      players: [
        for (final p in _list(r['players']))
          Player(
            id: PlayerId(_str(_map(p)['id'])),
            groupId: id,
            displayName: _str(_map(p)['displayName']),
            jerseyNumber: _map(p)['jerseyNumber'] as String?,
            status:
                PlayerStatus.tryParse(_map(p)['status'] as String?) ??
                PlayerStatus.active,
          ),
      ],
      guardians: [
        for (final g in _list(r['guardians']))
          GuardianLink(
            playerId: PlayerId(_str(_map(g)['playerId'])),
            groupId: id,
            uid: UserId(_str(_map(g)['uid'])),
            relation:
                PlayerRelation.tryParse(_map(g)['relation'] as String?) ??
                PlayerRelation.guardian,
          ),
      ],
      invites: [
        for (final i in _list(r['invites']))
          AdminInvite(
            code: _str(_map(i)['code'] ?? _map(i)['id']),
            isLink: _map(i)['type'] != 'email',
            email: _map(i)['email'] as String?,
            useCount: _int(_map(i)['useCount']),
            maxUses: (_map(i)['maxUses'] as num?)?.toInt(),
            expiresAt: _date(_map(i)['expiresAt']),
            createdAt: _date(_map(i)['createdAt']),
          ),
      ],
      recentMessages: [
        for (final m in _list(r['recentMessages']))
          AdminMessage(
            id: _str(_map(m)['id']),
            authorName: _str(_map(m)['authorName']),
            text: _str(_map(m)['text']),
            photoCount: _int(_map(m)['photoCount']),
            createdAt: _date(_map(m)['createdAt']),
          ),
      ],
      eventCount: _int(counts['events']),
      documentCount: _int(counts['documents']),
      pollCount: _int(counts['polls']),
    );
  }

  @override
  Future<void> openGroup(GroupId id) =>
      _call('openGroup', {'groupId': id.value});

  @override
  Future<void> setGroupSuspended(
    GroupId id, {
    required bool suspended,
    String? note,
  }) => _call('setGroupSuspended', {
    'groupId': id.value,
    'suspended': suspended,
    if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
  });

  @override
  Future<void> setGroupArchived(GroupId id, {required bool archived}) =>
      _call('archiveGroup', {'groupId': id.value, 'archived': archived});

  @override
  Future<void> setGroupHidden(GroupId id, {required bool hidden}) =>
      _call('setGroupHidden', {'groupId': id.value, 'hidden': hidden});

  @override
  Future<List<AdminOwnerEmail>> ownerEmails(List<GroupId> ids) async {
    final r = await _call('ownerEmails', {
      'groupIds': [for (final id in ids) id.value],
    });
    return [
      for (final row in _list(r['rows']).map(_map))
        AdminOwnerEmail(
          groupId: GroupId(_str(row['groupId'])),
          name: _str(row['name']),
          ownerName: _str(row['ownerName']),
          email: switch (row['email']) {
            final String e when e.isNotEmpty => e,
            _ => null,
          },
        ),
    ];
  }

  @override
  Future<List<AdminTag>> tags(AdminTagKind kind) async {
    final r = await _call('listTags', {'kind': kind.name});
    return [
      for (final row in _list(r['rows']).map(_map))
        if (_str(row['tag']) case final tag when tag.isNotEmpty)
          AdminTag(tag: tag, count: _int(row['count'])),
    ];
  }

  @override
  Future<int> editTags(
    AdminTagKind kind,
    List<String> ids, {
    List<String> add = const [],
    List<String> remove = const [],
  }) async {
    final r = await _call('editTags', {
      'kind': kind.name,
      'ids': ids,
      'add': add,
      'remove': remove,
    });
    return _int(r['changed']);
  }

  @override
  Future<void> setSpecialScheme(GroupId id, TeamScheme? scheme) =>
      _call('setSpecialScheme', {'groupId': id.value, 'scheme': scheme?.value});

  @override
  Future<void> setPlan(GroupId id, TeamPlan plan) =>
      _call('setPlan', {'groupId': id.value, 'plan': plan.value});

  @override
  Future<int> setKillSwitch(KillSwitch which, {required bool on}) async {
    final r = await _call('setKillSwitch', {'name': which.value, 'on': on});
    return (r['teams'] as num?)?.toInt() ?? 0;
  }

  @override
  Future<BlockedEmails> blockedEmails() async =>
      _blockedEmails(await _call('listBlockedEmails'));

  @override
  Future<({String pattern, BlockedEmails list})> blockEmail(
    String typed, {
    bool sure = false,
  }) async {
    final r = await _call('blockEmail', {
      'pattern': typed.trim(),
      if (sure) 'sure': true,
    });
    return (pattern: _str(r['pattern']), list: _blockedEmails(r));
  }

  @override
  Future<BlockedEmails> unblockEmail(String pattern) async =>
      _blockedEmails(await _call('unblockEmail', {'pattern': pattern}));

  /// The list of addresses never emailed (#215), as every op about it
  /// answers: `{ entries: [{ pattern, by, at }], always: [pattern] }`.
  static BlockedEmails _blockedEmails(Map<String, dynamic> r) => BlockedEmails(
    entries: [
      for (final row in _list(r['entries']).map(_map))
        if (_str(row['pattern']) case final pattern when pattern.isNotEmpty)
          BlockedEmail(
            pattern: pattern,
            by: switch (row['by']) {
              final String uid when uid.isNotEmpty => UserId(uid),
              _ => null,
            },
            at: _date(row['at']),
          ),
    ],
    always: [for (final p in _strings(r['always'])) BlockedEmail(pattern: p)],
  );

  @override
  Future<PlanSaveResult> savePlan(TeamPlan plan, PlanSettings settings) async {
    final r = await _call('savePlan', planToCallable(plan, settings));
    final off = _map(r['turnedOff']);
    return (
      turnedOff: {
        for (final feature in PlanFeature.values)
          feature: _int(off[feature.value]),
      },
      storage: _int(r['storage']),
    );
  }

  @override
  Future<Map<TeamPlan, int>> planCounts() async {
    final r = await _call('planCounts');
    return {for (final plan in TeamPlan.values) plan: _int(r[plan.value])};
  }

  @override
  Future<List<AdminSpecialTeam>> specialTeams() async {
    final r = await _call('listSpecialTeams');
    return [
      for (final row in _list(r['rows']).map(_map))
        // Only a scheme this build knows as special.
        if (TeamScheme.tryParse(row['scheme'] as String?) case final scheme?
            when specialEditionSchemes.contains(scheme))
          AdminSpecialTeam(
            id: GroupId(_str(row['id'])),
            name: _str(row['name']),
            scheme: scheme,
            since: _date(row['since']),
          ),
    ];
  }

  @override
  Future<void> deleteGroup(
    GroupId id,
    String confirmName, {
    bool alert = true,
  }) => _call(
    'deleteGroup',
    {
      'groupId': id.value,
      'confirmName': confirmName,
      // Only sent when off, so a server from before #203 is asked as it was.
      if (!alert) 'alert': false,
    },
    // A big team can take minutes; the server allows nine (TEAM-9).
    const Duration(minutes: 9),
  );

  @override
  Future<void> alertTeamsDeleted(List<GroupId> ids) =>
      _call('alertTeamsDeleted', {
        'groupIds': [for (final id in ids) id.value],
      });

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
  }) => _call('updateGroup', {
    'groupId': id.value,
    'name': ?name?.trim(),
    'description': ?description?.trim(),
    'color': ?color,
    'sport': ?sport?.value,
    'timeZone': ?timeZone,
    if (settings != null)
      'settings': {
        'membersCanCreateEvents': settings.membersCanCreateEvents,
        'membersCanCreatePolls': settings.membersCanCreatePolls,
        'membersCanUploadDocs': settings.membersCanUploadDocs,
        'membersCanInvite': settings.membersCanInvite,
        'allowMaybe': settings.allowMaybe,
        'defaultReminderOffsets': settings.defaultReminderOffsets,
      },
    if (chatTheme != null)
      'chatTheme': {
        // "Team color" as itself, as the team's own save writes it (#34).
        'bubbleColor': chatTheme.bubbleColor == chatBubbleTeamColor
            ? chatBubbleTeamValue
            : _hex(chatTheme.bubbleColor),
        'background': chatTheme.background.name,
        'backgroundPath': chatTheme.backgroundPath,
      },
    // Null is System default (#73), as the server and the rules take it.
    if (clearColorScheme)
      'colorScheme': null
    else
      'colorScheme': ?colorScheme?.value,
    'newMemberNotificationLevel': ?newMemberNotificationLevel?.value,
    // A feature turned on or off (TEAM-17).
    'duesEnabled': ?duesEnabled,
    'ledgerEnabled': ?ledgerEnabled,
    // Fees instead of Dues, or Dues again (#241).
    'duesAsFees': ?duesAsFees,
    // Hide past event reminders on or off (#190).
    'hidePastReminders': ?hidePastReminders,
    // How close to an event a player's Can't go tells the coaches (#197).
    'notGoingAlertHours': ?notGoingAlertHours,
    // Coaches RSVP too on or off (#199); the server keeps when it was
    // first turned on.
    'coachesRsvp': ?coachesRsvp,
    // Pester mode on or off, and its days and hours (#202).
    'pesterMode': ?pesterMode,
    'pesterDays': ?pesterDays,
    'pesterHours': ?pesterHours,
    'photoPath': ?photoPath,
  });

  @override
  Future<void> updatePlayer(
    PlayerId id, {
    required String name,
    String? jerseyNumber,
    String? walkUpSong,
  }) => _call('updatePlayer', {
    'playerId': id.value,
    'displayName': name.trim(),
    'jerseyNumber': jerseyNumber?.trim() ?? '',
    'walkUpSong': walkUpSong?.trim() ?? '',
  });

  @override
  Future<AdminPage<AdminUserRow>> listUsers(
    AdminUserQuery query, {
    PageCursor? after,
    int limit = adminPageSize,
  }) => _page(
    'listUsers',
    {
      if (query.query.trim().isNotEmpty) 'query': query.query.trim(),
      'filter': ?query.filter?.name,
      'sort': query.sort.name,
      'direction': query.ascending ? 'asc' : 'desc',
      'tag': ?query.tag,
      'limit': limit,
    },
    _userRow,
    after: after,
  );

  @override
  Future<AdminUserDetail> user(UserId uid) async {
    final r = await _call('getUser', {'uid': uid.value});
    final user = r['user'] is Map ? _map(r['user']) : r;
    return AdminUserDetail(
      user: _userRow({'uid': uid.value, ...user}),
      signInMethods: [for (final m in _list(r['signInMethods'])) '$m'],
      teams: [
        for (final t in _list(r['teams']))
          AdminUserTeam(
            groupId: GroupId(_str(_map(t)['groupId'])),
            name: _str(_map(t)['name'] ?? _map(t)['groupName']),
            role:
                MemberRole.tryParse(_map(t)['role'] as String?) ??
                MemberRole.member,
          ),
      ],
      apps: [for (final a in _list(r['apps'])) ?_appSeen(a)],
    );
  }

  @override
  Future<({UserId uid, bool emailBlocked})> createUser({
    required String email,
    required String displayName,
    GroupId? groupId,
    MemberRole? role,
  }) async {
    final r = await _call('createUser', {
      'email': email.trim(),
      'displayName': displayName.trim(),
      'groupId': ?groupId?.value,
      if (groupId != null) 'role': ?role?.value,
    });
    return (
      uid: UserId(_str(r['uid'])),
      emailBlocked: r['emailBlocked'] == true,
    );
  }

  @override
  Future<void> renameUser(UserId uid, String displayName) => _call(
    'updateUser',
    {'uid': uid.value, 'displayName': displayName.trim()},
  );

  @override
  Future<void> addUserToGroup(UserId uid, GroupId groupId, MemberRole role) =>
      _call('updateUser', {
        'uid': uid.value,
        'addToGroup': {'groupId': groupId.value, 'role': role.value},
      });

  @override
  Future<void> setUserDisabled(UserId uid, {required bool disabled}) =>
      _call('setUserDisabled', {'uid': uid.value, 'disabled': disabled});

  @override
  Future<void> revokeSessions(UserId uid) =>
      _call('revokeSessions', {'uid': uid.value});

  @override
  Future<void> sendPasswordReset(UserId uid) =>
      _call('sendPasswordReset', {'uid': uid.value});

  @override
  Future<void> deleteUser(UserId uid) =>
      _call('deleteUser', {'uid': uid.value});

  @override
  Future<void> setSuperAdmin(UserId uid, {required bool superAdmin}) =>
      _call('setSuperAdmin', {'uid': uid.value, 'superAdmin': superAdmin});

  @override
  Future<AdminPage<AdminReport>> listReports(
    ReportStatus status, {
    PageCursor? after,
    int limit = adminPageSize,
  }) => _page(
    'listReports',
    {'status': status.value, 'limit': limit},
    _report,
    after: after,
  );

  @override
  Future<void> resolveReport(
    String reportId,
    AdminReportAction action,
    String note,
  ) => _call('resolveReport', {
    'reportId': reportId,
    'action': action.name,
    'note': note.trim(),
  });

  @override
  Future<AdminPage<AuditEntry>> auditLog(
    AuditFilter filter, {
    PageCursor? after,
    int limit = adminPageSize,
  }) async {
    // Any other sort comes sorted from the server, which reads the same
    // filters' newest entries and sorts them (ADMIN-6).
    if (!filter.newestFirst) {
      return await _page(
        'listAudit',
        {
          'actorId': ?filter.actorId,
          'action': ?filter.action,
          'groupId': ?filter.groupId?.value,
          'from': ?filter.from?.toUtc().toIso8601String(),
          'until': ?filter.until?.toUtc().toIso8601String(),
          'sort': filter.sort.name,
          'direction': filter.ascending ? 'asc' : 'desc',
          'limit': limit,
        },
        (row) => _audit(_str(row['id']), row),
        after: after,
      );
    }
    // Each filter is an equality or a range on createdAt, newest first;
    // each combination has its index (firestore.indexes.json).
    Query<Map<String, dynamic>> q = _db.collection(Collections.auditLogs);
    if (filter.actorId case final actor?) {
      q = q.where('actorId', isEqualTo: actor);
    }
    if (filter.action case final action?) {
      q = q.where('action', isEqualTo: action);
    }
    if (filter.groupId case final group?) {
      q = q.where('groupId', isEqualTo: group.value);
    }
    if (filter.from case final from?) {
      q = q.where(
        'createdAt',
        isGreaterThanOrEqualTo: Timestamp.fromDate(from),
      );
    }
    if (filter.until case final until?) {
      q = q.where('createdAt', isLessThan: Timestamp.fromDate(until));
    }
    q = q.orderBy('createdAt', descending: true);
    if (after != null) {
      q = q.startAfterDocument(after.handle as DocumentSnapshot<Object?>);
    }
    try {
      final snap = await q.limit(limit).get();
      return (
        items: [for (final d in snap.docs) _audit(d.id, d.data())],
        next: snap.docs.length < limit ? null : PageCursor(snap.docs.last),
      );
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'permission-denied' => PermissionDenied(e.code),
        'unavailable' => Offline(e.code),
        _ => UnknownFailure('${e.code}: ${e.message}'),
      };
    }
  }

  @override
  Stream<AppConfig> watchConfig() => _config.snapshots().map(
    (s) => s.exists ? appConfigFromFirestore(s.data()!) : const AppConfig(),
  );

  @override
  Future<int> updateConfig(AppConfig config) async {
    final banner = config.announcementBanner;
    // "Anyone can create teams" isn't sent: the team creation kill switch
    // took its place (#206), and the server keeps the two in step.
    final result = await _call('updateConfig', {
      'maxGroupsCreatedPerUserPerDay': config.maxGroupsCreatedPerUserPerDay,
      'defaultStorageQuotaMb': config.defaultStorageQuotaMb,
      'maxUploadMb': config.maxUploadMb,
      'supportEmail': config.supportEmail.trim(),
      'emailAdminAlerts': config.emailAdminAlerts,
      'emailsPerDay': ?config.emailsPerDay,
      // Null puts the app's own back (#142).
      'defaultScheme': config.defaultScheme?.value,
      // Null puts the website's own back (#192).
      'websiteScheme': config.websiteScheme?.value,
      'announcementBanner': banner == null
          ? null
          : {
              'text': banner.text.trim(),
              'severity': banner.severity.name,
              'expiresAt': banner.expiresAt.toUtc().toIso8601String(),
            },
    });
    return (result['teamsUpdated'] as num?)?.toInt() ?? 0;
  }

  @override
  Future<void> saveCampTheme(TeamScheme scheme, CampTheme theme) =>
      _call('saveCampTheme', {
        'scheme': scheme.value,
        'colors': campColorsToConfig(theme.colors),
        'header': theme.header.value,
        'sprinkles': theme.sprinkles,
        // See-through colors (#135), percent solid; solid ones left out.
        'opacity': {
          for (final MapEntry(:key, :value) in theme.opacity.entries)
            key.value: value,
        },
      });

  @override
  Future<void> resetCampTheme(TeamScheme scheme) =>
      _call('resetCampTheme', {'scheme': scheme.value});

  @override
  Future<void> saveDueTags(DueTagSettings tags) =>
      _call('saveDueTags', dueTagsToConfig(tags));

  @override
  Future<void> saveCampCustomColors(
    TeamScheme scheme,
    CampCustomColors colors,
  ) => _call('saveCampCustomColors', {
    'scheme': scheme.value,
    'colors': campCustomColorsToConfig(colors),
  });

  @override
  Future<MinVersionSettings> minVersions() async =>
      minVersionsFromCallable(await _call('getMinVersions'));

  @override
  Future<MinVersionSettings> setMinVersions(
    Map<DevicePlatform, String> versions,
  ) async => minVersionsFromCallable(
    await _call('setMinVersions', {
      for (final platform in minVersionPlatforms)
        platform.value: versions[platform] ?? noMinimumVersion,
    }),
  );
}

/// The minimum app versions as the `getMinVersions` and `setMinVersions`
/// ops answer (ADMIN-13): a status, each platform's minimum, and what
/// each may be set to. A status this app doesn't know reads as
/// unavailable, so the page says so and offers nothing to save.
MinVersionSettings minVersionsFromCallable(Map<String, dynamic> r) {
  final versions = _map(r['versions']);
  final choices = _map(r['choices']);
  return MinVersionSettings(
    status: switch (r['status']) {
      'ok' => MinVersionsStatus.ok,
      'not-set-up' => MinVersionsStatus.notSetUp,
      _ => MinVersionsStatus.unavailable,
    },
    versions: {
      for (final platform in minVersionPlatforms)
        if (versions[platform.value] case final String version)
          platform: version,
    },
    choices: {
      for (final platform in minVersionPlatforms)
        platform: [
          for (final choice in _list(choices[platform.value]))
            if (_map(choice)['version'] case final String version)
              MinVersionChoice(
                version: version,
                people: _int(_map(choice)['people']),
              ),
        ],
    },
    days: r['days'] is num ? _int(r['days']) : 30,
  );
}

/// A palette color as the team docs store it, `#RRGGBB`, or null.
String? _hex(int? argb) => argb == null
    ? null
    : '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Reads `config/app` (ARCH §6.2). Missing fields keep the defaults.
AppConfig appConfigFromFirestore(Map<String, dynamic> d) {
  const defaults = AppConfig();
  final banner = d['announcementBanner'];
  final expires = banner is Map ? _date(banner['expiresAt']) : null;
  return AppConfig(
    maxGroupsCreatedPerUserPerDay:
        (d['maxGroupsCreatedPerUserPerDay'] as num?)?.toInt() ??
        defaults.maxGroupsCreatedPerUserPerDay,
    defaultStorageQuotaMb:
        (d['defaultStorageQuotaMb'] as num?)?.toInt() ??
        defaults.defaultStorageQuotaMb,
    maxUploadMb: (d['maxUploadMb'] as num?)?.toInt() ?? defaults.maxUploadMb,
    supportEmail: d['supportEmail'] as String? ?? '',
    emailAdminAlerts:
        d['emailAdminAlerts'] as bool? ?? defaults.emailAdminAlerts,
    emailsPerDay: (d['emailsPerDay'] as num?)?.toInt(),
    defaultScheme: TeamScheme.tryParse(d['defaultScheme'] as String?),
    websiteScheme: TeamScheme.tryParse(d['websiteScheme'] as String?),
    announcementBanner: banner is Map && expires != null
        ? Announcement(
            text: _str(banner['text']),
            severity:
                BannerSeverity.values.asNameMap()[banner['severity']] ??
                BannerSeverity.info,
            expiresAt: expires,
          )
        : null,
    themes: themesFromConfig(d['themes']),
    campThemes: campThemesFromConfig(d['campThemes']),
    campCustomColors: campCustomColorsFromConfig(d['campCustomColors']),
    dueTags: dueTagsFromConfig(d['dueTags']),
    plans: plansFromConfig(d['plans']),
    killSwitches: killSwitchesFromConfig(
      d['killSwitches'],
      date: _date,
      allowUserGroupCreation: d['allowUserGroupCreation'],
    ),
  );
}

AdminTeamRow _teamRow(Map<String, dynamic> r) {
  final owner = r['owner'] is Map
      ? _map(r['owner'])
      : const <String, dynamic>{};
  return AdminTeamRow(
    id: GroupId(_str(r['id'])),
    name: _str(r['name']),
    sport: Sport.tryParse(r['sport'] as String?) ?? Sport.other,
    ownerId: (owner['uid'] ?? r['ownerId']) as String?,
    ownerName: _str(owner['name'] ?? r['ownerName']),
    memberCount: _int(r['memberCount']),
    lastMessageAt: _date(r['lastMessageAt']),
    storageBytes: _int(r['storageBytes']),
    storageQuotaBytes: _int(r['storageQuotaBytes']),
    status: _teamStatus(r['status']),
    createdAt: _date(r['createdAt']),
    // Missing, from a server before plans, is Free (#201).
    // Free when there's none, or one this build doesn't know (#201).
    plan: switch (r['plan']) {
      final String p => TeamPlan.tryParse(p) ?? TeamPlan.free,
      _ => TeamPlan.free,
    },
    tags: _strings(r['tags']),
    // The owner's email and the Play test label (#204).
    ownerEmail: switch (r['ownerEmail']) {
      final String e when e.isNotEmpty => e,
      _ => null,
    },
    playTest: r['playTest'] == true,
  );
}

AdminUserRow _userRow(Map<String, dynamic> r) => AdminUserRow(
  uid: UserId(_str(r['uid'] ?? r['id'])),
  displayName: _str(r['displayName']),
  email: r['email'] as String?,
  status: UserStatus.tryParse(r['status'] as String?) ?? UserStatus.active,
  superAdmin: r['superAdmin'] == true,
  createdAt: _date(r['createdAt']),
  lastActiveAt: _date(r['lastActiveAt']),
  app: _appSeen(r['app']),
  tags: _strings(r['tags']),
  signInMethods: _strings(r['signInMethods']),
);

/// An app someone opened (#169), or null when [v] isn't one.
AdminAppSeen? _appSeen(Object? v) {
  final a = _map(v);
  final platform = _platform(a['platform']);
  final version = _str(a['version']);
  if (platform == null || version.isEmpty) return null;
  return AdminAppSeen(
    platform: platform,
    version: version,
    build: _str(a['build']),
    at: _date(a['at']),
  );
}

DevicePlatform? _platform(Object? v) =>
    v is String ? DevicePlatform.tryParse(v) : null;

Membership _member(GroupId id, Map<String, dynamic> m) => Membership(
  groupId: id,
  uid: UserId(_str(m['uid'])),
  role: MemberRole.tryParse(m['role'] as String?) ?? MemberRole.member,
  displayName: _str(m['displayName']),
  title: m['title'] as String?,
  playerSummary: m['playerSummary'] as String?,
  pending: m['pending'] == true,
);

AdminReport _report(Map<String, dynamic> r) => AdminReport(
  id: _str(r['id']),
  groupId: GroupId(_str(r['groupId'])),
  groupName: _str(r['groupName']),
  direct: r['direct'] == true,
  targetType:
      ReportTargetType.values.asNameMap()[r['targetType']] ??
      ReportTargetType.message,
  targetId: _str(r['targetId']),
  reason: ReportReason.tryParse(r['reason'] as String?) ?? ReportReason.other,
  subjectId: _str(r['subjectId']),
  subjectName: _str(r['subjectName']),
  excerpt: _str(r['excerpt']),
  details: r['details'] as String?,
  reporterId: _str(r['reporterId']),
  reporterName: _str(r['reporterName']),
  status: ReportStatus.tryParse(r['status'] as String?) ?? ReportStatus.open,
  resolution: r['resolution'] as String?,
  note: r['note'] as String?,
  createdAt: _date(r['createdAt']),
);

AuditEntry _audit(String id, Map<String, dynamic> d) => AuditEntry(
  id: id,
  actorId: _str(d['actorId']),
  action: _str(d['action']),
  groupId: d['groupId'] is String ? GroupId(d['groupId'] as String) : null,
  targetType: _str(d['targetType']),
  targetId: _str(d['targetId']),
  before: d['before'] is Map ? _plain(_map(d['before'])) : null,
  after: d['after'] is Map ? _plain(_map(d['after'])) : null,
  createdAt: _date(d['createdAt']),
);

TeamStatus _teamStatus(Object? v) =>
    TeamStatus.values.asNameMap()[v] ?? TeamStatus.active;

/// Callable results arrive as `Map<Object?, Object?>`.
Map<String, dynamic> _map(Object? v) =>
    v is Map ? v.map((k, v) => MapEntry('$k', v)) : <String, dynamic>{};

List<Object?> _list(Object? v) => v is List ? v : const [];

String _str(Object? v) => v is String ? v : '';

/// A list of strings as a callable sends it, leaving out anything else.
List<String> _strings(Object? v) => [
  for (final s in _list(v))
    if (s is String && s.isNotEmpty) s,
];

int _int(Object? v) => v is num ? v.toInt() : 0;

/// A date as callables send it (ISO 8601) or as Firestore stores it.
DateTime? _date(Object? v) => switch (v) {
  final Timestamp t => t.toDate(),
  final String s => DateTime.tryParse(s)?.toLocal(),
  final num ms => DateTime.fromMillisecondsSinceEpoch(ms.toInt()),
  _ => null,
};

/// Audit values with their timestamps as ISO 8601, so they show as text.
Map<String, Object?> _plain(Map<String, dynamic> m) => {
  for (final e in m.entries)
    e.key: switch (e.value) {
      final Timestamp t => t.toDate().toIso8601String(),
      final Map<Object?, Object?> inner => _plain(_map(inner)),
      final Object? other => other,
    },
};
