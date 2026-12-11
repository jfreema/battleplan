// The schedule's cards with the app's real fonts at the owner's phone's
// size (#188; the owner, 2026-12-11, with a screenshot of two practices
// each ending in a line that said only "Google Maps": "Remove the “Google
// maps” line from events cards on the events list. It takes up valuable
// space."). Google's terms keep the credit in the card, so it shares the
// address's last line, in the room under the stamp, at 12 scaled once.
// The test font draws every glyph 1 em wide, twice Roboto's width, so this
// file loads the real ones (they stay loaded for the whole file); the
// layout's rules are in google_credit_test.dart.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/places.dart';
import 'package:battleplan/features/schedule/presentation/google_address.dart';
import 'package:battleplan/features/schedule/presentation/schedule_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/golden.dart';
import 'helpers/scenes.dart';

void main() {
  setUpAll(loadAppFonts);

  // His two practices, each pinned to a place with no address typed.
  const life = PlaceAddress(
    full: '9323 Hooper Rd, Baton Rouge, LA 70818',
    short: '9323 Hooper Rd, Baton Rouge',
  );
  const school = PlaceAddress(
    full: '12656 Sullivan Rd, Baton Rouge, LA 70818',
    short: '12656 Sullivan Rd, Baton Rouge',
  );

  Event pinned(Event e, String placeId, {String note = ''}) => e.copyWith(
    location: EventLocation(
      name: e.location!.name,
      note: note,
      placeId: placeId,
    ),
  );

  testWidgets('on his phone, "Google Maps" shares the last line of each '
      'address, under the stamp, at 12 scaled once', (tester) async {
    // His phone: 402 wide, with iOS's largest ordinary text.
    tester.platformDispatcher.textScaleFactorTestValue = 1.35;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpTeam(
      tester,
      scheme: TeamScheme.navy,
      size: const Size(402, 874),
      placeSearch: FakePlaceSearchRepository()
        ..addresses['ChIJlife'] = life
        ..addresses['ChIJschool'] = school,
      events: [
        pinned(
          sceneEvent('e1', day: 14, place: 'Life Tabernacle Church'),
          'ChIJlife',
        ),
        pinned(
          sceneEvent('e2', day: 16, place: 'Central Middle'),
          'ChIJschool',
          note: '5/10 field behind the gym',
        ),
      ],
    );
    await tester.tap(find.text('Schedule'));
    await tester.pumpAndSettle();
    // Noah is going to the first already; going to the second too, so
    // each card has its stamp, as his did.
    await tester.tap(find.text('Going').at(1));
    await tester.pumpAndSettle();
    final stamps = find.byType(AnswerStamp);
    expect(stamps, findsNWidgets(2));
    final credits = find.text('Google Maps');
    expect(credits, findsNWidgets(2));
    // 12 scaled once, as Roboto draws it.
    final painter = TextPainter(
      text: TextSpan(
        text: GoogleMapsCredit.words,
        style: GoogleMapsCredit.style(onDark: true, size: 12),
      ),
      textDirection: TextDirection.ltr,
      textScaler: const TextScaler.linear(1.35),
    )..layout();
    final once = painter.width;
    painter.dispose();
    for (final (i, address) in [life, school].indexed) {
      final a = tester.getRect(find.text(address.short));
      final c = tester.getRect(credits.at(i));
      final stamp = tester.getRect(stamps.at(i));
      // On the address's last line, at its foot, after it.
      expect(c.bottom, moreOrLessEquals(a.bottom, epsilon: 1));
      expect(c.left, greaterThanOrEqualTo(a.right));
      expect(a.height, lessThan(3 * c.height), reason: 'two lines at most');
      // In the room under the stamp, clear of it.
      expect(c.right, greaterThan(stamp.left));
      expect(c.top, greaterThan(stamp.bottom));
      expect(c.width, moreOrLessEquals(once, epsilon: 0.5));
    }
    expect(tester.takeException(), isNull);
  });
}
