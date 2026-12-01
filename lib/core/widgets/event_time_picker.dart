import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The time picker for an event's times: Material's dial look, but a tap
/// or drag on its minute dial snaps to the nearest five minutes, the marks
/// it shows (#144, owner's request 2026-12-01: "I made the minute hand in
/// the event time scheduler too rigid by limiting it to 15 minute
/// increments. can you change it to 5 minute increments?"; quarter hours
/// from #137 that morning until then). Material's own dial lets a drag
/// land on any minute. The keyboard button swaps the dial for Material's
/// own typed entry, which takes any minute, for an odd start like 6:12;
/// Cancel there comes back to the dial.
Future<TimeOfDay?> showEventTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
}) async {
  var time = initialTime;
  for (;;) {
    if (!context.mounted) return null;
    final picked = await showDialog<EventTimePick>(
      context: context,
      builder: (_) => EventTimePicker(initialTime: time),
    );
    if (picked == null || !picked.typing) return picked?.time;
    time = picked.time;
    if (!context.mounted) return null;
    final typed = await showTimePicker(
      context: context,
      initialTime: time,
      initialEntryMode: TimePickerEntryMode.inputOnly,
    );
    if (typed != null) return typed;
  }
}

/// What [EventTimePicker] closes with: the time on its dial, and whether
/// the keyboard button closed it, to type the time instead.
typedef EventTimePick = ({TimeOfDay time, bool typing});

/// How far apart the minute dial's marks are, which a tap or drag snaps to.
const minuteStep = 5;

/// The minutes the dial offers: 00, 05, 10 … 55.
final List<int> minuteMarks = List.unmodifiable([
  for (var m = 0; m < 60; m += minuteStep) m,
]);

/// [minute] snapped to the nearest mark on the dial, where 58 comes round
/// to 00 (the hour doesn't change: the dial only sets minutes).
int nearestMinuteMark(int minute) =>
    (minute + minuteStep ~/ 2) ~/ minuteStep * minuteStep % 60;

/// The dialog [showEventTimePicker] opens: the hour, then the minute, on
/// a dial, with AM and PM unless the device uses a 24-hour clock. It
/// closes with a [EventTimePick], or nothing for Cancel.
class EventTimePicker extends StatefulWidget {
  const new({required this.initialTime, super.key});

  final TimeOfDay initialTime;

  @override
  State<EventTimePicker> createState() => _EventTimePickerState();
}

class _EventTimePickerState extends State<EventTimePicker> {
  late TimeOfDay _time = widget.initialTime;
  bool _minutes = false;

  void _set(TimeOfDay time) {
    if (time != _time) setState(() => _time = time);
  }

  void _close({required bool typing}) =>
      Navigator.pop<EventTimePick>(context, (time: _time, typing: typing));

  @override
  Widget build(BuildContext context) {
    final l = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final use24 = MediaQuery.alwaysUse24HourFormatOf(context);
    final hour = l.formatHour(_time, alwaysUse24HourFormat: use24);
    final minute = l.formatMinute(_time);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l.timePickerDialHelpText,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _Field(
                      text: hour,
                      semantics: '${l.timePickerHourModeAnnouncement} $hour',
                      selected: !_minutes,
                      wide: use24,
                      onTap: () => setState(() => _minutes = false),
                    ),
                    SizedBox(
                      width: 24,
                      child: Text(
                        ':',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.displayLarge?.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                    _Field(
                      text: minute,
                      semantics:
                          '${l.timePickerMinuteModeAnnouncement} $minute',
                      selected: _minutes,
                      wide: use24,
                      onTap: () => setState(() => _minutes = true),
                    ),
                    if (!use24) ...[
                      const SizedBox(width: 12),
                      _DayPeriod(time: _time, onChanged: _set),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 36),
              Center(
                child: LayoutBuilder(
                  builder: (context, box) => _Dial(
                    size: math.min(256, box.maxWidth),
                    time: _time,
                    minutes: _minutes,
                    use24: use24,
                    onChanged: _set,
                    onHourPicked: () => setState(() => _minutes = true),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.keyboard_outlined),
                    color: colors.onSurface,
                    tooltip: l.inputTimeModeButtonLabel,
                    onPressed: () => _close(typing: true),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(l.cancelButtonLabel),
                  ),
                  TextButton(
                    onPressed: () => _close(typing: false),
                    child: Text(l.okButtonLabel),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The hour or the minute above the dial; the one the dial sets is lit.
class _Field extends StatelessWidget {
  const new({
    required this.text,
    required this.semantics,
    required this.selected,
    required this.wide,
    required this.onTap,
  });

  final String text;
  final String semantics;
  final bool selected;

  /// A 24-hour clock's hours take two digits, as Material's do.
  final bool wide;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: semantics,
      excludeSemantics: true,
      child: Material(
        color: selected
            ? colors.primaryContainer
            : colors.surfaceContainerHighest,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: wide ? 114 : 96,
            height: 80,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  text,
                  style: theme.textTheme.displayLarge?.copyWith(
                    color: selected
                        ? colors.onPrimaryContainer
                        : colors.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// AM over PM, the one in use lit, as Material's picker has them.
class _DayPeriod extends StatelessWidget {
  const new({required this.time, required this.onChanged});

  final TimeOfDay time;
  final ValueChanged<TimeOfDay> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    Widget half(DayPeriod period, String label) {
      final selected = time.period == period;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: Material(
            color: selected ? colors.tertiaryContainer : Colors.transparent,
            child: InkWell(
              onTap: selected
                  ? null
                  : () => onChanged(
                      time.replacing(
                        hour:
                            time.hourOfPeriod +
                            (period == DayPeriod.pm ? 12 : 0),
                      ),
                    ),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: selected
                          ? colors.onTertiaryContainer
                          : colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final side = BorderSide(color: colors.outline);
    return Container(
      width: 52,
      height: 80,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        border: Border.fromBorderSide(side),
        borderRadius: const BorderRadius.all(Radius.circular(8)),
      ),
      child: Column(
        children: [
          half(DayPeriod.am, l.anteMeridiemAbbreviation),
          Container(height: 1, color: colors.outline),
          half(DayPeriod.pm, l.postMeridiemAbbreviation),
        ],
      ),
    );
  }
}

/// A value on the dial: where it sits, and what it shows.
class _Mark {
  const new(this.value, this.label, this.turn, {this.inner = false});

  /// The hour (0 to 23) or the minute.
  final int value;
  final String label;

  /// Clockwise from the top, as a fraction of a turn.
  final double turn;

  /// On a 24-hour clock's inner ring (13 to 23, and 00).
  final bool inner;
}

/// The clock face: the hours, then the minutes in fives (#144), with a hand
/// to the one picked. A tap or a drag picks the nearest mark.
class _Dial extends StatelessWidget {
  const new({
    required this.size,
    required this.time,
    required this.minutes,
    required this.use24,
    required this.onChanged,
    required this.onHourPicked,
  });

  final double size;
  final TimeOfDay time;
  final bool minutes;
  final bool use24;
  final ValueChanged<TimeOfDay> onChanged;
  final VoidCallback onHourPicked;

  static const _padding = 28.0;
  static const _ringGap = 28.0;
  static const _dot = 24.0;

  double get _outer => size / 2 - _padding;
  double get _inner => _outer - _ringGap;

  List<_Mark> _marks(MaterialLocalizations l) {
    if (minutes) {
      return [
        for (final m in minuteMarks)
          _Mark(m, l.formatMinute(TimeOfDay(hour: 0, minute: m)), m / 60),
      ];
    }
    if (use24) {
      // Material's 24-hour dial: 00 to 11 outside, 12 to 23 inside.
      return [
        for (var h = 0; h < 24; h++)
          _Mark(
            h,
            l.formatHour(
              TimeOfDay(hour: h, minute: 0),
              alwaysUse24HourFormat: true,
            ),
            (h % 12) / 12,
            inner: h >= 12,
          ),
      ];
    }
    return [
      for (var h = 0; h < 12; h++)
        _Mark(
          h + time.periodOffset,
          l.formatHour(TimeOfDay(hour: h, minute: 0)),
          h / 12,
        ),
    ];
  }

  /// The value picked on the dial.
  int get _value => minutes ? time.minute : time.hour;

  /// Where the picked value sits: on a mark, or for a minute the dial
  /// doesn't offer (one typed in, or from before #144), at its own place.
  ({double turn, bool inner, String label}) _picked(
    MaterialLocalizations l,
    List<_Mark> marks,
  ) {
    for (final m in marks) {
      if (m.value == _value) {
        return (turn: m.turn, inner: m.inner, label: m.label);
      }
    }
    return (turn: time.minute / 60, inner: false, label: l.formatMinute(time));
  }

  Offset _at(double turn, {required bool inner}) {
    final r = inner ? _inner : _outer;
    final a = turn * 2 * math.pi;
    return Offset(size / 2 + r * math.sin(a), size / 2 - r * math.cos(a));
  }

  /// The time for a touch at [p], snapped to the nearest mark.
  TimeOfDay _timeAt(Offset p) {
    final d = p - Offset(size / 2, size / 2);
    final turn = (math.atan2(d.dx, -d.dy) / (2 * math.pi)) % 1;
    if (minutes) {
      return time.replacing(minute: nearestMinuteMark((turn * 60).round()));
    }
    final step = (turn * 12).round() % 12;
    if (use24) {
      final inner = d.distance < (_outer + _inner) / 2;
      return time.replacing(hour: step + (inner ? 12 : 0));
    }
    return time.replacing(hour: step + time.periodOffset);
  }

  @override
  Widget build(BuildContext context) {
    final l = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final marks = _marks(l);
    final picked = _picked(l, marks);
    final dot = _at(picked.turn, inner: picked.inner);
    final style = theme.textTheme.bodyLarge;
    // The marks don't grow past half again their size, or they'd overlap.
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.5);
    Widget label(String text, Offset at, {required bool selected}) =>
        Positioned(
          left: at.dx - _dot,
          top: at.dy - _dot,
          width: _dot * 2,
          height: _dot * 2,
          child: ExcludeSemantics(
            child: Center(
              child: Text(
                text,
                textScaler: scaler,
                style: style?.copyWith(
                  color: selected ? colors.onPrimary : colors.onSurface,
                ),
              ),
            ),
          ),
        );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (t) {
        onChanged(_timeAt(t.localPosition));
        if (!minutes) onHourPicked();
      },
      onPanStart: (d) => onChanged(_timeAt(d.localPosition)),
      onPanUpdate: (d) => onChanged(_timeAt(d.localPosition)),
      onPanEnd: (_) {
        if (!minutes) onHourPicked();
      },
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _FacePainter(
                  face: colors.surfaceContainerHighest,
                  hand: colors.primary,
                  dot: dot,
                  dotRadius: _dot,
                ),
              ),
            ),
            for (final m in marks)
              Positioned(
                left: _at(m.turn, inner: m.inner).dx - _dot,
                top: _at(m.turn, inner: m.inner).dy - _dot,
                width: _dot * 2,
                height: _dot * 2,
                child: Semantics(
                  button: true,
                  selected: m.value == _value,
                  onTap: () {
                    onChanged(
                      minutes
                          ? time.replacing(minute: m.value)
                          : time.replacing(hour: m.value),
                    );
                    if (!minutes) onHourPicked();
                  },
                  child: Center(
                    child: Text(
                      m.label,
                      textScaler: scaler,
                      style: style?.copyWith(color: colors.onSurface),
                    ),
                  ),
                ),
              ),
            // The picked value again, over the hand's dot.
            label(picked.label, dot, selected: true),
          ],
        ),
      ),
    );
  }
}

/// The face, the hand from its center, and the dot on the picked mark.
class _FacePainter extends CustomPainter {
  const new({
    required this.face,
    required this.hand,
    required this.dot,
    required this.dotRadius,
  });

  final Color face;
  final Color hand;
  final Offset dot;
  final double dotRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    canvas
      ..drawCircle(center, size.shortestSide / 2, Paint()..color = face)
      ..drawLine(
        center,
        dot,
        Paint()
          ..color = hand
          ..strokeWidth = 2,
      )
      ..drawCircle(center, 4, Paint()..color = hand)
      ..drawCircle(dot, dotRadius, Paint()..color = hand);
  }

  @override
  bool shouldRepaint(_FacePainter old) =>
      old.face != face ||
      old.hand != hand ||
      old.dot != dot ||
      old.dotRadius != dotRadius;
}
