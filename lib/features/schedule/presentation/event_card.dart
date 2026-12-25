import 'dart:math' as math;

import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/gumdrop_style.dart';
import 'package:battleplan/core/design/team_theme.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/time_zones.dart';
import 'package:battleplan/core/widgets/camp_lettering.dart';
import 'package:battleplan/core/widgets/candy_sprinkles.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/players/application/providers.dart';
import 'package:battleplan/features/schedule/application/providers.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/rsvp.dart';
import 'package:battleplan/features/schedule/domain/schedule_rules.dart';
import 'package:battleplan/features/schedule/presentation/event_details_screen.dart';
import 'package:battleplan/features/schedule/presentation/event_row.dart';
import 'package:battleplan/features/schedule/presentation/schedule_format.dart';
import 'package:battleplan/features/schedule/presentation/schedule_screen.dart';
import 'package:battleplan/features/schedule/presentation/schedule_widgets.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// An event in the chat (CHAT-11): its type, title, day and time, and
/// place, kept live, so a canceled event shows struck through and a
/// deleted one says so. A series' card whose event is gone shows the
/// series' next event, or, with none left, the series as posted. While it
/// takes answers, it has Going / Maybe / Not going buttons (one set per
/// player for guardians), as in the chat mockup (SPEC §5.4). It's kept
/// short (#196): no address and no count of who's going, which the event's
/// page has; tapping the card anywhere else opens it (SCHED-4). A card
/// posted again by hand says it's a reminder and how many players haven't
/// answered (SCHED-8). A canceled event's card has what the person
/// canceling it said under Canceled, and the card a cancel posts for the
/// rest of a repeating event says how many it canceled (#171).
class EventCard extends ConsumerWidget {
  const new({
    required this.eventId,
    required this.groupId,
    this.seriesId,
    this.text = '',
    this.reminder = false,
    this.canceledCount = 0,
    super.key,
  });

  final EventId eventId;
  final GroupId groupId;

  /// The series a series' card was posted for.
  final String? seriesId;

  /// The card's one-line summary, as the server wrote it.
  final String text;

  /// Posted again by hand as a reminder (SCHED-8).
  final bool reminder;

  /// On the card a cancel posted (#171): how many events it canceled,
  /// this one first; 0 on any other card.
  final int canceledCount;

  /// The date's starburst at the usual text size, and the room between it
  /// and the title.
  static const double burstWidth = 92;
  static const double _burstHeight = 74;
  static const double _burstGap = 9;

  /// The weekday on the burst ("SAT"), over the day: 17 (Fresh Coat, #209).
  /// It was the weekday and the month at 11.5, the smallest words in the
  /// app; the month is before the time where it isn't this one.
  static const double dateSize = 17;

  /// What the title beside the burst needs of the header's width at the
  /// usual text size: "vs. Eagles" at 29 in its outline, about 127 px. A
  /// longer one is drawn smaller to fit, as it was.
  static const double titleNeeds = 130;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final style = GumdropStyle.of(context);
    var async = ref.watch(eventProvider(eventId));
    final zone = ref.watch(viewerTimeZoneProvider).value;
    // A card in the chat (design §3.5): the surface and its outline.
    final outline = c.surfaceBorderWidth == 0
        ? BorderSide.none
        : BorderSide(color: c.surfaceBorder, width: c.surfaceBorderWidth);
    final frame = style.cardDecoration(c.surface, 18, side: outline);
    // The card's event is gone, but its series goes on.
    var seriesLeft = false;
    if (seriesId case final s? when async.hasValue && async.value == null) {
      async = ref.watch(nextSeriesEventProvider(groupId, s));
      final series = ref.watch(eventSeriesProvider(s));
      seriesLeft = series.value != null;
      if (async.hasValue && async.value == null && series.isLoading) {
        async = const AsyncLoading();
      }
    }
    final event = async.value;
    if (event == null || zone == null) {
      return Container(
        width: 320,
        padding: const EdgeInsets.all(Space.md),
        decoration: frame,
        child: GumdropSurface(
          child: Builder(
            builder: (context) {
              final theme = Theme.of(context);
              return async.isLoading || zone == null
                  ? const LinearProgressIndicator()
                  : seriesLeft && text.isNotEmpty
                  ? Text(text, style: theme.textTheme.bodyMedium)
                  : Text(
                      l10n.eventCardDeleted,
                      style: TextStyle(
                        fontStyle: FontStyle.italic,
                        color: GumdropColors.of(context).textMuted,
                      ),
                    );
            },
          ),
        ),
      );
    }
    final accent = typeAccent(context, event.type);
    final day = ZonedTime.wallClock(zone, event.startAt);
    final where = placeLabel(l10n, event.location);
    // The burst says the weekday and the day; an event in another month
    // says which, before its time ("Apr 13 · 9:00–10:30 AM").
    final today = ZonedTime.wallClock(zone, DateTime.now());
    final monthShown = day.year == today.year && day.month == today.month
        ? null
        : DateFormat.MMMd(l10n.localeName).format(day);
    // The event panel (#85, SPEC §5.4): a header in the event's
    // color, with the date on a starburst and the kind on a mustard
    // tag over the title in outlined bubbly letters; then the time and
    // place, and the answers. Team Shirt (#104): the weekday and the tag
    // keep the stencil, the date and the title are bubbly.
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: TapCard(
        padding: EdgeInsets.zero,
        onTap: () => openEvent(
          context,
          event,
          from: AppLocalizations.of(context).tabChat,
        ),
        child: Builder(
          builder: (context) {
            final card = GumdropColors.of(context);
            final muted = TextStyle(
              fontFamily: AppFonts.body,
              fontWeight: AppFonts.reading,
              fontSize: 17,
              height: 23 / 17,
              color: card.textMuted,
            );
            final strong = muted.copyWith(
              fontSize: 18,
              height: 24 / 18,
              color: card.textPrimary,
            );
            final stencil = TextStyle(
              fontFamily: AppFonts.stencil,
              fontWeight: FontWeight.w900,
              color: card.ink,
            );
            final header = DecoratedBox(
              decoration: BoxDecoration(
                color: accent.face,
                border: Border(
                  bottom: BorderSide(color: card.ink, width: InkLine.width),
                ),
              ),
              // The color alone behind the title (Fresh Coat, #209; it had a
              // halftone, and candy stripes on Sugar Rush).
              child: Padding(
                padding: const EdgeInsets.fromLTRB(7, 5, 10, 9),
                child: LayoutBuilder(
                  builder: (context, box) {
                    // The date's burst grows with the text size (#132,
                    // [StickerScale]), as far as the title beside it
                    // keeps the room it needs.
                    final grown = StickerScale.within(
                      StickerScale.of(context),
                      spare:
                          box.maxWidth -
                          burstWidth -
                          _burstGap -
                          titleNeeds * StickerScale.wordsOf(context),
                      grows: burstWidth,
                    );
                    final dateScaler = TextScaler.linear(grown);
                    return Row(
                      children: [
                        // The date's burst, with two twinkles, inside the
                        // card's edge (#98).
                        Twinkled(
                          spots: [
                            const TwinkleSpot(size: 20, right: -10, top: -4),
                            TwinkleSpot(
                              size: 14,
                              right: -16,
                              top: 17 * grown,
                              second: true,
                            ),
                          ],
                          child: Starburst(
                            width: burstWidth * grown,
                            height: _burstHeight * grown,
                            points: 12,
                            inner: 0.8,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  DateFormat.E(l10n.localeName).format(day),
                                  maxLines: 1,
                                  textScaler: dateScaler,
                                  style: stencil.copyWith(
                                    fontSize: dateSize,
                                    height: 1,
                                    letterSpacing: dateSize * 0.05,
                                  ),
                                ),
                                Text(
                                  '${day.day}',
                                  maxLines: 1,
                                  textScaler: dateScaler,
                                  style: TextStyle(
                                    fontFamily: AppFonts.bubbly,
                                    fontWeight: AppFonts.displayWeight,
                                    fontSize: 27,
                                    height: 1,
                                    letterSpacing: 0,
                                    color: card.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: _burstGap),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CampTag(eventKindLabel(l10n, event)),
                              const SizedBox(height: 5),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: AlignmentDirectional.centerStart,
                                child: OutlinedText(
                                  event.title,
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontSize: 29,
                                    height: 36 / 29,
                                    letterSpacing: AppFonts.bubblySpacing(29),
                                    decoration: event.isCanceled
                                        ? TextDecoration.lineThrough
                                        : null,
                                    decorationColor: card.ink,
                                    decorationThickness: 2,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                header,
                // Off: said across the card, right under its name (#196).
                if (event.isCanceled) const _CanceledBand(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(13, 9, 13, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (reminder)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                AppIcons.notifications,
                                size: 18,
                                color: card.textPrimary,
                              ),
                              const SizedBox(width: Space.xs),
                              Text(
                                l10n.eventCardReminder,
                                style: Theme.of(context).textTheme.labelMedium
                                    ?.copyWith(color: card.textPrimary),
                              ),
                            ],
                          ),
                        ),
                      // Why it's off, as the person canceling it said, and
                      // how many went with it (#171).
                      if (event.isCanceled && event.cancelNote.isNotEmpty)
                        Text(event.cancelNote, style: strong),
                      if (event.isCanceled && canceledCount > 1)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: Text(
                            l10n.eventCardCanceledMore(
                              eventCount(l10n, event.type, canceledCount),
                            ),
                            style: muted,
                          ),
                        ),
                      // The time, and the place beside it in muted type, or
                      // under it where both don't fit on a line (#209), so
                      // neither the dot nor half the place is left at the
                      // end of the first.
                      LayoutBuilder(
                        builder: (context, box) {
                          TextSpan line(String? place) => TextSpan(
                            style: muted,
                            children: [
                              TextSpan(
                                text: [
                                  ?monthShown,
                                  timeRange(l10n, event, zone),
                                ].join(' · '),
                                style: strong,
                              ),
                              if (place != null) TextSpan(text: place),
                            ],
                          );
                          if (where == null) return Text.rich(line(null));
                          final beside = line('  · $where');
                          final painter = TextPainter(
                            text: beside,
                            maxLines: 1,
                            textDirection: Directionality.of(context),
                            textScaler: MediaQuery.textScalerOf(context),
                          )..layout(maxWidth: box.maxWidth);
                          final fits = !painter.didExceedMaxLines;
                          painter.dispose();
                          return Text.rich(
                            fits ? beside : line('\n$where'),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          );
                        },
                      ),
                      // Where exactly, on a line of its own: "Field 2"
                      // (#163). No address, the coach's or Google's with
                      // its "Google Maps", as on the schedule's cards
                      // (#188): the event's page has it, a tap away, and
                      // the card stays short in the chat (#196; the owner,
                      // 2026-12-12, of a canceled practice's card: "still
                      // has the address and google maps taking up lines
                      // and space when it shouldn't.", "i want the events
                      // posted to chat to be lean and compact.").
                      if (event.location?.note case final note?
                          when note.isNotEmpty)
                        Text(
                          note,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: muted,
                        ),
                      if (otherZoneLine(l10n, event, zone) case final z?)
                        Text(z, style: muted),
                      _CardRsvps(
                        event: event,
                        groupId: groupId,
                        zone: zone,
                        reminder: reminder,
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// "CANCELED" across a canceled event's card in the chat (#196; the owner,
/// 2026-12-12: "let's make the fact that an event was canceled more
/// prominent when it is posted to chat. I want it to be obvious that it
/// was posted to the chat to let people know it was cancelled."): a band
/// in the warning red from edge to edge under the header, over an ink rule
/// like the header's, with a crossed-out calendar and the word in big
/// stencil letters. It takes the place of the small badge the card had,
/// which the schedule's cards keep ([CanceledBadge]). The letters grow
/// with the person's text size, and shrink to fit rather than wrap.
class _CanceledBand extends StatelessWidget {
  const new();

  /// The letters' size, and the calendar's beside them.
  static const double size = 20;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    final word = AppLocalizations.of(context).eventCanceled;
    final ink = c.inkOn(c.cherry);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.cherry.face,
        border: Border(
          bottom: BorderSide(color: c.ink, width: InkLine.width),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(11, 5, 11, 4),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Sized with the letters, which an icon isn't by itself.
              ExcludeSemantics(
                child: Icon(
                  AppIcons.cancelEvent,
                  size: MediaQuery.textScalerOf(context).scale(size),
                  weight: 700,
                  color: ink,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                word.toUpperCase(),
                // Read as the word, not letter by letter.
                semanticsLabel: word,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontFamily: AppFonts.stencil,
                  fontWeight: FontWeight.w900,
                  fontSize: size,
                  height: 24 / size,
                  letterSpacing: size * 0.09,
                  color: ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The card's question and answer buttons (CHAT-11, SPEC §5.4.6, §7.5,
/// SCHED-5; Boot Camp Mix, #85): "IS NOAH GOING?", then one set of push
/// buttons per person I answer for (PLAYER-6) while I can still answer:
/// the same answers as the event's page, without the notes. Canceled and
/// started events take no answers, and are nothing here. How many are
/// going ("2/4 going") isn't on the card (#196; the owner, 2026-12-12:
/// "remove the line for who is going when it is posted to chat as well.",
/// "to save space."): the schedule's cards and the event's page have it.
class _CardRsvps extends ConsumerWidget {
  const new({
    required this.event,
    required this.groupId,
    required this.zone,
    this.reminder = false,
  });

  final Event event;
  final GroupId groupId;
  final String zone;

  /// A reminder's card also says how many players haven't answered.
  final bool reminder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!event.rsvpEnabled) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final group = ref.watch(settledGroupProvider(groupId)).value;
    if (group == null) return const SizedBox.shrink();
    final me = ref.watch(myMembershipProvider(groupId));
    final now = DateTime.now();
    final open =
        !event.startedBefore(now) && canAnswerNow(event, group, me, now);
    final everyone = open
        ? ref.watch(myParticipantsProvider(groupId))
        : const <Participant>[];
    // My answers from today on, one listener for every card in the chat.
    final mineAnswered = everyone.isEmpty
        ? null
        : ref
              .watch(myRsvpsProvider(groupId, from: startOfDay(zone, now)))
              .value;
    final answers = mineAnswered?[event.id.value] ?? const <String, Rsvp>{};
    // A coach is asked here only until they've answered (#199): after
    // that their row and its question are gone, and the event's page has
    // the answer.
    final mine = cardParticipants(
      everyone,
      mineAnswered == null ? null : answers,
    );
    final allowMaybe = group.settings.allowMaybe;
    // How many haven't answered, which only a reminder's card says
    // (SCHED-8), so only it counts the players. A basic group's members
    // answer for themselves (TEAM-14): there it's out of everyone who can
    // (not a read-only member, TEAM-18: groupAnswering), not the players.
    final unanswered = !reminder
        ? 0
        : group.hasPlayers
        ? math.max(
            0,
            (ref.watch(playersProvider(groupId)).value?.length ?? 0) -
                event.rsvpCounts.answered,
          )
        : ref.watch(groupAnsweringProvider(group.id, event.id))?.open ??
              math.max(
                0,
                group.answeringCount -
                    (event.rsvpCounts + event.staffCounts).answered,
              );
    final muted = TextStyle(
      fontFamily: AppFonts.body,
      fontWeight: AppFonts.reading,
      fontSize: 16,
      height: 21 / 16,
      color: GumdropColors.of(context).textMuted,
    );
    // The question in the bubbly letters ("Is Noah going?", #104), then
    // push buttons across the panel, a row for each player I answer for
    // (PLAYER-11).
    final card = GumdropColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (mine.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 3),
            child: Text(
              rsvpHeading(l10n, mine),
              style: TextStyle(
                fontFamily: AppFonts.bubbly,
                fontFamilyFallback: AppFonts.bubblyFallback,
                fontWeight: AppFonts.displayWeight,
                fontSize: 23,
                height: 28 / 23,
                letterSpacing: AppFonts.bubblySpacing(23),
                color: card.textPrimary,
              ),
            ),
          ),
        // A reminder also says how many on the team haven't answered
        // (SCHED-8).
        if (reminder && unanswered > 0)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(l10n.rsvpNotAnswered(unanswered), style: muted),
          ),
        for (final p in mine)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: RsvpButtons(
              event: event,
              participant: p,
              answer: answers[p.id],
              // The question names one person; several each get a name.
              label: mine.length > 1 ? cardRsvpLabel(l10n, p) : null,
              enabled: true,
              allowMaybe: allowMaybe,
              compact: true,
            ),
          ),
      ],
    );
  }
}
