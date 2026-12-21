import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/features/admin/application/providers.dart'
    show switchedOffProvider;
import 'package:battleplan/features/schedule/application/providers.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/places.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// "Google Maps", beside what Google's place search gave, as its
/// attribution rules ask (#145, #165): those two words, never translated
/// or wrapped, in plain Roboto at 12 to 16 points, white or near black
/// (#1F1F1F), whichever reads on what it's drawn on.
class GoogleMapsCredit extends StatelessWidget {
  const new({required this.onDark, this.size = 13, super.key});

  /// Whether it's drawn on a dark color.
  final bool onDark;
  final double size;

  /// Google's name for what it gives.
  static const words = 'Google Maps';

  /// The credit's type, for a line of its own or a span in one.
  static TextStyle style({required bool onDark, double size = 13}) => TextStyle(
    fontFamily: 'Roboto',
    fontFamilyFallback: const ['sans-serif'],
    fontStyle: FontStyle.normal,
    fontWeight: FontWeight.w400,
    fontSize: size,
    letterSpacing: 0,
    decoration: TextDecoration.none,
    color: onDark ? Colors.white : const Color(0xFF1F1F1F),
  );

  /// The credit as a span of a line of text, for where it follows other
  /// words (#188). A span is scaled with the person's text size once, as
  /// the line is; a [GoogleMapsCredit] in a [WidgetSpan] was scaled twice
  /// (by the line, and again by its own [Text]), which drew 12 as about
  /// 22 at the larger text sizes, over Google's 16. The space between the
  /// words doesn't break, so the line never splits them.
  static TextSpan span({required bool onDark, double size = 13}) => TextSpan(
    text: 'Google\u00A0Maps',
    style: style(onDark: onDark, size: size),
  );

  /// Whether [text], the color of the words around it, is light, which
  /// says the credit is on a dark color.
  static bool darkUnder(Color? text) =>
      text != null &&
      ThemeData.estimateBrightnessForColor(text) == Brightness.light;

  @override
  Widget build(BuildContext context) => Text(
    words,
    maxLines: 1,
    softWrap: false,
    style: style(onDark: onDark, size: size),
  );
}

/// The address Google has for [location]'s pin, when the coach typed none
/// of their own (#165): null while it's asked for, when there's nothing to
/// ask, and when Google has none or can't be asked just now. For the
/// event's page: no card shows an address, the schedule's since #188 and
/// the chat's since #196, so a list of cards asks Google nothing.
///
/// Nothing is asked while a super admin has Google Maps turned off (#206);
/// the server would answer none then anyway.
PlaceAddress? googleAddressOf(WidgetRef ref, EventLocation? location) {
  final placeId = placeIdToLookUp(location);
  return placeId == null || ref.watch(switchedOffProvider(KillSwitch.maps))
      ? null
      : ref.watch(placeAddressProvider(placeId)).value;
}
