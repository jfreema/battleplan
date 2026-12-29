import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/widgets/confirm_dialog.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/core/widgets/system_bar.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/groups.dart';
import 'package:battleplan/features/players/application/providers.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/players/domain/player_details.dart';
import 'package:battleplan/features/players/domain/roster_parser.dart';
import 'package:battleplan/features/players/presentation/date_of_birth_field.dart';
import 'package:battleplan/features/players/presentation/player_dialogs.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The page's margins: 20 px, the title's (SPEC §7.3), and 14 under it.
const _padding = EdgeInsets.fromLTRB(Space.page, 14, Space.page, Space.xl);

/// PLAYER-1 and PLAYER-4 at `/g/:groupId/players/add`. Admins add one
/// player (name, number, and date of birth) or paste a list with one
/// player per line, and are told of anyone the team has already (#236).
/// Parents, guardians, and adult players link themselves later by claiming
/// the player (PLAYER-3). Members add a player with how they're linked ("I
/// am this player" or their parent or guardian), pending until an admin
/// approves it.
class AddPlayersScreen extends ConsumerStatefulWidget {
  const new({required this.groupId, super.key});

  final GroupId groupId;

  @override
  ConsumerState<AddPlayersScreen> createState() => _AddPlayersScreenState();
}

class _AddPlayersScreenState extends ConsumerState<AddPlayersScreen> {
  final _name = TextEditingController();
  final _number = TextEditingController();
  final _paste = TextEditingController();
  bool _pasting = false;
  bool _saving = false;

  /// The pasted players against the team's (#236), as last shown.
  late ({
    List<NewPlayer> fresh,
    List<NewPlayer> onTeam,
    List<NewPlayer> waiting,
  })
  _check;

  /// The single player's date of birth (PLAYER-12), or null.
  DateTime? _dob;

  @override
  void dispose() {
    for (final c in [_name, _number, _paste]) {
      c.dispose();
    }
    super.dispose();
  }

  List<NewPlayer> _single() => [
    NewPlayer(
      name: _name.text.trim(),
      jerseyNumber: _number.text.trim().isEmpty ? null : _number.text.trim(),
      dateOfBirth: _dob == null ? null : formatDateOfBirth(_dob!),
    ),
  ];

  /// Back to where Add players was opened from. Opened from a link or a
  /// reload there's nothing to go back to, so the Team tab's roster, where
  /// the new players are, instead of go_router's "There is nothing to pop"
  /// (found 2026-11-10 adding players on a reloaded page).
  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/g/${widget.groupId.value}/team');
    }
  }

  /// Adds the one player, asking first when the team has one by that name
  /// (#236): on the roster, or a member's, waiting to be approved. Two
  /// players can share a name, so it's a question.
  Future<void> _addOne(List<Player> players, List<Player> pending) async {
    final l10n = AppLocalizations.of(context);
    final one = _single();
    final there = checkRoster(one, players: players, pending: pending);
    final name = one.single.name;
    if (there.fresh.isEmpty) {
      final onTeam = there.onTeam.isNotEmpty;
      final ok = await showConfirmDialog(
        context,
        title: onTeam
            ? l10n.playerOnTeamTitle(name)
            : l10n.playerWaitingTitle(name),
        message: onTeam ? l10n.playerOnTeamBody : l10n.playerWaitingBody,
        confirmLabel: l10n.addAnyway,
        cancelLabel: l10n.cancel,
      );
      if (!ok || !mounted) return;
    }
    await _add(one);
  }

  /// Adds [players]; [skipped] are pasted lines that couldn't be read,
  /// listed with how many were added (PLAYER-1), and with the names left
  /// out as the team has them ([onTeam], [waiting]; #236).
  Future<void> _add(
    List<NewPlayer> players, {
    List<String> skipped = const [],
    List<String> onTeam = const [],
    List<String> waiting = const [],
  }) async {
    final l10n = AppLocalizations.of(context);
    if (players.isEmpty || players.any((p) => p.name.isEmpty)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.playerNameRequired)));
      return;
    }
    setState(() => _saving = true);
    try {
      final added = await ref
          .read(playerRepositoryProvider)
          .addPlayers(widget.groupId, players);
      if (!mounted) return;
      if (skipped.isEmpty) {
        showAppSnackBar(context, l10n.playersAddedCount(added));
      } else {
        await AddResultsScreen.show(
          context,
          title: l10n.playersAddedTitle,
          sections: [
            ResultSection(l10n.resultsSummary, [
              l10n.playersAddedCount(added),
            ], counted: false),
            ResultSection(l10n.resultsOnTeam, onTeam),
            ResultSection(l10n.resultsWaiting, waiting),
            ResultSection(l10n.linesSkipped, skipped, problem: true),
          ],
        );
      }
      if (mounted) _leave();
    } on AppFailure catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(switch (e) {
            RateLimited() => l10n.signInRateLimited,
            InvalidInput(message: 'too-many-players') => l10n.tooManyPlayers(
              ref.read(teamPlayersMaxProvider(widget.groupId)),
            ),
            InvalidInput() => l10n.tooManyRosterLines(
              Limits.pastedRosterLinesMax,
            ),
            PermissionDenied(message: 'team-archived') => l10n.teamArchived,
            PermissionDenied() => l10n.notAllowed,
            Offline() => l10n.signInOffline,
            _ => l10n.errorAddPlayers,
          }),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// A member's player, pending until an admin approves (PLAYER-4).
  Future<void> _propose(ProposedPlayer p) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _saving = true);
    try {
      final status = await ref
          .read(playerRepositoryProvider)
          .proposePlayer(
            widget.groupId,
            name: p.name,
            relation: p.relation,
            title: p.title,
            jerseyNumber: p.jerseyNumber,
            dateOfBirth: p.dateOfBirth,
          );
      if (!mounted) return;
      showAppSnackBar(
        context,
        status == PlayerStatus.pending ? l10n.playerProposed : l10n.playerAdded,
      );
      _leave();
    } on AppFailure catch (e) {
      if (mounted) {
        showAppSnackBar(
          context,
          playerRequestFailure(
            l10n,
            e,
            playersMax: ref.read(teamPlayersMaxProvider(widget.groupId)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ReadOnlyPage.showsOn(ref, widget.groupId)) return const ReadOnlyPage();
    final l10n = AppLocalizations.of(context);
    // The app's frame (#14, 2026-11-16; it had a plain bar), back to the
    // Team tab, or to the event whose RSVP section opened it.
    final back = backLabelFrom(context, l10n.tabTeam);
    final teamAdmin =
        ref.watch(myMembershipProvider(widget.groupId))?.isAdmin ?? false;
    final superAdmin = ref.watch(authUserProvider).value?.isSuperAdmin ?? false;
    if (!teamAdmin && !superAdmin) {
      final me = ref.watch(authUserProvider).value?.uid;
      // A member is a player at most once per team, counting a claim or
      // player of their own still waiting for an admin (PLAYER-3).
      final canBeSelf =
          me != null &&
          canStillBeAPlayer(
            UserId(me),
            links:
                ref.watch(guardianLinksProvider(widget.groupId)).value ??
                const [],
            requests:
                ref.watch(myGuardianRequestsProvider(widget.groupId)).value ??
                const [],
            pendingPlayers:
                ref.watch(myPendingPlayersProvider(widget.groupId)).value ??
                const [],
          );
      return GumdropScaffold(
        maxWidth: 560,
        title: l10n.addPlayer,
        backLabel: back,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: _padding.aboveSystemBar(context),
              children: [
                ProposePlayerForm(
                  canBeSelf: canBeSelf,
                  saving: _saving,
                  onSubmit: (p) => unawaited(_propose(p)),
                ),
              ],
            ),
          ),
        ),
      );
    }
    // Who the team has already (#236). Admins read the players waiting to
    // be approved too (PLAYER-4). Nothing is added until both are known, or
    // can't be.
    final roster = ref.watch(playersProvider(widget.groupId));
    final asked = ref.watch(pendingPlayersProvider(widget.groupId));
    bool unknown(AsyncValue<List<Player>> v) =>
        v.isLoading && !v.hasValue && !v.hasError;
    final busy = _saving || unknown(roster) || unknown(asked);
    final onRoster = roster.value ?? const <Player>[];
    final pending = asked.value ?? const <Player>[];
    final parsed = parsePastedRoster(_paste.text);
    // Each player joins the roster as they're added, so until all of them
    // are, the page keeps what it said when the button was tapped.
    if (!_saving) {
      _check = checkRoster(parsed.players, players: onRoster, pending: pending);
    }
    final check = _check;
    String names(List<NewPlayer> players) =>
        players.map((p) => p.name).join(', ');
    // Up to 200 lines (PLAYER-1).
    final tooManyLines = parsed.lines > Limits.pastedRosterLinesMax;
    return GumdropScaffold(
      maxWidth: 560,
      title: l10n.addPlayers,
      backLabel: back,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: _padding.aboveSystemBar(context),
            children: [
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: false, label: Text(l10n.addOnePlayer)),
                  ButtonSegment(value: true, label: Text(l10n.pasteAList)),
                ],
                selected: {_pasting},
                showSelectedIcon: false,
                onSelectionChanged: (s) => setState(() => _pasting = s.first),
              ),
              const SizedBox(height: Space.xl),
              if (!_pasting) ...[
                TextField(
                  controller: _name,
                  maxLength: 60,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: l10n.playerNameLabel,
                    counterText: '',
                  ),
                ),
                const SizedBox(height: Space.md),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SizedBox(
                    width: 110,
                    child: TextField(
                      controller: _number,
                      maxLength: 4,
                      decoration: InputDecoration(
                        labelText: l10n.jerseyNumberLabel,
                        counterText: '',
                      ),
                    ),
                  ),
                ),
                // Kept in the player's details, not on the roster
                // (PLAYER-12). Super admins see details but don't set
                // them, so only the team's admins get it.
                if (teamAdmin) ...[
                  DateOfBirthField(
                    value: _dob,
                    onChanged: (d) => setState(() => _dob = d),
                  ),
                  const DateOfBirthPrivacyNote(),
                ],
                const SizedBox(height: Space.lg),
                // Who's linked comes from claims (PLAYER-3), not this form.
                Text(
                  l10n.addPlayerLinksLater,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: Space.xl),
                FilledButton(
                  onPressed: busy
                      ? null
                      : () => unawaited(_addOne(onRoster, pending)),
                  child: Text(l10n.addPlayer),
                ),
              ] else ...[
                Text(l10n.pasteRosterHelp),
                const SizedBox(height: Space.md),
                TextField(
                  controller: _paste,
                  minLines: 6,
                  maxLines: 14,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'Emma Rodriguez, 7\nArjun Shah, 12\nMia Chen',
                  ),
                ),
                const SizedBox(height: Space.md),
                // Each player as they'll be saved (#236): a line read the
                // wrong way shows here, before it's on the roster.
                Text(
                  parsed.lines == 0
                      ? l10n.pastePreview(0)
                      : l10n.importPlayersToAdd(check.fresh.length),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                if (!tooManyLines)
                  for (final p in check.fresh)
                    Text(
                      [
                        p.name,
                        if (p.jerseyNumber case final n?) '#$n',
                      ].join(' '),
                    ),
                if (check.onTeam.isNotEmpty) ...[
                  const SizedBox(height: Space.sm),
                  Text(l10n.pasteOnTeam(names(check.onTeam))),
                ],
                if (check.waiting.isNotEmpty) ...[
                  const SizedBox(height: Space.sm),
                  Text(l10n.pasteWaiting(names(check.waiting))),
                ],
                if (tooManyLines)
                  Text(
                    l10n.tooManyRosterLines(Limits.pastedRosterLinesMax),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                if (parsed.problems.isNotEmpty) ...[
                  const SizedBox(height: Space.sm),
                  Text(
                    l10n.addProblems(parsed.problems.join('\n')),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: Space.md),
                Text(
                  l10n.addPlayerLinksLater,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: Space.lg),
                FilledButton(
                  onPressed: busy || check.fresh.isEmpty || tooManyLines
                      ? null
                      : () => unawaited(
                          _add(
                            check.fresh,
                            skipped: parsed.problems,
                            onTeam: [for (final p in check.onTeam) p.name],
                            waiting: [for (final p in check.waiting) p.name],
                          ),
                        ),
                  child: Text(l10n.addPlayersCount(check.fresh.length)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
