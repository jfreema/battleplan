// Data-layer tests (SPEC §8.1): the chat's messages.
import 'dart:typed_data';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/chat/data/firestore_message_repository.dart';
import 'package:battleplan/features/chat/domain/message.dart';
import 'package:battleplan/features/chat/domain/search_words.dart';
import 'package:battleplan/features/polls/domain/poll.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_storage_mocks/firebase_storage_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';

import '../helpers/fake_functions.dart';

const _g = GroupId('g1');
const _me = UserId('alex');

FirebaseException _fs(String code) =>
    FirebaseException(plugin: 'cloud_firestore', code: code);

void main() {
  late FakeFirebaseFirestore db;
  late FakeFunctions functions;
  late MockFirebaseStorage storage;
  late FirestoreMessageRepository repo;

  setUp(() async {
    db = FakeFirebaseFirestore();
    functions = FakeFunctions();
    storage = MockFirebaseStorage();
    repo = FirestoreMessageRepository(db, storage, functions);
    await db.doc('groupMembers/g1_alex').set({
      'groupId': 'g1',
      'uid': 'alex',
      'displayName': 'Alex Kim',
      'photoPath': null,
      'playerSummary': 'Emma #7',
    });
  });

  test(
    'sends text with the author snapshot and the rate-limit stamp (ARCH §6.3)',
    () async {
      final id = repo.newMessageId();
      await repo.sendText(_g, _me, 'Hi team', id: id, replyToId: 'm0');
      final m = (await db.doc('messages/$id').get()).data()!;
      expect(m['authorName'], 'Alex Kim');
      expect(m['authorPlayerSummary'], 'Emma #7');
      expect(m['type'], 'text');
      expect(m['replyToId'], 'm0');
      final member = (await db.doc('groupMembers/g1_alex').get()).data()!;
      expect(member['lastPostedMessageId'], id);
      expect(member['lastReadAt'], isNotNull);
    },
  );

  test("the author's icon color goes on the message, and comes back on it "
      '(SET-8)', () async {
    await db.doc('groupMembers/g1_alex').update({'avatarColor': 'tangerine'});
    final id = repo.newMessageId();
    await repo.sendText(_g, _me, 'Hi team', id: id);
    final m = (await db.doc('messages/$id').get()).data()!;
    expect(m['authorAvatarColor'], 'tangerine');
    final read = await repo.watchMessage(_g, id).first;
    expect(read?.authorAvatarColor, AvatarColor.tangerine);
    // Someone who never picked one has none, and shows the hashed color.
    await db.doc('groupMembers/g1_alex').update({
      'avatarColor': FieldValue.delete(),
    });
    final plain = repo.newMessageId();
    await repo.sendText(_g, _me, 'Again', id: plain);
    expect((await repo.watchMessage(_g, plain).first)?.authorAvatarColor, null);
  });

  test('skips and reports a message that cannot be read, so the rest of '
      'the chat still shows', () async {
    final reported = <Object>[];
    final repo = FirestoreMessageRepository(
      db,
      storage,
      functions,
      onBadMessage: (e, _) => reported.add(e),
    );
    for (final (id, text, at) in [
      ('good1', 'Hi' as Object, 1),
      ('bad', <Object>[], 2),
      ('good2', 'Bye', 3),
    ]) {
      await db.doc('messages/$id').set({
        'groupId': 'g1',
        'authorId': 'alex',
        'type': 'text',
        'text': text,
        'createdAt': Timestamp.fromDate(DateTime.utc(2026, 10, 1, 0, at)),
      });
    }
    final page = await repo.watchNewest(_g).first;
    expect(page.messages.map((m) => m.id), ['good2', 'good1']);
    expect(reported.single.toString(), contains('bad'));
    final newer = await repo.loadNewer(_g, after: DateTime.utc(2026));
    expect(newer.messages.map((m) => m.id), ['good2', 'good1']);
    expect(await repo.watchMessage(_g, 'bad').first, isNull);
  });

  test('posts a poll and its message in one batch', () async {
    await repo.sendPoll(
      _g,
      _me,
      NewPoll(
        question: ' Pizza? ',
        options: const ['Yes', ' ', 'No'],
        closesAt: DateTime.utc(2026, 10, 30),
      ),
      id: 'p1',
    );
    final message = (await db.doc('messages/p1').get()).data()!;
    expect(message['type'], 'poll');
    expect(message['text'], 'Pizza?');
    expect(message['pollId'], 'p1');
    final poll = (await db.doc('polls/p1').get()).data()!;
    expect(poll['options'], [
      {'id': '0', 'text': 'Yes'},
      {'id': '1', 'text': 'No'},
    ]);
    expect(poll['closesAt'], isA<Timestamp>());
    await repo.sendPoll(
      _g,
      _me,
      const NewPoll(question: 'Q', options: ['a', 'b']),
      id: 'p2',
    );
    expect((await db.doc('polls/p2').get()).data()!['closesAt'], isNull);
    // One vote per player is written only when it's on (#96).
    expect(
      (await db.doc('polls/p2').get()).data()!.containsKey('perPlayer'),
      isFalse,
    );
    await repo.sendPoll(
      _g,
      _me,
      const NewPoll(question: 'Q', options: ['a', 'b'], perPlayer: true),
      id: 'p3',
    );
    expect((await db.doc('polls/p3').get()).data()!['perPlayer'], isTrue);
  });

  test('posts uploaded photos as an image message', () async {
    await repo.sendPhotos(_g, _me, (
      messageId: 'm9',
      attachments: const [
        Attachment(
          path: 'groups/g1/messages/m9/0.jpg',
          width: 4,
          height: 3,
          size: 10,
        ),
      ],
    ), caption: 'Team photo');
    final m = (await db.doc('messages/m9').get()).data()!;
    expect(m['type'], 'image');
    expect((m['attachments'] as List).single, containsPair('width', 4));
    expect(m.containsKey('playId'), isFalse);
  });

  test('a posted play names its saved play (BOARD-5)', () async {
    await repo.sendPhotos(
      _g,
      _me,
      (
        messageId: 'm10',
        attachments: const [Attachment(path: 'groups/g1/messages/m10/0.jpg')],
      ),
      caption: 'Relay',
      playId: 'play1',
    );
    final m = (await db.doc('messages/m10').get()).data()!;
    expect(m['playId'], 'play1');
    expect(m['text'], 'Relay');
  });

  test(
    'reads pages newest first, with replies, photos, and reactions',
    () async {
      for (var i = 0; i < 4; i++) {
        await db.doc('messages/m$i').set({
          'groupId': 'g1',
          'authorId': 'sam',
          'authorName': 'Sam',
          'type': i == 3 ? 'image' : 'text',
          'text': 'Message $i',
          'createdAt': Timestamp.fromDate(DateTime.utc(2026, 10, 1, 12, i)),
          if (i == 3) ...{
            'replyToId': 'm1',
            'replyPreview': {
              'authorName': 'Sam',
              'text': 'Message 1',
              'type': 'text',
              'deleted': false,
            },
            'attachments': [
              {
                'path': 'groups/g1/messages/m3/0.jpg',
                'width': 4,
                'height': 3,
                'size': 9,
              },
              {'nope': true},
            ],
            'reactions': {'alex': 'love', 'sam': 'unknown'},
            'editedAt': Timestamp.fromDate(DateTime.utc(2026, 10, 1, 13)),
            'playId': 'play1',
          },
          if (i == 0) ...{
            'deletedAt': Timestamp.fromDate(DateTime.utc(2026, 10, 2)),
            'deletedReason': 'author',
          },
        });
      }
      await db.doc('messages/other').set({
        'groupId': 'g2',
        'text': 'x',
        'createdAt': Timestamp.now(),
      });

      final page = await repo.watchNewest(_g, limit: 2).first;
      expect(page.messages.map((m) => m.id), ['m3', 'm2']);
      final m3 = page.messages.first;
      expect(m3.type, MessageType.image);
      expect(m3.replyPreview!.text, 'Message 1');
      expect(m3.attachments.single.contentType, 'image/jpeg');
      expect(m3.reactions, {'alex': Reaction.love});
      expect(m3.editedAt, isNotNull);
      expect(m3.playId, 'play1');
      expect(page.next, isNotNull);

      final older = await repo.loadOlder(_g, page.next!, limit: 2);
      expect(older.messages.map((m) => m.id), ['m1', 'm0']);
      expect(older.messages.last.deletedAt, isNotNull);
      expect(older.messages.last.deletedReason, 'author');

      expect(await repo.countUnread(_g, DateTime.utc(2026, 10, 1, 12, 1)), 2);
    },
  );

  test('unread counts leave out a blocked person even past the cap '
      '(CHAT-9, CHAT-12)', () async {
    final since = DateTime.utc(2026, 10, 2);
    final batch = db.batch();
    // 300 since the marker: every other one from Pat, whom I blocked.
    for (var i = 0; i < 300; i++) {
      batch.set(db.doc('messages/m$i'), {
        'groupId': 'g1',
        'type': 'text',
        'authorId': i.isEven ? 'pat' : 'sam',
        'text': 'Message $i',
        'createdAt': Timestamp.fromDate(since.add(Duration(minutes: i + 1))),
      });
    }
    await batch.commit();
    // 150 from Sam: still the 99+ the cap shows, never 0.
    expect(await repo.countUnread(_g, since, skipAuthors: {'pat'}), 100);
    // With fewer than the cap left once Pat's are out.
    final late = since.add(const Duration(minutes: 200));
    expect(await repo.countUnread(_g, late, skipAuthors: {'pat'}), 50);
    expect(await repo.countUnread(_g, late), 100);
  });

  test("lists the team's photo messages, newest first, a page at a time "
      '(DOC-7)', () async {
    Future<void> add(String id, String type, int minute, {String g = 'g1'}) =>
        db.doc('messages/$id').set({
          'groupId': g,
          'type': type,
          'authorId': 'alex',
          'text': '',
          'attachments': [
            if (type == 'image') {'path': 'groups/$g/chat/$id/0.jpg'},
          ],
          'createdAt': Timestamp.fromDate(DateTime.utc(2026, 10, 1, 9, minute)),
        });
    await add('a', 'image', 1);
    await add('b', 'text', 2);
    await add('c', 'image', 3);
    await add('d', 'image', 4, g: 'g2');
    await add('e', 'image', 5);
    final first = await repo.photoMessages(_g, limit: 2);
    expect([for (final m in first.messages) m.id], ['e', 'c']);
    expect(
      first.messages.first.attachments.single.path,
      'groups/g1/chat/e/0.jpg',
    );
    final rest = await repo.photoMessages(_g, before: first.next, limit: 2);
    expect([for (final m in rest.messages) m.id], ['a']);
    expect(rest.next, isNull);
  });

  test('a message keeps the words search finds it by, and an edit its new '
      'ones (CHAT-20)', () async {
    final id = repo.newMessageId();
    await repo.sendText(_g, _me, 'Tournament brackets are up!', id: id);
    var m = (await db.doc('messages/$id').get()).data()!;
    expect(m['words'], ['tournament', 'bracket']);

    await repo.sendPoll(
      _g,
      _me,
      const NewPoll(question: 'Pizza or tacos?', options: ['Pizza', 'Tacos']),
      id: 'p1',
    );
    expect((await db.doc('messages/p1').get()).data()!['words'], [
      'pizza',
      'taco',
    ]);

    // A photo without a caption has none, and keeps no field.
    await repo.sendPhotos(_g, _me, (
      messageId: 'ph1',
      attachments: const [Attachment(path: 'groups/g1/messages/ph1/0.jpg')],
    ));
    expect(
      (await db.doc('messages/ph1').get()).data(),
      isNot(contains('words')),
    );

    await repo.editText(id, 'Brackets moved to Sunday');
    m = (await db.doc('messages/$id').get()).data()!;
    expect(m['words'], ['bracket', 'moved', 'sunday']);
    await repo.editText('ph1', '');
    expect(
      (await db.doc('messages/ph1').get()).data(),
      isNot(contains('words')),
    );
  });

  test("searches a team's messages by their words, newest first, checking "
      'each against its own text (CHAT-20)', () async {
    Future<void> add(
      String id,
      String text,
      int minute, {
      String g = 'g1',
      List<String>? words,
      bool deleted = false,
    }) => db.doc('messages/$id').set({
      'groupId': g,
      'type': 'text',
      'authorId': 'alex',
      'authorName': 'Alex Kim',
      'text': text,
      'words': words ?? searchWords(text),
      'attachments': <Object>[],
      if (deleted) 'deletedAt': Timestamp.now(),
      'createdAt': Timestamp.fromDate(DateTime.utc(2026, 10, 1, 9, minute)),
    });
    await add('a', 'Tournament at Riverside Park', 1);
    await add('b', 'Tournament bracket is posted', 2);
    await add('c', 'Riverside tournament parking', 3);
    await add('d', 'Tournament for the other team', 4, g: 'g2');
    await add('e', 'Old tournament note', 5, deleted: true);
    // Words planted that its text doesn't have: never a result.
    await add('f', 'Free pizza', 6, words: ['tournament', 'riverside']);
    await add('g', 'Tournament at Riverside again', 7);

    final page = await repo.searchMessages(_g, ['riverside', 'tournament']);
    expect([for (final m in page.messages) m.id], ['g', 'c', 'a']);
    expect(page.next, isNull);

    // A page at a time: the server's page of the longest word, checked
    // here, can hold fewer than it read (g, then the planted f and the
    // deleted e).
    final first = await repo.searchMessages(_g, ['tournament'], limit: 3);
    expect([for (final m in first.messages) m.id], ['g']);
    final second = await repo.searchMessages(
      _g,
      ['tournament'],
      after: first.next,
      limit: 3,
    );
    expect([for (final m in second.messages) m.id], ['c', 'b', 'a']);
    final last = await repo.searchMessages(
      _g,
      ['tournament'],
      after: second.next,
      limit: 3,
    );
    expect(last.messages, isEmpty);
    expect(last.next, isNull);

    expect((await repo.searchMessages(_g, const [])).messages, isEmpty);
  });

  test('edits, reacts, and deletes', () async {
    await db.doc('messages/m1').set({
      'groupId': 'g1',
      'text': 'Helo',
      'reactions': <String, String>{},
    });
    await repo.editText('m1', 'Hello');
    await repo.setReaction('m1', _me, Reaction.fire);
    var m = (await db.doc('messages/m1').get()).data()!;
    expect(m['text'], 'Hello');
    expect(m['editedAt'], isNotNull);
    expect((m['reactions'] as Map)['alex'], 'fire');
    await repo.setReaction('m1', _me, null);
    m = (await db.doc('messages/m1').get()).data()!;
    expect((m['reactions'] as Map).containsKey('alex'), isFalse);

    await repo.deleteMessage('m1');
    expect(functions.lastData('deleteMessage'), {'messageId': 'm1'});
    for (final (code, type) in [
      ('permission-denied', isA<PermissionDenied>()),
      ('unavailable', isA<Offline>()),
      ('internal', isA<UnknownFailure>()),
    ]) {
      functions.fail('deleteMessage', code);
      await expectLater(repo.deleteMessage('m1'), throwsA(type));
    }
  });

  test('sends whom a message names and announcements only when set '
      '(CHAT-14, CHAT-15)', () async {
    await repo.sendText(
      _g,
      _me,
      '@everyone and @Sam Rivera',
      id: 'm9',
      mentions: ['sam'],
      mentionNames: {'sam': 'Sam Rivera', 'pat': 'Not named'},
      mentionsEveryone: true,
      announcement: true,
    );
    final m = (await db.doc('messages/m9').get()).data()!;
    expect(m['mentions'], ['sam']);
    // Only the names of the people it names.
    expect(m['mentionNames'], {'sam': 'Sam Rivera'});
    expect(m['mentionsEveryone'], isTrue);
    expect(m['announcement'], isTrue);
    final read = await repo.watchMessage(_g, 'm9').first;
    expect(read?.mentions, ['sam']);
    expect(read?.mentionNames, {'sam': 'Sam Rivera'});
    expect(read?.mentionsEveryone, isTrue);
    expect(read?.announcement, isTrue);
    expect(read?.mentionsMe('sam'), isTrue);

    // A plain message carries none of the fields, as the rules expect.
    await repo.sendText(_g, _me, 'Hi', id: 'm10');
    final plain = (await db.doc('messages/m10').get()).data()!;
    expect(
      plain.keys,
      isNot(
        anyOf(
          contains('mentions'),
          contains('mentionNames'),
          contains('mentionsEveryone'),
        ),
      ),
    );
    expect(plain.containsKey('announcement'), isFalse);
    expect(
      (await repo.watchMessage(_g, 'm10').first)?.mentionsMe('sam'),
      isFalse,
    );
  });

  test('unread counts leave out hidden messages for a member (#190)', () async {
    final since = DateTime.utc(2026, 10, 2);
    final batch = db.batch();
    // 150 since the marker: every third one hidden, and Pat's blocked.
    for (var i = 0; i < 150; i++) {
      batch.set(db.doc('messages/m$i'), {
        'groupId': 'g1',
        'type': 'text',
        'authorId': i < 10 ? 'pat' : 'sam',
        'text': 'Message $i',
        if (i % 3 == 0) 'hidden': true,
        'createdAt': Timestamp.fromDate(since.add(Duration(minutes: i + 1))),
      });
    }
    await batch.commit();
    // 100 shown: the cap still, counted again past it.
    expect(await repo.countUnread(_g, since, skipHidden: true), 100);
    final late = since.add(const Duration(minutes: 90));
    // From the 91st: 60 messages, 20 hidden.
    expect(await repo.countUnread(_g, late), 60);
    expect(await repo.countUnread(_g, late, skipHidden: true), 40);
    // Blocked and hidden together: Pat's are all before the 11th.
    expect(
      await repo.countUnread(_g, late, skipAuthors: {'pat'}, skipHidden: true),
      40,
    );
    final early = since.add(const Duration(minutes: 140));
    // From the 141st: 10, of which 3 are hidden (141, 144, 147).
    expect(await repo.countUnread(_g, early, skipHidden: true), 7);
  });

  test('reads a hidden message and a quote of one (#190)', () async {
    await db.doc('messages/h1').set({
      'groupId': 'g1',
      'authorId': 'sam',
      'authorName': 'Sam',
      'type': 'event',
      'eventId': 'e1',
      'reminder': true,
      'text': 'Practice',
      'hidden': true,
      'createdAt': Timestamp.fromDate(DateTime.utc(2026, 10, 1, 12)),
    });
    await db.doc('messages/r1').set({
      'groupId': 'g1',
      'authorId': 'pat',
      'authorName': 'Pat',
      'type': 'text',
      'text': 'On my way',
      'replyToId': 'h1',
      'replyPreview': {
        'authorName': 'Sam',
        'text': 'Practice',
        'type': 'event',
        'deleted': false,
        'hidden': true,
      },
      'createdAt': Timestamp.fromDate(DateTime.utc(2026, 10, 1, 13)),
    });
    final page = await repo.watchNewest(_g, limit: 5).first;
    final [reply, card] = page.messages;
    expect(card.hidden, isTrue);
    expect(card.reminder, isTrue);
    expect(reply.hidden, isFalse);
    expect(reply.replyPreview!.hidden, isTrue);
    expect(reply.replyPreview!.text, 'Practice');
  });

  test('hides through hideMessage, mapping refusals (#190)', () async {
    await repo.setHidden('m1', hidden: true);
    expect(functions.lastData('hideMessage'), {
      'messageId': 'm1',
      'hidden': true,
    });
    await repo.setHidden('m1', hidden: false);
    expect(functions.lastData('hideMessage'), {
      'messageId': 'm1',
      'hidden': false,
    });
    functions.fail('hideMessage', 'failed-precondition', 'not-hideable');
    await expectLater(
      repo.setHidden('m2', hidden: true),
      throwsA(
        isA<InvalidInput>().having((e) => e.message, 'message', 'not-hideable'),
      ),
    );
    for (final (code, type) in [
      ('permission-denied', isA<PermissionDenied>()),
      ('not-found', isA<NotFound>()),
      ('unavailable', isA<Offline>()),
      ('internal', isA<UnknownFailure>()),
    ]) {
      functions.fail('hideMessage', code);
      await expectLater(repo.setHidden('m1', hidden: true), throwsA(type));
    }
  });

  test("reminds who hasn't seen a message through remindUnseen, mapping "
      'refusals, and reads when the reminder was sent (#50)', () async {
    functions.handlers['remindUnseen'] = (_) => {'reminded': 4};
    expect(await repo.remindUnseen('m1'), 4);
    expect(functions.lastData('remindUnseen'), {'messageId': 'm1'});
    // Nobody left to remind, or an answer without a count: none.
    functions.handlers['remindUnseen'] = (_) => {'reminded': 0};
    expect(await repo.remindUnseen('m1'), 0);
    functions.handlers['remindUnseen'] = (_) => null;
    expect(await repo.remindUnseen('m1'), 0);
    for (final reason in ['already-reminded', 'not-remindable']) {
      functions.fail('remindUnseen', 'failed-precondition', reason);
      await expectLater(
        repo.remindUnseen('m1'),
        throwsA(
          isA<InvalidInput>().having((e) => e.message, 'message', reason),
        ),
      );
    }
    for (final (code, type) in [
      ('permission-denied', isA<PermissionDenied>()),
      ('not-found', isA<NotFound>()),
      ('unavailable', isA<Offline>()),
      ('internal', isA<UnknownFailure>()),
    ]) {
      functions.fail('remindUnseen', code);
      await expectLater(repo.remindUnseen('m1'), throwsA(type));
    }

    // The server's stamp on the message, and none on any other.
    final sentAt = DateTime.utc(2026, 10, 2, 9, 30);
    await db.doc('messages/a1').set({
      'groupId': 'g1',
      'authorId': 'pat',
      'authorName': 'Pat',
      'type': 'text',
      'text': 'Practice moves to 5:00',
      'announcement': true,
      'seenReminderAt': Timestamp.fromDate(sentAt),
      'seenReminderBy': 'pat',
      'createdAt': Timestamp.fromDate(DateTime.utc(2026, 10, 1, 12)),
    });
    await db.doc('messages/a2').set({
      'groupId': 'g1',
      'authorId': 'pat',
      'authorName': 'Pat',
      'type': 'text',
      'text': 'Bring both jerseys',
      'announcement': true,
      'createdAt': Timestamp.fromDate(DateTime.utc(2026, 10, 1, 11)),
    });
    final page = await repo.watchNewest(_g, limit: 2).first;
    final [reminded, not] = page.messages;
    expect(reminded.seenReminderAt?.toUtc(), sentAt);
    expect(not.seenReminderAt, isNull);
  });

  test("a watched message is null when it's gone or another team's", () async {
    expect(await repo.watchMessage(_g, 'nope').first, isNull);
    await db.doc('messages/x1').set({
      'groupId': 'other',
      'authorId': 'sam',
      'type': 'text',
      'text': 'Elsewhere',
    });
    expect(await repo.watchMessage(_g, 'x1').first, isNull);
  });

  test('pins through pinMessage, mapping a full bar (CHAT-15)', () async {
    await repo.setPinned('m1', pinned: true);
    expect(functions.lastData('pinMessage'), {
      'messageId': 'm1',
      'pinned': true,
    });
    await repo.setPinned('m1', pinned: false);
    expect(functions.lastData('pinMessage'), {
      'messageId': 'm1',
      'pinned': false,
    });
    functions.fail('pinMessage', 'failed-precondition', 'too-many-pins');
    await expectLater(
      repo.setPinned('m2', pinned: true),
      throwsA(
        isA<InvalidInput>().having(
          (e) => e.message,
          'message',
          'too-many-pins',
        ),
      ),
    );
    for (final (code, type) in [
      ('permission-denied', isA<PermissionDenied>()),
      ('not-found', isA<NotFound>()),
      ('unavailable', isA<Offline>()),
      ('internal', isA<UnknownFailure>()),
    ]) {
      functions.fail('pinMessage', code);
      await expectLater(repo.setPinned('m1', pinned: true), throwsA(type));
    }
  });

  test('maps write refusals to failures', () async {
    for (final (code, type) in [
      ('permission-denied', isA<PermissionDenied>()),
      ('aborted', isA<UnknownFailure>()),
    ]) {
      final db = FakeFirebaseFirestore();
      final repo = FirestoreMessageRepository(db, storage, functions);
      final doc = db.doc('messages/m1');
      whenCalling(Invocation.method(#update, null))
          .on(doc)
          .thenThrow(_fs(code));
      await expectLater(repo.editText('m1', 'x'), throwsA(type));
      await expectLater(
        repo.setReaction('m1', _me, Reaction.like),
        throwsA(type),
      );
    }
    for (final (code, type) in [
      ('permission-denied', isA<PermissionDenied>()),
      ('unavailable', isA<Offline>()),
      ('aborted', isA<UnknownFailure>()),
    ]) {
      final db = FakeFirebaseFirestore();
      final repo = FirestoreMessageRepository(db, storage, functions);
      whenCalling(Invocation.method(#get, null))
          .on(db.doc('groupMembers/g1_alex'))
          .thenThrow(_fs(code));
      await expectLater(repo.sendText(_g, _me, 'Hi'), throwsA(type));
    }
  });

  test('reads attachment URLs and bytes, or null when missing', () async {
    await storage
        .ref('groups/g1/messages/m1/0.jpg')
        .putData(
          Uint8List.fromList([1, 2]),
          SettableMetadata(contentType: 'image/jpeg'),
        );
    expect(
      await repo.attachmentUrl('groups/g1/messages/m1/0.jpg'),
      contains('m1'),
    );
    expect(await repo.attachmentBytes('groups/g1/messages/m1/0.jpg'), [1, 2]);
    expect(await repo.attachmentUrl('missing.jpg'), isNull);
  });
}
