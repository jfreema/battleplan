import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/candy.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/widgets/avatar.dart';
import 'package:battleplan/core/widgets/candy_box.dart';
import 'package:material_ui/material_ui.dart';

/// A person's dog tag (#85, SPEC §7.4): their initials in ink stencil on
/// their color (or their photo), on a rounded tag in a 2 px ink outline,
/// with a hole punched at its top. A candy drop (#98): on a 5 px lip of its
/// own darker shade, with a white shine down its left side.
///
/// It's 38 × 46 and hangs straight (Fresh Coat, #209): beside their
/// messages in the chat, where it lay on its side 42 × 30 and was turned a
/// little before, and from the ball chain on the event's players list.
class DogTag extends StatelessWidget {
  const new({
    required this.name,
    this.colorKey,
    this.color,
    this.imageUrl,
    this.fill,
    super.key,
  });

  /// Its size, without its lip.
  static const double width = 38;
  static const double height = 46;

  final String name;

  /// Keeps a person's color the same everywhere (their uid, usually).
  final String? colorKey;

  /// The icon color they picked; null for the hashed one.
  final AvatarColor? color;
  final String? imageUrl;

  /// A fill other than their color: the unanswered tag's.
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    final ink = c.ink;
    final url = imageUrl;
    final background = fill ?? Avatar.fillOf(c, color, colorKey ?? name);
    final initials = Text(
      Avatar.initialsOf(name),
      maxLines: 1,
      // The tag doesn't grow with the text size, so its initials don't
      // either, or big text would clip them.
      textScaler: TextScaler.noScaling,
      style: TextStyle(
        fontFamily: AppFonts.stencil,
        fontWeight: FontWeight.w900,
        fontSize: 19,
        height: 1,
        letterSpacing: 0.6,
        color: ink,
      ),
    );
    return Semantics(
      label: name,
      image: true,
      excludeSemantics: true,
      child: CandyBox(
        color: background,
        radius: 12,
        depth: 5,
        // Down its left side, clear of the first letter.
        shine: const Rect.fromLTWH(3, 8, 4, 17),
        shineColor: Candy.tagFaceShine,
        width: width,
        height: height,
        clipChild: true,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (url != null)
              Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            if (url == null)
              Padding(
                // Clear of the hole.
                padding: const EdgeInsets.only(top: 8),
                child: Center(child: initials),
              ),
            // The punched hole.
            Align(
              alignment: const Alignment(0, -0.78),
              child: Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: ink, shape: BoxShape.circle),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
