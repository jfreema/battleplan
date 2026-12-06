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
/// ask, and when Google has none or can't be asked just now.
PlaceAddress? googleAddressOf(WidgetRef ref, EventLocation? location) {
  final placeId = placeIdToLookUp(location);
  return placeId == null
      ? null
      : ref.watch(placeAddressProvider(placeId)).value;
}

/// A pinned place's address on a card (#165), on a line of its own with
/// "Google Maps" after it: Google's, asked for now and never saved, so
/// it's kept apart from the coach's own words (the place's name and the
/// location note above it), as Google's rules ask. Nothing at all when
/// the event has an address of its own, or Google's isn't there to show.
class GoogleAddressLine extends ConsumerWidget {
  const new({required this.location, required this.style, super.key});

  final EventLocation? location;

  /// The card's muted type, which the address is drawn in.
  final TextStyle style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final address = googleAddressOf(ref, location);
    if (address == null) return const SizedBox.shrink();
    // The credit follows the address as a word of its line would, and
    // goes to the next line whole when there's no room: it's never cut.
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '${address.brief}  '),
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: GoogleMapsCredit(
              onDark: GoogleMapsCredit.darkUnder(style.color),
              size: 12,
            ),
          ),
        ],
      ),
      style: style,
    );
  }
}
