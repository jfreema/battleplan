// A chat message gives the team a new newest message, and nothing else.
// The screens that don't show it aren't drawn again (#54): they watch the
// team through settledGroupProvider, or select what they show, where each
// watched the whole team and was drawn again on every message.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/features/dues/presentation/dues_screen.dart';
import 'package:battleplan/features/groups/presentation/roster_screen.dart';
import 'package:battleplan/features/plays/presentation/play_routes.dart';
import 'package:battleplan/features/schedule/presentation/schedule_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fakes.dart';
import 'helpers/scenes.dart';

/// Whether [e] is a [screen], or inside one.
bool _inside(Element e, Type screen) {
  if (e.widget.runtimeType == screen) return true;
  var found = false;
  e.visitAncestorElements((a) {
    found = a.widget.runtimeType == screen;
    return !found;
  });
  return found;
}

void main() {
  for (final (path, screen) in [
    ('/g/a/team', RosterScreen),
    ('/g/a/schedule', ScheduleScreen),
    ('/g/a/dues', DuesScreen),
    ('/g/a/dues/manage', DuesManageScreen),
    // The coach's Plays tab: the whiteboard, or the saved plays.
    ('/g/a/plays', PlaysRoute),
  ]) {
    testWidgets('$screen is not drawn again by a chat message', (tester) async {
      final teams = FakeGroupRepository({'a': sceneTeam});
      await pumpTeam(tester, scheme: TeamScheme.army, groupRepo: teams);
      await goTo(tester, path);
      expect(find.byType(screen), findsOneWidget);
      var redrawn = 0;
      debugOnRebuildDirtyWidget = (element, _) {
        if (_inside(element, screen)) redrawn++;
      };
      addTearDown(() => debugOnRebuildDirtyWidget = null);

      teams.setGroup(
        sceneTeam.copyWith(
          lastMessageAt: DateTime.utc(2026, 11, 29, 12),
          lastMessagePreview: 'Coach: see you at 6',
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(redrawn, 0);

      // A change the screen shows still draws it: the team's name.
      teams.setGroup(sceneTeam.copyWith(name: 'Thunder 14U'));
      await tester.pump();
      await tester.pump();
      expect(redrawn, greaterThan(0));
    });
  }
}
