// The coaches' plans (SCHED-17, #216): the row on an event only its
// coaches and admins see, a practice's activities and their times, a
// game's lineup, notes, copying from another event, and Share lineup.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/chat/application/composer_text.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/schedule/application/providers.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/event_plan.dart';
import 'package:battleplan/features/schedule/domain/recurrence.dart';
import 'package:battleplan/features/schedule/domain/schedule_rules.dart';
import 'package:battleplan/features/schedule/presentation/event_actions.dart';
import 'package:battleplan/features/schedule/presentation/event_plan.dart';
import 'package:battleplan/l10n/gen/app_localizations_en.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';
import 'helpers/scenes.dart';

const _team = GroupId('a');
const _game = EventId('e1');
const _practice = EventId('e2');

const _alex = AuthUser(
  uid: 'alex',
  email: 'alex@example.com',
  displayName: 'Alex Kim',
  emailVerified: true,
);
const _boss = AuthUser(
  uid: 'boss',
  email: 'boss@example.com',
  displayName: 'Boss',
  emailVerified: true,
  isSuperAdmin: true,
);

EventPlan get _practicePlan => const EventPlan(
  groupId: _team,
  eventId: _practice,
  activities: [
    PlanActivity(id: 'w', name: 'Warm-up', minutes: 10),
    PlanActivity(id: 'h', name: 'Hitting', minutes: 20, note: 'Two stations'),
    PlanActivity(id: 's', name: 'Scrimmage', minutes: 45),
  ],
  notes: 'Bring the cones',
);

EventPlan get _gamePlan => const EventPlan(
  groupId: _team,
  eventId: _game,
  lineup: [
    LineupSpot(playerId: PlayerId('noah'), position: 'GK'),
    LineupSpot(playerId: PlayerId('ava'), position: 'ST'),
    LineupSpot(playerId: PlayerId('leo'), bench: true),
  ],
  notes: 'Watch their number 10',
);

Future<void> _open(
  WidgetTester tester,
  EventId event, {
  FakeEventPlanRepository? plans,
  AuthUser user = coach,
  Sport sport = Sport.soccer,
  List<Event>? events,
  List<Membership>? members,
  bool archived = false,
  bool onEvent = false,
}) async {
  await pumpTeam(
    tester,
    scheme: TeamScheme.navy,
    user: user,
    plans: plans,
    events: events,
    members: members,
    team: sceneTeam.copyWith(
      sport: sport,
      archivedAt: archived ? DateTime.utc(2030) : null,
    ),
    // Tall, so a whole plan is built at once.
    size: const Size(402, 1700),
  );
  await pushTo(tester, '/g/a/schedule/e/${event.value}');
  if (!onEvent) await pushTo(tester, '/g/a/schedule/e/${event.value}/plan');
}

/// Opens the game's plan with nobody's answers in, and the roster [players]
/// gives.
Future<void> _openWith(
  WidgetTester tester,
  FakePlayerRepository players, {
  EventPlan? plan,
  double height = 1700,
}) async {
  await pumpApp(
    tester,
    auth: FakeAuthRepository(user: coach),
    groups: {'a': sceneTeam},
    memberships: sceneMembers,
    eventRepo: FakeEventRepository(sceneEvents),
    playerRepo: players,
    planRepo: FakeEventPlanRepository([plan ?? _gamePlan]),
    size: Size(402, height),
  );
  await pushTo(tester, '/g/a/schedule/e/${_game.value}/plan');
}

/// Taps [text], the last there is of it (a sheet's, over the page's).
Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

double _y(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text).last).dy;

/// Drags the row with [text] by its handle to where [onto] is.
Future<void> _drag(WidgetTester tester, String text, String onto) async {
  final handle = find.descendant(
    of: find.ancestor(
      of: find.text(text),
      matching: find.byType(ReorderableDelayedDragStartListener),
    ),
    matching: find.byIcon(Icons.drag_indicator),
  );
  final from = tester.getCenter(handle);
  final by = _y(tester, onto) - _y(tester, text);
  final drag = await tester.startGesture(from);
  await tester.pump(const Duration(milliseconds: 100));
  for (var i = 1; i <= 10; i++) {
    await drag.moveBy(Offset(0, by / 10 + by.sign));
    await tester.pump(const Duration(milliseconds: 50));
  }
  await drag.up();
  await tester.pumpAndSettle();
}

void main() {
  group('who sees it', () {
    testWidgets(
      'a coach sees Practice plan on a practice, with what is in it',
      (tester) async {
        final plans = FakeEventPlanRepository([_practicePlan]);
        await _open(tester, _practice, plans: plans, onEvent: true);
        expect(find.text('Practice plan'), findsOneWidget);
        expect(
          find.text(
            '3 activities, 75 of 90 minutes\nOnly coaches and admins see this.',
          ),
          findsOneWidget,
        );
        await _tap(tester, 'Practice plan');
        expect(find.text('Warm-up'), findsOneWidget);
      },
    );

    testWidgets('and Game plan on a game, saying what to add', (tester) async {
      await _open(tester, _game, onEvent: true);
      expect(find.text('Game plan'), findsOneWidget);
      expect(
        find.text('Add a lineup and notes.\nOnly coaches and admins see this.'),
        findsOneWidget,
      );
    });

    testWidgets('no plan on any other event', (tester) async {
      await _open(tester, const EventId('e3'), onEvent: true);
      expect(find.text('Team dinner'), findsWidgets);
      expect(find.text('Practice plan'), findsNothing);
      expect(find.text('Game plan'), findsNothing);
    });

    testWidgets('a member sees no row, and their app never asks for the plan', (
      tester,
    ) async {
      final plans = FakeEventPlanRepository([_gamePlan]);
      await _open(tester, _game, plans: plans, user: _alex, onEvent: true);
      expect(find.text('Game plan'), findsNothing);
      // Nor from its link.
      await pushTo(tester, '/g/a/schedule/e/e1/plan');
      expect(
        find.text("Only the team's coaches and admins see this."),
        findsOneWidget,
      );
      expect(find.text('Watch their number 10'), findsNothing);
      expect(plans.asked, isEmpty);
    });

    testWidgets('a member marked Coach sees and changes it', (tester) async {
      final plans = FakeEventPlanRepository([_gamePlan]);
      await _open(
        tester,
        _game,
        plans: plans,
        user: _alex,
        members: [
          for (final m in sceneMembers)
            if (m.uid.value == 'alex') m.copyWith(coach: true) else m,
        ],
      );
      expect(find.text('Noah L. #4'), findsOneWidget);
      expect(find.text('Add starters'), findsOneWidget);
      expect(find.text('Share lineup'), findsOneWidget);
    });

    testWidgets('a super admin viewing the team can change it, but not share', (
      tester,
    ) async {
      final plans = FakeEventPlanRepository([_gamePlan]);
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: _boss),
        groups: {'a': sceneTeam},
        // Not theirs: they aren't on it (ADMIN-3).
        memberships: sceneMembers,
        eventRepo: FakeEventRepository(sceneEvents),
        playerRepo: FakePlayerRepository(scenePlayers),
        planRepo: plans,
        size: const Size(402, 1700),
      );
      await pushTo(tester, '/g/a/schedule/e/e1/plan');
      expect(find.text('Noah L. #4'), findsOneWidget);
      expect(find.text('Add starters'), findsOneWidget);
      // The chat takes nothing from someone who isn't on the team.
      expect(find.text('Share lineup'), findsNothing);
      await _tap(tester, 'Noah L. #4');
      await _tap(tester, 'Remove from lineup');
      expect(plans.plans[_game]!.updatedBy, 'boss');
    });

    testWidgets("an archived team's plan is there to read", (tester) async {
      await _open(
        tester,
        _practice,
        plans: FakeEventPlanRepository([_practicePlan]),
        archived: true,
      );
      expect(find.text('Hitting'), findsOneWidget);
      expect(find.text('Bring the cones'), findsOneWidget);
      expect(find.text('Add activity'), findsNothing);
      expect(find.text('Copy from another practice'), findsNothing);
      expect(find.byIcon(Icons.drag_indicator), findsNothing);
    });

    test('a group has none, nor does a member who only made the event', () {
      final event = sceneEvents.first;
      final maker = testMembership('a', 'alex');
      expect(canSeePlan(event, sceneTeam, maker), isFalse);
      expect(
        canSeePlan(event, sceneTeam, maker.copyWith(role: MemberRole.admin)),
        isTrue,
      );
      // The owner who said they don't coach still runs the team.
      expect(
        canSeePlan(
          event,
          sceneTeam,
          testMembership(
            'a',
            'coach',
            role: MemberRole.owner,
          ).copyWith(coach: false),
        ),
        isTrue,
      );
      final basic = sceneTeam.copyWith(kind: GroupKind.group);
      expect(canSeePlan(event, basic, null, superAdmin: true), isFalse);
    });
  });

  group('a practice plan', () {
    testWidgets('gives each activity its time and adds up the minutes', (
      tester,
    ) async {
      await _open(
        tester,
        _practice,
        plans: FakeEventPlanRepository([_practicePlan]),
      );
      expect(find.text('6:00\u202FPM'), findsOneWidget);
      expect(find.text('6:10\u202FPM'), findsOneWidget);
      expect(find.text('6:30\u202FPM'), findsOneWidget);
      expect(find.text('20 min\nTwo stations'), findsOneWidget);
      expect(find.text('75 of 90 minutes'), findsOneWidget);
    });

    testWidgets('adds an activity, and says when it runs over', (tester) async {
      final plans = FakeEventPlanRepository([_practicePlan]);
      await _open(tester, _practice, plans: plans);
      await _tap(tester, 'Add activity');
      await tester.enterText(find.byKey(const Key('activity-name')), 'Relays');
      await _tap(tester, '30 min');
      await tester.enterText(
        find.byKey(const Key('activity-note')),
        'Teams of four',
      );
      await _tap(tester, 'Add activity');

      final saved = plans.plans[_practice]!.activities.last;
      expect(saved.name, 'Relays');
      expect(saved.minutes, 30);
      expect(saved.note, 'Teams of four');
      expect(plans.saves, [
        {PlanPart.activities},
      ]);
      expect(find.text('7:15\u202FPM'), findsOneWidget);
      expect(find.text('105 of 90 minutes · 15 minutes over'), findsOneWidget);
    });

    testWidgets('changes one, and removes one, wherever it is by then', (
      tester,
    ) async {
      final plans = FakeEventPlanRepository([_practicePlan]);
      await _open(tester, _practice, plans: plans);
      await _tap(tester, 'Hitting');
      // Another coach moves it to the top meanwhile, and adds one.
      plans.put(
        _practicePlan.copyWith(
          activities: [
            _practicePlan.activities[1],
            const PlanActivity(id: 'n', name: 'Bunting', minutes: 5),
            _practicePlan.activities[0],
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('activity-minutes')), '25');
      await _tap(tester, 'Save');
      expect(
        [
          for (final a in plans.plans[_practice]!.activities)
            (a.name, a.minutes),
        ],
        [('Hitting', 25), ('Bunting', 5), ('Warm-up', 10)],
      );

      await _tap(tester, 'Bunting');
      await _tap(tester, 'Remove activity');
      expect(
        [for (final a in plans.plans[_practice]!.activities) a.name],
        ['Hitting', 'Warm-up'],
      );
    });

    testWidgets('an activity needs a name, and at most 240 minutes', (
      tester,
    ) async {
      await _open(tester, _practice);
      expect(find.textContaining("Add what you'll do"), findsOneWidget);
      await _tap(tester, 'Add activity');
      FilledButton save() => tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Add activity').last,
      );
      expect(save().onPressed, isNull);
      await tester.enterText(find.byKey(const Key('activity-name')), 'Run');
      await tester.pump();
      expect(save().onPressed, isNotNull);
      await tester.enterText(find.byKey(const Key('activity-minutes')), '241');
      await tester.pump();
      expect(find.text('Up to 240 minutes'), findsOneWidget);
      expect(save().onPressed, isNull);
    });

    testWidgets('a drag moves an activity, and its time', (tester) async {
      final plans = FakeEventPlanRepository([_practicePlan]);
      await _open(tester, _practice, plans: plans);
      await _drag(tester, 'Scrimmage', 'Warm-up');
      expect(
        [for (final a in plans.plans[_practice]!.activities) a.id],
        ['s', 'w', 'h'],
      );
      expect(find.text('6:45\u202FPM'), findsOneWidget);
    });

    testWidgets('screen readers hear each one whole, and can move it', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final plans = FakeEventPlanRepository([_practicePlan]);
      await _open(tester, _practice, plans: plans);
      expect(
        find.bySemanticsLabel(
          RegExp('6:10.PM, Hitting, 20 minutes, Two stations'),
        ),
        findsOneWidget,
      );
      // On the very item that reads it, with its tap.
      final row = find.semantics
          .byLabel(RegExp('6:10.PM, Hitting, 20 minutes, Two stations'))
          .evaluate()
          .single
          .getSemanticsData();
      final actions = [
        for (final id in row.customSemanticsActionIds ?? const <int>[])
          CustomSemanticsAction.getAction(id)?.label,
      ];
      expect(actions, containsAll(['Move up', 'Move down']));
      expect(row.hasAction(SemanticsAction.tap), isTrue);
      semantics.dispose();
    });

    testWidgets("a change that can't be saved goes back", (tester) async {
      final plans = FakeEventPlanRepository([_practicePlan])..refuse = true;
      await _open(tester, _practice, plans: plans);
      await _tap(tester, 'Hitting');
      await _tap(tester, 'Remove activity');
      expect(find.text("You can't change this event."), findsOneWidget);
      expect(find.text('Hitting'), findsOneWidget);
    });

    testWidgets('an all-day practice has minutes but no times', (tester) async {
      await _open(
        tester,
        _practice,
        plans: FakeEventPlanRepository([_practicePlan]),
        events: [
          sceneEvents[1].copyWith(
            allDay: true,
            startDate: '2030-10-15',
            endDate: '2030-10-15',
          ),
        ],
      );
      expect(find.text('75 minutes'), findsOneWidget);
      expect(find.text('10 min'), findsOneWidget);
      expect(find.textContaining('6:00'), findsNothing);
    });

    testWidgets("says when it couldn't load, rather than showing none", (
      tester,
    ) async {
      final plans = FakeEventPlanRepository([_practicePlan])..failReads = true;
      await _open(tester, _practice, plans: plans);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Add activity'), findsNothing);
      plans.failReads = false;
      await _tap(tester, 'Try again');
      expect(find.text('Hitting'), findsOneWidget);
    });
  });

  group('notes', () {
    testWidgets('save on their own button', (tester) async {
      final plans = FakeEventPlanRepository([_practicePlan]);
      await _open(tester, _practice, plans: plans);
      expect(find.text('Save notes'), findsNothing);
      await tester.enterText(find.byKey(const Key('plan-notes')), 'Two balls');
      await tester.pump();
      await _tap(tester, 'Save notes');
      expect(plans.plans[_practice]!.notes, 'Two balls');
      expect(plans.saves, [
        {PlanPart.notes},
      ]);
      expect(find.text('Notes saved.'), findsOneWidget);
      expect(find.text('Save notes'), findsNothing);
    });

    testWidgets("leaving with notes that aren't saved asks", (tester) async {
      final plans = FakeEventPlanRepository([_practicePlan]);
      await _open(tester, _practice, plans: plans);
      await tester.enterText(find.byKey(const Key('plan-notes')), 'Two balls');
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Save your changes?'), findsOneWidget);
      await _tap(tester, 'Save');
      expect(plans.plans[_practice]!.notes, 'Two balls');
      // Back on the event.
      expect(find.byKey(const Key('plan-notes')), findsNothing);
    });

    testWidgets('leaving and saving them works with no connection', (
      tester,
    ) async {
      final plans = FakeEventPlanRepository([_practicePlan])..offline = true;
      await _open(tester, _practice, plans: plans);
      await tester.enterText(find.byKey(const Key('plan-notes')), 'Cones');
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tap(tester, 'Save');
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('plan-notes')), findsNothing, reason: 'left');
      expect(plans.plans[_practice]!.notes, 'Cones');
    });

    testWidgets("another coach's change doesn't touch what I'm typing", (
      tester,
    ) async {
      final plans = FakeEventPlanRepository([_practicePlan]);
      await _open(tester, _practice, plans: plans);
      await tester.enterText(find.byKey(const Key('plan-notes')), 'Mine');
      plans.put(_practicePlan.copyWith(notes: 'Theirs', activities: const []));
      await tester.pumpAndSettle();
      expect(find.text('Mine'), findsOneWidget);
      expect(find.text('Hitting'), findsNothing);
    });

    for (final first in [true, false]) {
      testWidgets("ones that can't be saved stay in the box "
          '(${first ? 'taken back first' : 'refused first'})', (tester) async {
        final plans = FakeEventPlanRepository([
          _practicePlan.copyWith(notes: 'Old'),
        ])..rollBackFirst = first;
        await _open(tester, _practice, plans: plans);
        plans.refuse = true;
        await tester.enterText(find.byKey(const Key('plan-notes')), 'New');
        await tester.pumpAndSettle();
        await _tap(tester, 'Save notes');
        await tester.pumpAndSettle();
        expect(plans.plans[_practice]!.notes, 'Old');
        expect(find.text('New'), findsOneWidget, reason: 'still typed');
        expect(find.text('Save notes'), findsOneWidget, reason: 'to retry');
      });
    }

    testWidgets("replacing another coach's new notes asks first", (
      tester,
    ) async {
      final plans = FakeEventPlanRepository([_practicePlan]);
      await _open(tester, _practice, plans: plans);
      await tester.enterText(find.byKey(const Key('plan-notes')), 'Mine');
      await tester.pumpAndSettle();
      plans.put(_practicePlan.copyWith(notes: 'Theirs', updatedBy: 'someone'));
      await tester.pumpAndSettle();
      await _tap(tester, 'Save notes');
      expect(find.text('Replace the new notes?'), findsOneWidget);
      expect(find.textContaining('Theirs'), findsOneWidget);
      await _tap(tester, 'Cancel');
      expect(plans.plans[_practice]!.notes, 'Theirs');
      expect(find.text('Mine'), findsOneWidget);
      await _tap(tester, 'Save notes');
      await _tap(tester, 'Replace');
      expect(plans.plans[_practice]!.notes, 'Mine');
    });

    testWidgets("a change elsewhere doesn't touch a line just begun", (
      tester,
    ) async {
      final plan = _practicePlan.copyWith(notes: 'Cones');
      final plans = FakeEventPlanRepository([plan]);
      await _open(tester, _practice, plans: plans);
      await tester.enterText(find.byKey(const Key('plan-notes')), 'Cones\n');
      await tester.pump();
      plans.put(plan.copyWith(activities: const []));
      await tester.pumpAndSettle();
      final box = tester.widget<TextField>(find.byKey(const Key('plan-notes')));
      expect(box.controller!.text, 'Cones\n');
    });

    testWidgets("a link that leaves the page asks too, as a browser's Back", (
      tester,
    ) async {
      final plans = FakeEventPlanRepository([_practicePlan]);
      await _open(tester, _practice, plans: plans);
      await tester.enterText(find.byKey(const Key('plan-notes')), 'Two balls');
      await tester.pumpAndSettle();
      await goTo(tester, '/g/a/chat');
      expect(find.text('Save your changes?'), findsOneWidget);
      await _tap(tester, 'Discard');
      expect(find.byKey(const Key('plan-notes')), findsNothing);
      expect(plans.plans[_practice]!.notes, _practicePlan.notes);
    });

    for (final width in [402.0, 1200.0]) {
      testWidgets('a link to another plan opens it, ${width.round()} wide', (
        tester,
      ) async {
        final plans = FakeEventPlanRepository([_practicePlan, _gamePlan]);
        await pumpTeam(
          tester,
          scheme: TeamScheme.navy,
          plans: plans,
          size: Size(width, 1700),
        );
        await goTo(tester, '/g/a/schedule/e/${_practice.value}/plan');
        expect(find.text('Bring the cones'), findsOneWidget);
        await goTo(tester, '/g/a/schedule/e/${_game.value}/plan');
        expect(find.text('Bring the cones'), findsNothing);
        expect(find.text('Watch their number 10'), findsOneWidget);
        await tester.enterText(find.byKey(const Key('plan-notes')), 'Press');
        await tester.pump();
        await _tap(tester, 'Save notes');
        expect(plans.plans[_game]!.notes, 'Press');
        expect(plans.plans[_practice]!.notes, 'Bring the cones');
      });
    }

    testWidgets('emptying the last of a plan leaves none', (tester) async {
      final plans = FakeEventPlanRepository([
        _practicePlan.copyWith(activities: const []),
      ]);
      await _open(tester, _practice, plans: plans);
      await tester.enterText(find.byKey(const Key('plan-notes')), '  ');
      await tester.pump();
      await _tap(tester, 'Save notes');
      expect(plans.plans[_practice]!.isEmpty, isTrue);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.textContaining('Add activities, times'), findsOneWidget);
    });
  });

  group('a lineup', () {
    testWidgets('has starters and a bench, and marks who may not be there', (
      tester,
    ) async {
      await _open(
        tester,
        _game,
        plans: FakeEventPlanRepository([
          _gamePlan.copyWith(
            lineup: [
              ..._gamePlan.lineup,
              const LineupSpot(playerId: PlayerId('gone'), bench: true),
            ],
          ),
        ]),
      );
      // Noah is going: no mark.
      expect(find.text('GK'), findsOneWidget);
      expect(find.text("ST · Can't go"), findsOneWidget);
      expect(find.text('Maybe'), findsOneWidget);
      expect(find.text('No longer on the team'), findsOneWidget);
      expect(_y(tester, 'Ava P. #12'), lessThan(_y(tester, 'Bench')));
      expect(_y(tester, 'Leo R. #9'), greaterThan(_y(tester, 'Bench')));
    });

    testWidgets('no marks on a game that takes no RSVPs', (tester) async {
      await _open(
        tester,
        _game,
        plans: FakeEventPlanRepository([_gamePlan]),
        events: [sceneEvents.first.copyWith(rsvpEnabled: false)],
      );
      expect(find.text('ST'), findsOneWidget);
      expect(find.text('Maybe'), findsNothing);
      expect(find.text("Hasn't answered"), findsNothing);
    });

    testWidgets("marks who hasn't answered, here and in the picker", (
      tester,
    ) async {
      await _openWith(tester, FakePlayerRepository(scenePlayers));
      expect(find.text("GK · Hasn't answered"), findsOneWidget);
      await _tap(tester, 'Add starters');
      // Mia, the one player not in the lineup.
      expect(
        find.descendant(
          of: find.byType(CheckboxListTile),
          matching: find.text("Hasn't answered"),
        ),
        findsOneWidget,
      );
    });

    testWidgets("says so when the roster won't load", (tester) async {
      await _openWith(
        tester,
        FakePlayerRepository(scenePlayers)
          ..playersStream = Stream.error(const Offline('unavailable')),
      );
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Watch their number 10'), findsOneWidget);
    });

    testWidgets('stops at the most a lineup takes, and says so', (
      tester,
    ) async {
      await _openWith(
        tester,
        FakePlayerRepository(scenePlayers),
        plan: _gamePlan.copyWith(
          lineup: [
            for (var i = 0; i < Limits.planLineupMax - 1; i++)
              LineupSpot(playerId: PlayerId('p$i')),
          ],
        ),
        height: 6000,
      );
      await _tap(tester, 'Add starters');
      await _tap(tester, 'Mia K. #7');
      expect(
        find.text('A lineup can have up to ${Limits.planLineupMax} players.'),
        findsOneWidget,
      );
      await _tap(tester, 'Noah L. #4');
      await _tap(tester, 'Add 1 player');
      // On the page now, with nobody more to add.
      expect(
        find.text('A lineup can have up to ${Limits.planLineupMax} players.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.ancestor(
                of: find.text('Add starters'),
                matching: find.byWidgetPredicate((w) => w is FilledButton),
              ),
            )
            .onPressed,
        isNull,
      );
    });

    testWidgets('adds players in the order they are tapped', (tester) async {
      final plans = FakeEventPlanRepository();
      await _open(tester, _game, plans: plans, sport: Sport.baseball);
      expect(find.text('Batting order'), findsOneWidget);
      expect(find.text('Bench'), findsNothing);
      await _tap(tester, 'Add players');
      expect(find.text("Can't go"), findsOneWidget);
      await _tap(tester, 'Mia K. #7');
      await _tap(tester, 'Noah L. #4');
      await _tap(tester, 'Ava P. #12');
      await _tap(tester, 'Mia K. #7');
      await _tap(tester, 'Mia K. #7');
      await _tap(tester, 'Add 3 players');
      expect(
        [for (final s in plans.plans[_game]!.lineup) s.playerId.value],
        ['noah', 'ava', 'mia'],
      );
      expect(find.text('1'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      // Only who's left is offered next.
      await _tap(tester, 'Add players');
      expect(
        find.widgetWithText(CheckboxListTile, 'Leo R. #9'),
        findsOneWidget,
      );
      expect(find.widgetWithText(CheckboxListTile, 'Noah L. #4'), findsNothing);
    });

    testWidgets('gives a player a position, and moves one to the bench', (
      tester,
    ) async {
      final plans = FakeEventPlanRepository([_gamePlan]);
      await _open(tester, _game, plans: plans);
      await _tap(tester, 'Noah L. #4');
      await _tap(tester, 'CB');
      await _tap(tester, 'Save');
      expect(plans.plans[_game]!.lineup.first.position, 'CB');

      await _tap(tester, 'Noah L. #4');
      await tester.enterText(find.byKey(const Key('spot-position')), 'Sweeper');
      await _tap(tester, 'Starts on the bench');
      await _tap(tester, 'Save');
      final noah = plans.plans[_game]!.lineup.firstWhere(
        (s) => s.playerId.value == 'noah',
      );
      expect(noah.position, 'Sweeper');
      expect(noah.bench, isTrue);

      await _tap(tester, 'Ava P. #12');
      await _tap(tester, 'Remove from lineup');
      expect(
        [for (final s in plans.plans[_game]!.lineup) s.playerId.value],
        ['noah', 'leo'],
      );
    });

    testWidgets('a drag changes the batting order', (tester) async {
      final plans = FakeEventPlanRepository([_gamePlan]);
      await _open(tester, _game, plans: plans, sport: Sport.softball);
      await _drag(tester, 'Leo R. #9', 'Noah L. #4');
      expect(
        [for (final s in plans.plans[_game]!.lineup) s.playerId.value],
        ['leo', 'noah', 'ava'],
      );
    });

    testWidgets("a drag among the starters leaves the bench's order", (
      tester,
    ) async {
      final plans = FakeEventPlanRepository([_gamePlan]);
      await _open(tester, _game, plans: plans);
      await _drag(tester, 'Ava P. #12', 'Noah L. #4');
      expect(
        [for (final s in plans.plans[_game]!.lineup) s.playerId.value],
        ['ava', 'noah', 'leo'],
      );
    });
  });

  group('Share lineup', () {
    testWidgets('puts the lineup alone in the chat box, sent by the coach', (
      tester,
    ) async {
      await _open(
        tester,
        _game,
        plans: FakeEventPlanRepository([
          _gamePlan.copyWith(
            lineup: [
              ..._gamePlan.lineup,
              const LineupSpot(playerId: PlayerId('gone')),
            ],
          ),
        ]),
      );
      await _tap(tester, 'Share lineup');
      final box = tester.widget<TextField>(find.byType(TextField));
      expect(
        box.controller!.text,
        'Lineup for vs. Eagles, Oct 14\n'
        '\n'
        'Starters\n'
        'Noah L. #4, GK\n'
        'Ava P. #12, ST\n'
        '\n'
        'Bench\n'
        'Leo R. #9',
      );
    });

    testWidgets('is numbered for a batting order, under what I had typed', (
      tester,
    ) async {
      await pumpTeam(
        tester,
        scheme: TeamScheme.navy,
        plans: FakeEventPlanRepository([_gamePlan]),
        team: sceneTeam.copyWith(sport: Sport.baseball),
        size: const Size(402, 1700),
      );
      await tester.enterText(find.byType(TextField), 'See you there!');
      await pushTo(tester, '/g/a/schedule/e/e1/plan');
      await _tap(tester, 'Share lineup');
      final box = tester.widget<TextField>(find.byType(TextField));
      expect(
        box.controller!.text,
        'See you there!\n'
        '\n'
        'Lineup for vs. Eagles, Oct 14\n'
        '1. Noah L. #4, GK\n'
        '2. Ava P. #12, ST\n'
        '3. Leo R. #9',
      );
    });

    testWidgets("asks about notes that aren't saved first", (tester) async {
      final plans = FakeEventPlanRepository([_gamePlan]);
      await _open(tester, _game, plans: plans);
      await tester.enterText(find.byKey(const Key('plan-notes')), 'Press high');
      await tester.pump();
      await _tap(tester, 'Share lineup');
      await _tap(tester, 'Save');
      expect(plans.plans[_game]!.notes, 'Press high');
      expect(find.textContaining('Lineup for vs. Eagles'), findsOneWidget);
    });

    testWidgets('again takes the place of the one still in the box', (
      tester,
    ) async {
      final plans = FakeEventPlanRepository([_gamePlan]);
      await _open(tester, _game, plans: plans);
      await _tap(tester, 'Share lineup');
      final old = tester.widget<TextField>(find.byType(TextField));
      await tester.enterText(
        find.byType(TextField),
        'Hi all!\n\n${old.controller!.text}',
      );
      plans.put(
        _gamePlan.copyWith(
          lineup: const [LineupSpot(playerId: PlayerId('mia'), position: 'P')],
        ),
      );
      await pushTo(tester, '/g/a/schedule/e/e1/plan');
      await _tap(tester, 'Share lineup');
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'Hi all!\n'
        '\n'
        'Lineup for vs. Eagles, Oct 14\n'
        '\n'
        'Starters\n'
        'Mia K. #7, P',
      );
    });

    test('is forgotten when someone else signs in (#214)', () async {
      final auth = FakeAuthRepository(user: _alex);
      final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(auth)],
      );
      addTearDown(container.dispose);
      final text = composerTextProvider(_team);
      container.listen(text, (_, _) {});
      await container.read(authUserProvider.future);
      container.read(text.notifier).put('Lineup', about: 'e1');
      // The same person, with a new name.
      auth.signInAs(_alex.copyWith(displayName: 'Alex K.'));
      await pumpEventQueue();
      expect(container.read(text)?.text, 'Lineup');
      auth.signInAs(_boss);
      await pumpEventQueue();
      expect(container.read(text), isNull);
    });

    testWidgets("isn't there on an archived team, whose lineup only shows", (
      tester,
    ) async {
      await _open(
        tester,
        _game,
        plans: FakeEventPlanRepository([_gamePlan]),
        archived: true,
      );
      expect(find.text('Noah L. #4'), findsOneWidget);
      for (final button in [
        'Share lineup',
        'Add starters',
        'Add to the bench',
        'Copy from another game',
      ]) {
        expect(find.text(button), findsNothing);
      }
      expect(find.byIcon(Icons.drag_indicator), findsNothing);
    });

    testWidgets('waits for a lineup', (tester) async {
      await _open(tester, _game);
      expect(find.text('Add starters'), findsOneWidget);
      expect(find.text('Share lineup'), findsNothing);
    });
  });

  group('copying', () {
    final earlier = sceneEvent('p0', day: 8);
    final scrimmage = sceneEvent(
      's0',
      day: 7,
      title: 'vs. Hawks',
      type: EventType.scrimmage,
    );

    testWidgets("takes another practice's activities and notes", (
      tester,
    ) async {
      final plans = FakeEventPlanRepository([
        _practicePlan.copyWith(eventId: earlier.id),
        // A game's isn't offered to a practice, nor one whose event is gone.
        _gamePlan,
        _practicePlan.copyWith(eventId: const EventId('gone')),
      ]);
      await _open(
        tester,
        _practice,
        plans: plans,
        events: [...sceneEvents, earlier],
      );
      await _tap(tester, 'Copy from another practice');
      expect(
        find.text('Tue, Oct 8 · 3 activities, 75 of 90 minutes'),
        findsOneWidget,
      );
      expect(find.byType(ListTile), findsOneWidget);
      await tester.tap(find.byType(ListTile));
      await tester.pumpAndSettle();
      // Nothing here to replace, so it doesn't ask.
      final copied = plans.plans[_practice]!;
      expect(copied.activities, _practicePlan.activities);
      expect(copied.notes, 'Bring the cones');
      expect(find.text('Bring the cones'), findsOneWidget);
      expect(find.text('Copied from Practice, Oct 8.'), findsOneWidget);
    });

    testWidgets("asks before replacing a plan, and leaves out who's gone", (
      tester,
    ) async {
      final plans = FakeEventPlanRepository([
        _gamePlan,
        EventPlan(
          groupId: _team,
          eventId: scrimmage.id,
          lineup: const [
            LineupSpot(playerId: PlayerId('mia'), position: 'ST'),
            LineupSpot(playerId: PlayerId('gone'), position: 'GK'),
          ],
        ),
      ]);
      await _open(
        tester,
        _game,
        plans: plans,
        events: [...sceneEvents, scrimmage],
      );
      await _tap(tester, 'Copy from another game');
      await _tap(tester, 'vs. Hawks');
      expect(find.text('Replace this plan?'), findsOneWidget);
      await _tap(tester, 'Cancel');
      expect(plans.plans[_game], _gamePlan);

      await _tap(tester, 'Copy from another game');
      await _tap(tester, 'vs. Hawks');
      await _tap(tester, 'Replace');
      expect(plans.plans[_game]!.lineup, const [
        LineupSpot(playerId: PlayerId('mia'), position: 'ST'),
      ]);
      expect(plans.plans[_game]!.notes, '');
    });

    testWidgets("one that can't be saved leaves what I'd typed", (
      tester,
    ) async {
      final plans = FakeEventPlanRepository([
        _practicePlan,
        _practicePlan.copyWith(eventId: earlier.id, notes: 'Their notes'),
      ]);
      await _open(
        tester,
        _practice,
        plans: plans,
        events: [...sceneEvents, earlier],
      );
      await tester.enterText(
        find.byKey(const Key('plan-notes')),
        'My own notes',
      );
      await tester.pumpAndSettle();
      await _tap(tester, 'Copy from another practice');
      await tester.tap(find.byType(ListTile));
      await tester.pumpAndSettle();
      plans.refuse = true;
      await _tap(tester, 'Replace');
      expect(find.text('My own notes'), findsOneWidget);
      expect(find.text('Save notes'), findsOneWidget, reason: 'still unsaved');
    });

    testWidgets("says it couldn't load when their events can't be read", (
      tester,
    ) async {
      final plans = FakeEventPlanRepository([
        _practicePlan.copyWith(eventId: earlier.id),
      ]);
      await _open(
        tester,
        _practice,
        plans: plans,
        events: [...sceneEvents, earlier],
      );
      final events = ProviderScope.containerOf(
        tester.element(find.byType(EventPlanScreen)),
      ).read(eventRepositoryProvider);
      (events as FakeEventRepository).unreadable.add(earlier.id);
      await _tap(tester, 'Copy from another practice');
      expect(find.text('No other practice has a plan yet.'), findsNothing);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('says so when no other has a plan', (tester) async {
      await _open(tester, _practice);
      await _tap(tester, 'Copy from another practice');
      expect(find.text('No other practice has a plan yet.'), findsOneWidget);
    });
  });

  group('deleting', () {
    final l10n = AppLocalizationsEn();

    test('a series edit says how many of the events it removes have plans', () {
      expect(
        removalLine(
          l10n,
          EventType.practice,
          const SeriesResult(removed: 4, removedRsvps: 9, removedPlans: 2),
        ),
        'Removes 4 practices; 9 people had answered. 2 of them have plans, '
        'which are deleted too.',
      );
      expect(
        removalLine(
          l10n,
          EventType.game,
          const SeriesResult(removed: 1, removedPlans: 1),
        ),
        'Removes 1 game; nobody had answered. Its plan is deleted too.',
      );
      expect(
        removalLine(
          l10n,
          EventType.practice,
          const SeriesResult(removed: 4, removedRsvps: 9),
        ),
        'Removes 4 practices; 9 people had answered.',
      );
    });

    for (final (what, plans, told) in [
      ('an event with a plan', [_gamePlan], findsOneWidget),
      ('one without', <EventPlan>[], findsNothing),
    ]) {
      testWidgets('$what: ${what.contains('without') ? 'nothing' : 'told'}', (
        tester,
      ) async {
        await _open(
          tester,
          _game,
          plans: FakeEventPlanRepository(plans),
          onEvent: true,
        );
        await tester.tap(find.byTooltip('More actions'));
        await tester.pumpAndSettle();
        await _tap(tester, 'Delete');
        expect(find.textContaining('Its plan is deleted too.'), told);
      });
    }
  });

  group('the domain', () {
    test('what each kind of event has', () {
      expect(PlanKind.of(EventType.practice), PlanKind.practice);
      expect(PlanKind.of(EventType.game), PlanKind.game);
      expect(PlanKind.of(EventType.scrimmage), PlanKind.game);
      expect(PlanKind.of(EventType.meeting), isNull);
      expect(PlanKind.of(EventType.social), isNull);
      expect(PlanKind.of(EventType.other), isNull);
    });

    test('positions fit where they are saved, for every sport', () {
      for (final sport in Sport.values) {
        final all = positionsOf(sport);
        expect(all.toSet(), hasLength(all.length));
        for (final p in all) {
          expect(p.length, lessThanOrEqualTo(Limits.planPositionMax));
        }
      }
      expect(positionsOf(Sport.other), isEmpty);
      expect(
        [
          for (final s in Sport.values)
            if (hasBattingOrder(s)) s,
        ],
        [Sport.baseball, Sport.softball],
      );
    });

    test('text is cut to its limit without halving an emoji', () {
      expect(planText('  Hitting ', 60), 'Hitting');
      expect(planText('ab⚾️cd', 3), 'ab⚾');
      expect(planText('ab🥎cd', 3), 'ab');
      expect(planText('ab🥎cd', 4), 'ab🥎');
    });

    test('an event with no length has no minutes to fill', () {
      final e = sceneEvents[1];
      expect(minutesOf(e), 90);
      expect(minutesOf(e.copyWith(endAt: e.startAt)), isNull);
      expect(minutesOf(e.copyWith(allDay: true)), isNull);
    });
  });
}
