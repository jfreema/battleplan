// The main screens on fake data, for the golden and accessibility tests
// (ARCH §9, SPEC §7.6). Dates are fixed rather than relative to today, so
// the screens draw the same every day: the chat is in 2025 (always shown
// with its year), the schedule in 2030 (still upcoming).
import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/env.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/core/services/time_zones.dart';
import 'package:battleplan/core/widgets/about_battleplan.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/chat/domain/emoji.dart';
import 'package:battleplan/features/chat/domain/message.dart';
import 'package:battleplan/features/documents/domain/document.dart';
import 'package:battleplan/features/dues/domain/due.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/groups/presentation/teams_screen.dart';
import 'package:battleplan/features/ledger/domain/ledger.dart';
import 'package:battleplan/features/notifications/domain/notification_item.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/plays/application/providers.dart';
import 'package:battleplan/features/plays/domain/board_layout.dart';
import 'package:battleplan/features/plays/domain/play.dart';
import 'package:battleplan/features/plays/domain/whiteboard_store.dart';
import 'package:battleplan/features/polls/domain/poll.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/event_plan.dart';
import 'package:battleplan/features/schedule/domain/rsvp.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';
import 'pump_app.dart';

/// A phone: iPhone 14/15 in logical pixels.
const phoneSize = Size(390, 844);

const coach = AuthUser(
  uid: 'coach',
  email: 'coach@example.com',
  displayName: 'Coach Lee',
  emailVerified: true,
);

/// Alex, a parent: Mia's guardian, and in the guardian scene Ava's too.
const alex = AuthUser(
  uid: 'alex',
  email: 'alex@example.com',
  displayName: 'Alex Kim',
  emailVerified: true,
);

/// Sam, a parent: Leo's guardian.
const sam = AuthUser(
  uid: 'sam',
  email: 'sam@example.com',
  displayName: 'Sam Rivera',
  emailVerified: true,
);

const boss = AuthUser(
  uid: 'boss',
  email: 'boss@example.com',
  displayName: 'Bea Boss',
  emailVerified: true,
  isSuperAdmin: true,
);

const _team = GroupId('a');
const _zone = 'America/Chicago';

Group get sceneTeam => testGroup('a', 'Thunder U14').copyWith(
  color: 0xFF2F5BEA,
  memberCount: 14,
  storageQuotaBytes: 500 * bytesPerMb,
);

/// The scene's icon colors (SET-8): Alex and Sam picked theirs; the coach
/// and Jo show the hashed ones.
const Map<String, AvatarColor> sceneAvatarColors = {
  'alex': AvatarColor.tangerine,
  'sam': AvatarColor.mint,
};

List<Membership> get sceneMembers => [
  testMembership('a', 'coach', role: MemberRole.owner, name: 'Coach Lee'),
  testMembership(
    'a',
    'alex',
    name: 'Alex Kim',
  ).copyWith(avatarColor: sceneAvatarColors['alex']),
  testMembership(
    'a',
    'sam',
    name: 'Sam Rivera',
  ).copyWith(avatarColor: sceneAvatarColors['sam']),
  testMembership('a', 'jo', name: 'Jo Park'),
];

/// Local wall-clock times, so they read the same in any time zone.
DateTime _chatAt(int day, int hour, int minute) =>
    DateTime(2025, 3, day, hour, minute);

/// An event on a fixed date in the team's zone.
Event sceneEvent(
  String id, {
  required int day,
  int hour = 18,
  String title = 'Practice',
  EventType type = EventType.practice,
  RsvpCounts counts = const RsvpCounts(),
  String place = 'Riverside Park',
  String address = '100 River Rd',
  String note = '',
}) {
  final start = ZonedTime.instantOf(
    _zone,
    DateTime.utc(2030, 10, day),
    hour * 60,
  );
  return Event(
    id: EventId(id),
    groupId: _team,
    type: type,
    title: title,
    startAt: start,
    endAt: start.add(const Duration(minutes: 90)),
    timeZone: _zone,
    createdBy: 'coach',
    location: EventLocation(name: place, address: address, note: note),
    rsvpCounts: counts,
    reminderOffsets: const [1440],
  );
}

List<Event> get sceneEvents => [
  sceneEvent(
    'e1',
    day: 14,
    title: 'vs. Eagles',
    type: EventType.game,
    counts: const RsvpCounts(going: 2, maybe: 1, notGoing: 1),
    // Where exactly, under the place on the event's page (#163).
    note: 'Field 2',
  ),
  sceneEvent('e2', day: 15, counts: const RsvpCounts(going: 3, maybe: 1)),
  sceneEvent(
    'e3',
    day: 15,
    hour: 20,
    title: 'Team dinner',
    type: EventType.social,
    place: "Rosa's Pizza",
    // Its own address, on the schedule's cards (#164).
    address: '212 Main St',
  ),
  sceneEvent('e4', day: 18, title: 'Parents meeting', type: EventType.meeting),
];

/// The scene's dues (DUES-1, DUES-2): the uniform fee, Noah's paid in one
/// payment, Mia's marked paid before payments were recorded, Leo's $20 of
/// $45, and Ava's owed; and a tournament fee with a note for everyone who
/// owes it, its date over (Past due, #153), Mia's paid, Ava's $10 of $30,
/// and Leo's owed. And how to pay.
/// The team's ledger (LEDGER-1): dues and a fundraiser in, a field, the
/// referees and a tournament out, across two months; one line with a
/// receipt, one removed; Sam a Read and write treasurer, Alex Read.
FakeLedgerRepository sceneLedger() {
  LedgerEntry line(
    String id,
    String title,
    int cents, {
    required String day,
    bool moneyIn = false,
    LedgerCategory category = LedgerCategory.other,
    String party = '',
    LedgerMethod? method,
    String by = 'coach',
  }) => LedgerEntry(
    id: id,
    groupId: _team,
    direction: moneyIn ? LedgerDirection.moneyIn : LedgerDirection.moneyOut,
    amountCents: cents,
    occurredOn: day,
    title: title,
    category: category,
    party: party,
    method: method,
    createdBy: by,
    createdAt: DateTime.utc(2026, 11, 2, 15),
    updatedBy: by,
    updatedAt: DateTime.utc(2026, 11, 2, 15),
  );
  return FakeLedgerRepository()
    ..entries.addAll([
      line(
        'l1',
        'Uniform fee',
        4500,
        day: '2026-11-28',
        moneyIn: true,
        category: LedgerCategory.dues,
        party: 'Mia #4',
        method: LedgerMethod.venmo,
      ).copyWith(source: LedgerSource.dues),
      line(
        'l2',
        'Field rental',
        12000,
        day: '2026-11-21',
        category: LedgerCategory.fields,
        party: 'Parks Dept',
        method: LedgerMethod.check,
      ).copyWith(
        note: 'Saturday mornings through December',
        receipts: const [
          LedgerReceipt(
            path: 'groups/a/ledger/l2/receipt-1.jpg',
            name: 'receipt-1.jpg',
            contentType: 'image/jpeg',
            sizeBytes: 812000,
          ),
        ],
      ),
      line(
        'l3',
        'Car wash',
        38000,
        day: '2026-11-14',
        moneyIn: true,
        category: LedgerCategory.fundraising,
        method: LedgerMethod.cash,
        by: 'sam',
      ),
      line(
        'l4',
        'Typo',
        1000,
        day: '2026-11-10',
      ).copyWith(removedBy: 'coach', removedAt: DateTime.utc(2026, 11, 10)),
      line(
        'l5',
        'Referees',
        6000,
        day: '2026-10-25',
        category: LedgerCategory.officials,
        party: 'League',
        method: LedgerMethod.zelle,
      ),
      line(
        'l6',
        'Starting balance',
        25000,
        day: '2026-10-01',
        moneyIn: true,
        category: LedgerCategory.startingBalance,
      ),
    ])
    ..treasurers[_team] = [
      (uid: const UserId('sam'), level: LedgerLevel.readWrite),
      (uid: const UserId('alex'), level: LedgerLevel.read),
    ]
    // What's unpaid across [sceneDues], as the server keeps it beside the
    // balance (DUES-6): Leo's $25 and Ava's $45, Leo's $30 and Ava's $20.
    ..duesUnpaid[_team] = 12000;
}

FakeDuesRepository sceneDues() {
  final repo = FakeDuesRepository()
    // Jo runs the dues without being an admin (DUES-6).
    ..duesAdmins[_team] = [const UserId('jo')]
    ..payments = const DuesPayments(
      venmo: '@thunder-u14',
      appleCash: '(555) 010-0144',
      note: "Put your player's name in the note.",
      updatedBy: 'coach',
    )
    ..dues.addAll(const [
      Due(
        id: 'd0',
        groupId: _team,
        title: 'Uniform fee',
        amountCents: 4500,
        dueOn: '2030-10-31',
      ),
      Due(
        id: 'd1',
        groupId: _team,
        title: 'Tournament fee',
        amountCents: 3000,
        dueOn: '2026-10-20',
        note: 'Fall classic entry.',
      ),
    ]);
  DuePayment pay(int cents, {String note = ''}) => DuePayment(
    id: 'pay-$cents-${note.length}',
    amountCents: cents,
    paidOn: '2026-11-02',
    by: 'coach',
    note: note,
  );
  final labels = {for (final p in scenePlayers) p.id.value: p.label};
  for (final (dueId, title, amount, dueOn, note, shares) in [
    (
      'd0',
      'Uniform fee',
      4500,
      '2030-10-31',
      '',
      [
        ('noah', DueStatus.paid, [pay(4500)]),
        // Marked paid before payments were recorded.
        ('mia', DueStatus.paid, null),
        ('leo', DueStatus.owed, [pay(2000, note: 'Venmo')]),
        ('ava', DueStatus.owed, null),
      ],
    ),
    (
      'd1',
      'Tournament fee',
      3000,
      '2026-10-20',
      'Fall classic entry.',
      [
        ('mia', DueStatus.paid, [pay(3000)]),
        ('leo', DueStatus.owed, null),
        ('ava', DueStatus.owed, [pay(1000, note: 'Cash')]),
      ],
    ),
  ]) {
    for (final (id, status, payments) in shares) {
      repo.charges.add(
        DueCharge(
          id: '${dueId}_$id',
          groupId: _team,
          dueId: dueId,
          title: title,
          amountCents: amount,
          dueOn: dueOn,
          note: note,
          participantType: ParticipantType.player,
          participantId: id,
          participantName: labels[id]!,
          status: status,
          payments: payments ?? const [],
          recordedCents: payments?.fold<int>(0, (a, p) => a + p.amountCents),
        ),
      );
    }
  }
  return repo;
}

/// The morning the tag scene is drawn on (#175): Monday, Dec 7, 2026.
final sceneTagsToday = DateTime(2026, 12, 7, 10);

/// Every tag a share can have (#175), on [sceneTagsToday]: the uniform
/// fee due Friday (Due soon), Leo's $10 waived for a sibling and $20 of
/// the rest paid, Mia's paid; team photos due today, Ava's unpaid, Noah's
/// paid; the tournament fee due five days ago, Ava's unpaid, with no date
/// tag (none from 1 to 9 days after); and the fall league fee due 17 days
/// ago (Past due), Leo's unpaid and Mia's waived.
FakeDuesRepository sceneTagDues() {
  final repo = FakeDuesRepository();
  final labels = {for (final p in scenePlayers) p.id.value: p.label};
  const pay = DuePayment(
    id: 'pay-leo-0001',
    amountCents: 2000,
    paidOn: '2026-12-02',
    by: 'coach',
    note: 'Venmo',
  );
  const waiver = DueWaiver(
    id: 'waive-leo-0001',
    amountCents: 1000,
    waivedOn: '2026-12-01',
    by: 'coach',
    note: 'Sibling discount',
  );
  for (final (dueId, title, amount, dueOn, shares) in [
    (
      'd0',
      'Uniform fee',
      4500,
      '2026-12-11',
      [('leo', DueStatus.owed), ('mia', DueStatus.paid)],
    ),
    (
      'd1',
      'Team photos',
      2000,
      '2026-12-07',
      [('ava', DueStatus.owed), ('noah', DueStatus.paid)],
    ),
    ('d2', 'Tournament fee', 3000, '2026-12-02', [('ava', DueStatus.owed)]),
    (
      'd3',
      'Fall league',
      9000,
      '2026-11-20',
      [('leo', DueStatus.owed), ('mia', DueStatus.waived)],
    ),
  ]) {
    repo.dues.add(
      Due(
        id: dueId,
        groupId: _team,
        title: title,
        amountCents: amount,
        dueOn: dueOn,
      ),
    );
    for (final (id, status) in shares) {
      final paidInFull = status == DueStatus.paid;
      var share = DueCharge(
        id: '${dueId}_$id',
        groupId: _team,
        dueId: dueId,
        title: title,
        amountCents: amount,
        dueOn: dueOn,
        participantType: ParticipantType.player,
        participantId: id,
        participantName: labels[id]!,
        status: status,
        payments: [
          if (paidInFull)
            DuePayment(
              id: 'pay-$id-$dueId',
              amountCents: amount,
              paidOn: '2026-12-01',
              by: 'coach',
            ),
        ],
        recordedCents: paidInFull ? amount : null,
      );
      if (dueId == 'd0' && id == 'leo') {
        share = share.copyWith(
          amountCents: amount - waiver.amountCents,
          waivedCents: waiver.amountCents,
          waivers: const [waiver],
          payments: const [pay],
          recordedCents: pay.amountCents,
        );
      }
      repo.charges.add(share);
    }
  }
  return repo;
}

/// What the parents see (DUES-2): the same dues; each family sees only
/// their own player's.
FakeDuesRepository sceneFamilyDues() => sceneDues();

/// The team's players (made up), each with one of the members as their
/// guardian; the coach answers for Noah.
List<Player> get scenePlayers => const [
  Player(
    id: PlayerId('noah'),
    groupId: _team,
    displayName: 'Noah Lee',
    jerseyNumber: '4',
  ),
  Player(
    id: PlayerId('mia'),
    groupId: _team,
    displayName: 'Mia Kim',
    jerseyNumber: '7',
  ),
  Player(
    id: PlayerId('leo'),
    groupId: _team,
    displayName: 'Leo Rivera',
    jerseyNumber: '9',
  ),
  Player(
    id: PlayerId('ava'),
    groupId: _team,
    displayName: 'Ava Park',
    jerseyNumber: '12',
  ),
];

List<GuardianLink> get sceneLinks => const [
  GuardianLink(
    playerId: PlayerId('noah'),
    groupId: _team,
    uid: UserId('coach'),
  ),
  GuardianLink(playerId: PlayerId('mia'), groupId: _team, uid: UserId('alex')),
  GuardianLink(playerId: PlayerId('leo'), groupId: _team, uid: UserId('sam')),
  GuardianLink(playerId: PlayerId('ava'), groupId: _team, uid: UserId('jo')),
];

/// A player's answer on the game: on a team, only players have answers
/// (PLAYER-6).
Rsvp _rsvp(String id, String name, RsvpStatus status) => Rsvp(
  eventId: const EventId('e1'),
  groupId: _team,
  participantType: ParticipantType.player,
  participantId: id,
  participantName: name,
  status: status,
);

/// A note on a player's answer to the game (#198), which the coach reads.
RsvpNote _note(String id, String note) => RsvpNote(
  eventId: const EventId('e1'),
  groupId: _team,
  participantType: ParticipantType.player,
  participantId: id,
  note: note,
);

Message _msg(
  String id,
  String author,
  String name,
  DateTime at, {
  String text = '',
  MessageType type = MessageType.text,
  List<Attachment> attachments = const [],
  Map<String, Reaction> reactions = const {},
  String? pollId,
  String? eventId,
  ReplyPreview? replyTo,
  String? replyToId,
}) => Message(
  id: id,
  groupId: _team,
  authorId: author,
  authorName: name,
  authorAvatarColor: sceneAvatarColors[author],
  type: type,
  text: text,
  attachments: attachments,
  reactions: reactions,
  pollId: pollId,
  eventId: eventId,
  replyToId: replyToId,
  replyPreview: replyTo,
  createdAt: at,
);

/// Newest first, as the repository returns them.
List<Message> get sceneMessages => [
  _msg(
    'm7',
    'coach',
    'Coach Lee',
    _chatAt(8, 9, 41),
    text: 'See everyone Monday!',
    // A reply of mine, its quote in my bubble (CHAT-13).
    replyToId: 'm3',
    replyTo: const ReplyPreview(
      authorName: 'Sam Rivera',
      text: 'Running 5 minutes late, save me a cone',
    ),
  ),
  _msg(
    'm6',
    'coach',
    'Coach Lee',
    _chatAt(8, 9, 40),
    type: MessageType.event,
    text: 'vs. Eagles',
    eventId: 'e1',
  ),
  _msg(
    'm5',
    'alex',
    'Alex Kim',
    _chatAt(8, 9, 12),
    text: 'Great hustle today',
    // Someone else's reply, its quote on the page.
    replyToId: 'm2',
    replyTo: const ReplyPreview(
      authorName: 'Coach Lee',
      text: 'Team dinner after the game?',
      type: MessageType.poll,
    ),
    reactions: const {
      'coach': Reaction.like,
      'sam': Reaction.like,
      'jo': Reaction.fire,
    },
  ),
  _msg(
    'm4',
    'alex',
    'Alex Kim',
    _chatAt(8, 9, 11),
    attachments: const [
      Attachment(path: 'groups/a/messages/m4/0.jpg', width: 800, height: 600),
      Attachment(path: 'groups/a/messages/m4/1.jpg', width: 800, height: 600),
      Attachment(path: 'groups/a/messages/m4/2.jpg', width: 800, height: 600),
    ],
  ),
  _msg(
    'm3',
    'sam',
    'Sam Rivera',
    _chatAt(8, 9, 5),
    text: 'Running 5 minutes late, save me a cone',
  ),
  _msg(
    'm2',
    'coach',
    'Coach Lee',
    _chatAt(7, 18, 0),
    type: MessageType.poll,
    text: 'Team dinner after the game?',
    pollId: 'm2',
  ),
  _msg(
    'm1',
    'system',
    '',
    _chatAt(7, 17, 0),
    type: MessageType.system,
    text: 'Jo Park joined',
  ),
];

Poll get scenePoll => const Poll(
  id: PollId('m2'),
  groupId: _team,
  createdBy: 'coach',
  question: 'Team dinner after the game?',
  options: [
    PollOption(id: '0', text: 'Pizza'),
    PollOption(id: '1', text: 'Tacos'),
    PollOption(id: '2', text: 'Home, thanks'),
  ],
  voteCounts: {'0': 5, '1': 3, '2': 1},
  voterCount: 9,
);

/// A chat with two ranked choice polls (#178): Sam's open one, which I've
/// ranked, as a card, and my own, closed, in my bubble with its winner.
Future<void> pumpRankedPolls(
  WidgetTester tester, {
  required TeamScheme scheme,
}) async {
  const options = [
    PollOption(id: '0', text: 'Thunder'),
    PollOption(id: '1', text: 'Storm Chasers'),
    PollOption(id: '2', text: 'Lightning Bolts'),
  ];
  final polls = FakePollRepository()
    ..put(
      const Poll(
        id: PollId('r1'),
        groupId: _team,
        createdBy: 'sam',
        question: 'New team name?',
        options: options,
        ranked: true,
        voteCounts: {'1': 4, '2': 3, '0': 1},
        voterCount: 8,
        points: {'0': 13, '1': 19, '2': 16},
      ),
    )
    ..put(
      Poll(
        id: const PollId('r2'),
        groupId: _team,
        createdBy: 'coach',
        question: 'Which spring tournament?',
        options: const [
          PollOption(id: '0', text: 'Lakeside Classic'),
          PollOption(id: '1', text: 'River City Cup'),
        ],
        ranked: true,
        closedAt: _chatAt(8, 8, 0),
        voteCounts: const {'0': 6, '1': 3},
        voterCount: 9,
        points: const {'0': 15, '1': 12},
      ),
    )
    ..votes['r1'] = {
      'coach': ['2', '1', '0'],
    }
    ..votes['r2'] = {
      'coach': ['1', '0'],
    };
  await pumpTeam(
    tester,
    scheme: scheme,
    pollRepo: polls,
    messages: FakeMessageRepository([
      _msg(
        'r1',
        'sam',
        'Sam Rivera',
        _chatAt(8, 9, 5),
        type: MessageType.poll,
        text: 'New team name?',
        pollId: 'r1',
      ),
      _msg(
        'r2',
        'coach',
        'Coach Lee',
        _chatAt(7, 18, 0),
        type: MessageType.poll,
        text: 'Which spring tournament?',
        pollId: 'r2',
      ),
    ]),
  );
}

List<Document> get sceneDocuments => [
  Document(
    id: const DocumentId('d1'),
    groupId: _team,
    kind: DocumentKind.file,
    name: 'Fall schedule.pdf',
    uploadedBy: 'coach',
    uploaderName: 'Coach Lee',
    pinned: true,
    path: 'groups/a/docs/d1/Fall schedule.pdf',
    contentType: 'application/pdf',
    size: 245 * 1024,
    createdAt: DateTime(2025, 2, 3, 10),
  ),
  Document(
    id: const DocumentId('d2'),
    groupId: _team,
    kind: DocumentKind.link,
    name: 'League rules',
    uploadedBy: 'sam',
    uploaderName: 'Sam Rivera',
    url: 'https://example.com/rules',
    createdAt: DateTime(2025, 2, 5, 12),
  ),
  Document(
    id: const DocumentId('d3'),
    groupId: _team,
    kind: DocumentKind.file,
    name: 'Medical form.docx',
    uploadedBy: 'alex',
    uploaderName: 'Alex Kim',
    path: 'groups/a/docs/d3/Medical form.docx',
    contentType: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    size: 38 * 1024,
    createdAt: DateTime(2025, 1, 20, 9),
  ),
];

FakeLocalPrefs _prefs({required TeamScheme scheme}) => FakeLocalPrefs()
  ..defaultSchemeValue = scheme
  // The notification pre-prompt is its own screen, not these.
  ..pushPrePromptShown = true;

/// The sign-in screen, signed out, as people see it in prod: Google only
/// until Apple is on (AUTH-1).
Future<void> pumpSignIn(
  WidgetTester tester, {
  required TeamScheme scheme,
}) async {
  await pumpApp(
    tester,
    auth: FakeAuthRepository(),
    env: const AppEnv(flavor: AppFlavor.prod, useEmulators: false),
    prefs: _prefs(scheme: scheme),
    size: phoneSize,
  );
}

/// The team's app on fake data, opened on the chat.
Future<void> pumpTeam(
  WidgetTester tester, {
  required TeamScheme scheme,
  AuthUser user = coach,
  Size size = phoneSize,
  FakeMessageRepository? messages,
  FakeAssignmentRepository? assignments,
  FakeEventPlanRepository? plans,
  FakeDuesRepository? dues,
  FakeLedgerRepository? ledger,
  List<GuardianLink>? links,
  List<GuardianRequest> requests = const [],
  FakeNotificationRepository? notifications,
  FakePlayRepository? plays,
  FakeInviteRepository? invites,
  FakeSharer? sharer,
  Group? team,
  List<Event>? events,
  FakePollRepository? pollRepo,
  MemberRole? role,
  FakeGroupRepository? groupRepo,
  FakePlaceSearchRepository? placeSearch,
  FakeDeviceLocation? deviceLocation,
  EmojiRepository? emojis,
  List<String> recentEmojis = const [],
  List<Membership>? members,
  List<Rsvp> answers = const [],
  List<Override> overrides = const [],
}) async {
  // The team's people: the scene's four, unless a scene brings its own
  // (their read markers, for who's seen a message, #50).
  final people = members ?? sceneMembers;
  final eventRepo = FakeEventRepository(events ?? sceneEvents);
  final rsvps = FakeRsvpRepository(eventRepo)
    ..rsvps.addAll([
      _rsvp('noah', 'Noah Lee', RsvpStatus.going),
      _rsvp('mia', 'Mia Kim', RsvpStatus.going),
      _rsvp('leo', 'Leo Rivera', RsvpStatus.maybe),
      _rsvp('ava', 'Ava Park', RsvpStatus.notGoing),
      // A scene's own, beside the players': a coach's (#199).
      ...answers,
    ])
    ..notes.add(_note('mia', 'Bringing snacks'));
  final polls =
      pollRepo ??
      (FakePollRepository()
        ..put(scenePoll)
        ..votes['m2'] = {
          'coach': ['0'],
        });
  await pumpApp(
    tester,
    auth: FakeAuthRepository(user: user),
    prefs: _prefs(scheme: scheme)..recentEmojis = recentEmojis,
    groups: {'a': team ?? sceneTeam},
    groupRepo: groupRepo,
    // My pick on the scene team is the same scheme (SET-2).
    memberships: [
      for (final m in people)
        if (m.uid.value == user.uid)
          m.copyWith(colorScheme: scheme, role: role ?? m.role)
        else
          m,
      if (!people.any((m) => m.uid.value == user.uid))
        testMembership('a', user.uid).copyWith(colorScheme: scheme),
    ],
    // The account's default wins over this device's once the profile loads.
    users: FakeUserRepository()..colorScheme = scheme,
    messageRepo: messages ?? FakeMessageRepository(sceneMessages),
    pollRepo: polls,
    eventRepo: eventRepo,
    rsvpRepo: rsvps,
    playerRepo: FakePlayerRepository(scenePlayers)
      ..links.addAll(links ?? sceneLinks)
      ..requests.addAll(requests),
    assignmentRepo: assignments,
    planRepo: plans,
    duesRepo: dues ?? sceneDues(),
    ledgerRepo: ledger ?? sceneLedger(),
    notifications: notifications,
    documentRepo: FakeDocumentRepository(sceneDocuments),
    playRepo: plays,
    invites: invites,
    sharer: sharer,
    placeSearch: placeSearch,
    deviceLocation: deviceLocation,
    emojis: emojis,
    admin: FakeAdminRepository(
      totalsValue: const AdminTotals(
        users: 1284,
        teams: 96,
        newTeams: 7,
        activeTeams: 61,
        messages: 18420,
        storageBytes: 18 * 1024 * bytesPerMb,
        openReports: 3,
        // The week's emails that failed (#39): the scene's five.
        emailProblems: 5,
        // Today's emails (#47), under where invites stop.
        emailsToday: 38,
        emailBudget: 90,
        emailBulkLimit: 63,
        // Google Maps today (#166): searches and address lookups.
        placeSearches: 57,
        placeSearchesMax: 320,
        placeLookups: 41,
        placeLookupsMax: 322,
        // Versions in use (#169): the last 30 days' apps.
        versions: [
          AdminVersionCount(
            platform: DevicePlatform.android,
            version: '1.5.4',
            build: '661',
            people: 412,
          ),
          AdminVersionCount(
            platform: DevicePlatform.android,
            version: '1.5.2',
            build: '652',
            people: 38,
          ),
          AdminVersionCount(
            platform: DevicePlatform.ios,
            version: '1.5.4',
            build: '661',
            people: 527,
          ),
          AdminVersionCount(
            platform: DevicePlatform.web,
            version: '1.5.4',
            build: '661',
            people: 96,
          ),
        ],
      ),
      emailProblems: sceneEmailProblems(),
    )..blocked = sceneBlockedEmails(),
    size: size,
    overrides: overrides,
  );
}

/// Five emails that failed (#39), newest first: a setup email the day's
/// limit stopped, one Firebase wouldn't make a link for, an invite to an
/// address the provider rejected, a password reset that couldn't reach the
/// provider, and a team email. All inside the week, so each row's time is
/// an age ("6m", "2d") that reads the same whatever day the pictures are
/// taken.
List<EmailFailure> sceneEmailProblems() {
  final now = DateTime.now();
  const limit = "The day's email limit was reached.";
  const quota =
      '{"statusCode":429,"name":"daily_quota_exceeded","message":"You have '
      'reached your daily email sending quota."}';
  return [
    EmailFailure(
      id: 'f1',
      kind: EmailFailureKind.setup,
      to: 'pat@example.com',
      uid: const UserId('pat'),
      name: 'Pat Lee',
      groupId: const GroupId('a'),
      teamName: 'Thunder U14',
      byUid: const UserId('sam'),
      byName: 'Sam Rivera',
      plain: limit,
      code: '429',
      message: quota,
      createdAt: now.subtract(const Duration(minutes: 6)),
    ),
    EmailFailure(
      id: 'f2',
      kind: EmailFailureKind.setup,
      to: 'nia@example.com',
      uid: const UserId('nia'),
      name: 'Nia Cole',
      groupId: const GroupId('a'),
      teamName: 'Thunder U14',
      byUid: const UserId('sam'),
      byName: 'Sam Rivera',
      plain:
          "Firebase won't make sign-in links. Email link sign-in is off in "
          'Firebase Authentication.',
      code: 'auth/operation-not-allowed',
      message: 'OPERATION_NOT_ALLOWED',
      createdAt: now.subtract(const Duration(minutes: 55)),
    ),
    EmailFailure(
      id: 'f3',
      kind: EmailFailureKind.invite,
      to: 'kim@example.com',
      groupId: const GroupId('b'),
      teamName: 'Lightning',
      byUid: const UserId('jo'),
      byName: 'Jo Park',
      plain: 'The provider rejected this address.',
      code: '422',
      message: '{"name":"validation_error","message":"Invalid `to` field."}',
      createdAt: now.subtract(const Duration(hours: 3)),
    ),
    EmailFailure(
      id: 'f4',
      kind: EmailFailureKind.passwordReset,
      to: 'max@example.com',
      uid: const UserId('max'),
      name: 'Max Ortiz',
      // No code and no message: the request never got an answer.
      plain: "Couldn't reach the email provider.",
      createdAt: now.subtract(const Duration(days: 2)),
    ),
    EmailFailure(
      id: 'f5',
      kind: EmailFailureKind.addedToTeam,
      to: 'lee@example.com',
      uid: const UserId('lee'),
      name: 'Lee Tran',
      groupId: const GroupId('a'),
      teamName: 'Thunder U14',
      byUid: const UserId('sam'),
      byName: 'Sam Rivera',
      plain: limit,
      code: '429',
      message: quota,
      createdAt: now.subtract(const Duration(days: 4)),
    ),
  ];
}

/// One of each kind of entry on Blocked emails (#215), and the test domains
/// that are always there.
BlockedEmails sceneBlockedEmails() => BlockedEmails(
  entries: [
    BlockedEmail(
      pattern: '*rival.com',
      by: const UserId('boss'),
      at: DateTime(2026, 12, 22, 9, 5),
    ),
    BlockedEmail(
      pattern: '*@thunder.org',
      by: const UserId('boss'),
      at: DateTime(2026, 12, 21, 15, 40),
    ),
    BlockedEmail(
      pattern: 'pat@lightning.org',
      by: const UserId('boss'),
      at: DateTime(2026, 12, 21, 15, 38),
    ),
  ],
  always: const [
    BlockedEmail(pattern: '*example.com'),
    BlockedEmail(pattern: '*example.org'),
    BlockedEmail(pattern: '*example.net'),
    BlockedEmail(pattern: '*example'),
    BlockedEmail(pattern: '*test'),
    BlockedEmail(pattern: '*invalid'),
  ],
);

/// The Super Admin Panel's Email problems page (ADMIN-14, #39), as a super
/// admin opens it on a phone.
Future<void> pumpEmailProblems(
  WidgetTester tester, {
  required TeamScheme scheme,
}) async {
  await pumpTeam(tester, scheme: scheme, user: boss);
  await goTo(tester, '/admin/email-problems');
}

/// One email problem's details (#39): who it was to, the team, who caused
/// it, when, the whole error, and Open person, Open team and Copy details.
Future<void> pumpEmailProblemDetails(
  WidgetTester tester, {
  required TeamScheme scheme,
}) async {
  await pumpEmailProblems(tester, scheme: scheme);
  // Under the Blocked emails row, large text leaves it past the foot.
  await tester.ensureVisible(find.text('Setup email · Nia Cole'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Setup email · Nia Cole'));
  await tester.pumpAndSettle();
}

/// Blocked emails (ADMIN-21, #215), from the row over the problems: the box
/// to block one more, a domain, a domain with its subdomains and one
/// address on the list, and what's always blocked.
Future<void> pumpBlockedEmails(
  WidgetTester tester, {
  required TeamScheme scheme,
}) async {
  await pumpEmailProblems(tester, scheme: scheme);
  await tester.tap(find.byKey(const Key('blockedEmails')));
  await tester.pumpAndSettle();
}

/// Teams' bell as a super admin sees it (NOTIF-11, #39): an email that
/// failed and the one that stands for the rest of an hour's, under
/// "BattlePlan admin", among a team's own news.
Future<void> pumpNotificationsEmailFailed(
  WidgetTester tester, {
  required TeamScheme scheme,
}) async {
  NotificationItem item(
    String id,
    String body,
    Duration age, {
    NotifyKind kind = NotifyKind.emailFailed,
    String groupId = '',
    String title = 'BattlePlan admin',
    String route = '/admin/email-problems',
    bool read = false,
  }) => NotificationItem(
    id: id,
    groupId: GroupId(groupId),
    kind: kind,
    title: title,
    body: body,
    route: route,
    read: read,
    createdAt: DateTime.now().subtract(age),
  );
  await pumpTeam(
    tester,
    scheme: scheme,
    user: boss,
    notifications: FakeNotificationRepository([
      item(
        'n1',
        'Sam replied to you: Sounds good',
        const Duration(minutes: 2),
        kind: NotifyKind.reply,
        groupId: 'a',
        title: 'Thunder U14',
        route: '/g/a/chat',
      ),
      item(
        'n2',
        'Setup email to Pat Lee (pat@example.com) for Thunder U14, from Sam '
            "Rivera, failed: the day's email limit was reached.",
        const Duration(minutes: 6),
        route: '/admin/email-problems?id=f1',
      ),
      item(
        'n3',
        'Practice tomorrow at 6:00 PM',
        const Duration(minutes: 40),
        kind: NotifyKind.eventReminder,
        groupId: 'a',
        title: 'Thunder U14',
        route: '/g/a/schedule',
        read: true,
      ),
      item(
        'n4',
        'More emails are failing: 6 in the last hour. Latest: the '
            "day's email limit was reached.",
        const Duration(minutes: 50),
      ),
      item(
        'n5',
        'Invite to kim@example.com for Lightning, from Jo Park, failed: the '
            'provider rejected this address.',
        const Duration(hours: 3),
        route: '/admin/email-problems?id=f3',
        read: true,
      ),
    ]),
  );
  await pushTo(tester, '/notifications');
}

Future<void> goTo(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
  await tester.pumpAndSettle();
}

/// Teams' own list: a wide screen's rail scrolls too.
Finder get _teamsList => find
    .descendant(of: find.byType(TeamsScreen), matching: find.byType(Scrollable))
    .first;

/// On Teams, scrolls down to its rows under Your schedule (SCHED-2): See
/// all, Join, Create, and the default color scheme, which the cards push
/// below a phone's fold, so a test that looks only at what's on screen
/// still sees them. Join comes to the top of what shows, or as near as
/// the list goes: on a phone that's the end of the page, with About
/// BattlePlan (#167) in sight too; at twice the text About is further
/// down, at [scrollToTeamsAbout].
Future<void> scrollToTeamsRows(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.text('Join a Team or Group'),
    200,
    scrollable: _teamsList,
  );
  await tester.pumpAndSettle();
}

/// On Teams, scrolls to About BattlePlan, the last thing on it (#167).
Future<void> scrollToTeamsAbout(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.byType(AboutBattleplan),
    200,
    scrollable: _teamsList,
  );
  await tester.pumpAndSettle();
}

/// Pushes [path] over what's showing, as the app opens a pushed screen,
/// so its bar has the back row ("‹ Team settings", SPEC §5.4.1). [goTo]
/// alone leaves nothing to go back to, so no back row.
Future<void> pushTo(WidgetTester tester, String path) async {
  unawaited(
    GoRouter.of(tester.element(find.byType(Scaffold).first)).push(path),
  );
  await tester.pumpAndSettle();
}

/// A team screen opened from Team settings, as its row there opens it.
Future<void> pumpFromTeamSettings(
  WidgetTester tester, {
  required TeamScheme scheme,
  required String path,
}) async {
  await pumpTeam(tester, scheme: scheme);
  await goTo(tester, '/g/a/info');
  await pushTo(tester, path);
}

/// The Team tab (SPEC §5.3): the team's card with Invite and Dues, then
/// the roster.
Future<void> pumpTeamTab(
  WidgetTester tester, {
  required TeamScheme scheme,
  Group? team,
}) async {
  await pumpTeam(tester, scheme: scheme, team: team);
  await openTeamTab(tester);
}

/// The scene's team with its ledger turned on (TEAM-17), for the ledger's
/// pictures: a team's ledger is off until its admins turn it on.
Group get sceneLedgerTeam => sceneTeam.copyWith(ledgerEnabled: true);

/// A team screen opened from the Team tab, as the card's Invite and Dues
/// open theirs.
Future<void> pumpFromTeamTab(
  WidgetTester tester, {
  required TeamScheme scheme,
  required String path,
  Group? team,
}) async {
  await pumpTeamTab(tester, scheme: scheme, team: team);
  await pushTo(tester, path);
}

Future<void> pumpChat(WidgetTester tester, {required TeamScheme scheme}) =>
    pumpTeam(tester, scheme: scheme);

/// The chat after the coach calls off Tuesday's practice with Post to
/// chat (SCHED-7, #171): the card the cancel posts, with CANCELED across
/// it and why under it (#196), under the game's card, which is still on.
Future<void> pumpChatCanceled(
  WidgetTester tester, {
  required TeamScheme scheme,
}) => pumpTeam(
  tester,
  scheme: scheme,
  events: [
    for (final e in sceneEvents)
      if (e.id.value == 'e2')
        e.copyWith(
          canceledAt: DateTime.utc(2030, 10, 14),
          cancelNote: 'Rain out',
        )
      else
        e,
  ],
  messages: FakeMessageRepository([
    _msg(
      'm8',
      'coach',
      'Coach Lee',
      _chatAt(8, 9, 45),
      type: MessageType.event,
      text: 'Practice',
      eventId: 'e2',
    ),
    ...sceneMessages,
  ]),
);

/// The chat for the coach after an announcement (#50): "Seen by 2 of 5"
/// under it. Alex and Sam have read past it; Jo read up to the message
/// before it, Kim never opened the chat, and Max hasn't joined.
Future<void> pumpChatSeen(WidgetTester tester, {required TeamScheme scheme}) =>
    pumpTeam(
      tester,
      scheme: scheme,
      members: [
        for (final m in sceneMembers)
          switch (m.uid.value) {
            'alex' => m.copyWith(lastReadAt: _chatAt(8, 9, 50)),
            'sam' => m.copyWith(lastReadAt: _chatAt(8, 9, 46)),
            'jo' => m.copyWith(lastReadAt: _chatAt(8, 9, 41)),
            _ => m,
          },
        testMembership('a', 'kim', name: 'Kim Nguyen'),
        testMembership('a', 'max', name: 'Max Ortiz').copyWith(pending: true),
      ],
      messages: FakeMessageRepository([
        _msg(
          'm8',
          'coach',
          'Coach Lee',
          _chatAt(8, 9, 45),
          text: 'Practice moves to 5:00 on Monday. Bring both jerseys.',
        ).copyWith(announcement: true),
        ...sceneMessages,
      ]),
    );

/// The sheet the Seen by line opens (#50): who hasn't seen the
/// announcement, and Remind them.
Future<void> pumpChatSeenSheet(
  WidgetTester tester, {
  required TeamScheme scheme,
}) async {
  await pumpChatSeen(tester, scheme: scheme);
  await tester.tap(find.text('Seen by 2 of 5'));
  await tester.pumpAndSettle();
}

/// The chat with the emoji panel open in the keyboard's place (CHAT-2,
/// #170): two recent ones, Team favorites, then the groups.
Future<void> pumpChatEmoji(
  WidgetTester tester, {
  required TeamScheme scheme,
}) async {
  await pumpTeam(tester, scheme: scheme, recentEmojis: const ['🎉', '⚽']);
  await tester.tap(find.byTooltip('Emojis'));
  await tester.pumpAndSettle();
}

Future<void> pumpSchedule(
  WidgetTester tester, {
  required TeamScheme scheme,
}) async {
  await pumpTeam(tester, scheme: scheme);
  await tester.tap(find.text('Schedule'));
  await tester.pumpAndSettle();
}

Future<void> pumpEventDetails(
  WidgetTester tester, {
  required TeamScheme scheme,
}) async {
  await pumpSchedule(tester, scheme: scheme);
  await tester.tap(find.text('vs. Eagles').first);
  await tester.pumpAndSettle();
}

/// The coaches' plans of the scene's practice and game (SCHED-17, #216):
/// 75 of the practice's 90 minutes, and a lineup with a player who can't go
/// and one who may not.
List<EventPlan> get scenePlans => const [
  EventPlan(
    groupId: _team,
    eventId: EventId('e2'),
    activities: [
      PlanActivity(id: 'a1', name: 'Warm-up', minutes: 10),
      PlanActivity(
        id: 'a2',
        name: 'Passing in threes',
        minutes: 20,
        note: 'Two touches, then one. Switch sides halfway.',
      ),
      PlanActivity(id: 'a3', name: 'Corners', minutes: 15),
      PlanActivity(id: 'a4', name: 'Scrimmage', minutes: 30),
    ],
    notes: 'Bring the small goals and both sets of pinnies.',
  ),
  EventPlan(
    groupId: _team,
    eventId: EventId('e1'),
    lineup: [
      LineupSpot(playerId: PlayerId('noah'), position: 'GK'),
      LineupSpot(playerId: PlayerId('mia'), position: 'CM'),
      LineupSpot(playerId: PlayerId('ava'), position: 'ST'),
      LineupSpot(playerId: PlayerId('leo'), bench: true),
    ],
    notes: 'Press high. Watch their number 10.',
  ),
];

/// A coach's practice plan (SCHED-17, #216).
Future<void> pumpPracticePlan(
  WidgetTester tester, {
  required TeamScheme scheme,
}) async {
  await pumpTeam(
    tester,
    scheme: scheme,
    plans: FakeEventPlanRepository(scenePlans),
  );
  await pushTo(tester, '/g/a/schedule/e/e2');
  await pushTo(tester, '/g/a/schedule/e/e2/plan');
}

/// A coach's game plan: the starters, the bench, and Share lineup.
Future<void> pumpGamePlan(
  WidgetTester tester, {
  required TeamScheme scheme,
}) async {
  await pumpTeam(
    tester,
    scheme: scheme,
    plans: FakeEventPlanRepository(scenePlans),
  );
  await pushTo(tester, '/g/a/schedule/e/e1');
  await pushTo(tester, '/g/a/schedule/e/e1/plan');
}

/// An event's page on a team whose coaches RSVP too (#199), for a coach
/// who is also a player's parent: Noah's question, then their own, "Are
/// you coaching?", which Coach Lee answered Going. Sam Rivera, a parent
/// the admins marked Coach, hasn't answered.
Future<void> pumpEventCoaches(
  WidgetTester tester, {
  required TeamScheme scheme,
}) async {
  await pumpTeam(
    tester,
    scheme: scheme,
    team: sceneTeam.copyWith(
      coachesRsvp: true,
      coachesRsvpSince: DateTime.utc(2030, 9),
    ),
    members: [
      for (final m in sceneMembers)
        if (m.uid.value == 'sam') m.copyWith(coach: true) else m,
    ],
    answers: const [
      Rsvp(
        eventId: EventId('e1'),
        groupId: _team,
        participantType: ParticipantType.member,
        participantId: 'coach',
        participantName: 'Coach Lee',
        status: RsvpStatus.going,
      ),
    ],
  );
  await tester.tap(find.text('Schedule'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('vs. Eagles').first);
  await tester.pumpAndSettle();
}

/// The foot of the same page (#199): the players' count with the coaches'
/// under it, who's going, and the COACHES list, with RSVP for a coach
/// beside its label.
Future<void> pumpEventCoachesList(
  WidgetTester tester, {
  required TeamScheme scheme,
}) async {
  await pumpEventCoaches(tester, scheme: scheme);
  await tester.drag(find.byType(Scrollable).first, const Offset(0, -2000));
  await tester.pumpAndSettle();
}

/// The Cancel event question on an event's page (SCHED-7, #171): the
/// note, Notify team and Post to chat.
Future<void> pumpEventCancel(
  WidgetTester tester, {
  required TeamScheme scheme,
}) async {
  await pumpEventDetails(tester, scheme: scheme);
  await tester.tap(find.byTooltip('More actions'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Cancel event').last);
  await tester.pumpAndSettle();
}

/// A basic group's schedule (TEAM-14): Thunder Parents, 9 members who
/// each answer for themselves, in the person's scheme.
Future<void> pumpGroupSchedule(
  WidgetTester tester, {
  required TeamScheme scheme,
}) async {
  const p = GroupId('p');
  final events = FakeEventRepository([
    sceneEvent(
      'g1',
      day: 16,
      hour: 19,
      title: 'Snack schedule meeting',
      type: EventType.meeting,
      place: 'Library',
    ).copyWith(groupId: p, staffCounts: const RsvpCounts(going: 4, maybe: 1)),
    sceneEvent(
      'g2',
      day: 19,
      title: 'Fall party',
      type: EventType.social,
      place: "Rosa's Pizza",
    ).copyWith(groupId: p, staffCounts: const RsvpCounts(going: 6)),
  ]);
  await pumpApp(
    tester,
    auth: FakeAuthRepository(user: coach),
    prefs: _prefs(scheme: scheme),
    groups: {
      'a': sceneTeam,
      'p': testGroup(
        'p',
        'Thunder Parents',
      ).copyWith(kind: GroupKind.group, color: 0xFF0F8A5F, memberCount: 9),
    },
    memberships: [
      for (final m in sceneMembers)
        if (m.uid.value == coach.uid) m.copyWith(colorScheme: scheme) else m,
      testMembership(
        'p',
        coach.uid,
        role: MemberRole.owner,
        name: 'Coach Lee',
      ).copyWith(colorScheme: scheme),
      testMembership('p', 'sam', name: 'Sam Rivera'),
    ],
    users: FakeUserRepository()..colorScheme = scheme,
    eventRepo: events,
    rsvpRepo: FakeRsvpRepository(events),
    size: phoneSize,
  );
  await goTo(tester, '/g/p/schedule');
}

Future<void> pumpDocuments(
  WidgetTester tester, {
  required TeamScheme scheme,
}) async {
  await pumpTeam(tester, scheme: scheme);
  // "Docs" on the phone's tab bar (#64).
  await tester.tap(find.text('Docs'));
  await tester.pumpAndSettle();
}

Future<void> pumpAdminDashboard(
  WidgetTester tester, {
  required TeamScheme scheme,
}) async {
  await pumpTeam(tester, scheme: scheme, user: boss);
  await goTo(tester, '/admin');
}

/// The main screens by name, for tests that go through them all.
final Map<
  String,
  Future<void> Function(WidgetTester, {required TeamScheme scheme})
>
mainScreens = {
  'sign_in': pumpSignIn,
  'chat': pumpChat,
  'schedule': pumpSchedule,
  'event_details': pumpEventDetails,
  'documents': pumpDocuments,
  'admin_dashboard': pumpAdminDashboard,
};

/// A wide screen: a laptop browser window, for the rail layout (SPEC §5.5).
const wideSize = Size(1280, 800);

/// Every key screen with a golden in every color scheme (SPEC §7.4): the main
/// screens, and welcome, Teams (and its rows under Your schedule), Your
/// schedule, Profile, Team settings, the team switcher, the Team tab,
/// settings, invite, both Color scheme screens, a group's schedule, Dues (an
/// admin's, a due, Who owes what, and a member's and a guardian's own), Your
/// icon, the chat and schedule of a parent who hasn't picked their player
/// yet, the wide rail layout, the theme editor, the dues tags (#176), ranked
/// choice polls and their ranking sheet (#178), a canceled event's card in
/// the chat (#196), an event's page where coaches RSVP too (#199), and the
/// coach's whiteboard on a baseball and a volleyball team.
final Map<
  String,
  Future<void> Function(WidgetTester, {required TeamScheme scheme})
>
goldenScreens = {
  ...mainScreens,
  'event_cancel': pumpEventCancel,
  // Coaches RSVP too (#199): a coach's own question, and the COACHES list.
  'event_coaches': pumpEventCoaches,
  'event_coaches_list': pumpEventCoachesList,
  // The coaches' plans (#216): a practice's, and a game's lineup.
  'practice_plan': pumpPracticePlan,
  'game_plan': pumpGamePlan,
  'welcome': (tester, {required scheme}) => pumpApp(
    tester,
    auth: FakeAuthRepository(user: coach),
    prefs: _prefs(scheme: scheme),
    users: FakeUserRepository()..colorScheme = scheme,
    size: phoneSize,
  ),
  // The top (SPEC §5.1), and a team's settings (§5.2).
  'teams': (tester, {required scheme}) async {
    await pumpTeam(tester, scheme: scheme);
    await goTo(tester, '/teams');
  },
  // Teams scrolled to its rows, which Your schedule's cards (SCHED-2) push
  // below the fold: See all, Join, Create, the default color scheme, and
  // About BattlePlan last (#167).
  'teams_rows': (tester, {required scheme}) async {
    await pumpTeam(tester, scheme: scheme);
    await goTo(tester, '/teams');
    await scrollToTeamsRows(tester);
  },
  // Your schedule's page, from See all on Teams (SCHED-2).
  'your_schedule': (tester, {required scheme}) async {
    await pumpTeam(tester, scheme: scheme);
    await goTo(tester, '/teams');
    await pushTo(tester, '/teams/schedule');
  },
  'profile': (tester, {required scheme}) async {
    await pumpTeam(tester, scheme: scheme);
    await goTo(tester, '/profile');
  },
  // From the chat's gear, with the chevron alone.
  'team_settings': (tester, {required scheme}) async {
    await pumpTeam(tester, scheme: scheme);
    await pushTo(tester, '/g/a/info');
  },
  // Team admin's Features (TEAM-17): Dues on and the ledger off, as a
  // team starts, with what turning each off does.
  'team_admin_features': (tester, {required scheme}) async {
    await pumpTeam(tester, scheme: scheme);
    await pushTo(tester, '/g/a/info');
    await pushTo(tester, '/g/a/settings');
    await tester.scrollUntilVisible(
      find.text('Features'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    // Features at the top, with both switches below it.
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -120));
    await tester.pumpAndSettle();
  },
  'team_switcher': (tester, {required scheme}) async {
    await pumpTeam(tester, scheme: scheme);
    await tester.tap(find.bySemanticsLabel(RegExp('Switch team: Thunder U14')));
    await tester.pumpAndSettle();
  },
  'team_tab': pumpTeamTab,
  // From Profile.
  'settings': (tester, {required scheme}) async {
    await pumpTeam(tester, scheme: scheme);
    await goTo(tester, '/profile');
    await pushTo(tester, '/settings');
  },
  'invite': (tester, {required scheme}) =>
      pumpFromTeamTab(tester, scheme: scheme, path: '/g/a/invite'),
  'chat_wide': (tester, {required scheme}) =>
      pumpTeam(tester, scheme: scheme, size: wideSize),
  // The emoji panel in the keyboard's place (CHAT-2, #170).
  'chat_emoji': pumpChatEmoji,
  // A canceled event's card in the chat (#196).
  'chat_canceled': pumpChatCanceled,
  // Who's seen an announcement (#50): the line under it, and its sheet.
  'chat_seen': pumpChatSeen,
  'chat_seen_sheet': pumpChatSeenSheet,
  // Ranked choice polls (#178): an open one's points, high to low, with my
  // places, and my closed one's winner; then the sheet to change my order.
  'poll_ranked': pumpRankedPolls,
  'poll_rank_sheet': (tester, {required scheme}) async {
    await pumpRankedPolls(tester, scheme: scheme);
    await tester.tap(find.text('Change ranking'));
    await tester.pumpAndSettle();
  },
  // Color scheme: how I see a team, and my default (SET-2).
  'color_scheme': (tester, {required scheme}) =>
      pumpFromTeamSettings(tester, scheme: scheme, path: '/g/a/scheme'),
  'color_scheme_default': (tester, {required scheme}) async {
    await pumpTeam(tester, scheme: scheme);
    await goTo(tester, '/teams/scheme');
  },
  'group_schedule': pumpGroupSchedule,
  // Manage dues (DUES-1, DUES-5, #237): everyone's, for the admins.
  'dues': (tester, {required scheme}) =>
      pumpFromTeamTab(tester, scheme: scheme, path: '/g/a/dues/manage'),
  // The ledger (LEDGER-1): the balance, money in and out, and the lines
  // under each month's name, as the owner sees it from the Team card.
  'ledger': (tester, {required scheme}) => pumpFromTeamTab(
    tester,
    scheme: scheme,
    path: '/g/a/ledger',
    team: sceneLedgerTeam,
  ),
  // One line (LEDGER-3): its details, a receipt, and who added it.
  'ledger_entry': (tester, {required scheme}) async {
    await pumpFromTeamTab(
      tester,
      scheme: scheme,
      path: '/g/a/ledger',
      team: sceneLedgerTeam,
    );
    await pushTo(tester, '/g/a/ledger/l2');
  },
  // Who sees it (LEDGER-2): the owner's treasurers, each at a level.
  'ledger_treasurers': (tester, {required scheme}) async {
    await pumpFromTeamTab(
      tester,
      scheme: scheme,
      path: '/g/a/ledger',
      team: sceneLedgerTeam,
    );
    await pushTo(tester, '/g/a/ledger/treasurers');
  },
  // One due's breakdown (DUES-2): who owes most first, each with what
  // they've paid and what's left.
  'dues_due': (tester, {required scheme}) async {
    await pumpFromTeamTab(tester, scheme: scheme, path: '/g/a/dues/manage');
    await pushTo(tester, '/g/a/dues/manage/d0');
  },
  // Who owes what (DUES-5): everyone across every due, by person.
  'dues_people': (tester, {required scheme}) async {
    await pumpFromTeamTab(tester, scheme: scheme, path: '/g/a/dues/manage');
    await pushTo(tester, '/g/a/dues/manage/people');
  },
  // Who runs the dues without being an admin (DUES-6): the owner's Dues
  // Admins, Jo, and Add a Dues Admin.
  'dues_admins': (tester, {required scheme}) async {
    await pumpFromTeamTab(tester, scheme: scheme, path: '/g/a/dues/manage');
    await pushTo(tester, '/g/a/dues/manage/admins');
  },
  // Every tag a share can have (#175): Who owes what on a Monday, with a
  // share due Friday (Due soon), one due today, one 5 days ago (no date
  // tag) and one 17 days ago (Past due), each beside Unpaid, Partly paid,
  // Paid or Waived, and what was waived apart from what was paid.
  'dues_tags': (tester, {required scheme}) async {
    await pumpTeam(
      tester,
      scheme: scheme,
      dues: sceneTagDues(),
      overrides: [clockProvider.overrideWithValue(() => sceneTagsToday)],
    );
    await openTeamTab(tester);
    await pushTo(tester, '/g/a/dues/manage');
    await pushTo(tester, '/g/a/dues/manage/people');
  },
  // Leo's uniform fee, as an admin opens it (#175): $10 waived for a
  // sibling, $20 paid, and Waive part beside Record a payment.
  'dues_share': (tester, {required scheme}) async {
    await pumpTeam(
      tester,
      scheme: scheme,
      dues: sceneTagDues(),
      overrides: [clockProvider.overrideWithValue(() => sceneTagsToday)],
    );
    await openTeamTab(tester);
    await pushTo(tester, '/g/a/dues/manage');
    await pushTo(tester, '/g/a/dues/manage/d0');
    // At large text Leo's row can start past what the list has built.
    await tester.scrollUntilVisible(
      find.text('Leo #9'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leo #9'));
    await tester.pumpAndSettle();
  },
  // Dues itself, for an admin (#237): what everyone gets, with the way to
  // Manage dues at the top.
  'dues_own': (tester, {required scheme}) =>
      pumpFromTeamTab(tester, scheme: scheme, path: '/g/a/dues'),
  // See as a family (DUES-8): an admin looks at Sam's Dues page.
  'dues_as': (tester, {required scheme}) async {
    await pumpTeam(tester, scheme: scheme, dues: sceneFamilyDues());
    await openTeamTab(tester);
    await pushTo(tester, '/g/a/dues/manage');
    await pushTo(tester, '/g/a/dues/manage/as/member/sam');
  },
  // What a parent sees (DUES-2, DUES-3): Leo's dues, and how to pay.
  'dues_member': (tester, {required scheme}) async {
    await pumpTeam(tester, scheme: scheme, user: sam, dues: sceneFamilyDues());
    await goTo(tester, '/g/a/dues');
  },
  // A guardian of two players: each share says whose it is.
  'dues_guardian': (tester, {required scheme}) async {
    await pumpTeam(
      tester,
      scheme: scheme,
      user: alex,
      dues: sceneFamilyDues(),
      links: [
        ...sceneLinks,
        const GuardianLink(
          playerId: PlayerId('ava'),
          groupId: _team,
          uid: UserId('alex'),
        ),
      ],
    );
    await goTo(tester, '/g/a/dues');
  },
  'your_icon': (tester, {required scheme}) async {
    await pumpTeam(tester, scheme: scheme);
    await goTo(tester, '/profile/icon');
  },
  // A new parent, not linked to a player yet (PLAYER-3): the card at the
  // top of the chat, and the line on the schedule's cards.
  'chat_pick': pumpNewParent,
  'schedule_pick': (tester, {required scheme}) async {
    await pumpNewParent(tester, scheme: scheme);
    await tester.tap(find.text('Schedule'));
    await tester.pumpAndSettle();
  },
  // The theme editor (#88, ADMIN-10): the scheme's own colors, as a super
  // admin opens it from Themes.
  'admin_theme_editor': (tester, {required scheme}) async {
    await pumpTeam(tester, scheme: scheme, user: boss);
    await goTo(tester, '/admin/themes');
    await pushTo(tester, '/admin/themes/${scheme.value}');
  },
  // The dues tags (#176, ADMIN-12): the preview of every tag in all twelve
  // schemes, then each tag's words and colors, as a super admin opens it.
  'admin_due_tags': (tester, {required scheme}) async {
    await pumpTeam(tester, scheme: scheme, user: boss);
    await goTo(tester, '/admin/dues-tags');
  },
  // Emails that failed (#39, ADMIN-14): the Super Admin Panel's page, and
  // Teams' bell with two of them under "BattlePlan admin" (NOTIF-11).
  'admin_email_problems': pumpEmailProblems,
  'notifications_email_failed': pumpNotificationsEmailFailed,
  // The coach's whiteboard (BOARD-2) on a baseball team, with the mockup's
  // relay on it: Boot Camp's board pieces (#87).
  'plays': (tester, {required scheme}) => pumpWhiteboard(
    tester,
    scheme: scheme,
    sport: Sport.baseball,
    board: PlayBoard.baseball,
    variant: BoardVariant.full,
    elements: sceneRelay,
  ),
  // A volleyball team's: both sides in a 5-1, the net between them.
  'plays_volleyball': (tester, {required scheme}) => pumpWhiteboard(
    tester,
    scheme: scheme,
    sport: Sport.volleyball,
    board: PlayBoard.volleyball,
    variant: BoardVariant.full,
    elements: startingStep(
      teamFormations(PlayBoard.volleyball, BoardVariant.full)[1],
      opponentFormations(PlayBoard.volleyball, BoardVariant.full)[1],
      ball: ballSpot(PlayBoard.volleyball, BoardVariant.full),
    ).elements,
  ),
  // Saved plays filling a phone (BOARD-4, #209): the relay with its steps
  // and notes, and a half court with the team's lane.
  'play_baseball': (tester, {required scheme}) => pumpSavedPlay(
    tester,
    scheme: scheme,
    play: Play(
      id: const PlayId('relay'),
      groupId: const GroupId('a'),
      board: PlayBoard.baseball,
      variant: BoardVariant.full,
      title: 'Relay home',
      note:
          'Center and right both go to the ball. The second baseman takes '
          'the throw on the grass, turns toward home, and throws one hop to '
          'the catcher.',
      steps: [for (var i = 0; i < 3; i++) PlayStep(elements: sceneRelay)],
      updatedAt: DateTime(2026, 10, 15),
    ),
  ),
  'play_basketball': (tester, {required scheme}) => pumpSavedPlay(
    tester,
    scheme: scheme,
    play: Play(
      id: const PlayId('manToMan'),
      groupId: const GroupId('a'),
      board: PlayBoard.basketball,
      variant: BoardVariant.half,
      title: 'Man to man',
      steps: [
        startingStep(
          teamFormations(PlayBoard.basketball, BoardVariant.half).first,
          opponentFormations(PlayBoard.basketball, BoardVariant.half).first,
          ball: ballSpot(PlayBoard.basketball, BoardVariant.half),
        ),
      ],
      updatedAt: DateTime(2026, 10, 15),
    ),
  ),
};

/// The team's coach looking at [play], one of its saved plays, over the
/// list it's in.
Future<void> pumpSavedPlay(
  WidgetTester tester, {
  required TeamScheme scheme,
  required Play play,
}) async {
  await pumpTeam(tester, scheme: scheme, plays: FakePlayRepository([play]));
  await goTo(tester, '/g/a/plays/${play.id.value}');
}

/// The team (playing [sport]) on its Plays tab, its coach's whiteboard
/// holding [elements] on [board].
Future<void> pumpWhiteboard(
  WidgetTester tester, {
  required TeamScheme scheme,
  required Sport sport,
  required PlayBoard board,
  required BoardVariant variant,
  required List<BoardElement> elements,
}) async {
  final whiteboard = MemoryWhiteboardStore();
  await whiteboard.save(const GroupId('a'), (
    board: board,
    variant: variant,
    title: '',
    note: '',
    steps: [PlayStep(elements: elements)],
  ));
  await pumpTeam(
    tester,
    scheme: scheme,
    team: sceneTeam.copyWith(sport: sport),
    overrides: [whiteboardStoreProvider.overrideWithValue(whiteboard)],
  );
  await goTo(tester, '/g/a/plays');
}

/// The mockup's relay (style 31's Plays, #87), on the baseball board: the
/// nine in the field, a runner off second and the batter; center field and
/// right field go to the ball, the second baseman out to take the throw
/// and relay it home, the runner rounds third, the batter heads for first.
/// Drawn from the mockup's own points, on its 390 by 401.8 board, which
/// showed the field from 16 feet in at each side and 4% from the top.
final List<BoardElement> sceneRelay = () {
  BoardPoint p(double x, double y) {
    const side = 16 / BaseballField.widthFeet;
    return (x: side + x / 390 * (1 - 2 * side), y: 0.04 + y / 401.8 * 0.96);
  }

  // A curved run: the mockup's quadratic curve, then its arrow's point.
  List<BoardPoint> curve(
    (double, double) a,
    (double, double) c,
    (double, double) e,
    (double, double) tip,
  ) => [
    for (var i = 0; i <= 12; i++)
      p(_bezier(a.$1, c.$1, e.$1, i / 12), _bezier(a.$2, c.$2, e.$2, i / 12)),
    p(tip.$1, tip.$2),
  ];
  var n = 0;
  BoardElement run(ArrowKind kind, List<BoardPoint> points) =>
      BoardElement.arrow(id: 'r${n++}', kind: kind, points: points);
  BoardElement at(MarkerSide side, String label, double x, double y) =>
      BoardElement.marker(id: 'm${n++}', at: p(x, y), side: side, label: label);
  return [
    run(ArrowKind.run, [p(206.7, 88.4), p(269.6, 64.6)]),
    run(ArrowKind.run, [p(304.2, 135.7), p(284.5, 71.9)]),
    run(ArrowKind.run, [p(237.2, 243.7), p(281.9, 207.4)]),
    run(ArrowKind.pass, [p(281.1, 71.6), p(283.9, 196.9)]),
    run(ArrowKind.pass, [p(279.5, 213.5), p(208.9, 335.8)]),
    run(ArrowKind.run, [p(84.3, 159.9), p(101.2, 257.5)]),
    run(
      ArrowKind.run,
      curve((185, 255.8), (125.3, 304.2), (161.7, 336.6), (163.3, 338)),
    ),
    run(
      ArrowKind.run,
      curve((186.6, 350.5), (225, 353.9), (244.3, 318.6), (245.4, 316.6)),
    ),
    at(MarkerSide.team, 'P', 195, 306),
    at(MarkerSide.team, 'C', 195, 370.6),
    at(MarkerSide.team, '1B', 256.7, 284.4),
    at(MarkerSide.team, '2B', 227.5, 251.6),
    at(MarkerSide.team, 'SS', 162.5, 251.6),
    at(MarkerSide.team, '3B', 133.3, 284.4),
    at(MarkerSide.team, 'LF', 82.1, 147.6),
    at(MarkerSide.team, 'CF', 195, 92.8),
    at(MarkerSide.team, 'RF', 307.9, 147.6),
    at(MarkerSide.opponent, 'R', 193.3, 247.4),
    at(MarkerSide.opponent, 'B', 180.4, 359.9),
    at(MarkerSide.ball, '', 280.9, 60.3),
  ];
}();

/// A quadratic Bézier's coordinate at [t], from [a] through [c] to [e].
double _bezier(double a, double c, double e, double t) =>
    (1 - t) * (1 - t) * a + 2 * (1 - t) * t * c + t * t * e;

/// The team as Sam, a parent who just joined and isn't linked to a player
/// yet (PLAYER-3), opened on the chat, whose card says how to answer
/// RSVPs. With [waiting], Sam has asked to be linked to Leo, and a team
/// admin hasn't approved it yet.
Future<void> pumpNewParent(
  WidgetTester tester, {
  required TeamScheme scheme,
  bool waiting = false,
}) => pumpTeam(
  tester,
  scheme: scheme,
  user: sam,
  links: [
    for (final l in sceneLinks)
      if (l.uid.value != 'sam') l,
  ],
  requests: [
    if (waiting)
      const GuardianRequest(
        playerId: PlayerId('leo'),
        groupId: _team,
        uid: UserId('sam'),
        status: GuardianRequestStatus.pending,
      ),
  ],
);

/// Screens as a computer shows them, for tests run as one (a
/// TargetPlatformVariant of macOS, a Mac's browser): the emoji pop-up over
/// the chat, above the list a ":word" suggests (CHAT-2, #170).
final Map<
  String,
  Future<void> Function(WidgetTester, {required TeamScheme scheme})
>
computerScreens = {
  'chat_emoji_wide': (tester, {required scheme}) async {
    await pumpTeam(
      tester,
      scheme: scheme,
      size: wideSize,
      recentEmojis: const ['🎉', '⚽'],
    );
    await tester.tap(find.byTooltip('Emojis'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byWidgetPredicate((w) => w is TextField && w.maxLines == 6),
      'Nice :fi',
    );
    await tester.pumpAndSettle();
  },
};
