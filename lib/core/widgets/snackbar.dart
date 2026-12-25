import 'package:material_ui/material_ui.dart';

/// The one way to show a short message. [brief] takes it away in half the
/// time, for a few words over something the person is about to use.
void showAppSnackBar(
  BuildContext context,
  String message, {
  bool brief = false,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        duration: Duration(seconds: brief ? 2 : 4),
      ),
    );
}
