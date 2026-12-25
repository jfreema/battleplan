// Read-only members (SPEC TEAM-18, #218): a team's admins let someone see
// everything a member sees and change none of it.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/widgets/info_tag.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/chat/domain/message.dart';
import 'package:battleplan/features/chat/presentation/composer.dart';
import 'package:battleplan/features/chat/presentation/photo_grid.dart';
import 'package:battleplan/features/chat/presentation/seen_by_sheet.dart';
import 'package:battleplan/features/documents/domain/document_rules.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/groups/presentation/person_screen.dart';
import 'package:battleplan/features/groups/presentation/read_only_page.dart';
import 'package:battleplan/features/groups/presentation/roster_screen.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/players/presentation/date_of_birth_field.dart';
import 'package:battleplan/features/plays/domain/play.dart';
import 'package:battleplan/features/plays/domain/play_rules.dart';
import 'package:battleplan/features/plays/presentation/play_editor_screen.dart';
import 'package:battleplan/features/plays/presentation/play_screen.dart';
import 'package:battleplan/features/schedule/domain/assignment.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/event_plan.dart';
import 'package:battleplan/features/schedule/domain/rsvp.dart';
import 'package:battleplan/features/schedule/domain/schedule_rules.dart';
import 'package:battleplan/features/schedule/presentation/event_details_screen.dart';
import 'package:battleplan/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';
import 'helpers/scenes.dart';

const alex = AuthUser(
  uid: 'alex',
  email: 'alex@example.com',
  displayName: 'Alex Kim',
  emailVerified: true,
);

/// The scene's people with Alex, Mia's parent, read-only.
List<Membership> readOnlyAlex() => [
  for (final m in sceneMembers)
    if (m.uid.value == 'alex') m.copyWith(readOnly: true) else m,
];

/// The scene's team as [alex], read-only or ([plain]) an ordinary member,
/// so each test shows what's gone was there.
Future<void> pumpAsAlex(
  WidgetTester tester, {
  bool plain = false,
  List<GuardianLink>? links,
  FakeMessageRepository? messages,
  FakePollRepository? pollRepo,
  FakeAssignmentRepository? assignments,
  Group? team,
  Size size = const Size(400, 1600),
}) => pumpTeam(
  tester,
  scheme: TeamScheme.navy,
  user: alex,
  members: plain ? null : readOnlyAlex(),
  links: links,
  messages: messages,
  pollRepo: pollRepo,
  assignments: assignments,
  team: team,
  size: size,
);

void main() {
  final team = testGroup('a', 'Thunder');
  final member = testMembership('a', 'maria', name: 'Maria Rodriguez');
  final readOnly = member.copyWith(readOnly: true);

  group('the rules the screens go by', () {
    test('only a plain member is read-only, whatever is stored', () {
      expect(member.isReadOnly, isFalse);
      expect(readOnly.isReadOnly, isTrue);
      for (final role in [
        MemberRole.owner,
        MemberRole.admin,
        MemberRole.participant,
      ]) {
        expect(readOnly.copyWith(role: role).isReadOnly, isFalse);
      }
    });

    test(
      'plays: a play maker draws and a member posts; read-only, neither',
      () {
        final maker = member.copyWith(playMaker: true);
        expect(canEditPlays(team, maker), isTrue);
        expect(canEditPlays(team, maker.copyWith(readOnly: true)), isFalse);
        expect(canPostPlays(team, member), isTrue);
        expect(canPostPlays(team, readOnly), isFalse);
        expect(
          canPostPlays(
            team.copyWith(archivedAt: DateTime.utc(2026, 11)),
            member,
          ),
          isFalse,
        );
        expect(canPostPlays(team, null), isFalse);
        expect(canPostPlays(null, member), isFalse);
      },
    );

    test('documents: none added, and their own not changed', () {
      final own = sceneDocuments.first.copyWith(uploadedBy: 'maria');
      expect(canAddDocuments(team, member), isTrue);
      expect(canAddDocuments(team, readOnly), isFalse);
      expect(canManageDocument(own, team, member), isTrue);
      expect(canDeleteDocument(own, team, member), isTrue);
      expect(canManageDocument(own, team, readOnly), isFalse);
      expect(canDeleteDocument(own, team, readOnly), isFalse);
      // They still report someone else's (SAFE-1).
      expect(canReportDocument(sceneDocuments.first, readOnly), isTrue);
      // A super admin changes any team's (§3), but adds one as someone on
      // the team, which a read-only member doesn't (the rules' takesPart).
      expect(canManageDocument(own, team, readOnly, superAdmin: true), isTrue);
      expect(canAddDocuments(team, member, superAdmin: true), isTrue);
      expect(canAddDocuments(team, readOnly, superAdmin: true), isFalse);
    });

    test('the schedule: no events, answers, or tasks', () {
      final open = team.copyWith(
        settings: const GroupSettings(membersCanCreateEvents: true),
      );
      final own = sceneEvents.first.copyWith(createdBy: 'maria');
      final now = own.startAt.subtract(const Duration(days: 1));
      expect(canCreateEvents(open, member), isTrue);
      expect(canCreateEvents(open, readOnly), isFalse);
      expect(canCreateEvents(open, readOnly, superAdmin: true), isTrue);
      expect(canManageEvent(own, open, member), isTrue);
      expect(canManageEvent(own, open, readOnly), isFalse);
      expect(canRepost(own, open, member, now: now), isTrue);
      expect(canRepost(own, open, readOnly, now: now), isFalse);
      expect(canVolunteer(open, member), isTrue);
      expect(canVolunteer(open, readOnly), isFalse);
      expect(canAnswerNow(own, open, member, now), isTrue);
      expect(canAnswerNow(own, open, readOnly, now), isFalse);
      // Marked Coach by an older server, they'd see the plan and leave it.
      final coach = readOnly.copyWith(coach: true);
      expect(PlanKind.of(own.type), isNotNull);
      expect(canSeePlan(own, open, coach), isTrue);
      expect(canEditPlan(own, open, coach), isFalse);
      expect(canEditPlan(own, open, coach.copyWith(readOnly: false)), isTrue);
      expect(answersAsCoach(coach, coachesRsvp: true), isFalse);
    });

    test('a basic group waits on nobody who is read-only', () {
      final roster = [
        testMembership('a', 'coach', role: MemberRole.owner),
        member,
        testMembership('a', 'sam').copyWith(readOnly: true),
        testMembership('a', 'jo').copyWith(readOnly: true),
      ];
      // Sam answered before; Jo never did.
      final rsvps = [
        const Rsvp(
          groupId: GroupId('a'),
          eventId: EventId('e1'),
          participantType: ParticipantType.member,
          participantId: 'sam',
          participantName: 'sam',
          status: RsvpStatus.going,
          respondedBy: 'sam',
        ),
      ];
      List<String> ids({bool withReadOnly = false}) => [
        for (final p in eventParticipants(
          roster,
          const [],
          isTeam: false,
          rsvps: rsvps,
          withReadOnly: withReadOnly,
        ).staff)
          p.id,
      ];
      expect(ids(), ['coach', 'maria', 'sam']);
      // An admin still picks anyone to answer for.
      expect(ids(withReadOnly: true), ['coach', 'maria', 'sam', 'jo']);
      expect(unansweredOf(rsvps, roster, const [], isTeam: false), (
        open: 2,
        coaches: 0,
        total: 3,
      ));
      final group = team.copyWith(memberCount: 4, readOnlyCount: 2);
      expect(group.answeringCount, 2);
      expect(group.copyWith(readOnlyCount: 0).answeringCount, 4);
      expect(group.copyWith(readOnlyCount: 9).answeringCount, 0);
    });

    test('nobody asks them who they are here for', () {
      PlayerPick pick(Membership me) => playerPickOf(
        me: me,
        archived: false,
        links: const [],
        requests: const [],
        pendingPlayers: const [],
        players: scenePlayers,
      );
      expect(pick(member).stage, PlayerPickStage.ask);
      expect(pick(readOnly), const PlayerPick());
    });

    test('their page says so for each team', () {
      final l10n = AppLocalizationsEn();
      expect(roleLineOf(l10n, readOnly), 'Read-only');
      expect(
        roleLineOf(l10n, readOnly.copyWith(playerSummary: 'Emma #7')),
        'Read-only · Parent of Emma #7',
      );
      expect(
        roleLineOf(l10n, readOnly.copyWith(role: MemberRole.admin)),
        'Admin',
      );
    });
  });

  group("an admin's switch", () {
    Finder onCard(Finder what) =>
        find.descendant(of: find.byType(MemberCard), matching: what);
    final readOnlySwitch = find.widgetWithText(SwitchListTile, 'Read-only');
    final tag = find.widgetWithText(InfoTag, 'Read-only');

    Future<FakeMemberRepository> openCard(
      WidgetTester tester, {
      AuthUser viewer = coach,
      MemberRole role = MemberRole.owner,
      Membership? target,
      Group? on,
    }) async {
      final members = FakeMemberRepository([
        if (viewer.uid != 'coach')
          testMembership('a', 'coach', role: MemberRole.owner, name: 'Lee'),
        testMembership('a', viewer.uid, role: role, name: 'Viewer Vee'),
        target ?? member,
      ]);
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: viewer),
        groups: {'a': on ?? team},
        memberRepo: members,
      );
      await openTeamTab(
        tester,
        label: (on ?? team).hasPlayers ? 'Team' : 'People',
      );
      await tester.tap(find.text('Maria Rodriguez'));
      await tester.pumpAndSettle();
      return members;
    }

    testWidgets('makes a member read-only from their card, which turns Coach '
        'and Play maker off and keeps them off', (tester) async {
      final members = await openCard(
        tester,
        target: member.copyWith(coach: true, playMaker: true),
      );
      SwitchListTile at(String label) => tester.widget<SwitchListTile>(
        find.widgetWithText(SwitchListTile, label),
      );
      expect(at('Coach').value, isTrue);
      expect(at('Play maker').value, isTrue);
      await tester.ensureVisible(readOnlySwitch);
      expect(
        find.text(
          "Sees what members see, but can't chat, vote, RSVP, or change "
          'anything',
        ),
        findsOneWidget,
      );
      expect(at('Read-only').value, isFalse);
      await tester.tap(readOnlySwitch);
      await tester.pumpAndSettle();
      expect(members.calls, ['readOnly maria true']);
      expect(at('Read-only').value, isTrue);
      expect(onCard(tag), findsOneWidget);
      for (final label in ['Coach', 'Play maker']) {
        expect(at(label).value, isFalse);
        expect(at(label).onChanged, isNull);
      }
      await tester.tap(readOnlySwitch);
      await tester.pumpAndSettle();
      expect(members.calls.last, 'readOnly maria false');
      expect(onCard(tag), findsNothing);
      expect(at('Coach').onChanged, isNotNull);
    });

    testWidgets('is there in a basic group too', (tester) async {
      final members = await openCard(
        tester,
        on: team.copyWith(kind: GroupKind.group),
      );
      await tester.tap(readOnlySwitch);
      await tester.pumpAndSettle();
      expect(members.calls, ['readOnly maria true']);
      expect(onCard(tag), findsOneWidget);
    });

    testWidgets("isn't on an admin, who can't be", (tester) async {
      await openCard(tester, target: readOnly.copyWith(role: MemberRole.admin));
      expect(readOnlySwitch, findsNothing);
      expect(onCard(tag), findsNothing);
    });

    testWidgets("isn't shown to members, who see the tag: on the card, and "
        "on the person's row of the member list", (tester) async {
      await openCard(
        tester,
        viewer: alex,
        role: MemberRole.member,
        target: readOnly,
      );
      expect(readOnlySwitch, findsNothing);
      expect(onCard(tag), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.byType(MemberCard), findsNothing);
      expect(
        find.descendant(
          of: find.widgetWithText(ListTile, 'Maria Rodriguez'),
          matching: tag,
        ),
        findsOneWidget,
      );
      // Only on theirs.
      expect(tag, findsOneWidget);
    });

    testWidgets("is on a player's own row when the account is a player's", (
      tester,
    ) async {
      await pumpAsAlex(
        tester,
        links: [
          const GuardianLink(
            playerId: PlayerId('mia'),
            groupId: GroupId('a'),
            uid: UserId('alex'),
            relation: PlayerRelation.self,
          ),
        ],
      );
      await openTeamTab(tester);
      expect(
        find.descendant(
          of: find.widgetWithText(ListTile, 'Mia Kim'),
          matching: tag,
        ),
        findsOneWidget,
      );
    });
  });

  group('in the chat', () {
    testWidgets('a line says so where the box to type in would be', (
      tester,
    ) async {
      await pumpAsAlex(tester, plain: true);
      expect(find.byType(Composer), findsOneWidget);
      expect(find.byKey(const Key('chat-read-only')), findsNothing);

      await pumpAsAlex(tester);
      expect(find.byType(Composer), findsNothing);
      expect(
        find.text(
          "You're read-only on this team. You can see the chat, but not post.",
        ),
        findsOneWidget,
      );
    });

    testWidgets('a group says group, and an empty chat asks nothing', (
      tester,
    ) async {
      await pumpAsAlex(
        tester,
        messages: FakeMessageRepository(),
        team: sceneTeam.copyWith(kind: GroupKind.group),
      );
      expect(
        find.text(
          "You're read-only in this group. You can see the chat, but not "
          'post.',
        ),
        findsOneWidget,
      );
      expect(find.text('No messages yet.'), findsOneWidget);
      expect(find.textContaining('Say hi'), findsNothing);
    });

    Message text(String id, String author, String words) => Message(
      id: id,
      groupId: const GroupId('a'),
      authorId: author,
      authorName: author,
      type: MessageType.text,
      text: words,
      createdAt: DateTime(2025, 3, 8, 9),
    );

    testWidgets("someone else's message can be copied and reported, not "
        'answered or reacted to', (tester) async {
      for (final plain in [true, false]) {
        await pumpAsAlex(
          tester,
          plain: plain,
          messages: FakeMessageRepository([text('m1', 'sam', 'Hello all')]),
        );
        await tester.longPress(find.text('Hello all'));
        await tester.pumpAndSettle();
        expect(find.text('Copy text'), findsOneWidget);
        expect(find.text('Report'), findsOneWidget);
        final does = plain ? findsOneWidget : findsNothing;
        expect(find.text('Reply'), does);
        expect(find.byType(Divider), plain ? findsWidgets : findsNothing);
      }
    });

    testWidgets("their own from before can't be edited or deleted", (
      tester,
    ) async {
      for (final plain in [true, false]) {
        await pumpAsAlex(
          tester,
          plain: plain,
          messages: FakeMessageRepository([text('m1', 'alex', 'Hello all')]),
        );
        await tester.longPress(find.text('Hello all'));
        await tester.pumpAndSettle();
        expect(find.text('Copy text'), findsOneWidget);
        final does = plain ? findsOneWidget : findsNothing;
        expect(find.text('Edit'), does);
        expect(find.text('Delete'), does);
      }
    });

    testWidgets('their own photo has no menu, with nothing left to put in '
        'one', (tester) async {
      for (final plain in [true, false]) {
        await pumpAsAlex(
          tester,
          plain: plain,
          messages: FakeMessageRepository([
            text('m1', 'alex', '').copyWith(
              type: MessageType.image,
              attachments: const [
                Attachment(path: 'p', width: 40, height: 40, size: 9),
              ],
            ),
          ]),
        );
        await tester.longPress(find.byType(PhotoGrid));
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), plain ? findsOneWidget : findsNothing);
      }
    });

    testWidgets('what was still sending when it was turned on can only be '
        'deleted: a text, a photo, and a poll', (tester) async {
      Future<void> addMenu(String choice) async {
        await tester.tap(find.byTooltip('Add photos or a poll'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(choice));
        await tester.pumpAndSettle();
      }

      Future<void> tapSend() async {
        await tester.pump();
        await tester.tap(find.byTooltip('Send'));
        await tester.pumpAndSettle();
      }

      final sends = <String, Future<void> Function()>{
        'a text': () async {
          await tester.enterText(find.byType(TextField), 'Rain check?');
          await tapSend();
        },
        'a photo': () async {
          await addMenu('Photo library');
          await tapSend();
        },
        'a poll': () async {
          await addMenu('Create poll');
          for (final (i, words) in ['Dinner?', 'Yes', 'No'].indexed) {
            await tester.enterText(find.byType(TextField).at(i), words);
          }
          await tester.pump();
          await tester.tap(find.text('Post'));
          await tester.pumpAndSettle();
        },
      };
      for (final MapEntry(key: what, value: send) in sends.entries) {
        final people = FakeMemberRepository([testMembership('a', 'alex')]);
        await pumpApp(
          tester,
          auth: FakeAuthRepository(user: alex),
          groups: {'a': team},
          memberRepo: people,
          messageRepo: FakeMessageRepository()
            ..failPolls = true
            ..failSends = const PermissionDenied('test')
            ..failUploads = 2,
          photoPicker: FakePhotoPicker([
            (bytes: tinyPng, contentType: 'image/png'),
          ]),
        );
        await send();
        expect(find.text('Retry'), findsOneWidget, reason: what);
        expect(find.text('Delete'), findsOneWidget, reason: what);

        await people.updateMember(
          const GroupId('a'),
          const UserId('alex'),
          readOnly: true,
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('chat-read-only')), findsOneWidget);
        expect(find.text('Retry'), findsNothing, reason: what);
        expect(find.text('Delete'), findsOneWidget, reason: what);
      }
    });

    testWidgets("who's seen their pinned message shows, with nobody to "
        'remind', (tester) async {
      for (final plain in [true, false]) {
        await pumpAsAlex(
          tester,
          plain: plain,
          messages: FakeMessageRepository([text('m1', 'alex', 'Bring water')]),
          team: sceneTeam.copyWith(pinnedMessageIds: const ['m1']),
        );
        await tester.tap(find.textContaining('Seen by'));
        await tester.pumpAndSettle();
        expect(find.byType(SeenBySheet), findsOneWidget);
        expect(find.text('Remind them'), plain ? findsOneWidget : findsNothing);
      }
    });

    testWidgets('double-tapping a message leaves no reaction', (tester) async {
      for (final plain in [true, false]) {
        final repo = FakeMessageRepository([text('m1', 'sam', 'Hello all')]);
        await pumpAsAlex(tester, plain: plain, messages: repo);
        await tester.tap(find.text('Hello all'));
        await tester.pump(const Duration(milliseconds: 60));
        await tester.tap(find.text('Hello all'));
        await tester.pumpAndSettle();
        expect(
          repo.messages.single.reactions,
          plain ? {'alex': Reaction.love} : isEmpty,
        );
      }
    });

    testWidgets('a poll shows its results and takes no vote; one of theirs '
        "isn't theirs to close", (tester) async {
      for (final plain in [true, false]) {
        final polls = FakePollRepository()
          ..put(scenePoll.copyWith(createdBy: 'alex'));
        await pumpAsAlex(tester, plain: plain, pollRepo: polls);
        expect(find.text(scenePoll.question), findsWidgets);
        expect(find.text('Close poll'), plain ? findsOneWidget : findsNothing);
        await tester.tap(find.text(scenePoll.options.first.text).first);
        await tester.pumpAndSettle();
        expect(
          polls.votes['m2']?['alex'],
          plain ? [scenePoll.options.first.id] : isNull,
        );
      }
    });

    testWidgets('"Hasn\'t voted" leaves them out', (tester) async {
      final polls = FakePollRepository()..put(scenePoll);
      await pumpTeam(
        tester,
        scheme: TeamScheme.navy,
        members: readOnlyAlex(),
        pollRepo: polls,
        size: const Size(400, 1600),
      );
      await tester.tap(find.text('See votes'));
      await tester.pumpAndSettle();
      expect(find.text("Hasn't voted · 3"), findsOneWidget);
      expect(find.text('Sam Rivera'), findsWidgets);
      final sheet = find.ancestor(
        of: find.text("Hasn't voted · 3"),
        matching: find.byType(ListView),
      );
      expect(
        find.descendant(of: sheet, matching: find.textContaining('Alex Kim')),
        findsNothing,
      );
    });
  });

  group('on the schedule', () {
    testWidgets("their player's answer shows, with no buttons to change it", (
      tester,
    ) async {
      for (final plain in [true, false]) {
        await pumpAsAlex(tester, plain: plain);
        await tester.tap(find.text('Schedule'));
        await tester.pumpAndSettle();
        expect(find.byType(RsvpButtons), plain ? findsWidgets : findsNothing);
        await tester.tap(find.text('vs. Eagles').first);
        await tester.pumpAndSettle();
        expect(find.byType(RsvpButtons), plain ? findsOneWidget : findsNothing);
        expect(
          find.text("You're read-only here, so an admin sets your RSVP."),
          plain ? findsNothing : findsOneWidget,
        );
        // Who's going is still theirs to see, their player in it.
        expect(find.textContaining('Mia K.'), findsWidgets);
      }
    });

    testWidgets('on an archived team, nothing says an admin sets their RSVP', (
      tester,
    ) async {
      await pumpAsAlex(
        tester,
        team: sceneTeam.copyWith(archivedAt: DateTime.utc(2026, 10, 7)),
      );
      await goTo(tester, '/g/a/schedule/e/e1');
      expect(find.byType(RsvpButtons), findsNothing);
      expect(find.textContaining("You're read-only here"), findsNothing);
      expect(find.textContaining('Mia K.'), findsWidgets);
    });

    testWidgets('an open task has no Volunteer, and theirs no Drop out', (
      tester,
    ) async {
      Assignment task(String id, AssignmentKind kind, {String? holder}) =>
          Assignment(
            id: id,
            groupId: const GroupId('a'),
            eventId: const EventId('e1'),
            kind: kind,
            assigneeUid: holder,
            assignedBy: holder,
            createdBy: 'coach',
            createdAt: DateTime.utc(2026, 10, 2),
          );
      for (final plain in [true, false]) {
        await pumpAsAlex(
          tester,
          plain: plain,
          assignments: FakeAssignmentRepository([
            task('t1', AssignmentKind.snacks),
            task('t2', AssignmentKind.drinks, holder: 'alex'),
          ]),
        );
        await goTo(tester, '/g/a/schedule/e/e1/assignments');
        expect(find.text('Snacks'), findsOneWidget);
        final does = plain ? findsOneWidget : findsNothing;
        expect(find.text('Volunteer'), does);
        expect(find.text('Drop out'), does);
      }
    });

    testWidgets("a group's count waits on nobody who's read-only, but has one "
        "who answered: on the event's card, its page, and a reminder", (
      tester,
    ) async {
      const p = GroupId('p');
      // Four people. Sam said Going, and is read-only now; Jo is too, with
      // no answer; the coach and Ana haven't answered.
      final party = sceneEvent(
        'g1',
        day: 16,
        title: 'Fall party',
        type: EventType.social,
      ).copyWith(groupId: p, staffCounts: const RsvpCounts(going: 1));
      final events = FakeEventRepository([party]);
      final rsvps = FakeRsvpRepository(events)
        ..rsvps.add(
          Rsvp(
            groupId: p,
            eventId: party.id,
            participantType: ParticipantType.member,
            participantId: 'sam',
            participantName: 'Sam',
            status: RsvpStatus.going,
            respondedBy: 'sam',
          ),
        );
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {
          'p': testGroup(
            'p',
            'Parents',
          ).copyWith(kind: GroupKind.group, memberCount: 4, readOnlyCount: 2),
        },
        memberships: [
          testMembership('p', 'coach', role: MemberRole.owner),
          testMembership('p', 'ana'),
          testMembership('p', 'sam').copyWith(readOnly: true),
          testMembership('p', 'jo').copyWith(readOnly: true),
        ],
        eventRepo: events,
        rsvpRepo: rsvps,
        messageRepo: FakeMessageRepository([
          Message(
            id: 'r1',
            groupId: p,
            authorId: 'coach',
            authorName: 'Coach Lee',
            type: MessageType.event,
            text: 'Fall party',
            eventId: party.id.value,
            reminder: true,
            createdAt: DateTime.now(),
          ),
        ]),
      );
      await goTo(tester, '/g/p');
      expect(find.text("2 haven't answered"), findsOneWidget);
      await goTo(tester, '/g/p/schedule');
      expect(find.textContaining('1/3 going'), findsOneWidget);
      await goTo(tester, '/g/p/schedule/e/g1');
      expect(find.text('1 of 3 going'), findsOneWidget);
    });
  });

  group('on the Team tab', () {
    testWidgets('no Add or Invite, and nobody asks who they are here for', (
      tester,
    ) async {
      for (final plain in [true, false]) {
        await pumpAsAlex(tester, plain: plain, links: const []);
        await openTeamTab(tester);
        final does = plain ? findsOneWidget : findsNothing;
        expect(find.byTooltip('Add player'), does);
        expect(find.text('Invite'), does);
        expect(find.text('Who are you here for?'), does);
        // Dues stay: they still see what they owe.
        expect(find.text('Dues'), findsOneWidget);
      }
    });

    testWidgets("a player can't be claimed", (tester) async {
      for (final plain in [true, false]) {
        await pumpAsAlex(tester, plain: plain, links: const []);
        await goTo(tester, '/g/a/team/players/mia');
        expect(
          find.text('Claim this player'),
          plain ? findsOneWidget : findsNothing,
        );
      }
    });

    testWidgets('a player already theirs is seen, not changed', (tester) async {
      for (final plain in [true, false]) {
        await pumpAsAlex(tester, plain: plain);
        await goTo(tester, '/g/a/team/players/mia');
        final does = plain ? findsOneWidget : findsNothing;
        expect(find.byTooltip('Edit player'), does);
        expect(find.byIcon(AppIcons.invite), does);
        expect(find.text('Unlink'), does);
        expect(find.text('Edit details'), does);
        expect(find.byType(DropdownButton<GuardianTitle>), does);
        // Details, which only the player's people and admins see.
        expect(find.text('Details'), findsOneWidget);
      }
    });
  });

  testWidgets('Documents has no +', (tester) async {
    for (final plain in [true, false]) {
      await pumpAsAlex(tester, plain: plain);
      await goTo(tester, '/g/a/documents');
      expect(find.text('League rules'), findsOneWidget);
      expect(
        find.byType(FloatingActionButton),
        plain ? findsOneWidget : findsNothing,
      );
    }
  });

  testWidgets("a play's editor shows the play instead, but not to a super "
      'admin', (tester) async {
    const play = Play(
      id: PlayId('p1'),
      groupId: GroupId('a'),
      title: 'Bunt defense',
      board: PlayBoard.baseball,
      variant: BoardVariant.full,
      createdBy: 'coach',
    );
    for (final root in [false, true]) {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: alex.copyWith(isSuperAdmin: root)),
        groups: {'a': team},
        memberships: [testMembership('a', 'alex').copyWith(readOnly: true)],
        playRepo: FakePlayRepository([play]),
      );
      await goTo(tester, '/g/a/plays/p1/edit');
      expect(
        find.byType(PlayScreen),
        root ? findsNothing : findsOneWidget,
        reason: '$root',
      );
      expect(
        find.byType(PlayEditorScreen),
        root ? findsOneWidget : findsNothing,
        reason: '$root',
      );
    }
  });

  testWidgets('a super admin who is read-only on the team edits their player '
      'as super admins do, and only reads the details', (tester) async {
    final players = FakePlayerRepository(scenePlayers)
      ..links.addAll(sceneLinks);
    final admin = FakeAdminRepository();
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: alex.copyWith(isSuperAdmin: true)),
      groups: {'a': sceneTeam},
      memberships: readOnlyAlex(),
      playerRepo: players,
      admin: admin,
    );
    await goTo(tester, '/g/a/team/players/mia/details');
    expect(find.byType(ReadOnlyPage), findsOneWidget);
    await goTo(tester, '/g/a/team/players/mia');
    await tester.tap(find.byTooltip('Edit player'));
    await tester.pumpAndSettle();
    expect(find.byType(DateOfBirthField), findsNothing);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(admin.calls, contains(startsWith('player mia')));
    expect(players.calls, isEmpty);
  });

  testWidgets('a page that only does something says why, by its address', (
    tester,
  ) async {
    await pumpAsAlex(tester);
    for (final path in [
      '/g/a/schedule/new',
      '/g/a/schedule/e/e1/edit',
      '/g/a/players/add',
      '/g/a/who',
      '/g/a/invite',
      '/g/a/invite/email',
      '/g/a/team/players/mia/details',
    ]) {
      await goTo(tester, path);
      expect(find.byType(ReadOnlyPage), findsOneWidget, reason: path);
      expect(
        find.text(
          "You're read-only here, so you can't do this. An admin can change "
          'that.',
        ),
        findsOneWidget,
        reason: path,
      );
    }
  });
}
