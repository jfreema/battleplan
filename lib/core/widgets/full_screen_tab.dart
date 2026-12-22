import 'package:material_ui/material_ui.dart';

/// Tells a tab's page that it has the whole phone (Fresh Coat, #209): the
/// team's header and tab bar step aside for the Plays board, which runs to
/// every edge with its controls floating over it. The team's shell puts it
/// around its tabs; the board draws its own way [onBack], since the
/// header's arrow is gone.
class FullScreenTab extends InheritedWidget {
  const new({
    required this.fullScreen,
    required super.child,
    this.onBack,
    super.key,
  });

  /// Whether the header and the tab bar are out of the way.
  final bool fullScreen;

  /// Back to the tab I came from, for a page that's the tab itself; null
  /// for a page on top of another, which goes back to that.
  final VoidCallback? onBack;

  /// The way back from the tab under [context] while it has the whole
  /// phone, or null.
  static VoidCallback? backOf(BuildContext context) {
    final tab = context.dependOnInheritedWidgetOfExactType<FullScreenTab>();
    return tab != null && tab.fullScreen ? tab.onBack : null;
  }

  @override
  bool updateShouldNotify(FullScreenTab old) =>
      fullScreen != old.fullScreen || (onBack == null) != (old.onBack == null);
}
