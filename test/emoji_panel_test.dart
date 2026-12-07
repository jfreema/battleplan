// The emoji panel in the message box (SPEC CHAT-2, #170): the smiley
// beside Send, the panel in the keyboard's place on a phone and as a
// pop-up on a computer, search, recent emoji, and ":word" on a computer.
import 'dart:async';
import 'dart:math' as math;

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/schemes.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/chat/application/emoji.dart';
import 'package:battleplan/features/chat/data/package_emoji_repository.dart';
import 'package:battleplan/features/chat/domain/message.dart';
import 'package:battleplan/features/chat/presentation/composer.dart';
import 'package:battleplan/features/chat/presentation/emoji_panel.dart';
import 'package:battleplan/features/groups/presentation/shell_parts.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';
import 'helpers/scenes.dart';

void main() {
  final start = DateTime.now().subtract(const Duration(days: 1));
  final photo = (bytes: tinyPng, contentType: 'image/png');
  const computer = Size(1280, 800);
  final onAComputer = TargetPlatformVariant.only(TargetPlatform.macOS);

  Message msg(int i) => Message(
    id: 'm$i',
    groupId: const GroupId('a'),
    authorId: 'sam',
    authorName: 'Sam Rivera',
    type: MessageType.text,
    text: 'Message $i',
    createdAt: start.add(Duration(minutes: i)),
  );

  /// Team a's chat, as its coach, all read.
  Future<({FakeMessageRepository repo, FakeLocalPrefs prefs})> openChat(
    WidgetTester tester, {
    FakeLocalPrefs? prefs,
    Size size = const Size(400, 900),
    bool realList = false,
  }) async {
    final repo = FakeMessageRepository([msg(1)]);
    final kept = await pumpApp(
      tester,
      size: size,
      auth: FakeAuthRepository(user: coach),
      groups: {'a': testGroup('a', 'Thunder')},
      memberRepo: FakeMemberRepository([
        testMembership(
          'a',
          'coach',
          role: MemberRole.owner,
        ).copyWith(lastReadAt: msg(1).createdAt),
        testMembership('a', 'sam', name: 'Sam Rivera'),
      ]),
      messageRepo: repo,
      photoPicker: FakePhotoPicker([photo]),
      prefs: prefs,
      emojis: realList ? PackageEmojiRepository() : null,
    );
    return (repo: repo, prefs: kept);
  }

  /// The message box: the text field of several lines.
  Finder box() =>
      find.byWidgetPredicate((w) => w is TextField && w.maxLines == 6);

  TextField boxWidget(WidgetTester tester) => tester.widget<TextField>(box());

  String typed(WidgetTester tester) => boxWidget(tester).controller!.text;

  /// The panel's search box.
  Finder search() => find.descendant(
    of: find.byType(EmojiPanel),
    matching: find.byType(TextField),
  );

  /// An emoji in the panel, the first where it's in two groups.
  Finder emoji(String char) => find
      .descendant(of: find.byType(EmojiPanel), matching: find.text(char))
      .first;

  /// Every place an emoji is in the panel: none when it isn't there.
  Finder inPanel(String char) =>
      find.descendant(of: find.byType(EmojiPanel), matching: find.text(char));

  /// One of the bar's groups, or an emoji, by the name a pointer resting
  /// on it shows.
  Finder named(String name) =>
      find.byWidgetPredicate((w) => w is Tooltip && w.message == name);

  /// Send, for whether it's lit.
  IconButton sendButton(WidgetTester tester) => tester.widget<IconButton>(
    find.ancestor(
      of: find.byTooltip('Send'),
      matching: find.byType(IconButton),
    ),
  );

  /// The cell an emoji is tapped in.
  Finder cell(String char) =>
      find.ancestor(of: emoji(char), matching: find.byType(InkWell)).first;

  /// The rows a ":word" suggests, by their names.
  Finder suggestions() => find.descendant(
    of: find.byType(Composer),
    matching: find.byType(ListTile),
  );

  Finder suggestion(String name) => find.widgetWithText(ListTile, name);

  Future<void> openPanel(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Emojis'));
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(box(), text);
    await tester.pumpAndSettle();
  }

  Future<void> send(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
  }

  /// The phone's keyboard is [height] up the screen: 0 for down. On a
  /// phone whose screen keeps [inset] clear at its bottom (an iPhone's
  /// home bar), the keyboard covers that first.
  Future<void> keyboard(
    WidgetTester tester,
    double height, {
    double inset = 0,
  }) async {
    tester.view.viewInsets = FakeViewPadding(bottom: height);
    if (inset > 0) {
      tester.view.viewPadding = FakeViewPadding(bottom: inset);
      tester.view.padding = FakeViewPadding(
        bottom: math.max(0, inset - height),
      );
    }
    await tester.pump();
    await tester.pump();
  }

  /// The team's tabs under the page.
  Finder tabs() => find.byType(OpenFieldTabBar);

  Future<void> go(WidgetTester tester, String path) async {
    GoRouter.of(tester.element(find.byType(Navigator).first)).go(path);
    await tester.pumpAndSettle();
  }

  group("on a phone, in the keyboard's place (#170)", () {
    testWidgets('the smiley beside Send opens the panel under the box: '
        'Recent, then Team favorites, then every group; the box keeps the '
        'cursor and no keyboard', (tester) async {
      await openChat(tester);
      expect(find.byType(EmojiPanel), findsNothing);
      // Beside Send, inside the box.
      final smiley = tester.getRect(find.byTooltip('Emojis'));
      final arrow = tester.getRect(find.byTooltip('Send'));
      expect(smiley.right, lessThanOrEqualTo(arrow.left + 0.5));
      expect(smiley.width, greaterThanOrEqualTo(48));
      expect(tester.getRect(box()).contains(smiley.center), isTrue);

      await openPanel(tester);
      final panel = tester.getRect(find.byType(EmojiPanel));
      // Under the box, across the screen.
      expect(panel.top, greaterThanOrEqualTo(tester.getRect(box()).bottom));
      expect(panel.width, 400);
      // No keyboard seen yet: 280 with the line along its top.
      expect(panel.height, 277);
      // No recent ones yet: Recent is always there, 😂 👍 👎 🔥 in a row,
      // then the favorites, the reactions' 16.
      expect(find.text('Recent'), findsOneWidget);
      expect(find.text('Team favorites'), findsOneWidget);
      final lol = tester.getRect(cell('😂'));
      expect(
        lol.top,
        greaterThanOrEqualTo(tester.getRect(find.text('Recent')).bottom),
      );
      expect(
        lol.bottom,
        lessThanOrEqualTo(tester.getRect(find.text('Team favorites')).top),
      );
      expect(lol.left, 2);
      for (final (i, char) in ['👍', '👎', '🔥'].indexed) {
        expect(
          tester.getRect(cell(char)),
          lol.shift(Offset((i + 1) * 49.5, 0)),
          reason: char,
        );
      }
      for (final char in ['👍', '❤️', '🔥', '⚾', '🏀', '⚽', '🏆']) {
        expect(emoji(char), findsOneWidget, reason: char);
      }
      // Built just under the fold.
      expect(
        find.text('Smileys and people', skipOffstage: false),
        findsOneWidget,
      );
      // Eight across, each a tap target.
      expect(tester.getSize(cell('👍')), const Size(49.5, 48));
      // The box is read-only, so the keyboard stays down, with the cursor
      // showing where an emoji will go.
      expect(boxWidget(tester).readOnly, isTrue);
      expect(boxWidget(tester).focusNode!.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isFalse);
      // The button is a keyboard now.
      expect(find.byTooltip('Emojis'), findsNothing);
      expect(find.byTooltip('Keyboard'), findsOneWidget);
    });

    testWidgets('a tap puts the emoji where the cursor is and the panel '
        'stays, so a few go in; Send sends them and the device remembers '
        'them, the newest first', (tester) async {
      final kept = await openChat(tester);
      await type(tester, 'Go team');
      boxWidget(tester).controller!.selection = const TextSelection.collapsed(
        offset: 2,
      );
      await tester.pump();
      await openPanel(tester);
      await tester.tap(emoji('🔥'));
      await tester.pump();
      expect(typed(tester), 'Go🔥 team');
      expect(find.byType(EmojiPanel), findsOneWidget);
      await tester.tap(emoji('🎉'));
      await tester.pump();
      expect(typed(tester), 'Go🔥🎉 team');
      // The cursor is after them (each two UTF-16 units).
      expect(
        boxWidget(tester).controller!.selection,
        const TextSelection.collapsed(offset: 6),
      );
      await send(tester);
      expect(kept.repo.sent, ['Go🔥🎉 team']);
      expect(kept.prefs.recentEmojis, ['🎉', '🔥']);
      // The panel stays after Send, as the keyboard would.
      expect(find.byType(EmojiPanel), findsOneWidget);
      expect(typed(tester), isEmpty);
    });

    testWidgets('an emoji alone can be sent: Send lights up with nothing '
        'typed', (tester) async {
      final kept = await openChat(tester);
      await openPanel(tester);
      expect(sendButton(tester).onPressed, isNull);
      await tester.tap(emoji('🎉'));
      await tester.pump();
      expect(sendButton(tester).onPressed, isNotNull);
      await send(tester);
      expect(kept.repo.sent, ['🎉']);
    });

    testWidgets('the ones used lead the panel next time under Recent, after '
        '😂 👍 👎 🔥, the newest first, two rows at most; one picked now '
        "doesn't move them until the panel opens again", (tester) async {
      final all = [for (final e in testEmojiCatalog.all) e.char];
      expect(all, hasLength(20));
      final prefs = FakeLocalPrefs()..recentEmojis = all;
      await openChat(tester, prefs: prefs);
      await openPanel(tester);
      final recent = tester.getRect(find.text('Recent'));
      final favorites = tester.getRect(find.text('Team favorites'));
      // Eight across a 400-point phone: two rows of 48 and no more, then
      // the next heading (33).
      expect(favorites.top - recent.top, 2 * 48 + 33);
      // 😂 👍 👎 🔥 first, where the device used them or not, and only
      // once each; then the rest, the newest first: 😀, 🐶, 🍕, 🍎, then
      // the next row.
      expect(all.sublist(0, 7), ['😀', '😂', '👍', '🐶', '🔥', '🍕', '🍎']);
      Rect at(int i) =>
          tester.getRect(cell('😂')).shift(Offset(i % 8 * 49.5, i ~/ 8 * 48.0));
      final first = tester.getRect(cell('😂'));
      expect(first.top, greaterThanOrEqualTo(recent.bottom));
      expect(first.left, 2);
      final row = ['😂', '👍', '👎', '🔥', '😀', '🐶', '🍕', '🍎', all[7]];
      for (final (i, char) in row.indexed) {
        expect(tester.getRect(cell(char)), at(i), reason: char);
      }

      // Pizza, the seventh, is picked: it's the newest on the device, and
      // stays where it is under the finger.
      await tester.tap(emoji('🍕'));
      await tester.pump();
      expect(prefs.recentEmojis.first, '🍕');
      expect(prefs.recentEmojis, hasLength(20));
      expect(tester.getRect(cell('😂')), first);
      expect(tester.getRect(cell('🍕')), at(6));

      // Next time, it's first after the four.
      await tester.tap(find.byTooltip('Close emojis'));
      await tester.pumpAndSettle();
      await openPanel(tester);
      expect(tester.getRect(cell('😂')), first);
      expect(tester.getRect(cell('🔥')), at(3));
      expect(tester.getRect(cell('🍕')), at(4));
      expect(tester.getRect(cell('😀')), at(5));
    });

    testWidgets('a tap on the box, or on the button (a keyboard meanwhile), '
        'brings the keyboard back', (tester) async {
      await openChat(tester);
      await openPanel(tester);
      await tester.tap(box());
      await tester.pumpAndSettle();
      expect(find.byType(EmojiPanel), findsNothing);
      expect(boxWidget(tester).readOnly, isFalse);
      expect(boxWidget(tester).focusNode!.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
      expect(find.byTooltip('Emojis'), findsOneWidget);
      expect(find.byTooltip('Keyboard'), findsNothing);

      await openPanel(tester);
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.tap(find.byTooltip('Keyboard'));
      await tester.pumpAndSettle();
      expect(find.byType(EmojiPanel), findsNothing);
      expect(tester.testTextInput.isVisible, isTrue);
    });

    testWidgets("the panel's close button and Android's back close it, with "
        'no keyboard, and the chat stays', (tester) async {
      await openChat(tester);
      await openPanel(tester);
      await tester.tap(find.byTooltip('Close emojis'));
      await tester.pumpAndSettle();
      expect(find.byType(EmojiPanel), findsNothing);
      expect(boxWidget(tester).focusNode!.hasFocus, isFalse);
      expect(tester.testTextInput.isVisible, isFalse);

      await openPanel(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(EmojiPanel), findsNothing);
      expect(tester.testTextInput.isVisible, isFalse);
      // Still in the chat.
      expect(box(), findsOneWidget);
      expect(find.text('Message 1'), findsOneWidget);
    });

    testWidgets(
      "an iPhone's swipe back isn't turned off by the open panel",
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      (tester) async {
        await openChat(tester);
        await openPanel(tester);
        expect(find.byType(EmojiPanel), findsOneWidget);
        final scope = tester.widget<PopScope<Object?>>(
          find.descendant(
            of: find.byType(Composer),
            matching: find.byWidgetPredicate((w) => w is PopScope<Object?>),
          ),
        );
        expect(scope.canPop, isTrue);
      },
    );

    testWidgets("it's as tall as the keyboard it takes the place of, over "
        'the tabs as the keyboard was, and shows as much as the keyboard '
        'has left on its way down, so the box stays where it was; the '
        'keyboard coming back finds the box there too', (tester) async {
      await openChat(tester);
      final rest = tester.getRect(box());
      expect(tabs(), findsOneWidget);
      await tester.tap(box());
      await tester.pumpAndSettle();
      await keyboard(tester, 336);
      final typing = tester.getRect(box());
      expect(typing.bottom, lessThan(rest.bottom - 200));

      await openPanel(tester);
      // The keyboard is still up: none of the panel shows yet. The tabs
      // under the keyboard are gone.
      expect(tester.getRect(box()), typing);
      expect(tester.getSize(find.byType(EmojiPanel)).height, 0);
      expect(tabs(), findsNothing);
      // It goes down (the box is read-only now), and the panel shows as
      // far as the keyboard has gone.
      await keyboard(tester, 200);
      expect(tester.getRect(box()), typing);
      final part = tester.getSize(find.byType(EmojiPanel)).height;
      expect(part, greaterThan(0));
      await keyboard(tester, 0);
      expect(tester.getRect(box()), typing);
      final whole = tester.getSize(find.byType(EmojiPanel)).height;
      expect(whole, greaterThan(part));
      // All of it and its line are the keyboard's height, down to the
      // screen's edge.
      expect(whole + 3, 336);
      expect(tester.getRect(find.byType(EmojiPanel)).bottom, 900);
      expect(tester.takeException(), isNull);

      // Back to the keyboard: the panel waits under the box, answering
      // nothing, while the keyboard comes up, and goes once it's there.
      await tester.tap(box());
      await tester.pump();
      expect(boxWidget(tester).readOnly, isFalse);
      expect(find.byTooltip('Emojis'), findsOneWidget);
      expect(find.byType(EmojiPanel), findsOneWidget);
      expect(tester.getRect(box()), typing);
      await keyboard(tester, 200);
      expect(tester.getRect(box()), typing);
      expect(tester.getSize(find.byType(EmojiPanel)).height, part);
      expect(tabs(), findsNothing);
      await keyboard(tester, 336);
      expect(find.byType(EmojiPanel), findsNothing);
      expect(tester.getRect(box()), typing);
      // The tabs are back under the keyboard, and show when it goes.
      expect(tabs(), findsOneWidget);
      tester.testTextInput.hide();
      await keyboard(tester, 0);
      expect(tester.getRect(box()), rest);
    });

    testWidgets('a shorter keyboard leaves the box where it was too, and '
        'under the least the panel is, the panel is taller than the '
        "keyboard's place", (tester) async {
      await openChat(tester);
      await tester.tap(box());
      await tester.pumpAndSettle();
      await keyboard(tester, 229);
      final typing = tester.getRect(box());
      await openPanel(tester);
      expect(tester.getRect(box()), typing);
      await keyboard(tester, 0);
      expect(tester.getRect(box()), typing);
      expect(tester.getSize(find.byType(EmojiPanel)).height, 229 - 3);
      // And back.
      await tester.tap(box());
      await tester.pump();
      await keyboard(tester, 229);
      expect(find.byType(EmojiPanel), findsNothing);
      expect(tester.getRect(box()), typing);

      // A keyboard under the least: the panel is 200.
      await keyboard(tester, 0);
      await keyboard(tester, 150);
      final low = tester.getRect(box());
      await openPanel(tester);
      await keyboard(tester, 0);
      expect(tester.getSize(find.byType(EmojiPanel)).height, 200 - 3);
      expect(tester.getRect(box()).bottom, low.bottom - 50);
      expect(tester.takeException(), isNull);
    });

    testWidgets("on a phone that keeps its screen's bottom clear (an "
        "iPhone's home bar), the panel and the room under it are the "
        "keyboard's height, and the box stays where it was", (tester) async {
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewPadding);
      tester.view.viewPadding = const FakeViewPadding(bottom: 34);
      tester.view.padding = const FakeViewPadding(bottom: 34);
      await openChat(tester);
      final rest = tester.getRect(box());
      await tester.tap(box());
      await tester.pumpAndSettle();
      await keyboard(tester, 336, inset: 34);
      final typing = tester.getRect(box());
      await openPanel(tester);
      expect(tester.getRect(box()), typing);
      // On its way down, past the home bar's room too.
      for (final height in [300.0, 120.0, 34.0, 20.0, 0.0]) {
        await keyboard(tester, height, inset: 34);
        expect(tester.getRect(box()), typing, reason: '$height');
      }
      // Down to the screen's edge, under the home bar: the list scrolls
      // clear of it at its end.
      final panel = tester.getRect(find.byType(EmojiPanel));
      expect(panel.bottom, 900);
      expect(panel.height, 336 - 3);
      expect(tabs(), findsNothing);
      final list = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(EmojiPanel),
              matching: find.byType(Scrollable),
            )
            .last,
      );
      list.position.jumpTo(list.position.maxScrollExtent);
      await tester.pump();
      final cells = find.descendant(
        of: find.byType(EmojiPanel),
        matching: find.byType(InkWell),
      );
      final lowest = [
        for (final e in cells.evaluate())
          tester.getRect(find.byWidget(e.widget)).bottom,
      ].reduce(math.max);
      expect(lowest, lessThanOrEqualTo(900 - 34));
      expect(lowest, greaterThan(900 - 34 - 56));
      // And back up.
      await tester.tap(box());
      await tester.pump();
      for (final height in [20.0, 34.0, 200.0]) {
        await keyboard(tester, height, inset: 34);
        expect(tester.getRect(box()), typing, reason: '$height');
      }
      await keyboard(tester, 336, inset: 34);
      expect(find.byType(EmojiPanel), findsNothing);
      expect(tester.getRect(box()), typing);
      tester.testTextInput.hide();
      await keyboard(tester, 0, inset: 34);
      expect(tester.getRect(box()), rest);
      expect(tabs(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the tabs go while the panel is open and come back when it '
        'closes; another tab keeps its own, and leaving with the panel open '
        'brings them back', (tester) async {
      await openChat(tester);
      final rest = tester.getRect(box());
      await openPanel(tester);
      expect(tabs(), findsNothing);
      expect(tester.getRect(find.byType(EmojiPanel)).bottom, 900);
      // Closed: the tabs are back and the box is where it was.
      await tester.tap(find.byTooltip('Close emojis'));
      await tester.pumpAndSettle();
      expect(find.byType(EmojiPanel), findsNothing);
      expect(tabs(), findsOneWidget);
      expect(tester.getRect(box()), rest);

      // Another tab, opened from a notification, say, has its tabs; back
      // on Chat the panel is as it was.
      await openPanel(tester);
      await go(tester, '/g/a/schedule');
      expect(tabs(), findsOneWidget);
      await go(tester, '/g/a/chat');
      expect(find.byType(EmojiPanel), findsOneWidget);
      expect(tabs(), findsNothing);

      // Out of the team and in again: the tabs, and no panel.
      await go(tester, '/teams');
      expect(tester.takeException(), isNull);
      await go(tester, '/g/a/chat');
      expect(tabs(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets("where the keyboard doesn't come back (a tablet with a real "
        'one), the panel goes after a moment', (tester) async {
      await openChat(tester);
      final rest = tester.getRect(box());
      await tester.tap(box());
      await tester.pumpAndSettle();
      await keyboard(tester, 336);
      await openPanel(tester);
      await keyboard(tester, 0);
      await tester.tap(box());
      await tester.pump();
      expect(find.byType(EmojiPanel), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump();
      expect(find.byType(EmojiPanel), findsNothing);
      expect(tester.getRect(box()), rest);
    });

    testWidgets('searching brings the keyboard up, and the panel is its '
        'search box and one row above it: the favorites, then what the '
        "search finds, in order; the keyboard's search key adds the first", (
      tester,
    ) async {
      final kept = await openChat(tester);
      await openPanel(tester);
      await tester.tap(search());
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isTrue);
      await keyboard(tester, 336);
      // One row right above the keyboard: no headings, no groups.
      final panel = tester.getRect(find.byType(EmojiPanel));
      expect(panel.height, lessThan(130));
      expect(panel.bottom, 900 - 336);
      // The search box kept the keyboard as the panel changed around it
      // (a new box would have let it go, and it would drop).
      expect(tester.testTextInput.isVisible, isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      expect(find.text('Team favorites'), findsNothing);
      expect(named('Flags'), findsNothing);
      // Each a tap target across, and the row's height.
      final thumb = tester.getRect(cell('👍'));
      expect(thumb.size, const Size(48, 56));
      expect(tester.getRect(cell('❤️')).top, thumb.top);

      await tester.enterText(search(), 'fire');
      await tester.pumpAndSettle();
      expect(inPanel('👍'), findsNothing);
      // 🔥 Fire, then 🚒 Fire Engine and 🧯 Fire Extinguisher.
      final fire = tester.getRect(cell('🔥'));
      expect(fire.left, 2);
      expect(tester.getRect(cell('🚒')), fire.shift(const Offset(48, 0)));
      expect(tester.getRect(cell('🧯')), fire.shift(const Offset(96, 0)));

      // A tap adds one, and the search box keeps the cursor for another.
      await tester.tap(emoji('🚒'));
      await tester.pump();
      expect(typed(tester), '🚒');
      expect(tester.widget<TextField>(search()).focusNode!.hasFocus, isTrue);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(typed(tester), '🚒🔥');
      expect(kept.prefs.recentEmojis, ['🔥', '🚒']);

      await tester.enterText(search(), 'zebra');
      await tester.pumpAndSettle();
      expect(find.text('No emojis found'), findsOneWidget);
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      expect(find.text('No emojis found'), findsNothing);
      expect(emoji('👍'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets("the panel's close button closes it with no keyboard while "
        "its search box has one, and the search box doesn't correct what's "
        'typed', (tester) async {
      await openChat(tester);
      final rest = tester.getRect(box());
      await tester.tap(box());
      await tester.pumpAndSettle();
      await keyboard(tester, 336);
      await openPanel(tester);
      tester.testTextInput.hide();
      await keyboard(tester, 0);
      await tester.tap(search());
      await tester.pumpAndSettle();
      await keyboard(tester, 336);
      expect(tester.testTextInput.isVisible, isTrue);
      // "soc" stays "soc", not "doc".
      final field = tester.widget<TextField>(search());
      expect(field.autocorrect, isFalse);
      expect(field.enableSuggestions, isFalse);

      await tester.tap(find.byTooltip('Close emojis'));
      await tester.pumpAndSettle();
      expect(find.byType(EmojiPanel), findsNothing);
      // The cursor doesn't go back to the box, which would keep the
      // keyboard up.
      expect(boxWidget(tester).focusNode!.hasFocus, isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
      await keyboard(tester, 0);
      expect(tester.getRect(box()), rest);
      expect(tabs(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('with no keyboard on the screen (a tablet with a real one), '
        'a search lists what it finds in the whole panel', (tester) async {
      await openChat(tester);
      await openPanel(tester);
      await tester.tap(search());
      await tester.pumpAndSettle();
      await tester.enterText(search(), 'ball');
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(EmojiPanel)).height, 277);
      expect(find.text('Team favorites'), findsNothing);
      expect(named('Flags'), findsNothing);
      // ⚽ Soccer Ball has the word in its name; ⚾ Baseball and
      // 🏀 Basketball as a keyword, the shorter name first.
      final soccer = tester.getRect(cell('⚽'));
      expect(tester.getRect(cell('⚾')), soccer.shift(const Offset(49.5, 0)));
      expect(tester.getRect(cell('🏀')), soccer.shift(const Offset(99, 0)));
      expect(inPanel('🔥'), findsNothing);
    });

    testWidgets("the whole list: the bar's eight groups are tap targets, "
        'jump to theirs, and the one showing is marked', (tester) async {
      await openChat(tester, realList: true);
      await openPanel(tester);
      const groups = [
        'Smileys and people',
        'Animals and nature',
        'Food and drink',
        'Activities',
        'Travel and places',
        'Objects',
        'Symbols',
        'Flags',
      ];
      bool? marked(String name) => tester
          .widget<Semantics>(
            find.descendant(
              of: named(name),
              matching: find.byWidgetPredicate(
                (w) => w is Semantics && w.properties.button == true,
              ),
            ),
          )
          .properties
          .selected;
      for (final name in groups) {
        expect(tester.getSize(named(name)), const Size(50, 48));
        // At the top (Recent and Team favorites), none is.
        expect(marked(name), isFalse, reason: name);
      }
      final top = tester.getRect(find.text('Recent')).top;

      await tester.tap(named('Flags'));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('Flags')).top, top);
      expect(marked('Flags'), isTrue);
      expect(marked('Symbols'), isFalse);
      expect(emoji('🏁'), findsOneWidget);

      await tester.tap(named('Food and drink'));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('Food and drink')).top, top);
      expect(marked('Food and drink'), isTrue);
      expect(marked('Flags'), isFalse);
      // A real one from the list goes in.
      await tester.tap(emoji('🍇'));
      await tester.pump();
      expect(typed(tester), '🍇');
    });

    testWidgets("the bar's icons stand out from the panel, and the marked "
        'one from the pill behind it, in every color scheme', (tester) async {
      double contrast(Color a, Color b) {
        final la = a.computeLuminance();
        final lb = b.computeLuminance();
        return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
      }

      Icon icon(String name) => tester.widget<Icon>(
        find.descendant(of: named(name), matching: find.byType(Icon)),
      );
      for (final scheme in bootCampSchemes) {
        await pumpTeam(tester, scheme: scheme);
        await openPanel(tester);
        await tester.tap(named('Activities'));
        await tester.pumpAndSettle();
        final panel = tester
            .widget<Material>(
              find
                  .ancestor(
                    of: find.byType(EmojiPanel),
                    matching: find.byType(Material),
                  )
                  .first,
            )
            .color!;
        final pill = tester
            .widget<Container>(
              find.descendant(
                of: named('Activities'),
                matching: find.byType(Container),
              ),
            )
            .decoration!;
        // 3 to 1, what a control's icon needs (WCAG 1.4.11).
        expect(
          contrast(icon('Activities').color!, (pill as BoxDecoration).color!),
          greaterThanOrEqualTo(3),
          reason: '${scheme.value}: the marked group on its pill',
        );
        expect(
          contrast(icon('Flags').color!, panel),
          greaterThanOrEqualTo(3),
          reason: '${scheme.value}: a group on the panel',
        );
        // The pill shows against the panel at all.
        expect(pill.color, isNot(panel), reason: scheme.value);
      }
    });

    testWidgets('at twice the text size the emoji are bigger, fewer across, '
        'and nothing is cut off', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await openChat(tester);
      await openPanel(tester);
      expect(tester.takeException(), isNull);
      // 28 points doubled and room around it: five across.
      expect(tester.getSize(cell('🔥')), const Size(79.2, 72));
      await tester.tap(emoji('🔥'));
      await tester.pump();
      expect(typed(tester), '🔥');
      await tester.tap(search());
      await tester.pumpAndSettle();
      await keyboard(tester, 336);
      await tester.enterText(search(), 'zebra');
      await tester.pumpAndSettle();
      expect(find.text('No emojis found'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets("it adds to a photo's caption", (tester) async {
      final kept = await openChat(tester);
      await tester.tap(find.byTooltip('Add photos or a poll'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Photo library'));
      await tester.pumpAndSettle();
      expect(find.text('Add a caption…'), findsOneWidget);
      await openPanel(tester);
      await tester.tap(emoji('🎉'));
      await tester.pump();
      expect(typed(tester), '🎉');
      await send(tester);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(kept.repo.photoBatches, [1]);
      expect(kept.repo.messages.first.type, MessageType.image);
      expect(kept.repo.messages.first.text, '🎉');
    });

    testWidgets('a direct conversation has it too', (tester) async {
      final id = FakeGroupRepository.directId('coach', 'sam');
      final repo = FakeMessageRepository();
      await pumpApp(
        tester,
        size: phoneSize,
        auth: FakeAuthRepository(user: coach),
        groups: {
          'a': testGroup('a', 'Thunder'),
          id: testDirectChat(id, {'coach': 'Coach Lee', 'sam': 'Sam Rivera'}),
        },
        memberRepo: FakeMemberRepository([
          testMembership('a', 'coach', role: MemberRole.owner),
          testMembership('a', 'sam', name: 'Sam Rivera'),
          testParticipant(id, 'coach', 'sam', name: 'Coach Lee'),
          testParticipant(id, 'sam', 'coach', name: 'Sam Rivera'),
        ]),
        messageRepo: repo,
      );
      unawaited(
        GoRouter.of(tester.element(find.byType(Navigator).first))
            .push('/messages/$id'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Message Sam Rivera…'), findsOneWidget);
      await openPanel(tester);
      // Down to the bottom of the screen: no tab bar under it here.
      expect(tester.getRect(find.byType(EmojiPanel)).bottom, phoneSize.height);
      await tester.tap(emoji('👍'));
      await tester.pump();
      await send(tester);
      expect(repo.sent, ['👍']);
    });

    testWidgets('typing a colon and a word suggests nothing on a phone, '
        'whose keyboard has its own emoji', (tester) async {
      await openChat(tester);
      await type(tester, 'Nice :fire');
      expect(suggestions(), findsNothing);
    });
  });

  group('on a computer, a pop-up above the box (#170)', () {
    testWidgets(
      "the smiley opens it above the box, its right edge on the box's; the "
      'box keeps the cursor for typing; a click adds one and it stays',
      variant: onAComputer,
      (tester) async {
        await openChat(tester, size: computer);
        await openPanel(tester);
        final panel = tester.getRect(find.byType(EmojiPanel));
        final field = tester.getRect(box());
        expect(panel.size, const Size(400, 420));
        expect(panel.bottom, lessThanOrEqualTo(field.top));
        expect(panel.right, moreOrLessEquals(field.right, epsilon: 0.5));
        // Not in the keyboard's place: the box is where it was, typed in
        // as before, and the button is still the smiley.
        expect(boxWidget(tester).readOnly, isFalse);
        expect(boxWidget(tester).focusNode!.hasFocus, isTrue);
        expect(find.byTooltip('Emojis'), findsOneWidget);
        expect(find.byTooltip('Keyboard'), findsNothing);
        expect(find.byTooltip('Close emojis'), findsNothing);
        expect(find.text('Team favorites'), findsOneWidget);

        await type(tester, 'Go ');
        await tester.tap(emoji('🔥'));
        await tester.pump();
        await tester.tap(emoji('🏆'));
        await tester.pump();
        expect(typed(tester), 'Go 🔥🏆');
        expect(find.byType(EmojiPanel), findsOneWidget);
      },
    );

    testWidgets(
      'the smiley again, a click outside it, Escape, and sending close it',
      variant: onAComputer,
      (tester) async {
        final kept = await openChat(tester, size: computer);
        await openPanel(tester);
        await tester.tap(find.byTooltip('Emojis'));
        await tester.pumpAndSettle();
        expect(find.byType(EmojiPanel), findsNothing);

        await openPanel(tester);
        await tester.tapAt(tester.getCenter(find.text('Message 1')));
        await tester.pumpAndSettle();
        expect(find.byType(EmojiPanel), findsNothing);

        // Escape from the box, and from the panel's search box.
        await openPanel(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(EmojiPanel), findsNothing);
        expect(boxWidget(tester).focusNode!.hasFocus, isTrue);
        await openPanel(tester);
        await tester.tap(search());
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(EmojiPanel), findsNothing);
        expect(boxWidget(tester).focusNode!.hasFocus, isTrue);

        // A click in the box doesn't close it; Enter sends, and that does.
        await openPanel(tester);
        await tester.tap(box());
        await tester.pumpAndSettle();
        expect(find.byType(EmojiPanel), findsOneWidget);
        await tester.tap(emoji('🎉'));
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(kept.repo.sent, ['🎉']);
        expect(find.byType(EmojiPanel), findsNothing);
      },
    );

    testWidgets(
      'a search lists what it finds in the pop-up, and Enter adds the first',
      variant: onAComputer,
      (tester) async {
        await openChat(tester, size: computer);
        await openPanel(tester);
        await tester.tap(search());
        await tester.pumpAndSettle();
        await tester.enterText(search(), 'fire');
        await tester.pumpAndSettle();
        expect(tester.getSize(find.byType(EmojiPanel)), const Size(400, 420));
        expect(find.text('Team favorites'), findsNothing);
        final fire = tester.getRect(cell('🔥'));
        expect(tester.getRect(cell('🚒')), fire.shift(const Offset(49.5, 0)));
        expect(tester.getRect(cell('🧯')), fire.shift(const Offset(99, 0)));
        expect(inPanel('👍'), findsNothing);
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pump();
        expect(typed(tester), '🔥');
        expect(find.byType(EmojiPanel), findsOneWidget);
      },
    );

    testWidgets('a narrow window keeps it on the page', variant: onAComputer, (
      tester,
    ) async {
      await openChat(tester, size: const Size(360, 520));
      await openPanel(tester);
      final panel = tester.getRect(find.byType(EmojiPanel));
      expect(panel.left, greaterThanOrEqualTo(8));
      expect(panel.right, lessThanOrEqualTo(352));
      expect(panel.top, greaterThanOrEqualTo(8));
      expect(panel.bottom, lessThanOrEqualTo(tester.getRect(box()).top));
      expect(tester.takeException(), isNull);
    });
  });

  group('a colon and a word on a computer (#170)', () {
    testWidgets(
      'suggests the emoji it could be in a list above the box, the best '
      'first; the arrows and Enter pick one, with a space after it',
      variant: onAComputer,
      (tester) async {
        final kept = await openChat(tester, size: computer);
        await type(tester, 'Nice :fi');
        // 🔥 Fire, 🚒 Fire Engine and 🧯 Fire Extinguisher start with it,
        // the shorter name first; 🏁 Chequered Flag by "finish".
        expect(suggestions(), findsNWidgets(4));
        final tops = [
          for (final name in [
            'Fire',
            'Fire Engine',
            'Fire Extinguisher',
            'Chequered Flag',
          ])
            tester.getRect(suggestion(name)).top,
        ];
        expect(tops, [...tops]..sort());
        expect(tops.toSet(), hasLength(4));
        expect(tops.last, lessThan(tester.getRect(box()).top));
        expect(tester.widget<ListTile>(suggestion('Fire')).selected, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expect(
          tester.widget<ListTile>(suggestion('Fire Engine')).selected,
          isTrue,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        // Enter picked it instead of sending.
        expect(typed(tester), 'Nice 🚒 ');
        expect(kept.repo.sent, isEmpty);
        expect(suggestions(), findsNothing);
        expect(kept.prefs.recentEmojis, ['🚒']);
        expect(boxWidget(tester).focusNode!.hasFocus, isTrue);
      },
    );

    testWidgets(
      "among equal matches, the team's favorites and this device's recent "
      'ones come first: ":tro" is the trophy before the troll, and a recent '
      'one before both',
      variant: onAComputer,
      (tester) async {
        final kept = await openChat(tester, size: computer, realList: true);
        await type(tester, 'GG :tro');
        expect(tester.widget<ListTile>(suggestion('Trophy')).selected, isTrue);
        expect(
          tester.getRect(suggestion('Trophy')).top,
          lessThan(tester.getRect(suggestion('Troll')).top),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(typed(tester), 'GG 🏆 ');

        // A trolleybus used now leads ":tro" from here on.
        kept.prefs.recentEmojis = const ['🚎'];
        ProviderScope.containerOf(tester.element(find.byType(Composer)))
            .invalidate(recentEmojisProvider);
        await type(tester, 'Bus :tro');
        expect(
          tester.widget<ListTile>(suggestion('Trolleybus')).selected,
          isTrue,
        );
      },
    );

    testWidgets(
      'Tab picks the first, a click picks any, and Escape closes the list '
      'until the word changes',
      variant: onAComputer,
      (tester) async {
        await openChat(tester, size: computer);
        await type(tester, ':soc');
        expect(suggestion('Soccer Ball'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(typed(tester), '⚽ ');

        await type(tester, 'We won :fi');
        await tester.tap(suggestion('Chequered Flag'));
        await tester.pumpAndSettle();
        expect(typed(tester), 'We won 🏁 ');
        expect(suggestions(), findsNothing);

        await type(tester, ':fi');
        expect(suggestions(), findsNWidgets(4));
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(suggestions(), findsNothing);
        expect(typed(tester), ':fi');
        await type(tester, ':fir');
        expect(suggestions(), findsNWidgets(3));
      },
    );

    testWidgets(
      'not for a time, a smiley typed out, one letter, or a word no emoji '
      'has',
      variant: onAComputer,
      (tester) async {
        final kept = await openChat(tester, size: computer);
        for (final text in ['Practice at 6:30', ':D', 'ok :p', ':zebra']) {
          await type(tester, text);
          expect(suggestions(), findsNothing, reason: text);
        }
        // Enter sends it as typed.
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(kept.repo.sent, [':zebra']);
      },
    );

    testWidgets('the pop-up sits above the list', variant: onAComputer, (
      tester,
    ) async {
      await openChat(tester, size: computer);
      await openPanel(tester);
      await type(tester, ':fi');
      expect(suggestions(), findsNWidgets(4));
      expect(
        tester.getRect(find.byType(EmojiPanel)).bottom,
        lessThanOrEqualTo(tester.getRect(suggestion('Fire')).top),
      );
    });
  });
}
