// The team the app opens on is read along with my memberships, not after
// them (opening_team.dart).

import 'dart:async';

import 'package:battleplan/app/opening_team.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/chat/application/providers.dart';
import 'package:battleplan/features/chat/domain/chat_queue_store.dart';
import 'package:battleplan/features/chat/domain/message.dart';
import 'package:battleplan/features/groups/application/providers.dart'
    hide group;
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/settings/application/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fakes.dart';

/// Memberships that arrive when the test says, as over a slow connection.
class _SlowMembers(super.memberships) extends FakeMemberRepository {
  final arrive = Completer<void>();

  @override
  Stream<List<Membership>> watchMyMemberships(UserId uid) async* {
    await arrive.future;
    yield* super.watchMyMemberships(uid);
  }
}

/// Counts who is reading a team's messages.
class _CountedMessages() extends FakeMessageRepository {
  int reading = 0;

  @override
  Stream<MessagePage> watchNewest(GroupId groupId, {int limit = 50}) {
    final out = StreamController<MessagePage>();
    final sub = super.watchNewest(groupId, limit: limit).listen(out.add);
    reading++;
    out.onCancel = () {
      reading--;
      return sub.cancel();
    };
    return out.stream;
  }
}

void main() {
  const a = GroupId('a');

  test('the opening team is the last chat, when the app starts there', () {
    GroupId? at(String start, [String? last = '/g/a/chat']) =>
        openingTeam(start: start, last: last);
    expect(at('/'), a);
    expect(at('/app/'), a);
    expect(at('/g/a/chat'), a);
    expect(at('/app/g/a/chat'), a);
    // Somewhere else: another team, another tab, an invite.
    expect(at('/g/b/chat'), isNull);
    expect(at('/g/a/schedule'), isNull);
    expect(at('/join/ABC'), isNull);
    // Left on Teams, or never opened.
    expect(at('/', '/teams'), isNull);
    expect(at('/', null), isNull);
  });

  late _SlowMembers members;
  late _CountedMessages messages;
  late MemoryChatQueueStore queue;

  ProviderContainer open({required List<Membership> mine, AuthUser? user}) {
    members = _SlowMembers(mine);
    messages = _CountedMessages();
    final container = ProviderContainer(
      overrides: [
        startRouteProvider.overrideWithValue('/'),
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(user: user),
        ),
        groupRepositoryProvider.overrideWithValue(
          FakeGroupRepository({'a': testGroup('a', 'Thunder')}),
        ),
        memberRepositoryProvider.overrideWithValue(members),
        messageRepositoryProvider.overrideWithValue(messages),
        chatQueueStoreProvider.overrideWithValue(queue),
        localPrefsRepositoryProvider.overrideWithValue(
          FakeLocalPrefs()..lastTeamRoute = '/g/a/chat',
        ),
      ],
    )..listen(warmOpeningTeamProvider, (_, _) {});
    addTearDown(container.dispose);
    return container;
  }

  /// Lets the fakes' streams deliver, a moment that no timer needs.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 1));
    }
  }

  setUp(() => queue = MemoryChatQueueStore());

  const me = UserId('coach');
  const coach = AuthUser(
    uid: 'coach',
    email: 'coach@example.com',
    emailVerified: true,
  );

  testWidgets('its messages are read before my memberships arrive, and let '
      'go after', (tester) async {
    final container = open(mine: [testMembership('a', 'coach')], user: coach);
    await settle(tester);
    expect(messages.reading, 1);
    expect(container.read(groupProvider(a)).value, isNotNull);
    members.arrive.complete();
    await settle(tester);
    await tester.pump(const Duration(seconds: 9));
    expect(messages.reading, 1);
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
    expect(messages.reading, 0);
  });

  testWidgets("a chat that's open keeps its messages when it lets go", (
    tester,
  ) async {
    final container = open(mine: [testMembership('a', 'coach')], user: coach);
    members.arrive.complete();
    await settle(tester);
    container.listen(chatMessagesProvider(a), (_, _) {});
    await tester.pump(const Duration(seconds: 11));
    await tester.pump();
    expect(messages.reading, 1);
  });

  testWidgets('not on the team anymore: it lets go at once', (tester) async {
    open(mine: [testMembership('b', 'coach')], user: coach);
    await settle(tester);
    expect(messages.reading, 1);
    members.arrive.complete();
    await settle(tester);
    expect(messages.reading, 0);
  });

  // Texts left unsent (CHAT-4) carry their writer since #214, so these say
  // who wrote them: one without a writer is never sent by itself, and would
  // prove nothing about the early read.
  testWidgets('a text left unsent waits until its chat is really open', (
    tester,
  ) async {
    await queue.save(a, me, const [
      SavedText(id: 'q', text: 'Running late', authorId: 'coach'),
    ]);
    final container = open(mine: [testMembership('a', 'coach')], user: coach);
    members.arrive.complete();
    await settle(tester);
    await tester.pump(const Duration(seconds: 5));
    // The messages are being read, and nothing has gone out.
    expect(messages.sent, isEmpty);
    expect(messages.reading, 1);
    expect(queue.load(a, me), hasLength(1));
    container.listen(chatMessagesProvider(a), (_, _) {});
    await settle(tester);
    await tester.pump(const Duration(seconds: 5));
    expect(messages.sent, ['Running late']);
  });

  testWidgets("a text the last person left unsent isn't sent as mine, early "
      'or once the chat is open (#214)', (tester) async {
    const parent = UserId('parent');
    await queue.save(a, parent, const [
      SavedText(id: 'q', text: 'Running late', authorId: 'parent'),
    ]);
    final container = open(mine: [testMembership('a', 'coach')], user: coach);
    members.arrive.complete();
    await settle(tester);
    await tester.pump(const Duration(seconds: 5));
    expect(messages.sent, isEmpty);
    expect(messages.reading, 1);
    container.listen(chatMessagesProvider(a), (_, _) {});
    await settle(tester);
    await tester.pump(const Duration(seconds: 5));
    expect(messages.sent, isEmpty);
    expect(container.read(chatMessagesProvider(a)).queued, isEmpty);
    // Still there for the parent.
    expect(queue.load(a, parent), hasLength(1));
  });

  testWidgets('signed out: nothing is read', (tester) async {
    open(mine: const []);
    await settle(tester);
    expect(messages.reading, 0);
  });
}
