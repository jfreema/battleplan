import 'package:battleplan/core/design/fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Design tokens from SPEC §7.3. Screens use these, never raw numbers.
abstract final class AppTokens {
  /// Brand blue (SPEC §7.1, Q9): the brand mark, and a team with no color.
  static const Color brand = Color(0xFF2F5BEA);
}

/// 4-point spacing grid.
abstract final class Space {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;

  /// Side padding on phones and on wide screens.
  static double gutter(double width) => width >= Breakpoints.wide ? xl : lg;

  /// Open Field's page gutter: Teams, Profile, pushed screens and lists of
  /// rows on the page sit 20 px from the edge, level with their titles.
  static const double page = 20;
}

/// Chat messages' text (CHAT-1): the plain face's Regular on every platform
/// (Lato, #104), 18 px on a 24 px line (Fresh Coat, #209; 17 before, the
/// owner's request 2026-10-27), the same in others' bubbles and mine.
abstract final class ChatText {
  static const double size = 18;
  static const double height = 24 / 18;

  /// [base] as message text: the face, size, line height, and weight.
  /// [mine] for my own bubbles.
  static TextStyle of(TextStyle? base, {bool mine = false}) => face(base)
      .copyWith(
        fontSize: size,
        height: height,
        fontWeight: AppFonts.reading,
        letterSpacing: 0,
      );

  /// [base] in the message face only, for the name and time beside it.
  static TextStyle face(TextStyle? base) =>
      (base ?? const TextStyle()).copyWith(fontFamily: AppFonts.body);
}

/// The look's drawn lines (SPEC §7.4), one width everywhere: what edges a
/// panel, a push button, a tag, a balloon, the header and the tab bar.
///
/// Boot Camp Mix (#85) drew them 3 px, 2.5 on small pieces, over a 4 px
/// shadow. Fresh Coat (#209, the owner's pick 2026-12-21) is the same look
/// with thinner lines and a shorter shadow, so the words stand out from
/// what's around them. A focus ring is still 3 px, wider than any outline.
abstract final class InkLine {
  /// An outline's width, and a rule's between two parts of a panel.
  static const double width = 2;

  /// How far a panel's hard shadow falls, down and to the right.
  static const double drop = 3;
}

/// Corner radii (Gumdrop Pop design §3).
abstract final class Corners {
  static const double chip = 8;

  /// Text fields and selects.
  static const double input = 14;

  /// Small cards: attendee rows, stat tiles, picker tiles.
  static const double tile = 18;

  /// Cards and settings sections.
  static const double card = 20;

  /// Chat bubbles; the tail corner is [bubbleTail].
  static const double bubble = 22;
  static const double bubbleTail = 6;

  /// Large cards: the poll card, dialogs.
  static const double panel = 22;

  /// Sheets, the tab bar, the game card.
  static const double sheet = 26;
  static const double pill = 999;
}

abstract final class Breakpoints {
  /// At and above this width the tabs move to a left rail (SPEC §5.5, D9).
  static const double wide = 840;

  /// Under this a screen is a phone's to the Plays board: the field fills
  /// it, with everything else floating over the field (BOARD-2, #209).
  static const double phoneBoard = 600;

  /// Readable width for chat and other centered content.
  static const double contentMax = 840;
}

/// Quick, subtle motion: 150 to 250 ms with standard easing, and none at
/// all when the system asks to reduce motion (SPEC §7.3).
abstract final class Motion {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 200);
  static const Duration slow = Duration(milliseconds: 250);

  /// Material 3's standard easing.
  static const Curve curve = Easing.standard;

  /// Whether the system asks to reduce motion.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// [d], or zero when the system asks to reduce motion (SPEC §7.3).
  static Duration of(BuildContext context, Duration d) =>
      reduced(context) ? Duration.zero : d;
}

/// Type scale (Gumdrop Pop design §2; Team Shirt, #104): the headings are
/// the bubbly letters, which the theme's headline and title styles carry.
///
/// Fresh Coat (#209) made the small sizes bigger, for reading at arm's
/// length: words to read are 16 or more, and a label is never under 14.
abstract final class TypeScale {
  // The bubbly letters' sizes (Team Shirt, #104): Lilita One is wider than
  // the stencil was, so the big ones are about a tenth under it.

  /// The team's name on its tab screens.
  static const double teamName = 33;

  /// A screen's title.
  static const double headline = 29;

  /// A section heading.
  static const double section = 25;
  static const double title = 22;

  /// A small title: a document's name, a row that names something.
  static const double subtitle = 18;

  /// The smallest title: a section of a form or a sheet.
  static const double smallTitle = 17;
  static const double body = 17;

  /// Second to the body: a subtitle, a hint, a note.
  static const double secondary = 16;

  /// A push button's lettering, in the plain face's Black.
  static const double button = 16;

  /// The smallest label, in the plain face.
  static const double label = 14;
}
