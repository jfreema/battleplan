import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The type size for a big title that may wrap but must never break a word
/// in two (#74, owner's report 2026-11-20: an away game's "@ Springfield
/// Isotopes" came out as "Springfie / ld" with larger text): the first of
/// [sizes], largest first, at which each of [words] (built at that size)
/// fits [maxWidth] on a line of its own, with the text size at [context].
/// When none does, smaller still, until the widest word fits.
///
/// [words] are the title's unbreakable pieces, each one span: usually its
/// words, but a prefix bound to the first word with a no-break space
/// ("@ Springfield") counts as one.
///
/// With [whole] (the title in one span, built at that size) and [maxLines]
/// (the lines the title may take at a size), one of [sizes] must also wrap
/// the whole title onto no more than its lines of [maxWidth]. So a short
/// title keeps the largest size, and a longer one steps down before it
/// takes another line (#184, the owner 2026-12-11: "make the title of the
/// event card take up much less vertical space", and "the size of the text
/// can be that big if it's a short title but has to shrink as more
/// characters are added"). A title too long for that at the smallest of
/// [sizes] stays that size and takes the lines it needs: it's never cut
/// short, and shrinks further only for a word that wouldn't fit.
double wholeWordSize(
  BuildContext context, {
  required double maxWidth,
  required List<double> sizes,
  required List<InlineSpan> Function(double size) words,
  InlineSpan Function(double size)? whole,
  int Function(double size)? maxLines,
}) {
  assert(
    (whole == null) == (maxLines == null),
    'whole and maxLines go together',
  );
  final scaler = MediaQuery.textScalerOf(context);
  final direction = Directionality.of(context);
  double widest(double size) {
    var widest = 0.0;
    for (final word in words(size)) {
      final painter = TextPainter(
        text: word,
        maxLines: 1,
        textDirection: direction,
        textScaler: scaler,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    return widest;
  }

  // Whether the whole title wraps onto the lines [maxLines] gives [size],
  // or fewer; true when no limit was asked for.
  bool fewEnoughLines(double size) {
    if (whole == null || maxLines == null) return true;
    final painter = TextPainter(
      text: whole(size),
      textDirection: direction,
      textScaler: scaler,
    )..layout(maxWidth: maxWidth);
    final lines = painter.computeLineMetrics().length;
    painter.dispose();
    return lines <= maxLines(size);
  }

  for (final size in sizes) {
    if (widest(size) <= maxWidth && fewEnoughLines(size)) return size;
  }
  // Its words fit at the smallest, so only its lines were too many: the
  // smallest, on as many lines as it takes.
  if (widest(sizes.last) <= maxWidth) return sizes.last;
  // Under the smallest: the largest size that fits, found by halving (a
  // piece may hold a part that doesn't shrink, like a prefix's own size).
  var fits = _floor;
  if (widest(fits) > maxWidth) return fits;
  var tooBig = sizes.last;
  for (var i = 0; i < 12; i++) {
    final mid = (fits + tooBig) / 2;
    if (widest(mid) <= maxWidth) {
      fits = mid;
    } else {
      tooBig = mid;
    }
  }
  return fits;
}

/// The least it shrinks to: a word that doesn't fit even so breaks.
const _floor = 8.0;
