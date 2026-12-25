import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/candy.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/gumdrop_style.dart';
import 'package:battleplan/core/design/team_theme.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/widgets/camo.dart';
import 'package:battleplan/core/widgets/camp_lettering.dart';
import 'package:battleplan/core/widgets/candy_box.dart';
import 'package:battleplan/core/widgets/candy_sprinkles.dart';
import 'package:battleplan/core/widgets/focus_ring_ink.dart';
import 'package:battleplan/features/schedule/presentation/schedule_format.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// The schedule's Gumdrop Pop pieces (design §3.15, §3.16): cards, the date
/// block, the going bar, answer discs, stat tiles, and the RSVP gumdrops.

/// A tappable Boot Camp Mix panel (#85, SPEC §7.3): the panel color, a 3 px
/// ink outline on a hard 3/3 shadow, corners of 15 (#98), and its [child]
/// in the card's colors ([GumdropSurface]). [edge], when given, is a 5 px stripe down its
/// left side (the event type's color). A [footer] sits under it on the
/// card, outside what a tap opens: buttons of its own, like the answers.
/// The keyboard focus rings the whole card (SPEC §7.6).
class TapCard extends StatefulWidget {
  const new({
    required this.child,
    this.onTap,
    this.footer,
    this.edge,
    this.radius,
    this.padding = const EdgeInsets.fromLTRB(15, 8, 12, 4),
    this.footerBand,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Widget? footer;
  final Color? edge;

  /// Its corners: the panels' (15, or Sugar Rush's 20) unless given.
  final double? radius;
  final EdgeInsetsGeometry padding;

  /// The footer as its own band (#85): this color under a 2 px ink rule,
  /// across the whole card, as the schedule's answer row is.
  final Color? footerBand;

  @override
  State<TapCard> createState() => _TapCardState();
}

class _TapCardState extends State<TapCard> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    final style = GumdropStyle.of(context);
    final rim = BorderSide(color: c.surfaceBorder, width: c.surfaceBorderWidth);
    final resolved = widget.padding.resolve(Directionality.of(context));
    final edge = widget.edge;
    final radius = BorderRadius.circular(widget.radius ?? style.panelRadius);
    Widget ink(EdgeInsets padding) => InkWell(
      onTap: widget.onTap,
      // The ring around the card shows the focus instead.
      focusColor: Colors.transparent,
      onFocusChange: (f) => setState(() => _focused = f),
      child: Padding(padding: padding, child: widget.child),
    );
    final band = widget.footerBand;
    final body = switch (widget.footer) {
      null => ink(resolved),
      final footer when band != null => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ink(resolved),
          DecoratedBox(
            decoration: BoxDecoration(
              color: band,
              border: Border(
                top: BorderSide(color: c.ink, width: InkLine.width),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 2, 9, 4),
              child: footer,
            ),
          ),
        ],
      ),
      final footer => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ink(resolved.copyWith(bottom: 2)),
          Padding(padding: resolved.copyWith(top: 0), child: footer),
        ],
      ),
    };
    return GumdropSurface(
      child: DecoratedBox(
        // The hard shadow, down and to the right (or Sugar Rush's lip).
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: style.panelShadows(shadow: c.pageShadow, ink: c.ink),
        ),
        // Outside the card, whose rim would cover a ring drawn on it.
        child: FocusRing(
          focused: _focused,
          radius: radius,
          child: Material(
            color: c.surface,
            shape: RoundedRectangleBorder(side: rim, borderRadius: radius),
            clipBehavior: Clip.antiAlias,
            child: edge == null
                ? body
                : Stack(
                    children: [
                      body,
                      PositionedDirectional(
                        start: 0,
                        top: 0,
                        bottom: 0,
                        width: 5,
                        child: ColoredBox(color: edge),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// A schedule panel's date pennant (Boot Camp Mix, #85, SPEC §7.4): the
/// event's color under a halftone, down the panel's left side and ending
/// in a point edged in ink, with the weekday in small ink stencil over the
/// day in big outlined bubbly letters (Team Shirt, #104). It reads as the
/// day.
///
/// Its lettering grows with the person's text size, and the pennant with
/// it (#132, [StickerScale]): it was one size whatever the text size.
class DatePennant extends StatelessWidget {
  const new({
    required this.day,
    required this.color,
    this.scale,
    this.semanticLabel,
    super.key,
  });

  final DateTime day;

  /// The event's color.
  final Color color;
  final String? semanticLabel;

  /// How far its lettering has grown with the text size
  /// ([StickerScale.of] when null). A card gives less where its words
  /// need the room.
  final double? scale;

  /// The pennant's width, to its point, at the usual text size.
  static const double width = 78;

  /// How much wider it is for each 1.0 its lettering grows: the widest
  /// date's own width ("30" at 34), so a bigger date keeps the room it
  /// had around it, and the point and the edge stay as they are.
  static const double grows = 40;

  /// Its width with its lettering at [scale].
  static double widthAt(double scale) => width + grows * (scale - 1);

  /// The room between its point and the panel's text.
  static const double gap = 7;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    final l10n = AppLocalizations.of(context);
    final grown = scale ?? StickerScale.of(context);
    final scaler = TextScaler.linear(grown);
    return Semantics(
      label: semanticLabel ?? dayLabel(l10n, day),
      excludeSemantics: true,
      child: CustomPaint(
        painter: _PennantPainter(
          color: color,
          ink: c.ink,
          stripes: c.roles.palette.touches.stripes,
        ),
        child: SizedBox(
          width: widthAt(grown),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(0, 4, 13, 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  DateFormat.E(l10n.localeName).format(day),
                  maxLines: 1,
                  textScaler: scaler,
                  style: TextStyle(
                    fontFamily: AppFonts.stencil,
                    fontWeight: FontWeight.w900,
                    fontSize: 17,
                    height: 18 / 17,
                    letterSpacing: 17 * 0.04,
                    color: c.inkOn(
                      GumdropAccent(face: color, lip: c.ink, text: color),
                    ),
                  ),
                ),
                OutlinedText(
                  '${day.day}',
                  // As far as the pennant has grown, not the whole text
                  // size.
                  textScaler: scaler,
                  shadow: 2.5,
                  maxLines: 1,
                  // The date in the bubbly letters; the weekday over it
                  // keeps the stencil (Team Shirt, #104).
                  style: const TextStyle(
                    fontSize: 34,
                    height: 38 / 34,
                    letterSpacing: 0,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The pennant: an ink shape with the color 4 px inside its point, the
/// halftone over the color, and a glossy candy face (#98): a soft white
/// oval, 7 by 24, near its left edge, clear of the weekday (#209: 10 by
/// 26 lay over the W of "WED").
class _PennantPainter extends CustomPainter {
  new({required this.color, required this.ink, this.stripes = false});

  final Color color;
  final Color ink;

  /// Sugar Rush's candy stripes over the color (#98).
  final bool stripes;

  Path _shape(Size size, double right) {
    const point = 15.0;
    return Path()
      ..moveTo(0, 0)
      ..lineTo(right - point, 0)
      ..lineTo(right, size.height / 2)
      ..lineTo(right - point, size.height)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(_shape(size, size.width), Paint()..color = ink);
    final face = _shape(size, size.width - 4);
    canvas
      ..drawPath(face, Paint()..color = color)
      ..save()
      ..clipPath(face);
    DotGridPainter(
      color: const Color(0x2B1B1D13),
      radius: 1.5,
    ).paint(canvas, size);
    if (stripes) CandyStripesPainter.paintStripes(canvas, size);
    canvas
      ..drawOval(
        Rect.fromCenter(center: const Offset(8.5, 25), width: 7, height: 24),
        Paint()..color = const Color(0x8CFFFFFF),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_PennantPainter old) =>
      old.color != color || old.ink != ink || old.stripes != stripes;
}

/// My answer stamped on a schedule panel (#85): "GOING!" with a check on
/// green, "MAYBE" on orange, or "CAN'T GO" on salmon, in ink stencil in a
/// 2 px ink outline. A candy drop (#98): corners of 10, on a lip of its
/// own darker shade 5 px deep, with a shine at its top left.
///
/// Only a card with no answer buttons has it (Fresh Coat, #209): one whose
/// answers have closed, where nothing else says mine. Under the buttons the
/// picked one says it, larger, and the stamp said it twice.
///
/// Its lettering and check grow with the person's text size, and the
/// stamp around them (#132, [StickerScale]).
class AnswerStamp extends StatelessWidget {
  const new({
    required this.status,
    this.twinkle = false,
    this.scale,
    super.key,
  });

  final RsvpStatus status;

  /// A twinkle on a Going! stamp's top right corner (#98): the first
  /// card's, so a list has one.
  final bool twinkle;

  /// How far its lettering has grown with the text size
  /// ([StickerScale.of] when null). A card gives less where its words
  /// need the room.
  final double? scale;

  /// The room a panel's words leave it at the usual text size: the widest
  /// stamp ("GOING!" with its check), its 9 px from the panel's edge, and
  /// a gap.
  static const double room = 96;

  /// How much more room it takes for each 1.0 its lettering grows:
  /// "GOING!" and its check at 15, which are what grow.
  static const double grows = 57;

  /// The room it takes with its lettering at [scale].
  static double roomAt(double scale) => room + grows * (scale - 1);

  /// How far down a panel it reaches with its lettering at [scale], set
  /// 8 px from the panel's top: its line of lettering and what's around
  /// it, and its lip, with 3 px to spare: 43 px at the usual size.
  static double reachAt(double scale) => 25 + 18.4 * scale;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    final l10n = AppLocalizations.of(context);
    final accent = statusAccent(context, status);
    final grown = scale ?? StickerScale.of(context);
    final label = switch (status) {
      RsvpStatus.going => '${statusLabel(l10n, status)}!',
      _ => statusLabel(l10n, status),
    };
    final stamp = CandyBox(
      color: accent.face,
      lip: accent.lip,
      radius: 10,
      depth: 5,
      shine: const Rect.fromLTWH(6, 3, 11, 3.5),
      padding: const EdgeInsets.fromLTRB(6, 5, 8, 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (status == RsvpStatus.going) ...[
            Icon(
              AppIcons.going,
              // Sized with the letters.
              size: 15 * grown,
              weight: 700,
              color: c.inkOn(accent),
            ),
            const SizedBox(width: 3),
          ],
          Text(
            label,
            maxLines: 1,
            textScaler: TextScaler.linear(grown),
            style: TextStyle(
              fontFamily: AppFonts.stencil,
              fontWeight: FontWeight.w900,
              fontSize: 15,
              height: 1,
              letterSpacing: 15 * 0.05,
              color: c.inkOn(accent),
            ),
          ),
        ],
      ),
    );
    return twinkle && status == RsvpStatus.going
        ? Twinkled(
            spots: const [TwinkleSpot(size: 17, right: -8, top: -7)],
            child: stamp,
          )
        : stamp;
  }
}

/// A quiet row that goes somewhere else (#22): an [icon], its [label] and a
/// chevron, all muted, at least 48 px tall. "Sync to my calendar" at the top
/// of Upcoming, and "Import a schedule" at its end and in New event (#221),
/// where it scrolls with the rest instead of floating over it. One that
/// does something right there, as "Same as your last home game" does
/// (#224), has no chevron ([goes]), and can say what in a [detail] line.
class QuietRow extends StatelessWidget {
  const new({
    required this.icon,
    required this.label,
    required this.onTap,
    this.inset = Space.md,
    this.detail,
    this.goes = true,
    super.key,
  });

  final IconData icon;
  final String label;

  /// A smaller line under [label].
  final String? detail;

  /// Whether it goes somewhere else, which the chevron says.
  final bool goes;

  /// Null while it can't be used.
  final VoidCallback? onTap;

  /// How far the icon and the chevron are from the row's ends: none in a
  /// form, whose other rows start at its edge.
  final double inset;

  @override
  Widget build(BuildContext context) {
    final muted = GumdropColors.of(context).textMutedOnPage;
    return FocusRingInk(
      onTap: onTap,
      radius: BorderRadius.circular(12),
      child: Semantics(
        button: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: inset),
            child: Row(
              children: [
                Icon(icon, size: 20, color: muted),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: GumdropStyle.of(context).label(
                          TextStyle(
                            fontSize: 17,
                            fontWeight: AppFonts.bold,
                            color: muted,
                          ),
                        ),
                      ),
                      if (detail case final detail?)
                        Text(
                          detail,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: muted),
                        ),
                    ],
                  ),
                ),
                if (goes)
                  Icon(
                    AppIcons.chevronRight,
                    size: 18,
                    weight: 700,
                    color: muted,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A month's label in the schedule (#85): its name in mustard bubbly
/// letters (Team Shirt, #104), as it's written, on an ink block with
/// corners of 9 (#98), a mustard star before it.
class MonthLabel extends StatelessWidget {
  const new({required this.month, super.key});

  final DateTime month;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    final l10n = AppLocalizations.of(context);
    // The month in the trim's solid color, see-through or not (#135).
    final mustard = c.roles.solidPalette.mustard;
    return Semantics(
      header: true,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Container(
          decoration: BoxDecoration(
            color: c.ink,
            borderRadius: BorderRadius.circular(9),
          ),
          padding: const EdgeInsets.fromLTRB(11, 3, 13, 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CustomPaint(
                painter: _StarPainter(mustard),
                size: const Size(15, 15),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  DateFormat.MMMM(l10n.localeName).format(month),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  // The month in the bubbly letters (Team Shirt, #104).
                  style: TextStyle(
                    fontFamily: AppFonts.bubbly,
                    fontFamilyFallback: AppFonts.bubblyFallback,
                    fontWeight: AppFonts.displayWeight,
                    fontSize: 20,
                    height: 26 / 20,
                    letterSpacing: 20 * 0.03,
                    color: mustard,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A five-pointed star in [color].
class _StarPainter extends CustomPainter {
  new(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // The design's star, as fractions of its box.
    const points = [
      (0.50, 0.0),
      (0.61, 0.35),
      (0.98, 0.35),
      (0.68, 0.57),
      (0.79, 0.91),
      (0.50, 0.70),
      (0.21, 0.91),
      (0.32, 0.57),
      (0.02, 0.35),
      (0.39, 0.35),
    ];
    final path = Path();
    for (final (i, (x, y)) in points.indexed) {
      final p = Offset(x * size.width, y * size.height);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path..close(), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_StarPainter old) => old.color != color;
}

/// The RSVP choice: Going, Maybe, and Can't go in equal parts, built on
/// [SegmentedButton] so it keeps its selection semantics and keyboard
/// behavior: candy push buttons (#85, #98), 56 tall on an 8 px lip on the
/// event's page, and on the schedule and chat cards ([compact], SPEC §7.3)
/// 40 tall in a 52 px tap height, the picked one in its answer's color sunk
/// onto its lip. On the cards an answer nobody picked is a flat outlined
/// pill (#133), so a list of events shows one candy per person, not a shine
/// on every button.
///
/// Locked ([onChanged] null: past the deadline, once the event starts, an
/// archived team, a super admin viewing), it's one flat tag with the answer
/// in the row's place instead, so nothing that can't be pressed looks
/// pressable (#53).
class RsvpChoice extends StatelessWidget {
  const new({
    required this.statuses,
    required this.current,
    required this.onChanged,
    this.compact = false,
    this.onCleared,
    super.key,
  });

  final List<RsvpStatus> statuses;
  final RsvpStatus? current;

  /// Null when it can't be changed (past the deadline, say).
  final ValueChanged<RsvpStatus>? onChanged;
  final bool compact;

  /// A tap on the chosen answer clears it (RsvpButtons gives this
  /// wherever an answer can be changed, #44); without it the answer stays.
  final VoidCallback? onCleared;

  static const double _gap = 10;

  /// The room between a card's three.
  static const double cardGap = 8;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final height = compact ? 52.0 : 64.0;
    final gap = compact ? cardGap : _gap;
    final enabled = onChanged != null;
    if (!enabled) {
      return _LockedAnswer(status: current, height: height, compact: compact);
    }
    final n = statuses.length;
    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<RsvpStatus>(
        emptySelectionAllowed: true,
        showSelectedIcon: false,
        segments: [
          for (final (i, s) in statuses.indexed)
            ButtonSegment(
              value: s,
              // The segments are equal, so each gives up the same share of
              // the gaps: none at the outer edges, [_gap] between.
              label: Padding(
                padding: EdgeInsetsDirectional.only(
                  start: gap * i / n,
                  end: gap * (n - 1 - i) / n,
                ),
                child: _RsvpPush(
                  status: s,
                  label: statusLabel(l10n, s),
                  selected: s == current,
                  enabled: enabled,
                  page: !compact,
                  height: height,
                ),
              ),
            ),
        ],
        selected: {?current},
        style: ButtonStyle(
          backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
          // The gumdrops and pills draw every state, the keyboard focus as
          // a ring around themselves (ButtonFocusRing).
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          side: const WidgetStatePropertyAll(BorderSide.none),
          shape: const WidgetStatePropertyAll(RoundedRectangleBorder()),
          padding: const WidgetStatePropertyAll(EdgeInsets.zero),
          minimumSize: WidgetStatePropertyAll(Size(48, height)),
          elevation: const WidgetStatePropertyAll(0),
          splashFactory: NoSplash.splashFactory,
          // Already 48 or taller; padding would clip the gumdrops' tops.
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onSelectionChanged: enabled
            ? (s) {
                // Tapping the chosen answer again keeps it, or clears it.
                if (s.isEmpty) {
                  onCleared?.call();
                  return;
                }
                onChanged!(s.first);
              }
            : null,
      ),
    );
  }
}

/// A locked answer (SCHED-5, #53): one flat pill at the start of the row,
/// in the row's height ([height]), so nothing moves when the deadline
/// passes. An answer is its icon and word on its candy (mint, lemon, or the
/// warning red for Not going) in ink or white, with no lip, raise, or
/// outline; no answer is "No reply" in muted text, outlined like an
/// InfoTag. Screen readers hear "Going. RSVPs are closed."
class _LockedAnswer extends StatelessWidget {
  const new({
    required this.status,
    required this.height,
    required this.compact,
  });

  final RsvpStatus? status;
  final double height;

  /// On a card (the schedule's): its card colors and smaller type.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final answer = status;
    final label = answer == null ? l10n.rsvpNoReply : statusLabel(l10n, answer);
    final Widget tag;
    if (answer == null) {
      final muted = c.onCard ? c.textMuted : c.textMutedOnPage;
      tag = Container(
        constraints: BoxConstraints(minHeight: compact ? 38 : 42),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: ShapeDecoration(
          shape: StadiumBorder(
            side: BorderSide(color: c.outline, width: InkLine.width),
          ),
        ),
        child: Center(
          widthFactor: 1,
          child: Text(
            label,
            maxLines: 1,
            // Lettered as the answer buttons it stands in for (#104).
            style: GumdropStyle.of(context).label(
              TextStyle(fontSize: compact ? 16 : 18, height: 1.2, color: muted),
            ),
          ),
        ),
      );
    } else {
      final accent = statusAccent(context, answer);
      // Ink on its candy; white on the warning red.
      final ink = c.inkOn(accent);
      final (glyph, size) = switch (answer) {
        RsvpStatus.going => (AppIcons.going, compact ? 16.0 : 18.0),
        RsvpStatus.maybe => (AppIcons.maybe, compact ? 18.0 : 20.0),
        RsvpStatus.notGoing => (AppIcons.notGoing, compact ? 14.0 : 16.0),
      };
      tag = Container(
        constraints: BoxConstraints(minHeight: compact ? 38 : 42),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: accent.face,
          borderRadius: BorderRadius.circular(21),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(glyph, size: size, weight: 700, color: ink),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GumdropStyle.of(context).label(
                  TextStyle(
                    fontSize: compact ? 16 : 18,
                    height: 1.2,
                    color: ink,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Semantics(
      container: true,
      label: '$label. ${l10n.eventRsvpClosed}',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Align(alignment: AlignmentDirectional.centerStart, child: tag),
      ),
    );
  }
}

/// One RSVP push button (Boot Camp Mix, #85, SPEC §7.3), a candy gumdrop
/// (#98): a licorice one, the panel color on a lip of its darker shade,
/// in an ink outline; picked, its answer's color (green, orange, or Can't
/// go's salmon) on its own lip with the answer's icon, sunk onto its lip.
/// The label is in the plain face's Black (#104), ink on a picked one. On
/// the event's page ([page]) 56 tall, corners of 18, on an 8 px lip,
/// sinking 4; on the cards a pill 40 tall on a 6 px lip, sinking 3, in a 52
/// px tap height (#209). Picked, the lip under it is 4 deep.
///
/// On the cards, an unpicked one is flat (#133, owner's go 2026-11-30: "do
/// #133"): a pill in the page's outline color, no fill, lip, raise, or
/// shine, its label in the panel's lettering, level with a picked one's
/// face. Every card has three per person, so the shine on each was the
/// list's loudest thing; now only the answer picked is a candy.
class _RsvpPush extends StatelessWidget {
  const new({
    required this.status,
    required this.label,
    required this.selected,
    required this.enabled,
    required this.page,
    required this.height,
  });

  final RsvpStatus status;
  final String label;
  final bool selected;
  final bool enabled;

  /// The event page's bigger buttons.
  final bool page;

  /// The tap height it's centered in.
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    final accent = statusAccent(context, status);
    final face = page ? 56.0 : 40.0;
    final depth = page ? 8.0 : 6.0;
    final sink = page ? 4.0 : 3.0;
    // The cards' are pills, as the ones not picked are (Fresh Coat, #209);
    // the page's too on Sugar Rush (#98).
    final corners = !page || GumdropStyle.of(context).pills ? face / 2 : 18.0;
    final radius = BorderRadius.circular(corners);
    final fill = selected ? accent.face : c.surface;
    // On the panel color, so in the panel's lettering, on a card or on the
    // event's page (Candy Pop's navy on white, #86).
    final panel = c.card;
    final text = selected
        ? c.inkOn(accent)
        : enabled
        ? panel.textPrimary
        : panel.textMuted;
    final glyph = switch (status) {
      RsvpStatus.going => AppIcons.going,
      RsvpStatus.maybe => AppIcons.maybe,
      RsvpStatus.notGoing => AppIcons.notGoing,
    };
    final labelStyle = GumdropStyle.of(context)
        .label(TextStyle(fontSize: page ? 19 : 16, height: 1, color: text));
    if (!page && !selected) {
      return SizedBox(
        width: double.infinity,
        height: height,
        child: Padding(
          // Level with a picked one's face, sunk 3 onto its lip.
          padding: EdgeInsets.only(top: 3 + sink, bottom: 9 - sink),
          child: Align(
            child: ButtonFocusRing(
              radius: BorderRadius.circular(face / 2),
              child: Container(
                height: face,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: ShapeDecoration(
                  shape: StadiumBorder(
                    side: BorderSide(color: c.outline, width: InkLine.width),
                  ),
                ),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label, maxLines: 1, style: labelStyle),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    final button = ButtonFocusRing(
      radius: radius,
      child: CandyBox(
        color: fill,
        lip: selected ? accent.lip : c.raisedLip,
        radius: corners,
        depth: selected ? 4 : depth,
        shine: page
            ? const Rect.fromLTWH(12, 5, 20, 5)
            : const Rect.fromLTWH(9, 3, 12, 3.5),
        shineColor: Candy.streakOn(fill),
        height: face,
        padding: EdgeInsets.symmetric(horizontal: page ? 6 : 4),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected) ...[
                  Icon(glyph, size: page ? 21 : 17, weight: 700, color: text),
                  const SizedBox(width: 3),
                ],
                Text(
                  label,
                  maxLines: 1,
                  // The plain face's Black (Team Shirt, #104), as the
                  // answer is written: "Going", "Can't go".
                  style: labelStyle,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return SizedBox(
      width: double.infinity,
      height: height,
      child: Padding(
        // Room for the lip under every button.
        padding: page
            ? EdgeInsets.only(bottom: depth)
            : const EdgeInsets.only(top: 3, bottom: 9),
        child: Align(
          child: Transform.translate(
            // Picked, sunk onto its lip.
            offset: selected ? Offset(0, sink) : Offset.zero,
            child: button,
          ),
        ),
      ),
    );
  }
}
