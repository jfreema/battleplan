import 'package:material_ui/material_ui.dart';

/// Keeps a bottom sheet's content above what the phone draws over the app
/// at the bottom of the screen: Android's three buttons or its gesture bar,
/// or the iPhone's home bar (#239, owner: "the bottom of the fee card gets
/// blocked ou tby the android UI on this samsung phone", then "fix it so it
/// doesnt have that problem on any modern phones"). The sheet's own color
/// still goes down behind them.
///
/// Sheets need it because [showModalBottomSheet]'s `useSafeArea` leaves the
/// bottom out, and of what goes in a sheet only a list with no padding of
/// its own makes room by itself. A [SafeArea] or a list inside this one
/// finds the room already made, so it's never made twice; and with the
/// keyboard up, which covers the bar, there's none to make.
class AboveSystemBar extends StatelessWidget {
  const new({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      SafeArea(top: false, left: false, right: false, child: child);
}

/// The same for a page (#239), whose list goes on scrolling behind the bar
/// and only ends above it.
extension SystemBarRoom on EdgeInsets {
  /// This padding, for a page's scrolling list, with room under its last
  /// row for the phone's own bar: a list given a padding doesn't add it.
  /// None is added where something else is at the bottom, as the tab bar is
  /// under a tab's page. On a page with a [Scaffold.bottomNavigationBar],
  /// [context] has to be one inside the [Scaffold]'s body.
  EdgeInsets aboveSystemBar(BuildContext context) =>
      copyWith(bottom: bottom + MediaQuery.paddingOf(context).bottom);
}
