import 'dart:math' as math;

import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/gumdrop_style.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/widgets/camp_lettering.dart';
import 'package:battleplan/core/widgets/team_dot.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/schedule/application/providers.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/rsvp.dart';
import 'package:battleplan/features/schedule/presentation/schedule_format.dart';
import 'package:battleplan/features/schedule/presentation/schedule_widgets.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// One event in a schedule list (SCHED-1), as a Boot Camp Mix panel (#85,
/// SPEC §7.4): the date pennant in the event's color down its left side,
/// the title in the bubbly letters (Team Shirt, #104), the time, the place
/// and "7/12 going", and under a rule an answer row for each person I
/// answer for ("Noah?" and push buttons), where the picked one says my
/// answer; on a card with no such row, it's stamped at the top right
/// (Fresh Coat, #209: until then every card had the stamp);
/// for someone not linked to a player yet, a line that says how to get
/// them (PLAYER-3). In Your schedule it names the team beside its color
/// (SCHED-2, PLAYER-9).
/// Canceled events are struck through with a badge (SCHED-7).
class EventRow extends StatelessWidget {
  const new({
    required this.event,
    required this.group,
    required this.viewerZone,
    required this.onTap,
    this.answerButtons,
    this.hint,
    this.day,
    this.participants = const [],
    this.answers = const {},
    this.showTeam = false,
    this.playerCount = 0,
    this.groupTotal,
    this.noteCount = 0,
    this.padding = listPadding,
    this.twinkle = false,
    super.key,
  });

  /// Around a card in a schedule list: its 16 px gutter, and 12 between
  /// cards.
  static const listPadding = EdgeInsets.symmetric(horizontal: 16, vertical: 6);

  final Event event;

  /// The event's team, for Maybe and the team label.
  final Group? group;
  final String viewerZone;
  final VoidCallback onTap;

  /// The RSVP rows for each person I answer for, to answer without opening
  /// the event; null where I can't answer now (past, closed, or no RSVPs).
  final Widget? answerButtons;

  /// In place of [answerButtons] where I have none because I'm not linked
  /// to a player yet (PLAYER-3): "Pick your player to answer", or who I'm
  /// waiting on. Under the card's text, outside what a tap opens.
  final Widget? hint;

  /// The day on the date column; the event's own day in the viewer's zone
  /// when null.
  final DateTime? day;

  /// Who I answer for on this team, and my answers by participant ID.
  final List<Participant> participants;
  final Map<String, Rsvp> answers;
  final bool showTeam;

  /// The team's active players, for "7/12 going" (PLAYER-6).
  final int playerCount;

  /// In a basic group with read-only members, how many can answer (see
  /// [groupAnsweringProvider]); null when the group's own count says it.
  final int? groupTotal;

  /// How many notes on its answers I may read (#198): a note icon and the
  /// number after the counts, so a coach sees there's something to read.
  final int noteCount;

  /// Around the card: [listPadding], or no gutter on Teams, whose own
  /// lines the cards up with the team cards (SCHED-2).
  final EdgeInsetsGeometry padding;

  /// Whether a Going! stamp on it has a twinkle (#98): the list's first
  /// card's.
  final bool twinkle;

  /// What a card's words need of its width at the usual text size: its
  /// time ("6:00–7:30 PM") or a title like "Scrimmage", each about 108 px
  /// across.
  static const double wordsNeed = 112;

  /// What they need on a card that names its team over its title (Your
  /// schedule): "Thunder U14 · For Noah" with the team's dot is about
  /// 192 px across.
  static const double teamLineNeeds = 192;

  /// How far a card [width] wide lets its date pennant and its answer
  /// stamp grow with the text size (#132): the scale [asked] of them
  /// ([StickerScale.of]), or less where they'd take room the card's words
  /// need, which is [wordsNeed] ([teamLineNeeds] on a card with a
  /// [teamLine]) times how far the words themselves have grown ([words],
  /// [StickerScale.wordsOf]).
  ///
  /// The pennant's is worked out as if the card had a stamp, and from
  /// those two measures, not the card's own words, so every card of a
  /// list has the same pennant and their words line up; the stamp has
  /// what the pennant leaves. A card is 32 px narrower than its phone. So
  /// at 1.3 times the text a team's schedule grows both all the way on a
  /// phone 390 points wide or more, the pennant all the way and the stamp
  /// a little on one 375 wide, the pennant a little on one 360 wide, and
  /// neither on one 320 wide: the words are short of room there as it is,
  /// and they come first. Your schedule's cards, whose team line is the
  /// longest of their words, keep theirs on every phone.
  static ({double pennant, double stamp}) stickerScales({
    required double width,
    required double asked,
    required double words,
    bool teamLine = false,
  }) {
    final need = (teamLine ? teamLineNeeds : wordsNeed) * words;
    final pennant = StickerScale.within(
      asked,
      spare:
          width - DatePennant.width - DatePennant.gap - AnswerStamp.room - need,
      grows: DatePennant.grows,
    );
    final stamp = StickerScale.within(
      asked,
      spare:
          width -
          DatePennant.widthAt(pennant) -
          DatePennant.gap -
          AnswerStamp.room -
          need,
      grows: AnswerStamp.grows,
    );
    return (pennant: pennant, stamp: stamp);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final canceled = event.isCanceled;
    // A team counts players only; a group, everyone (PLAYER-6) but its
    // read-only members with no answer (TEAM-18), and never fewer than have
    // answered, which is as near as it comes until [groupTotal] is here.
    final isTeam = group?.hasPlayers ?? true;
    final total = isTeam
        ? playerCount
        : math.max(
            groupTotal ?? group?.answeringCount ?? 0,
            (event.rsvpCounts + event.staffCounts).answered,
          );
    // The players I'm here for; my own player needs no name (PLAYER-9).
    final players = [
      for (final p in participants)
        if (p.isPlayer && !p.isMe) p,
    ];
    final date = day ?? dayOf(event, viewerZone);
    final buttons = event.takesRsvps && !canceled ? answerButtons : null;
    final footer = buttons ?? (event.takesRsvps && !canceled ? hint : null);
    final accent = typeAccent(context, event.type);
    final type = typeLabel(l10n, event.type);

    // My answer, stamped, where everyone I answer for gave the same one
    // and no answer row says it.
    final given = {for (final p in participants) answers[p.id]?.status};
    final stamp =
        buttons == null && participants.isNotEmpty && given.length == 1
        ? given.single
        : null;

    return Padding(
      padding: padding,
      child: TapCard(
        onTap: onTap,
        padding: EdgeInsets.zero,
        footer: footer,
        footerBand: buttons == null
            ? null
            : GumdropColors.of(context).roles.palette.answerRow,
        child: Builder(
          builder: (context) {
            final card = GumdropColors.of(context);
            final style = GumdropStyle.of(context);
            final muted = TextStyle(
              fontFamily: AppFonts.body,
              fontWeight: AppFonts.reading,
              fontSize: 16,
              height: 20 / 16,
              color: card.textMuted,
            );
            final count = event.takesRsvps
                ? eventCountsText(l10n, event, isTeam: isTeam, total: total)
                : null;
            final where = [
              ?placeLabel(l10n, event.location),
              ?count,
            ].join(' · ');
            // The card's width says how far its pennant and its stamp
            // may grow with the text size (#132). Outside the
            // IntrinsicHeight, which a LayoutBuilder can't be under.
            return LayoutBuilder(
              builder: (context, box) {
                final grown = stickerScales(
                  width: box.maxWidth,
                  asked: StickerScale.of(context),
                  words: StickerScale.wordsOf(context),
                  teamLine: showTeam && group != null,
                );
                // The stamp sits at the panel's top right, beside its
                // first lines, which end short of it. The lines after
                // the time (the place, its note) do too while they start
                // beside it, as at the usual text size; at larger text
                // they start under it and run to the panel's edge, so a
                // bigger stamp takes no room from them (#132).
                final beside = stamp == null
                    ? 0.0
                    : AnswerStamp.roomAt(grown.stamp) - 10;
                // Where the first lines end: 8 px of padding, then the
                // team's line (20), the title's (26) and the time's (22).
                final firstLines =
                    8 +
                    ((showTeam && group != null ? 20 : 0) + 26 + 22) *
                        StickerScale.wordsOf(context);
                final under = firstLines >= AnswerStamp.reachAt(grown.stamp)
                    ? 0.0
                    : beside;
                return IntrinsicHeight(
                  child: Stack(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          DatePennant(
                            day: date,
                            color: accent.face,
                            scale: grown.pennant,
                            semanticLabel: '$type, ${dayLabel(l10n, date)}',
                          ),
                          const SizedBox(width: DatePennant.gap),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsetsDirectional.only(
                                top: 8,
                                bottom: 9,
                                end: 10,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  // Clear of the stamp, as big as it is.
                                  Padding(
                                    padding: EdgeInsetsDirectional.only(
                                      end: beside,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (showTeam && group != null)
                                          Row(
                                            children: [
                                              // The team's true color, ringed where
                                              // it would vanish into the card (#36).
                                              TeamDot(
                                                color: group!.color == null
                                                    ? AppTokens.brand
                                                    : Color(group!.color!),
                                              ),
                                              const SizedBox(width: 6),
                                              Flexible(
                                                child: Text(
                                                  [
                                                    group!.name,
                                                    if (players.isNotEmpty)
                                                      l10n.eventForPlayers(
                                                        joinAnd(l10n, [
                                                          for (final p
                                                              in players)
                                                            p.firstName,
                                                        ]),
                                                      ),
                                                  ].join(' · '),
                                                  maxLines: 1,
                                                  style: style.label(
                                                    TextStyle(
                                                      fontWeight:
                                                          AppFonts.reading,
                                                      fontSize: 16,
                                                      height: 20 / 16,
                                                      color: card.textMuted,
                                                    ),
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                event.title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                // The title in the bubbly letters
                                                // (Team Shirt, #104).
                                                style: TextStyle(
                                                  fontFamily: AppFonts.bubbly,
                                                  fontFamilyFallback:
                                                      AppFonts.bubblyFallback,
                                                  fontWeight:
                                                      AppFonts.displayWeight,
                                                  fontSize: 22,
                                                  height: 26 / 22,
                                                  letterSpacing:
                                                      AppFonts.bubblySpacing(
                                                        22,
                                                      ),
                                                  color: card.textPrimary,
                                                  decoration: canceled
                                                      ? TextDecoration
                                                            .lineThrough
                                                      : null,
                                                ),
                                              ),
                                            ),
                                            if (canceled) ...[
                                              const SizedBox(width: 8),
                                              const CanceledBadge(),
                                            ],
                                          ],
                                        ),
                                        // The time, then the note icon (#198)
                                        // beside it where it fits whole, else
                                        // on the next line: the icon never
                                        // costs the time letters, or the card
                                        // a line where there's room.
                                        Wrap(
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          spacing: 10,
                                          children: [
                                            Text(
                                              timeRange(
                                                l10n,
                                                event,
                                                viewerZone,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: muted.copyWith(
                                                fontSize: 17,
                                                height: 22 / 17,
                                                color: card.textPrimary,
                                              ),
                                            ),
                                            if (noteCount > 0 && !canceled)
                                              _NoteMark(
                                                count: noteCount,
                                                style: muted,
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  // Under the stamp, or beside it.
                                  Padding(
                                    padding: EdgeInsetsDirectional.only(
                                      end: under,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        // "6:00 PM CDT · 7:00 PM your time" (SCHED-9).
                                        if (otherZoneLine(
                                              l10n,
                                              event,
                                              viewerZone,
                                            )
                                            case final z?)
                                          Text(z, style: muted),
                                        if (where.isNotEmpty)
                                          Text(
                                            where,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: muted,
                                            // "7 of 12 players going", not "7 slash
                                            // 12".
                                            semanticsLabel: count == null
                                                ? null
                                                : [
                                                    ?placeLabel(
                                                      l10n,
                                                      event.location,
                                                    ),
                                                    if (isTeam)
                                                      l10n.rsvpPlayersGoing(
                                                        goingOf(
                                                          event,
                                                          isTeam: isTeam,
                                                        ),
                                                        total,
                                                      )
                                                    else
                                                      l10n.rsvpMembersGoing(
                                                        goingOf(
                                                          event,
                                                          isTeam: isTeam,
                                                        ),
                                                        total,
                                                      ),
                                                  ].join(' · '),
                                          ),
                                        // Where exactly, on a line of its own
                                        // (#163, #164): "Field 2". No address, the
                                        // coach's or Google's: it's on the event's
                                        // page, a tap away, and the list stays short
                                        // (#188; the owner, 2026-12-11: "If they
                                        // want to look at the address and/or google
                                        // maps they can click on the card and go to
                                        // the event page where all that lives.").
                                        if (event.location?.note
                                            case final note?
                                            when note.isNotEmpty)
                                          Text(
                                            note,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: muted,
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (stamp != null && !canceled)
                        PositionedDirectional(
                          end: 9,
                          top: 8,
                          child: ExcludeSemantics(
                            child: AnswerStamp(
                              status: stamp,
                              twinkle: twinkle,
                              scale: grown.stamp,
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// The notes on a card's answers I may read (#198): the note icon and
/// how many, in the card's muted words. Screen readers hear "2 notes".
class _NoteMark extends StatelessWidget {
  const new({required this.count, required this.style});

  final int count;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Semantics(
    label: AppLocalizations.of(context).eventNoteCount(count),
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          AppIcons.rsvpNote,
          size: MediaQuery.textScalerOf(context).scale(17),
          color: style.color,
        ),
        const SizedBox(width: 3),
        Text('$count', maxLines: 1, style: style),
      ],
    ),
  );
}

/// The red "Canceled" badge (SCHED-7): a tag chip in the warning red,
/// with its white text (design §3.6).
class CanceledBadge extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: c.cherry.face,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Text(
        AppLocalizations.of(context).eventCanceled,
        // A badge: the plain face's Black at 14 (Team Shirt, #104).
        style: GumdropStyle.of(
          context,
        ).label(TextStyle(fontSize: 14, height: 1, color: c.inkOn(c.cherry))),
      ),
    );
  }
}
