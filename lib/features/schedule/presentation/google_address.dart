import 'dart:math' as math;

import 'package:battleplan/features/schedule/application/providers.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/places.dart';
import 'package:flutter/rendering.dart';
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
/// ask, and when Google has none or can't be asked just now.
PlaceAddress? googleAddressOf(WidgetRef ref, EventLocation? location) {
  final placeId = placeIdToLookUp(location);
  return placeId == null
      ? null
      : ref.watch(placeAddressProvider(placeId)).value;
}

/// A pinned place's address on a card (#165), on a line of its own with
/// "Google Maps" at its right: Google's, asked for now and never saved,
/// so it's kept apart from the coach's own words (the place's name and the
/// location note above it), as Google's rules ask. The credit shares the
/// address's last line rather than taking a line of its own (#188; the
/// owner, 2026-12-11: "Remove the “Google maps” line from events cards on
/// the events list. It takes up valuable space."): Google lets it sit to
/// the right of what it credits, in the same card, but not be left off.
/// Nothing at all when the event has an address of its own, or Google's
/// isn't there to show.
class GoogleAddressLine extends ConsumerWidget {
  const new({required this.location, required this.style, super.key});

  final EventLocation? location;

  /// The card's muted type, which the address is drawn in.
  final TextStyle style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final address = googleAddressOf(ref, location);
    if (address == null) return const SizedBox.shrink();
    // The address wraps in what the credit leaves of the line, and the
    // credit sits at the foot of it, whole, at Google's smallest size.
    return CreditBeside(
      address: Text(address.brief, style: style),
      credit: GoogleMapsCredit(
        onDark: GoogleMapsCredit.darkUnder(style.color),
        size: 12,
      ),
    );
  }
}

/// An address with Google's credit at the end of its last line (#188): the
/// address wraps in what the credit leaves of the width, and the two
/// share a foot. When the credit would take more than half the width
/// (very large text on a narrow card), it goes under the address, at the
/// end, instead: Google's name is never shrunk, wrapped or cut, and never
/// pushes the line past the card. It answers intrinsic sizes, which a
/// LayoutBuilder can't, since the schedule's cards are sized by them.
class CreditBeside extends MultiChildRenderObjectWidget {
  new({required Widget address, required Widget credit, super.key})
    : super(children: [address, credit]);

  /// Between the address and the credit.
  static const double gap = 8;

  @override
  RenderCreditBeside createRenderObject(BuildContext context) =>
      RenderCreditBeside(textDirection: Directionality.of(context));

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCreditBeside renderObject,
  ) => renderObject.textDirection = Directionality.of(context);
}

/// Where [CreditBeside]'s two children are.
class _CreditSlot extends ContainerBoxParentData<RenderBox>;

/// [CreditBeside]'s layout: its first child the address, its second the
/// credit.
class RenderCreditBeside extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _CreditSlot>,
        RenderBoxContainerDefaultsMixin<RenderBox, _CreditSlot> {
  new({required this._textDirection});

  /// Which end is the start, where the address goes.
  TextDirection get textDirection => _textDirection;
  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  RenderBox get _address => firstChild!;
  RenderBox get _credit => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _CreditSlot) child.parentData = _CreditSlot();
  }

  /// Whether a credit [creditWidth] wide goes beside the address in
  /// [width]: when it takes at most half of it.
  static bool besideIn(double width, double creditWidth) =>
      creditWidth + CreditBeside.gap <= width / 2;

  /// How wide the address is given in [width]: what the credit leaves of
  /// it beside it, or all of it over the credit.
  static double addressWidthIn(double width, double creditWidth) =>
      besideIn(width, creditWidth)
      ? width - creditWidth - CreditBeside.gap
      : width;

  /// The credit's width, whole on one line.
  double get _creditWidth => _credit.getMaxIntrinsicWidth(double.infinity);

  @override
  double computeMinIntrinsicWidth(double height) =>
      math.max(_address.getMinIntrinsicWidth(height), _creditWidth);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _address.getMaxIntrinsicWidth(height) + CreditBeside.gap + _creditWidth;

  @override
  double computeMinIntrinsicHeight(double width) =>
      _heightIn(width, (box, w) => box.getMinIntrinsicHeight(w));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _heightIn(width, (box, w) => box.getMaxIntrinsicHeight(w));

  double _heightIn(double width, double Function(RenderBox, double) height) {
    final creditWidth = _creditWidth;
    final credit = height(_credit, creditWidth);
    final address = height(_address, addressWidthIn(width, creditWidth));
    return besideIn(width, creditWidth)
        ? math.max(address, credit)
        : address + credit;
  }

  /// Lays both out in [constraints] (or measures them, when [dry]) and
  /// says where each goes and how big the whole is.
  ({Size size, Offset address, Offset credit, BoxConstraints addressBox})
  _arrange(BoxConstraints constraints, {required bool dry}) {
    final width = constraints.maxWidth;
    final creditBox = BoxConstraints(maxWidth: width);
    final credit = dry
        ? _credit.getDryLayout(creditBox)
        : (_credit..layout(creditBox, parentUsesSize: true)).size;
    final beside = besideIn(width, credit.width);
    final addressWidth = addressWidthIn(width, credit.width);
    final addressBox = addressWidth.isFinite
        ? BoxConstraints.tightFor(width: addressWidth)
        : const BoxConstraints();
    final address = dry
        ? _address.getDryLayout(addressBox)
        : (_address..layout(addressBox, parentUsesSize: true)).size;
    final whole = constraints.constrain(
      Size(
        width.isFinite
            ? width
            : address.width + CreditBeside.gap + credit.width,
        beside
            ? math.max(address.height, credit.height)
            : address.height + credit.height,
      ),
    );
    final ltr = _textDirection == TextDirection.ltr;
    // The address at the start; the credit at the end, at the address's
    // foot beside it or under it.
    return (
      size: whole,
      address: Offset(
        ltr ? 0 : whole.width - address.width,
        beside ? whole.height - address.height : 0,
      ),
      credit: Offset(
        ltr ? whole.width - credit.width : 0,
        whole.height - credit.height,
      ),
      addressBox: addressBox,
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _arrange(constraints, dry: true).size;

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final arranged = _arrange(constraints, dry: true);
    final own = _address.getDryBaseline(arranged.addressBox, baseline);
    return own == null ? null : own + arranged.address.dy;
  }

  @override
  void performLayout() {
    final arranged = _arrange(constraints, dry: false);
    (_address.parentData! as _CreditSlot).offset = arranged.address;
    (_credit.parentData! as _CreditSlot).offset = arranged.credit;
    size = arranged.size;
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToFirstActualBaseline(baseline);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
