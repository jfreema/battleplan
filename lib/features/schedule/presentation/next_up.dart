import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/gumdrop_style.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/haptics.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/time_zones.dart';
import 'package:battleplan/core/widgets/camo.dart';
import 'package:battleplan/features/schedule/application/next_up.dart';
import 'package:battleplan/features/schedule/application/providers.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/rsvp.dart';
import 'package:battleplan/features/schedule/presentation/event_details_screen.dart';
import 'package:battleplan/features/schedule/presentation/schedule_format.dart';
import 'package:battleplan/features/schedule/presentation/schedule_screen.dart';
import 'package:battleplan/features/schedule/presentation/schedule_widgets.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// What the next event is, in a few words (#43): its title, with its type
/// in front of a "vs." title ("Game vs. Hornets"); the type alone when the
/// title is the type's name ("Practice").
String nextUpWhat(AppLocalizations l10n, Event e) {
  final type = typeLabel(l10n, e.type);
  final title = e.title.trim();
  if (title.isEmpty || title.toLowerCase() == type.toLowerCase()) return type;
  if (title.toLowerCase().startsWith('vs')) return '$type $title';
  return title;
}

/// When it starts, in the viewer's zone (#43): "Today 4:00 PM", "Tomorrow
/// 4:00 PM", "Sat 4:00 PM" this week, "Sat, Nov 28 4:00 PM" after; an
/// all-day event says "All day" for its time. [spoken] spells the day out
/// for screen readers ("Saturday 4:00 PM").
String nextUpWhen(
  AppLocalizations l10n,
  Event e,
  String zone,
  DateTime now, {
  bool spoken = false,
}) {
  final day = dayOf(e, zone);
  final wall = ZonedTime.wallClock(zone, now);
  final today = DateTime.utc(wall.year, wall.month, wall.day);
  final ahead = day.difference(today).inDays;
  final locale = l10n.localeName;
  final String dayWord;
  if (ahead <= 0) {
    dayWord = l10n.today;
  } else if (ahead == 1) {
    dayWord = l10n.nextUpTomorrow;
  } else if (ahead < 7) {
    dayWord = (spoken ? DateFormat.EEEE(locale) : DateFormat.E(locale)).format(
      day,
    );
  } else {
    dayWord = (spoken ? DateFormat.MMMMEEEEd(locale) : DateFormat.MMMEd(locale))
        .format(day);
  }
  final time = e.allDay ? l10n.eventAllDay : timeIn(l10n, e.startAt, zone);
  return '$dayWord $time';
}

/// The Next up strip at the top of a team's chat (#43, SPEC CHAT-21): one
/// slim row under the header, above the pinned row, naming the team's next
/// event in the next two weeks (what, when, where), and for a coach how
/// many haven't answered ("3 no reply", #223). While it needs my answer it
/// asks about one person at a time, "Alex?" with Going and Can't go right
/// on it (a tap saves, as the schedule's buttons do), then about the next.
/// The one person I answer for answered, the answer as a flat tag. A tap
/// anywhere else opens the event. It's never a message: nothing is posted,
/// and it's gone while the keyboard is up.
class NextUpStrip extends ConsumerStatefulWidget {
  const new({required this.groupId, this.search, super.key});

  final GroupId groupId;

  /// The chat's search button (CHAT-20), 48 square, at the end of the
  /// strip's first row when the chat has no other row for it (#223). It
  /// comes and goes with the strip.
  final Widget? search;

  @override
  ConsumerState<NextUpStrip> createState() => _NextUpStripState();
}

class _NextUpStripState extends ConsumerState<NextUpStrip>
    with WidgetsBindingObserver {
  /// How long after an answer the buttons take no other. They stay where
  /// they are and ask about the next person, so the second tap of a double
  /// tap would answer for someone nobody was asked about.
  static const _pause = Duration(milliseconds: 500);

  /// How far inside its button the search icon is, so that it's the icon
  /// that ends at the gutter, as in the pinned row.
  static const double _searchInset = 12;

  Timer? _pausing;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _pausing?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// The keyboard coming up or going changes the view's insets.
  @override
  void didChangeMetrics() => setState(() {});

  void _answer(Event event, Participant person, RsvpStatus status) {
    if (_pausing?.isActive ?? false) return;
    _pausing = Timer(_pause, () {});
    Haptics.selection();
    unawaited(
      setRsvpWithFeedback(
        context,
        ref,
        event,
        RsvpAnswer(participant: person, status: status),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final groupId = widget.groupId;
    // Out of the way while typing. The view's own insets: the chat's
    // Scaffold takes the keyboard out of its body's MediaQuery.
    if (View.of(context).viewInsets.bottom > 0) {
      return const SizedBox.shrink();
    }
    final next = ref.watch(nextUpProvider(groupId)).value;
    final zone = ref.watch(viewerTimeZoneProvider).value;
    if (next == null || zone == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final gutter = Space.gutter(MediaQuery.sizeOf(context).width);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    // On a knitted page (#200) what's on the page itself is outlined, as in
    // the pinned row under it.
    final search = switch (widget.search) {
      final button? => KnitWords(child: button),
      null => null,
    };
    final event = next.event;
    final now = ref.watch(minuteClockProvider);
    final what = nextUpWhat(l10n, event);
    final when = nextUpWhen(l10n, event, zone, now);
    final place = placeLabel(l10n, event.location);
    void open() => openEvent(context, event, from: l10n.tabChat);

    // What goes at the end: who's asked about with the answer buttons, the
    // answer, or Canceled.
    final asking = event.isCanceled ? null : next.asking;
    final answer = next.myAnswer?.status;
    final Widget? end;
    if (event.isCanceled) {
      end = _QuietTag(label: l10n.eventCanceled);
    } else if (asking != null) {
      end = KnitWords(
        child: CardRsvpRow(
          label: cardRsvpLabel(l10n, asking),
          semanticName: asking.shownName,
          // The buttons say it's still to answer: no coral dot beside them.
          unanswered: false,
          pills: 2,
          onPage: true,
          choice: RsvpChoice(
            statuses: const [RsvpStatus.going, RsvpStatus.notGoing],
            current: null,
            compact: true,
            onChanged: (s) => _answer(event, asking, s),
          ),
        ),
      );
    } else if (answer != null) {
      end = _AnswerTag(status: answer);
    } else {
      end = null;
    }

    // What a screen reader hears, before the buttons.
    final spoken = [
      l10n.nextUpSpoken(what, nextUpWhen(l10n, event, zone, now, spoken: true)),
      ?place,
    ].join(', ');
    final label = [
      spoken,
      if (event.isCanceled)
        l10n.eventCanceled
      else if (asking != null)
        l10n.nextUpNeedsAnswer
      else if (answer != null)
        l10n.nextUpYourAnswer(statusLabel(l10n, answer)),
      if (next.noReply > 0) l10n.rsvpNotAnswered(next.noReply),
    ].map((part) => '$part.').join(' ');

    final muted = c.textMutedOnPage;
    final tappable = Semantics(
      button: true,
      label: label,
      onTap: open,
      excludeSemantics: true,
      child: InkWell(
        onTap: open,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Icon(AppIcons.schedule, size: 20, color: muted),
                const SizedBox(width: 10),
                Expanded(
                  child: _StripLine(
                    what: what,
                    when: when,
                    place: place,
                    canceled: event.isCanceled,
                    noReply: next.noReply,
                    chevron: end == null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    // The name and the buttons, or the tag, at the end of the line on a wide
    // screen; under it on a phone or with large text, where they'd squeeze
    // it. The search stays at the end of the line either way.
    final body = LayoutBuilder(
      builder: (context, box) {
        final room = box.maxWidth - (search == null ? 0 : 48);
        final beside =
            end != null && room >= (asking != null ? 640 : 360) && scale <= 1.3;
        final line = Row(
          children: [
            Expanded(child: KnitWords(child: tappable)),
            if (beside) ...[
              const SizedBox(width: Space.sm),
              if (asking != null) SizedBox(width: 300, child: end) else end,
            ],
            ?search,
          ],
        );
        if (end == null || beside) return line;
        // Under the line the buttons get room for large text.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            line,
            Padding(
              padding: EdgeInsets.only(
                left: asking != null ? 0 : 30,
                right: search == null ? 0 : _searchInset,
                bottom: 6,
              ),
              child: asking == null
                  ? end
                  : ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 340),
                      child: end,
                    ),
            ),
          ],
        );
      },
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.divider)),
      ),
      child: Padding(
        padding: EdgeInsets.only(
          left: gutter,
          right: search == null ? gutter : gutter - _searchInset,
        ),
        child: body,
      ),
    );
  }
}

/// The strip's words: "NEXT UP Practice · Tomorrow 4:00 PM · Field 3", on
/// one line or two, cut with "…". [noReply] ends them for a coach, "· 3 no
/// reply" in bold (#223); where that wouldn't fit on the two lines it gets
/// its own under them, so a long place never cuts it off. The [chevron]
/// after them is there only where they fit beside it: the words need the
/// room more, on a phone with large text.
class _StripLine extends StatelessWidget {
  const new({
    required this.what,
    required this.when,
    required this.place,
    required this.canceled,
    required this.noReply,
    required this.chevron,
  });

  final String what;
  final String when;
  final String? place;
  final bool canceled;
  final int noReply;
  final bool chevron;

  static const _lines = 2;

  /// The chevron and the space before it.
  static const double _chevronRoom = 26;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    const bold = TextStyle(fontWeight: AppFonts.bold);
    final style = TextStyle(
      fontFamily: AppFonts.body,
      fontWeight: AppFonts.reading,
      fontSize: 16,
      height: 21 / 16,
      color: c.textOnPage,
    );
    final words = [
      // A small label in the plain face's capitals (Team Shirt, #104),
      // at 12 (#132; 11 before).
      TextSpan(
        text: '${l10n.nextUpLabel.toUpperCase()}  ',
        style: GumdropStyle.caps(
          TextStyle(fontSize: TypeScale.label, color: c.textMutedOnPage),
        ),
      ),
      TextSpan(
        text: what,
        style: bold.copyWith(
          decoration: canceled ? TextDecoration.lineThrough : null,
        ),
      ),
      TextSpan(text: ' · $when'),
      if (place != null) TextSpan(text: ' · $place'),
    ];
    final count = noReply == 0 ? null : l10n.nextUpNoReply(noReply);
    final whole = [
      ...words,
      if (count != null) TextSpan(text: ' · $count', style: bold),
    ];
    Widget text(List<InlineSpan> spans) => Text.rich(
      TextSpan(children: spans),
      maxLines: _lines,
      overflow: TextOverflow.ellipsis,
      style: style,
    );

    /// Whether all of it fits on the two lines, [width] wide.
    bool fits(double width) {
      final painter = TextPainter(
        text: TextSpan(
          style: DefaultTextStyle.of(context).style
              .merge(style)
              // As Text draws it with the phone's Bold Text on.
              .merge(
                MediaQuery.boldTextOf(context)
                    ? const TextStyle(fontWeight: FontWeight.bold)
                    : null,
              ),
          children: whole,
        ),
        maxLines: _lines,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: width);
      final all = !painter.didExceedMaxLines;
      painter.dispose();
      return all;
    }

    return LayoutBuilder(
      builder: (context, box) {
        if (chevron && fits(box.maxWidth - _chevronRoom)) {
          return Row(
            children: [
              Expanded(child: text(whole)),
              const SizedBox(width: _chevronRoom - 20),
              Icon(
                AppIcons.chevronRight,
                size: 20,
                weight: 700,
                color: c.textMutedOnPage,
              ),
            ],
          );
        }
        if (count == null || fits(box.maxWidth)) return text(whole);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            text(words),
            text([TextSpan(text: count, style: bold)]),
          ],
        );
      },
    );
  }
}

/// The coral dot, centered on the first line of text [fontSize] and
/// [height] beside it, so it stays by the first line when the text wraps.
Widget _dot(BuildContext context, double fontSize, double height) {
  final line = MediaQuery.textScalerOf(context).scale(fontSize) * height;
  return Padding(
    padding: EdgeInsets.only(top: ((line - 8) / 2).clamp(0, 40)),
    child: Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        color: GumdropColors.of(context).you.face,
        shape: BoxShape.circle,
      ),
    ),
  );
}

/// An answer given, as one flat tag in its color with its icon (#53).
class _AnswerTag extends StatelessWidget {
  const new({required this.status});

  final RsvpStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final accent = statusAccent(context, status);
    final ink = c.inkOn(accent);
    return Container(
      constraints: const BoxConstraints(minHeight: 32),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: accent.face,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(statusIcon(status), size: 16, weight: 700, color: ink),
          const SizedBox(width: 6),
          Text(
            statusLabel(l10n, status),
            // The plain face's Black, as a small answer button (#104).
            style: GumdropStyle.of(context)
                .label(TextStyle(fontSize: 15, height: 1.2, color: ink)),
          ),
        ],
      ),
    );
  }
}

/// A quiet outlined tag: Canceled on the strip.
class _QuietTag extends StatelessWidget {
  const new({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 32),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: ShapeDecoration(
        shape: StadiumBorder(side: BorderSide(color: c.outline, width: 1.5)),
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          label,
          style: GumdropStyle.of(context).label(
            TextStyle(fontSize: 15, height: 1.2, color: c.textMutedOnPage),
          ),
        ),
      ),
    );
  }
}

/// The Next line on a team's card on Teams (#43): "Next: Practice · Sat
/// 4:00 PM", muted, with a coral dot in front and "· Needs your answer"
/// while something waits on me. Nothing with no event in two weeks. No
/// buttons: the card stays one target, and answering is in Your schedule
/// under the cards or the team's Next up strip.
class TeamCardNextLine extends ConsumerWidget {
  const new({required this.groupId, super.key});

  final GroupId groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The same list Your schedule under the cards listens to: no listener
    // of its own.
    final next = ref.watch(nextUpProvider(groupId, onTeams: true)).value;
    final zone = ref.watch(viewerTimeZoneProvider).value;
    if (next == null || zone == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final now = ref.watch(minuteClockProvider);
    final event = next.event;
    final what = nextUpWhat(l10n, event);
    final needs = next.needsAnswer;
    final tail = [
      if (event.isCanceled) l10n.eventCanceled,
      if (needs) l10n.nextUpNeedsAnswer,
    ];
    final spoken = [
      l10n.teamCardNextSpoken(
        what,
        nextUpWhen(l10n, event, zone, now, spoken: true),
      ),
      for (final t in tail) t.toLowerCase(),
    ].join(', ');
    final muted = TextStyle(
      fontFamily: AppFonts.body,
      fontWeight: AppFonts.reading,
      fontSize: 16,
      height: 20 / 16,
      letterSpacing: -0.2,
      color: c.textMuted,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (needs) ...[_dot(context, 15, 19 / 15), const SizedBox(width: 6)],
          Flexible(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: l10n.teamCardNext(
                      what,
                      nextUpWhen(l10n, event, zone, now),
                    ),
                  ),
                  if (event.isCanceled)
                    TextSpan(text: ' · ${l10n.eventCanceled}'),
                  if (needs)
                    TextSpan(
                      text: ' · ${l10n.nextUpNeedsAnswer}',
                      style: TextStyle(
                        fontWeight: AppFonts.bold,
                        color: c.textPrimary,
                      ),
                    ),
                ],
              ),
              semanticsLabel: spoken,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: muted,
            ),
          ),
        ],
      ),
    );
  }
}
