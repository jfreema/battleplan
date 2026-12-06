import 'package:material_ui/material_ui.dart';

/// Lets a page stand where the tab bar under it is (#170): the chat's
/// emoji panel takes the keyboard's place on a phone, and a keyboard
/// covers the tabs. The shell with the tab bar builds itself in this and
/// leaves the bar out while it's [TabBarCoverState.covered].
class TabBarCover extends StatefulWidget {
  const new({required this.builder, super.key});

  /// Builds the shell: without its tab bar when it's covered.
  final Widget Function(BuildContext context, {required bool covered}) builder;

  /// The cover of the tab bar under [context], or null where no shell
  /// with one is. The caller is built again when the bar goes or comes
  /// back.
  static TabBarCoverState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Covered>()?.state;

  @override
  State<TabBarCover> createState() => TabBarCoverState();
}

class TabBarCoverState extends State<TabBarCover> {
  bool _covered = false;

  /// The page has taken the tab bar's place.
  bool get covered => _covered;

  /// Takes the tab bar's place, or gives it back. Nothing once the shell
  /// is gone.
  set covered(bool value) {
    if (!mounted || value == _covered) return;
    setState(() => _covered = value);
  }

  @override
  Widget build(BuildContext context) => _Covered(
    state: this,
    covered: _covered,
    child: Builder(
      builder: (context) => widget.builder(context, covered: _covered),
    ),
  );
}

class _Covered extends InheritedWidget {
  const new({required this.state, required this.covered, required super.child});

  final TabBarCoverState state;
  final bool covered;

  @override
  bool updateShouldNotify(_Covered old) => covered != old.covered;
}
