import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/widgets/avatar.dart';
import 'package:battleplan/core/widgets/skeleton.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/players/application/providers.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/polls/application/providers.dart';
import 'package:battleplan/features/polls/domain/poll.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Who chose each option, or just [optionId] when an option was tapped, and
/// who hasn't voted yet (POLL-3). Only for polls that aren't anonymous, and
/// for super admins on anonymous ones too (#177); the rules refuse the read
/// otherwise. On a one-vote-per-player poll (#96), the players, each with
/// who voted for them. On a ranked poll (#178), each voter (or player) once,
/// with their ranking under the name ("1. Storm · 2. Thunder · 3.
/// Lightning"); from an option's points, the option and its points head
/// the list, which is ordered by where each ranked it, best first.
class PollVotersSheet extends ConsumerWidget {
  const new({required this.poll, this.optionId, super.key});

  final Poll poll;

  /// The option tapped, or null for every option.
  final String? optionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (poll.perPlayer) return _PlayerVoters(poll: poll, optionId: optionId);
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final votes = ref.watch(pollVotesProvider(poll.id));
    final roster = ref.watch(rosterProvider(poll.groupId)).value ?? const [];
    Membership? memberOf(String uid) =>
        roster.where((m) => m.uid == UserId(uid)).firstOrNull;
    String nameOf(String uid) =>
        memberOf(uid)?.nameWithPlayers ?? l10n.formerMember;

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(
        Space.lg,
        Space.lg,
        Space.lg,
        Space.xs,
      ),
      child: Text(text, style: theme.textTheme.titleSmall),
    );
    Widget person(String uid, {String? ranking}) => ListTile(
      dense: true,
      // Initials from the name alone, not "A#" from "Andy Dunn #12".
      leading: Avatar(
        name: memberOf(uid)?.displayName ?? nameOf(uid),
        colorKey: uid,
        color: memberOf(uid)?.avatarColor,
        size: 32,
      ),
      title: Text(nameOf(uid)),
      subtitle: ranking == null ? null : Text(ranking),
    );

    final list = votes.value;
    if (list == null) {
      // Lists load with skeleton rows, not spinners (SPEC §7.5).
      return const SkeletonList(rows: 3);
    }
    final voted = {for (final v in list) v.uid};
    final notVoted = [
      for (final m in roster)
        // A read-only member can't (TEAM-18), so nobody's waiting on them.
        if (!voted.contains(m.uid.value) && !m.isReadOnly) m.uid.value,
    ];
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: Space.lg),
      children: [
        heading(rankedHeading(l10n, poll, optionId) ?? l10n.pollVotesTitle),
        // Ranked (#178): each person once, with their ranking.
        if (poll.ranked)
          for (final v in byPlace(list, (v) => v.ranking, optionId))
            person(v.uid, ranking: rankingLine(l10n, poll, v.ranking))
        else
          for (final option in poll.options)
            if (optionId == null || option.id == optionId)
              if (list.where((v) => v.optionIds.contains(option.id)).toList()
                  case final chose) ...[
                heading(
                  '${option.text} · ${l10n.pollOptionVotes(chose.length)}',
                ),
                for (final v in chose) person(v.uid),
              ],
        if (notVoted.isNotEmpty) ...[
          heading('${l10n.pollNotVoted} · ${notVoted.length}'),
          for (final uid in notVoted) person(uid),
        ],
      ],
    );
  }
}

/// Who chose each option on a one-vote-per-player poll (#96): each player
/// ("Luke #7") with who voted for them ("Voted by Claire Dunphy"), then
/// the roster's players with no vote yet.
class _PlayerVoters extends ConsumerWidget {
  const new({required this.poll, this.optionId});

  final Poll poll;
  final String? optionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final votes = ref.watch(pollPlayerVotesProvider(poll.id));
    final players = ref.watch(playersProvider(poll.groupId)).value ?? const [];
    final roster = ref.watch(rosterProvider(poll.groupId)).value ?? const [];
    Player? playerOf(PlayerId id) =>
        players.where((p) => p.id == id).firstOrNull;
    String voterName(String uid) =>
        roster.where((m) => m.uid == UserId(uid)).firstOrNull?.displayName ??
        l10n.formerMember;

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(
        Space.lg,
        Space.lg,
        Space.lg,
        Space.xs,
      ),
      child: Text(text, style: theme.textTheme.titleSmall),
    );
    Widget player(PlayerId id, {String? votedBy, String? ranking}) {
      final p = playerOf(id);
      final name = p?.label ?? l10n.pollFormerPlayer;
      final lines = [if (votedBy != null) l10n.pollVotedBy(votedBy), ?ranking];
      return ListTile(
        dense: true,
        leading: Avatar(
          name: p?.displayName ?? name,
          colorKey: id.value,
          size: 32,
        ),
        title: Text(name),
        subtitle: lines.isEmpty ? null : Text(lines.join('\n')),
      );
    }

    final list = votes.value;
    if (list == null) {
      // Lists load with skeleton rows, not spinners (SPEC §7.5).
      return const SkeletonList(rows: 3);
    }
    final voted = {
      for (final v in list)
        if (v.optionIds.isNotEmpty) v.playerId,
    };
    final notVoted = [
      for (final p in players)
        if (!voted.contains(p.id)) p.id,
    ];
    // In roster order, then any who left the roster.
    int order(PlayerPollVote v) {
      final i = players.indexWhere((p) => p.id == v.playerId);
      return i < 0 ? players.length : i;
    }

    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: Space.lg),
      children: [
        heading(rankedHeading(l10n, poll, optionId) ?? l10n.pollVotesTitle),
        // Ranked (#178): each player once, in roster order (or by where
        // they ranked the option tapped), with their ranking.
        if (poll.ranked)
          for (final v in byPlace(
            [...list.where((v) => v.optionIds.isNotEmpty)]
              ..sort((a, b) => order(a) - order(b)),
            (v) => v.ranking,
            optionId,
          ))
            player(
              v.playerId,
              votedBy: voterName(v.uid),
              ranking: rankingLine(l10n, poll, v.ranking),
            )
        else
          for (final option in poll.options)
            if (optionId == null || option.id == optionId)
              if (list.where((v) => v.optionIds.contains(option.id)).toList()
                    ..sort((a, b) => order(a) - order(b))
                  case final chose) ...[
                heading(
                  '${option.text} · ${l10n.pollOptionVotes(chose.length)}',
                ),
                for (final v in chose)
                  player(v.playerId, votedBy: voterName(v.uid)),
              ],
        if (notVoted.isNotEmpty) ...[
          heading('${l10n.pollNotVoted} · ${notVoted.length}'),
          for (final id in notVoted) player(id),
        ],
      ],
    );
  }
}

/// The heading of a ranked poll's list from an option's points (#178):
/// "Storm · 14 points". Null otherwise.
String? rankedHeading(AppLocalizations l10n, Poll poll, String? optionId) {
  if (!poll.ranked || optionId == null) return null;
  final option = poll.options.where((o) => o.id == optionId).firstOrNull;
  if (option == null) return null;
  return '${option.text} · ${l10n.pollOptionPoints(poll.pointsFor(optionId))}';
}

/// A ranking as a line (#178), 1st place first: "1. Storm · 2. Thunder · 3.
/// Lightning".
String rankingLine(AppLocalizations l10n, Poll poll, List<String> ranking) {
  final textOf = {for (final o in poll.options) o.id: o.text};
  return [
    for (final (i, id) in ranking.indexed)
      if (textOf[id] case final text?) l10n.pollRankPlace(i + 1, text),
  ].join(' · ');
}

/// [votes] in their order, or, from an option's points ([optionId]), by
/// where each ranked it, best first; a stable sort, so ties keep their
/// order (#178).
List<T> byPlace<T>(
  List<T> votes,
  List<String> Function(T) ranking,
  String? optionId,
) {
  if (optionId == null) return votes;
  int place(T v) {
    final i = ranking(v).indexOf(optionId);
    return i < 0 ? 1 << 20 : i;
  }

  final indexed = [...votes.indexed]
    ..sort((a, b) {
      final by = place(a.$2).compareTo(place(b.$2));
      return by != 0 ? by : a.$1.compareTo(b.$1);
    });
  return [for (final (_, v) in indexed) v];
}
