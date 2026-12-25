import 'dart:async';

import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/color_math.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/gumdrop_style.dart';
import 'package:battleplan/core/design/team_theme.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/time_zones.dart';
import 'package:battleplan/core/text_lists.dart';
import 'package:battleplan/core/widgets/adaptive_sheet.dart';
import 'package:battleplan/core/widgets/confirm_dialog.dart';
import 'package:battleplan/core/widgets/focus_ring_ink.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/core/widgets/viewer_zone.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/notifications/application/bell_clearer.dart';
import 'package:battleplan/features/notifications/domain/bell_target.dart';
import 'package:battleplan/features/notifications/notifications.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/polls/application/providers.dart';
import 'package:battleplan/features/polls/domain/poll.dart';
import 'package:battleplan/features/polls/presentation/poll_voters_sheet.dart';
import 'package:battleplan/features/polls/presentation/rank_poll_sheet.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// A poll in the chat (POLL-2, CHAT-11): the question, each option with a
/// live result bar, count, and percentage, checkmarks on my choices, how
/// many people voted, and when it closes. Tapping an option votes; tapping
/// it again removes the vote. Results are always visible. On polls that
/// aren't anonymous, tapping an option's count (or long-pressing the
/// option) shows who chose it, and See votes shows everyone, including who
/// hasn't voted (POLL-3). On an anonymous poll only super admins get
/// these (#177); members and team admins see counts.
///
/// A ranked poll (#178) lists the options by their points, high to low,
/// each with its points and a bar for its share of the most it could get,
/// and my place for it in the ring. Tapping an option, or Rank options
/// (Change ranking once I've voted), opens the sheet to drag every option
/// into my order.
///
/// Voting, or opening the votes, clears what the bell has about the poll
/// (#222).
///
/// Drawn as Gumdrop Pop's poll card (§3.10): a POLL tag, who asked and
/// when, the question, each option a gumdrop with its bar, and the footer.
class PollCard extends ConsumerStatefulWidget {
  const new({
    required this.pollId,
    required this.groupId,
    this.asked,
    this.time,
    this.mine = false,
    this.bubbleColor,
    super.key,
  });

  /// My bubble's color from the chat look, or null for coral.
  final Color? bubbleColor;

  /// My own poll: drawn inside my coral bubble, in ink (SPEC §7.3).
  final bool mine;

  final PollId pollId;
  final GroupId groupId;

  /// Who asked, "You asked" or "Coach L. asked", beside the tag.
  final String? asked;

  /// When it was asked, at the end of the tag's row.
  final String? time;

  @override
  ConsumerState<PollCard> createState() => _PollCardState();
}

class _PollCardState extends ConsumerState<PollCard> {
  /// Rebuilds the card at its close time, so it turns Closed on time even
  /// though the server's tick writes closedAt a few minutes later.
  Timer? _closeTimer;
  DateTime? _timerFor;

  /// Set when the timer for [_timerFor] fires.
  bool _reachedClose = false;

  /// On a one-vote-per-player poll (#96), my players' votes as I just cast
  /// them, shown until the server's come back, so a tap answers at once.
  Map<PlayerId, Set<String>>? _pending;

  /// The same for their rankings on a ranked poll (#178).
  Map<PlayerId, List<String>>? _pendingRanking;
  Timer? _pendingTimer;

  @override
  void dispose() {
    _closeTimer?.cancel();
    _pendingTimer?.cancel();
    super.dispose();
  }

  void _rebuildAt(DateTime? closesAt) {
    if (closesAt == _timerFor) return;
    _closeTimer?.cancel();
    _timerFor = closesAt;
    _reachedClose = false;
    final wait = closesAt?.difference(DateTime.now());
    if (wait == null || wait.isNegative) return;
    _closeTimer = Timer(wait, () {
      if (mounted) setState(() => _reachedClose = true);
    });
  }

  PollId get pollId => widget.pollId;

  /// The text on my bubble: ink on coral, or ink or white, whichever
  /// reads better, on the chat look's color.
  Color _inkOn(BuildContext context) {
    final c = GumdropColors.of(context);
    final fill = widget.bubbleColor;
    if (fill == null) return c.inkOn(c.you);
    return ColorMath.contrast(c.ink, fill) >=
            ColorMath.contrast(const Color(0xFFFFFFFF), fill)
        ? c.ink
        : const Color(0xFFFFFFFF);
  }

  GroupId get groupId => widget.groupId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final poll = ref.watch(pollProvider(pollId));
    // Others' polls are cards; mine is my coral bubble, with an ink edge on
    // a page close to its color, as my text bubbles have (CHAT-18).
    final page = GumdropColors.of(context);
    final fill = widget.bubbleColor ?? page.you.face;
    Widget frame(Widget child) => ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: widget.mine
          ? DecoratedBox(
              decoration: BoxDecoration(
                color: fill,
                border: ColorMath.contrast(fill, page.page) < 2
                    ? Border.all(color: page.ink, width: 2)
                    : null,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(Corners.bubble),
                  topRight: Radius.circular(Corners.bubble),
                  bottomLeft: Radius.circular(Corners.bubble),
                  bottomRight: Radius.circular(Corners.bubbleTail),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: child,
              ),
            )
          : GumdropCard(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
              child: child,
            ),
    );
    final value = poll.value;
    if (value == null) {
      return frame(
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Builder(
            builder: (context) => poll.isLoading
                ? const LinearProgressIndicator()
                : Text(
                    l10n.pollRemoved,
                    style: TextStyle(
                      fontStyle: FontStyle.italic,
                      color: widget.mine
                          ? _inkOn(context)
                          : GumdropColors.of(context).textMuted,
                    ),
                  ),
          ),
        ),
      );
    }
    // One vote per player (#96): I vote for my players, and my choices
    // are theirs; on other polls, my own vote.
    final perPlayer = value.perPlayer;
    final myPlayers = perPlayer
        ? ref.watch(myVotingPlayersProvider(groupId))
        : const <Player>[];
    final playerVotes = perPlayer
        ? ref.watch(myPlayersPollVotesProvider(pollId, groupId)).value ??
              const <PlayerId, PlayerPollVote>{}
        : const <PlayerId, PlayerPollVote>{};
    // Whose votes mine would replace are named from the roster (#96), so
    // it's kept loaded while the card shows.
    if (perPlayer && myPlayers.isNotEmpty) ref.watch(rosterProvider(groupId));
    final pending = _pending;
    if (pending != null &&
        pending.entries.every(
          (e) => _same(e.value, playerVotes[e.key]?.optionIds ?? const {}),
        )) {
      // The server has them: show its votes from here on.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && identical(_pending, pending)) {
          setState(() => _pending = null);
        }
      });
    }
    // Ranked (#178): each of my players' rankings, 1st place first, as I
    // just cast them until the server's come back.
    final ranked = value.ranked;
    final pendingRanking = _pendingRanking;
    if (pendingRanking != null &&
        pendingRanking.entries.every(
          (e) => sameRanking(
            e.value,
            playerVotes[e.key]?.ranking ?? const <String>[],
          ),
        )) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && identical(_pendingRanking, pendingRanking)) {
          setState(() => _pendingRanking = null);
        }
      });
    }
    final rankings = {
      for (final p in myPlayers)
        p.id:
            pendingRanking?[p.id] ??
            playerVotes[p.id]?.ranking ??
            const <String>[],
    };
    final players = {
      for (final p in myPlayers)
        p.id: ranked
            ? rankings[p.id]!.toSet()
            : pending?[p.id] ??
                  playerVotes[p.id]?.optionIds ??
                  const <String>{},
    };
    final myVote = perPlayer
        ? const <String>[]
        : ref.watch(myPollVoteProvider(pollId)).value ?? const <String>[];
    final mine = perPlayer
        ? {for (final v in players.values) ...v}
        : myVote.toSet();
    // My ranking on a ranked poll (#178): my own, or my players' when
    // they're all the same; otherwise each one's shows under the question.
    final myRanking = !ranked
        ? const <String>[]
        : !perPlayer
        ? myVote
        : rankings.values.isNotEmpty &&
              rankings.values.every(
                (r) => sameRanking(r, rankings.values.first),
              )
        ? rankings.values.first
        : const <String>[];
    final me = ref.watch(authUserProvider).value?.uid;
    final superAdmin = ref.watch(authUserProvider).value?.isSuperAdmin ?? false;
    final isAdmin =
        (ref.watch(myMembershipProvider(groupId))?.isAdmin ?? false) ||
        superAdmin;
    // Who chose what: anyone on a poll that isn't anonymous, and only super
    // admins on an anonymous one (#177), as the rules allow. Team admins
    // see counts like everyone else.
    final showsVoters = !value.anonymous || superAdmin;
    // Archived teams are read-only (TEAM-9): results show, nothing changes.
    final archived =
        ref.watch(groupProvider(groupId).select((g) => g.value?.isArchived)) ??
        false;
    // A super admin viewing the team sees results but can't vote (ADMIN-3).
    final viewing = ref.watch(viewingAsSuperAdminProvider(groupId));
    // So does a read-only member (TEAM-18), for their players too, and one
    // who made the poll before can't close it.
    final readOnly = ref.watch(readOnlyHereProvider(groupId));
    if (value.closedAt == null) _rebuildAt(value.closesAt);
    final closed = value.isClosedAt(DateTime.now()) || _reachedClose;
    final canClose =
        !closed &&
        !archived &&
        ((value.createdBy == me && !readOnly) || isAdmin);
    final leaders = closed ? value.leaders : const <String>{};

    final tags = [
      ?widget.asked,
      if (ranked) l10n.pollRanked,
      if (perPlayer) l10n.pollPerPlayer,
      if (value.anonymous) l10n.pollAnonymous,
      if (value.allowMultiple) l10n.pollChooseAny,
    ];
    // Who votes on a one-vote-per-player poll (#96): my players, or, for
    // someone with none, or who's read-only, who does.
    String answerOf(Set<String> ids) => ids.isEmpty
        ? l10n.pollPlayerNoVote
        : joinAnd(l10n, [
            for (final o in value.options)
              if (ids.contains(o.id)) o.text,
          ]);
    // A player's ranking (#178), 1st place first: "Sunday, Saturday, Friday".
    String rankingOf(List<String> ids) =>
        ids.isEmpty ? l10n.pollPlayerNoVote : rankingText(value, ids);
    final voting = !perPlayer
        ? null
        : myPlayers.isEmpty || readOnly
        ? l10n.pollPerPlayerWhoVotes
        : l10n.pollVotingFor(
            joinAnd(l10n, [for (final p in myPlayers) p.firstName]),
          );
    // Each one's vote, where my players' votes differ (another guardian
    // voted for one of them): "Luke: Saturday · Alex: Sunday".
    final differ =
        myPlayers.length > 1 &&
        (ranked
            ? rankings.values.any((r) => !sameRanking(r, rankings.values.first))
            : players.values.any((v) => !_same(v, players.values.first)));
    final each = differ
        ? [
            for (final p in myPlayers)
              l10n.pollPlayerChoice(
                p.firstName,
                ranked ? rankingOf(rankings[p.id]!) : answerOf(players[p.id]!),
              ),
          ].join(' · ')
        : null;
    // Someone with no players can't vote on a one-vote-per-player poll
    // (#96).
    final cantVote =
        closed ||
        archived ||
        viewing ||
        readOnly ||
        (perPlayer && myPlayers.isEmpty);
    // Whether I (or one of my players) have a ranking to change or take
    // back (#178).
    final rankedVote = perPlayer
        ? rankings.values.any((r) => r.isNotEmpty)
        : myVote.isNotEmpty;
    void rank() => unawaited(
      _rank(
        context,
        value,
        mine: myRanking,
        voted: rankedVote,
        players: myPlayers,
        rankings: rankings,
        votes: playerVotes,
      ),
    );
    final playerCount =
        ref.watch(groupProvider(groupId).select((g) => g.value?.playerCount)) ??
        0;
    final voted = perPlayer
        ? l10n.pollPlayersVoted(
            value.voterCount,
            playerCount > value.voterCount ? playerCount : value.voterCount,
          )
        : l10n.pollVoters(value.voterCount);
    final status = closed
        ? l10n.pollClosed
        : value.closesAt == null
        ? null
        : l10n.pollClosesAt(
            closesLabel(
              l10n,
              value.closesAt!,
              DateTime.now(),
              zone: ViewerZone.of(context),
            ),
          );

    return frame(
      Builder(
        builder: (context) {
          final c = GumdropColors.of(context);
          final style = GumdropStyle.of(context);
          final ink = widget.mine ? _inkOn(context) : c.textPrimary;
          final rule = widget.mine ? ink.withValues(alpha: 0.22) : c.divider;
          final small = TextStyle(
            fontFamily: AppFonts.body,
            fontWeight: AppFonts.reading,
            fontSize: 15,
            color: widget.mine ? ink : c.textMuted,
          );
          final link = style.label(
            TextStyle(
              fontWeight: AppFonts.bold,
              fontSize: 16,
              color: ink,
              decoration: TextDecoration.underline,
              decorationThickness: 1.5,
              decorationColor: ink,
            ),
          );
          final time = widget.time ?? '';
          final who = tags.join(' · ');
          final mark = Padding(
            padding: const EdgeInsetsDirectional.only(end: 5),
            child: Icon(AppIcons.poll, size: 16, weight: 700, color: ink),
          );
          final label = Text(
            l10n.pollLabel.toUpperCase(),
            semanticsLabel: l10n.pollLabel,
            // A small label in the plain face's capitals (#104), at 12
            // on the 16 px line it had (#132; 11 before).
            style: GumdropStyle.caps(
              TextStyle(
                fontSize: TypeScale.label,
                height: 16 / TypeScale.label,
                color: ink,
              ),
            ),
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              // The head: POLL, who asked and how, and when, on one line
              // where they fit. With larger text, a longer name or a narrow
              // card, who and when go under POLL, so neither is cut off.
              LayoutBuilder(
                builder: (context, box) {
                  double widthOf(String text, TextStyle? style) {
                    final painter = TextPainter(
                      text: TextSpan(
                        text: text,
                        style: DefaultTextStyle.of(context).style.merge(style),
                      ),
                      textDirection: Directionality.of(context),
                      textScaler: MediaQuery.textScalerOf(context),
                      maxLines: 1,
                    )..layout();
                    final width = painter.width;
                    painter.dispose();
                    return width;
                  }

                  // The mark with its room, and a pixel over for a measure
                  // rounded down.
                  final needs =
                      16 +
                      5 +
                      widthOf(label.data!, label.style) +
                      Space.sm +
                      widthOf(who, small) +
                      (time.isEmpty ? 0 : Space.sm + widthOf(time, small)) +
                      1;
                  if (needs > box.maxWidth) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [mark, label]),
                        Text(
                          [
                            ...tags,
                            // "3:05 PM" stays whole at a line's end.
                            if (time.isNotEmpty) time.replaceAll(' ', '\u00A0'),
                          ].join(' · '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: small,
                        ),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      mark,
                      label,
                      const SizedBox(width: Space.sm),
                      Expanded(
                        child: Text(
                          who,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: small,
                        ),
                      ),
                      if (time.isNotEmpty) ...[
                        const SizedBox(width: Space.sm),
                        Text(time, style: small),
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: 6),
              Text(
                value.question,
                style: TextStyle(
                  fontFamily: AppFonts.body,
                  fontWeight: AppFonts.bold,
                  fontSize: 18,
                  height: 23 / 18,
                  color: ink,
                ),
              ),
              if (voting != null) ...[
                const SizedBox(height: 4),
                Text(voting, style: small),
              ],
              if (each != null) Text(each, style: small),
              const SizedBox(height: 4),
              // By points, high to low, on a ranked poll (#178).
              for (final option in value.resultOrder)
                _OptionRow(
                  poll: value,
                  option: option,
                  chosen: !ranked && mine.contains(option.id),
                  place: myRanking.contains(option.id)
                      ? myRanking.indexOf(option.id) + 1
                      : null,
                  leading: leaders.contains(option.id),
                  // Grays the other bars once there's a result (#53).
                  decided: leaders.isNotEmpty,
                  onCoral: widget.mine,
                  bubbleInk: widget.mine ? ink : null,
                  bubbleFill: widget.bubbleColor,
                  onTap: cantVote
                      ? null
                      : ranked
                      ? rank
                      : perPlayer
                      ? () => unawaited(
                          _votePlayers(
                            context,
                            value,
                            myPlayers,
                            players,
                            playerVotes,
                            option.id,
                          ),
                        )
                      : () => unawaited(
                          _vote(context, ref, value, mine, option.id),
                        ),
                  onShowVoters: !showsVoters
                      ? null
                      : () => unawaited(
                          _showVoters(context, value, optionId: option.id),
                        ),
                ),
              // Ranked (#178): the sheet to put every option in order, or
              // change my order, as a button under the options, where it's
              // easy to find (a tap on an option opens it too).
              if (ranked && !cantVote) ...[
                const SizedBox(height: Space.sm),
                OutlinedButton(
                  onPressed: rank,
                  child: Text(
                    rankedVote ? l10n.pollChangeRanking : l10n.pollRank,
                  ),
                ),
                const SizedBox(height: Space.xs),
              ],
              // The footer, on a rule: how many voted, then the links.
              const SizedBox(height: 6),
              Container(height: 1.5, color: rule),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: Space.sm,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(
                        [voted, ?status].join(' · '),
                        style: small.copyWith(fontSize: 16),
                      ),
                    ),
                    Wrap(
                      spacing: 4,
                      children: [
                        // Even before anyone votes: it lists who hasn't
                        // (POLL-3).
                        if (showsVoters)
                          TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            onPressed: () =>
                                unawaited(_showVoters(context, value)),
                            child: Text(l10n.pollSeeVotes, style: link),
                          ),
                        if (canClose)
                          TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            onPressed: () =>
                                unawaited(_close(context, ref, value)),
                            child: Text(l10n.pollClose, style: link),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _vote(
    BuildContext context,
    WidgetRef ref,
    Poll poll,
    Set<String> mine,
    String optionId,
  ) async {
    final uid = ref.read(authUserProvider).value?.uid;
    if (uid == null) return;
    final l10n = AppLocalizations.of(context);
    final bell = ref.read(bellClearerProvider);
    final next = toggledVote(mine, optionId, allowMultiple: poll.allowMultiple);
    try {
      await ref.read(pollRepositoryProvider).setVote(poll, UserId(uid), next);
      unawaited(bell.clear(BellTarget.poll(poll.id)));
    } on AppFailure catch (e) {
      if (!context.mounted) return;
      // Refused by the rules: it closed while this screen showed it open.
      showAppSnackBar(
        context,
        e is PermissionDenied ? l10n.pollVoteClosed : l10n.pollVoteFailed,
      );
    }
  }

  /// Votes for all of [players], my players, on a one-vote-per-player poll
  /// (#96): what tapping [optionId] does to their votes ([current], as
  /// shown), sent for the ones it changes. Where it would change a vote
  /// another guardian cast ([votes] are the server's, with who cast them),
  /// it asks first, saying whose and what, and that they'll be told.
  Future<void> _votePlayers(
    BuildContext context,
    Poll poll,
    List<Player> players,
    Map<PlayerId, Set<String>> current,
    Map<PlayerId, PlayerPollVote> votes,
    String optionId,
  ) async {
    final uid = ref.read(authUserProvider).value?.uid;
    if (uid == null) return;
    final l10n = AppLocalizations.of(context);
    final next = playerVotesAfterTap(
      current,
      [for (final p in players) p.id],
      optionId,
      allowMultiple: poll.allowMultiple,
    );
    final bell = ref.read(bellClearerProvider);
    final changes = {
      for (final MapEntry(:key, :value) in next.entries)
        if (!_same(value, current[key] ?? const {})) key: value,
    };
    if (changes.isEmpty) return;
    final replaced = replacedVotes(votes, changes, uid);
    if (replaced.isNotEmpty &&
        !await _confirmReplace(context, poll, players, replaced, votes)) {
      return;
    }
    if (!mounted) return;
    _pendingTimer?.cancel();
    setState(() => _pending = {...current, ...changes});
    try {
      await ref.read(pollRepositoryProvider).setPlayerVotes(poll, changes);
      unawaited(bell.clear(BellTarget.poll(poll.id)));
      // Should the server's votes come back otherwise (someone voted at
      // the same moment), they show anyway, a moment later.
      _pendingTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => _pending = null);
      });
    } on AppFailure catch (e) {
      if (!mounted) return;
      setState(() => _pending = null);
      if (!context.mounted) return;
      // Refused: it closed while this screen showed it open.
      showAppSnackBar(
        context,
        e is PermissionDenied ? l10n.pollVoteClosed : l10n.pollVoteFailed,
      );
    }
  }

  /// Opens the ranking sheet of a ranked poll (#178) from [mine], my
  /// ranking (empty if I haven't one), and votes what it returns: a
  /// ranking, or none to take the vote back. On a one-vote-per-player poll
  /// it's for all of [players], my players, whose rankings are
  /// [rankings] as shown; where it would change a ranking another
  /// guardian cast ([votes] are the server's), it asks first, as a tap
  /// does on other polls.
  Future<void> _rank(
    BuildContext context,
    Poll poll, {
    required List<String> mine,
    required bool voted,
    required List<Player> players,
    required Map<PlayerId, List<String>> rankings,
    required Map<PlayerId, PlayerPollVote> votes,
  }) async {
    final uid = ref.read(authUserProvider).value?.uid;
    if (uid == null) return;
    final l10n = AppLocalizations.of(context);
    final bell = ref.read(bellClearerProvider);
    final ranking = await showRankPoll(
      context,
      poll: poll,
      // Where my players' rankings differ, the first one's.
      initial: mine.isNotEmpty
          ? mine
          : rankings.values.where((r) => r.isNotEmpty).firstOrNull ?? const [],
      voted: voted,
      votingFor: poll.perPlayer
          ? l10n.pollVotingFor(
              joinAnd(l10n, [for (final p in players) p.firstName]),
            )
          : null,
    );
    if (ranking == null || !context.mounted) return;
    void failed(AppFailure e) => showAppSnackBar(
      context,
      // Refused: it closed while this screen showed it open.
      e is PermissionDenied ? l10n.pollVoteClosed : l10n.pollVoteFailed,
    );
    if (!poll.perPlayer) {
      try {
        await ref
            .read(pollRepositoryProvider)
            .setVote(poll, UserId(uid), ranking);
        unawaited(bell.clear(BellTarget.poll(poll.id)));
      } on AppFailure catch (e) {
        if (context.mounted) failed(e);
      }
      return;
    }
    final changes = {
      for (final p in players)
        if (!sameRanking(rankings[p.id] ?? const [], ranking)) p.id: ranking,
    };
    if (changes.isEmpty) return;
    final replaced = replacedRankings(votes, [...changes.keys], ranking, uid);
    if (replaced.isNotEmpty &&
        !await _confirmReplace(context, poll, players, replaced, votes)) {
      return;
    }
    if (!mounted) return;
    _pendingTimer?.cancel();
    setState(() => _pendingRanking = {...rankings, ...changes});
    try {
      await ref.read(pollRepositoryProvider).setPlayerVotes(poll, changes);
      unawaited(bell.clear(BellTarget.poll(poll.id)));
      // Should the server's come back otherwise, they show anyway.
      _pendingTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => _pendingRanking = null);
      });
    } on AppFailure catch (e) {
      if (!mounted) return;
      setState(() => _pendingRanking = null);
      if (context.mounted) failed(e);
    }
  }

  /// "Replace Phil's vote?" (#96): whose votes for which players my vote
  /// changes, and that they'll be told. On a ranked poll (#178) each line
  /// gives their ranking from [votes]. True to go ahead.
  Future<bool> _confirmReplace(
    BuildContext context,
    Poll poll,
    List<Player> players,
    List<ReplacedVote> replaced,
    Map<PlayerId, PlayerPollVote> votes,
  ) {
    final l10n = AppLocalizations.of(context);
    final roster = ref.read(rosterProvider(groupId)).value ?? const [];
    String nameOf(String uid) =>
        roster.where((m) => m.uid.value == uid).firstOrNull?.displayName ??
        l10n.formerMember;
    String first(String name) => name.trim().split(RegExp(r'\s+')).first;
    String answerOf(Set<String> ids) => joinAnd(l10n, [
      for (final o in poll.options)
        if (ids.contains(o.id)) o.text,
    ]);
    String playerOf(PlayerId id) =>
        players.where((p) => p.id == id).firstOrNull?.firstName ??
        l10n.pollFormerPlayer;
    final voters = {for (final r in replaced) r.uid};
    final takingBack = replaced.every((r) => r.after.isEmpty);
    final who = first(nameOf(voters.first));
    return showConfirmDialog(
      context,
      title: switch ((voters.length == 1, takingBack)) {
        (true, false) => l10n.pollReplaceTitle(who),
        (true, true) => l10n.pollTakeBackTitle(who),
        (false, false) => l10n.pollReplaceTitleMany,
        (false, true) => l10n.pollTakeBackTitleMany,
      },
      message: [
        for (final r in replaced)
          if (poll.ranked)
            l10n.pollRankedReplaceLine(
              nameOf(r.uid),
              playerOf(r.playerId),
              rankingText(poll, votes[r.playerId]?.ranking ?? [...r.before]),
            )
          else
            l10n.pollReplaceLine(
              nameOf(r.uid),
              answerOf(r.before),
              playerOf(r.playerId),
            ),
        l10n.pollReplaceNotice,
      ].join('\n'),
      confirmLabel: takingBack
          ? l10n.pollTakeBackAction
          : l10n.pollReplaceAction,
      cancelLabel: l10n.cancel,
    );
  }

  Future<void> _showVoters(
    BuildContext context,
    Poll poll, {
    String? optionId,
  }) => showAdaptiveSheet<void>(
    context,
    // Seeing the votes is what "the poll closed" and "your vote was
    // replaced" lead to, so it clears them from the bell (#222).
    builder: (_) => ClearsBell(
      target: BellTarget.poll(poll.id),
      child: PollVotersSheet(poll: poll, optionId: optionId),
    ),
  );

  Future<void> _close(BuildContext context, WidgetRef ref, Poll poll) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showConfirmDialog(
      context,
      title: l10n.pollCloseTitle,
      message: l10n.pollCloseBody,
      confirmLabel: l10n.pollClose,
      cancelLabel: l10n.cancel,
    );
    if (!ok) return;
    try {
      await ref.read(pollRepositoryProvider).closePoll(poll.id);
    } on AppFailure {
      if (context.mounted) showAppSnackBar(context, l10n.pollCloseFailed);
    }
  }
}

/// Whether [a] and [b] are the same choices.
bool _same(Set<String> a, Set<String> b) =>
    a.length == b.length && a.containsAll(b);

/// A ranking's options in its order, 1st place first (#178): "Sunday,
/// Saturday, Friday".
String rankingText(Poll poll, List<String> ranking) {
  final textOf = {for (final o in poll.options) o.id: o.text};
  return [for (final id in ranking) ?textOf[id]].join(', ');
}

/// When a poll closes, short: "5:00 PM" today, "Fri 5:00 PM" this week,
/// "Fri, Oct 23 5:00 PM" further out; in the viewer's [zone] (SET-7).
String closesLabel(
  AppLocalizations l10n,
  DateTime at,
  DateTime now, {
  String? zone,
}) {
  final local = wallClockIn(zone, at);
  final wallNow = wallClockIn(zone, now);
  // UTC dates, so a day that's 23 hours long here still counts as one.
  final today = DateTime.utc(wallNow.year, wallNow.month, wallNow.day);
  final day = DateTime.utc(local.year, local.month, local.day);
  final days = day.difference(today).inDays;
  final format = days == 0
      ? DateFormat.jm(l10n.localeName)
      : days > 0 && days < 7
      ? DateFormat.E(l10n.localeName).add_jm()
      : DateFormat.MMMEd(l10n.localeName).add_jm();
  return format.format(local);
}

/// One option (SPEC §7.3): an 18 px ring (filled, with a check, for my
/// choice), the text, the votes and share on the right (which show who
/// chose it), and a 6 px bar under it filled to its share of voters. On my
/// coral bubble ([onCoral]) it's all in ink.
///
/// Where it can't be voted in ([onTap] null: closed, an archived team, a
/// super admin viewing), it reads as a result, not a choice (#53): no ring,
/// only a plain check for my choice, and no ripple or focus. On a closed
/// poll the most votes ([leading]) get a trophy after the text and keep
/// their mint bar, while the others' bars go gray ([decided]).
///
/// On a ranked poll (#178) it shows the option's points, its bar filled to
/// its share of the most it could get, and in the ring my [place] for it;
/// a tap opens the ranking sheet rather than picking it.
class _OptionRow extends StatelessWidget {
  const new({
    required this.poll,
    required this.option,
    required this.chosen,
    required this.leading,
    required this.decided,
    required this.onTap,
    required this.onShowVoters,
    this.place,
    this.onCoral = false,
    this.bubbleInk,
    this.bubbleFill,
  });

  /// On my bubble: its text color, and its fill (null for coral).
  final Color? bubbleInk;
  final Color? bubbleFill;

  final Poll poll;
  final PollOption option;
  final bool chosen;

  /// On a ranked poll (#178), where I ranked it, 1 being first; null if I
  /// haven't ranked.
  final int? place;

  /// Ahead once the poll has closed.
  final bool leading;

  /// The poll closed with votes: the bars of options not [leading] go gray.
  final bool decided;
  final bool onCoral;
  final VoidCallback? onTap;

  /// Who chose this option (POLL-3); null on anonymous polls.
  final VoidCallback? onShowVoters;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final ranked = poll.ranked;
    // Ranked (#178): points, and their share of the most it could get.
    final share = ranked
        ? poll.pointShareOf(option.id)
        : poll.shareOf(option.id);
    final votes = poll.votesFor(option.id);
    final points = poll.pointsFor(option.id);
    final mark = place;
    final ink = onCoral ? bubbleInk ?? c.inkOn(c.you) : c.textPrimary;
    final track = onCoral ? ink.withValues(alpha: 0.18) : c.cardTrack;
    final locked = onTap == null;
    // The winner's bar stays mint; once decided, the rest go quiet gray.
    final fill = decided && !leading
        ? (onCoral
              ? ink.withValues(alpha: 0.35)
              : c.textMuted.withValues(alpha: 0.45))
        : onCoral
        ? ink
        : c.mint.face;
    final shape = poll.allowMultiple ? BoxShape.rectangle : BoxShape.circle;
    final radius = poll.allowMultiple ? BorderRadius.circular(5) : null;
    // My place for it on a ranked poll (#178), drawn at a fixed size (12,
    // #132; 11 before), in its 18 px ring: the row's label says it in
    // words.
    Widget placeNumber(Color color) => Center(
      child: Text(
        '$mark',
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontFamily: AppFonts.body,
          fontWeight: AppFonts.bold,
          fontSize: TypeScale.label,
          height: 1,
          color: color,
        ),
      ),
    );
    final marker = locked
        // Nothing to pick: my choice's plain check (or my place), else the
        // ring's room, so the options still line up.
        ? SizedBox.square(
            dimension: 18,
            child: mark != null
                ? placeNumber(ink)
                : chosen
                ? Icon(AppIcons.check, size: 18, weight: 800, color: ink)
                : null,
          )
        : mark != null
        // My place in the filled ring.
        ? Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(color: ink, shape: BoxShape.circle),
            child: placeNumber(onCoral ? bubbleFill ?? c.you.face : c.surface),
          )
        : Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              color: chosen ? ink : null,
              border: Border.all(color: ink, width: 2),
              shape: shape,
              borderRadius: radius,
            ),
            child: chosen
                ? Icon(
                    AppIcons.check,
                    size: 13,
                    weight: 800,
                    color: onCoral ? bubbleFill ?? c.you.face : c.surface,
                  )
                : null,
          );
    final percent = (share * 100).round();
    final count = Text(
      ranked
          ? l10n.pollOptionPoints(points)
          : l10n.pollOptionVotesShare(votes, (share * 100).round()),
      style: TextStyle(
        fontFamily: AppFonts.body,
        fontWeight: AppFonts.reading,
        fontSize: 16,
        height: 25 / 16,
        color: ink,
      ),
    );
    final yourPlace = mark == null
        ? null
        : l10n.pollYourPlace(mark, poll.options.length);
    return Semantics(
      button: !locked,
      // A result says the choice in words: "Saturday, 8 votes, 73%, your
      // choice, most votes" (#53); a ranked one, "Saturday, 14 points, you
      // ranked it 1 of 4, most points" (#178), and opens the ranking
      // sheet rather than being picked.
      selected: locked || ranked ? null : chosen,
      label: ranked
          ? [
              option.text,
              l10n.pollOptionPoints(points),
              ?yourPlace,
              if (leading) l10n.pollMostPoints,
            ].join(', ')
          : locked
          ? [
              option.text,
              l10n.pollOptionVotes(votes),
              l10n.pollSharePercent(percent),
              if (chosen) l10n.pollYourChoice,
              if (leading) l10n.pollMostVotes,
            ].join(', ')
          : '${option.text}, ${l10n.pollOptionVotes(votes)}',
      // The label replaces the row's own semantics, so it carries the
      // actions too, or screen readers couldn't vote.
      excludeSemantics: true,
      onTap: onTap,
      onLongPress: onShowVoters,
      child: FocusRingInk(
        onTap: onTap,
        radius: BorderRadius.circular(8),
        child: GestureDetector(
          onLongPress: onShowVoters,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // The count at its own width, so the option's text has
                  // the rest of the row; never over half of it, so big text
                  // wraps the count rather than overflowing.
                  LayoutBuilder(
                    builder: (context, box) {
                      // With large text the count goes under the option,
                      // so the option has the row and no word is split
                      // (#53); otherwise it's beside it, never over half.
                      final under =
                          MediaQuery.textScalerOf(context).scale(1) > 1.5;
                      final countBox = BoxConstraints(
                        maxWidth: under
                            ? box.maxWidth - 26
                            : (box.maxWidth / 2).clamp(48.0, double.infinity),
                      );
                      final text = Text.rich(
                        TextSpan(
                          text: option.text,
                          children: [
                            // The most votes, right after the text; the
                            // space lets it wrap rather than split a word.
                            if (leading) ...[
                              const TextSpan(text: ' '),
                              WidgetSpan(
                                alignment: PlaceholderAlignment.middle,
                                child: Icon(
                                  AppIcons.trophy,
                                  size: 16,
                                  fill: 1,
                                  color: ink,
                                ),
                              ),
                            ],
                          ],
                        ),
                        maxLines: under ? 3 : 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppFonts.body,
                          fontWeight: chosen || leading
                              ? AppFonts.bold
                              : AppFonts.reading,
                          fontSize: 16,
                          height: 22 / 16,
                          color: ink,
                        ),
                      );
                      final votes = switch (onShowVoters) {
                        // Its own tap target: the count shows who chose
                        // it, the rest of the row votes.
                        final show? => Tooltip(
                          message: l10n.pollSeeWhoChose(option.text),
                          child: InkWell(
                            onTap: show,
                            borderRadius: BorderRadius.circular(Corners.chip),
                            child: ConstrainedBox(
                              constraints: countBox.copyWith(
                                minHeight: 36,
                                minWidth: 48,
                              ),
                              child: Align(
                                alignment: under
                                    ? AlignmentDirectional.centerStart
                                    : Alignment.center,
                                widthFactor: 1,
                                child: count,
                              ),
                            ),
                          ),
                        ),
                        null => ConstrainedBox(
                          constraints: countBox,
                          child: count,
                        ),
                      };
                      if (under) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                marker,
                                const SizedBox(width: 8),
                                Expanded(child: text),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                start: 26,
                              ),
                              child: votes,
                            ),
                          ],
                        );
                      }
                      return Row(
                        children: [
                          marker,
                          const SizedBox(width: 8),
                          Expanded(child: text),
                          const SizedBox(width: Space.sm),
                          votes,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 26),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: SizedBox(
                        height: 6,
                        child: ColoredBox(
                          color: track,
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: FractionallySizedBox(
                              widthFactor: share.clamp(0, 1),
                              heightFactor: 1,
                              child: ColoredBox(color: fill),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
