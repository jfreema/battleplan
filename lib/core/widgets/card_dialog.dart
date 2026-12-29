import 'dart:math' as math;

import 'package:battleplan/core/design/team_theme.dart';
import 'package:battleplan/core/widgets/system_bar.dart';
import 'package:material_ui/material_ui.dart';

/// [showDialog] with its content in the card context (SPEC §7.4): a dialog
/// is drawn on a card, so its text, outlines and candy texts take the
/// card's colors, not the page's.
Future<T?> showCardDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) => showDialog<T>(
  context: context,
  barrierDismissible: barrierDismissible,
  builder: (_) => GumdropSurface(child: Builder(builder: builder)),
);

/// [showModalBottomSheet] with its content in the card context, as
/// [showCardDialog]. It opens in the nearest navigator, a tab's own under
/// a team's header, or with [useRootNavigator] over the whole app, where
/// a tall one still stops below the header of the screen it opens from, so
/// the header and its back stay in view (#154, owner: "fix that please so
/// that the profile card/edit screen doesnt. block the top header that has
/// the back button on it"); a tap there closes it, as anywhere above it
/// does, and it still swipes down. What's in it stays above the phone's own
/// bar at the bottom ([AboveSystemBar], #239).
Future<T?> showCardSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool useSafeArea = false,
  bool? showDragHandle,
  bool useRootNavigator = false,
}) {
  final height = MediaQuery.sizeOf(context).height;
  final top = headerBottom(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: useSafeArea,
    showDragHandle: showDragHandle,
    useRootNavigator: useRootNavigator,
    // Below the header, but never under half the window (a phone on its
    // side).
    constraints: top <= 0
        ? null
        : (Theme.of(context).bottomSheetTheme.constraints ??
                  const BoxConstraints(maxWidth: 640))
              .copyWith(maxHeight: math.max(height - top, height / 2)),
    builder: (_) => GumdropSurface(
      child: AboveSystemBar(child: Builder(builder: builder)),
    ),
  );
}

/// How far down the window the header of the screen at [context] reaches
/// (#154): the bottom of the nearest app bar over it (a pushed screen's,
/// with its back), or the top of the navigator it's in (a team's tab,
/// under the team's header and any banner), whichever is lower; 0 with
/// neither, over the whole window.
double headerBottom(BuildContext context) {
  double topOf(BuildContext c) {
    final box = c.findRenderObject();
    return box is RenderBox && box.hasSize && box.attached
        ? box.localToGlobal(Offset.zero).dy
        : 0;
  }

  var bottom = 0.0;
  if (Navigator.maybeOf(context) case final nav?) bottom = topOf(nav.context);
  for (
    var s = context.findAncestorStateOfType<ScaffoldState>();
    s != null;
    s = s.context.findAncestorStateOfType<ScaffoldState>()
  ) {
    if (s.hasAppBar) {
      bottom = math.max(bottom, topOf(s.context) + (s.appBarMaxHeight ?? 0));
      break;
    }
  }
  return bottom;
}
