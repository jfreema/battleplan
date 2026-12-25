import 'package:battleplan/core/design/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A page's main button at the foot of the screen, under a hairline, where
/// a thumb is and however long the page: Save and add another on New event
/// (#224), Ask to link on "Who are you here for?" (#227). It's the
/// Scaffold's `bottomNavigationBar`, so a snackbar sits above it.
class BottomActionBar extends StatelessWidget {
  const new({required this.child, this.maxWidth = double.infinity, super.key});

  /// The button. It's as wide as the bar's column.
  final Widget child;

  /// How wide the button may be: the page's own column, less its margins.
  final double maxWidth;

  /// Whether the bar leaves room for the page above it, over the keyboard
  /// when that's open. A short screen (a phone on its side) with large text
  /// doesn't have it: there the button goes at the page's end instead.
  static bool fits(BuildContext context) {
    final height =
        MediaQuery.sizeOf(context).height -
        MediaQuery.viewInsetsOf(context).bottom;
    return height >=
        MediaQuery.textScalerOf(context).scale(300).clamp(300, 480);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.lg,
            vertical: Space.sm,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: SizedBox(width: double.infinity, child: child),
          ),
        ),
      ],
    ),
  );
}
