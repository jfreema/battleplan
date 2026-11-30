import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/widgets/focus_ring_ink.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Google's "Get it on Google Play" badge, which opens the listing with
/// [onPressed], over Google's credit line (INV-7, ROADMAP task 509): for
/// the web app's join page in an Android browser, or on a computer under
/// Apple's badge. The Android app never shows it.
///
/// Google's badge guidelines ask for its artwork unchanged (Google's
/// `en_badge_web_generic.png`, trimmed of its transparent margin to the
/// badge, as `website/images/google-play-badge.png` is), no smaller than
/// another store's badge beside it, with a quarter of its height clear
/// around it, linking only to the app's listing, and for the credit line.
class GooglePlayBadge extends StatelessWidget {
  const new({required this.onPressed, super.key});

  /// The badge, 564 × 168 pixels.
  static const asset = 'assets/store/google-play-badge.png';

  /// Its height on screen, the App Store badge's.
  static const height = 44.0;

  /// Its width at [height], from the artwork's own shape, so the link has
  /// its full size before the image loads.
  static const double width = height * 564 / 168;

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          link: true,
          label: l10n.googlePlayBadgeLabel,
          excludeSemantics: true,
          child: FocusRingInk(
            onTap: onPressed,
            radius: BorderRadius.circular(12),
            // Room for the focus ring, off the artwork.
            child: Padding(
              padding: const EdgeInsets.all(Space.xs),
              child: Image.asset(
                asset,
                width: width,
                height: height,
                excludeFromSemantics: true,
              ),
            ),
          ),
        ),
        // With the padding above, a quarter of the badge's height clear.
        const SizedBox(height: Space.sm),
        Text(
          l10n.googleCredit,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
