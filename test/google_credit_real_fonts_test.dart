// "Google Maps" with the app's real fonts at the owner's phone's size
// (#188; the owner, 2026-12-11, with a screenshot of two practices each
// ending in a line that said only "Google Maps": "Remove the “Google
// maps” line from events cards on the events list. It takes up valuable
// space."). The schedule's cards have no address since then, so no credit
// either; the chat's event card still shows a pinned place's address from
// Google, and Google's terms keep the credit in that card, so it shares
// the address's last line, at 12 scaled once. The test font draws every
// glyph 1 em wide, twice Roboto's width, so this file loads the real ones
// (they stay loaded for the whole file); the layout's rules are in
// google_credit_test.dart.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/chat/domain/message.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/places.dart';
import 'package:battleplan/features/schedule/presentation/google_address.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/golden.dart';
import 'helpers/scenes.dart';

void main() {
  setUpAll(loadAppFonts);

  // His practice at the church, pinned to it with no address typed.
  const life = PlaceAddress(
    full: '9323 Hooper Rd, Baton Rouge, LA 70818',
    short: '9323 Hooper Rd, Baton Rouge',
  );

  testWidgets("on his phone, the chat's event card has \"Google Maps\" on "
      "the address's last line, at 12 scaled once, and the schedule's "
      'card has neither', (tester) async {
    // His phone: 402 wide, with iOS's largest ordinary text.
    tester.platformDispatcher.textScaleFactorTestValue = 1.35;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpTeam(
      tester,
      scheme: TeamScheme.navy,
      size: const Size(402, 874),
      placeSearch: FakePlaceSearchRepository()..addresses['ChIJlife'] = life,
      events: [
        sceneEvent('e1', day: 14, place: 'Life Tabernacle Church').copyWith(
          location: const EventLocation(
            name: 'Life Tabernacle Church',
            placeId: 'ChIJlife',
          ),
        ),
      ],
      messages: FakeMessageRepository([
        Message(
          id: 'e',
          groupId: const GroupId('a'),
          authorId: 'sam',
          authorName: 'Sam Rivera',
          type: MessageType.event,
          text: 'Practice',
          eventId: 'e1',
          createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
        ),
      ]),
    );
    await tester.pumpAndSettle();
    final address = tester.getRect(find.text(life.short));
    final credit = tester.getRect(find.text('Google Maps'));
    // On the address's last line, at its foot, after it.
    expect(credit.bottom, moreOrLessEquals(address.bottom, epsilon: 1));
    expect(credit.left, greaterThanOrEqualTo(address.right));
    // 12 scaled once, as Roboto draws it.
    final painter = TextPainter(
      text: TextSpan(
        text: GoogleMapsCredit.words,
        style: GoogleMapsCredit.style(onDark: true, size: 12),
      ),
      textDirection: TextDirection.ltr,
      textScaler: const TextScaler.linear(1.35),
    )..layout();
    expect(credit.width, moreOrLessEquals(painter.width, epsilon: 0.5));
    painter.dispose();
    // The schedule's card: the place, and no address or credit (#188).
    await tester.tap(find.text('Schedule'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Life Tabernacle'), findsWidgets);
    expect(find.text(life.short), findsNothing);
    expect(find.text('Google Maps'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
