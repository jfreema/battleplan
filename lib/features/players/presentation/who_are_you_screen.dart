import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/team_theme.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/logging.dart';
import 'package:battleplan/core/text_lists.dart';
import 'package:battleplan/core/widgets/bottom_action_bar.dart';
import 'package:battleplan/core/widgets/camp_app_bar.dart';
import 'package:battleplan/core/widgets/card_dialog.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/core/widgets/system_bar.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/groups.dart';
import 'package:battleplan/features/players/application/providers.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/players/presentation/player_dialogs.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// PLAYER-3 at `/g/:groupId/who`, opened from the chat's card, a schedule
/// card, an event, the Team tab, or Dues by someone on a team who isn't
/// linked to a player yet. Joining goes straight into the team instead
/// (owner's request 2026-11-10):
///
/// - **I'm a player**: pick yourself from the roster (a claim as yourself),
///   or add yourself (a pending player linked to you, PLAYER-4).
/// - **I'm here for a player**: pick your players (claims as their parent
///   or guardian), or add one who isn't listed, listed as Guardian or
///   Parent (#95).
/// - **I'm a coach or another adult**: saved on their membership
///   ([HereFor.nobody]), so the team's prompts stop asking them.
///
/// Ticking a player brings up the button that asks, at the foot of the
/// screen: "Ask to link Eli" (#227, UX9). It was under the whole roster, so
/// a new parent ticked their child and nothing seemed to happen. Going Back
/// with someone ticked says that nobody has been asked yet.
///
/// Claims and new players wait for a team admin (Q15). Every way out goes
/// back to where they came from (owner's go 2026-11-16), which then says
/// who they're waiting on; opened by its address, with nothing under it,
/// it goes to the team's chat. People an admin already linked to a player
/// (PLAYER-1) are sent straight back.
class WhoAreYouScreen extends ConsumerStatefulWidget {
  const new({required this.groupId, super.key});

  final GroupId groupId;

  /// Whether the page may go (the route's `onExit`), for the ways out that
  /// Back's own question doesn't see: a browser's Back, or a `go` from a
  /// notification. Yes unless someone is ticked and nobody has been asked;
  /// then it says so, and its button asks first (#227).
  static Future<bool> mayLeave() async {
    final page = _WhoAreYouScreenState._open;
    if (page == null || !page.mounted || page._leaving) return true;
    return await page._mayGo();
  }

  @override
  ConsumerState<WhoAreYouScreen> createState() => _WhoAreYouScreenState();
}

class _WhoAreYouScreenState extends ConsumerState<WhoAreYouScreen> {
  /// The page on screen, for [WhoAreYouScreen.mayLeave].
  static _WhoAreYouScreenState? _open;

  /// Null until they pick: `self` is "I'm a player", `guardian` is "I'm
  /// here for a player".
  PlayerRelation? _as;

  /// What a guardian is listed as (#95): a guardian unless they pick
  /// Parent.
  GuardianTitle _title = GuardianTitle.guardian;
  final Set<PlayerId> _picked = {};

  /// Who's being asked for right now, from the tap until it's done or
  /// refused: the button keeps saying so as the requests arrive one by one.
  List<Player>? _asking;
  bool _adding = false;
  bool _saving = false;
  bool _checkedLinks = false;

  /// Who's ticked and still to be asked for, as last drawn.
  List<Player> _ticked = const [];

  /// "You haven't asked yet" is up.
  bool _questioning = false;

  /// Leaving for good: the page no longer asks.
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _open = this;
  }

  @override
  void dispose() {
    if (_open == this) _open = null;
    super.dispose();
  }

  /// Back to the screen this was opened from: it's pushed, so that's a pop.
  /// With nothing under it (opened by its address), the team's chat.
  /// Nothing when the phone's Back has closed it already, while a request
  /// was on its way: that would close the screen under it too.
  void _leave() {
    if (!(ModalRoute.of(context)?.isActive ?? true)) return;
    _leaving = true;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/g/${widget.groupId.value}/chat');
    }
  }

  /// [_leave], once this frame is drawn and the screen has finished sliding
  /// in: with an `onExit` on its route, it can't be popped before that.
  void _leaveOnceIn() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    final slide = ModalRoute.of(context)?.animation;
    if (slide == null || slide.isCompleted) return _leave();
    late final AnimationStatusListener whenIn;
    whenIn = (status) {
      if (!status.isCompleted) return;
      slide.removeStatusListener(whenIn);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _leave();
      });
    };
    slide.addStatusListener(whenIn);
  });

  /// "I'm a coach or another adult": remembered for this team, so its card
  /// and schedule hints stop asking (PLAYER-3). Not waited for: the save
  /// reaches the server whenever it can, and leaving shouldn't hang on it.
  void _notHereForAPlayer() {
    final uid = ref.read(authUserProvider).value?.uid;
    if (uid != null) {
      unawaited(
        ref
            .read(memberRepositoryProvider)
            .setMyHereFor(widget.groupId, UserId(uid), HereFor.nobody)
            .catchError((Object e) {
              Log.warn("Saving I'm a coach or another adult failed", e);
            }),
      );
    }
    _leave();
  }

  /// Runs [action], says what it did, and goes by way of [leave]: back to
  /// where they came from unless it says otherwise, or with [stay] to the
  /// list, where someone is still ticked. False when it was refused.
  Future<bool> _run(
    Future<String> Function() action, {
    bool stay = false,
    VoidCallback? leave,
  }) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _saving = true);
    var leaving = false;
    try {
      final done = await action();
      if (!mounted) return true;
      showAppSnackBar(context, done);
      if (stay) {
        _adding = false;
      } else {
        // The button stays as it is while the screen slides away.
        leaving = true;
        (leave ?? _leave)();
      }
      return true;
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
      return false;
    } finally {
      if (mounted && !leaving) {
        setState(() {
          _asking = null;
          _saving = false;
        });
      }
    }
  }

  /// Claims every one of [picked] as [_as] (PLAYER-3), then goes by way of
  /// [leave], as [_run] does. False when one was refused.
  Future<bool> _claim(List<Player> picked, {VoidCallback? leave}) async {
    final l10n = AppLocalizations.of(context);
    final relation = _as!;
    final title = _title;
    // Taken now: Back can close the screen while the first is on its way,
    // and the rest are still asked for.
    final repo = ref.read(playerRepositoryProvider);
    _asking = picked;
    return await _run(leave: leave, () async {
      var linked = true;
      for (final p in picked) {
        final outcome = await repo.claimPlayer(
          widget.groupId,
          p.id,
          relation,
          title: title,
        );
        // Asked for: if the next one is refused, trying again doesn't ask
        // for this one twice.
        _picked.remove(p.id);
        linked = linked && outcome == ClaimOutcome.linked;
      }
      return linked ? l10n.claimLinked : l10n.guardianRequestSent;
    });
  }

  /// Back, or out of the screen, by way of [leave], once [_question] has
  /// been answered.
  Future<void> _back(List<Player> picked, {required VoidCallback leave}) async {
    if (picked.isEmpty || _saving) return leave();
    switch (await _question(picked)) {
      case _ when !mounted:
      case null:
        return;
      case true:
        await _claim(picked);
      case false:
        leave();
    }
  }

  /// [WhoAreYouScreen.mayLeave], for this page. Whoever asked does the
  /// going, so asking here only says whether it went through.
  Future<bool> _mayGo() async {
    final picked = _ticked;
    if (picked.isEmpty || _saving) return true;
    // The question is up already: it's still to be answered.
    if (_questioning) return false;
    final ask = await _question(picked);
    if (!mounted) return true;
    if (ask == null) return false;
    if (ask && !await _claim(picked, leave: () {})) return false;
    _leaving = true;
    return true;
  }

  /// With [picked] ticked and nobody asked, says so before the page goes
  /// (#227): ticking looks like it was enough, and the tick used to go
  /// without a word. True to ask, the same as the button on the page, false
  /// for Not now, and null, by closing it, to stay here.
  Future<bool?> _question(List<Player> picked) async {
    final l10n = AppLocalizations.of(context);
    _questioning = true;
    try {
      return await showCardDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.whoNotAskedTitle),
          content: Text(l10n.whoNotAskedBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.notNow),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(_askLabel(l10n, picked), textAlign: TextAlign.center),
            ),
          ],
        ),
      );
    } finally {
      _questioning = false;
    }
  }

  /// What the button that asks says: who it asks for, by first name for one
  /// or two, "Ask to link Eli and Max", then how many.
  String _askLabel(AppLocalizations l10n, List<Player> picked) =>
      _as == PlayerRelation.self
      ? l10n.claimMyself
      : picked.length > 2
      ? l10n.sendGuardianRequest(picked.length)
      : l10n.askToLinkNames(
          joinAnd(l10n, [for (final p in picked) p.firstName]),
        );

  /// Ticks or unticks [p], whose row is [row].
  void _tick(Player p, BuildContext row, {required bool on}) {
    setState(() {
      // You're one player at most (PLAYER-3).
      if (_as == PlayerRelation.self) _picked.clear();
      on ? _picked.add(p.id) : _picked.remove(p.id);
    });
    if (!on) return;
    // The bar comes up from the foot of the screen, over the lowest rows: a
    // row it would cover moves up, so the tick stays in sight.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!row.mounted) return;
      Scrollable.ensureVisible(
        row,
        duration: Motion.of(row, Motion.normal),
        curve: Motion.curve,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  /// Adds a player who isn't listed, linked as [_as] (PLAYER-4). With
  /// [picked] still ticked on the list, it goes back there, not away.
  Future<void> _propose(ProposedPlayer p, List<Player> picked) async {
    final l10n = AppLocalizations.of(context);
    await _run(stay: picked.isNotEmpty, () async {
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
      return status == PlayerStatus.pending
          ? l10n.playerProposed
          : l10n.playerAdded;
    });
  }

  @override
  Widget build(BuildContext context) {
    _ticked = const [];
    if (ReadOnlyPage.showsOn(ref, widget.groupId)) return const ReadOnlyPage();
    final l10n = AppLocalizations.of(context);
    final me = ref.watch(authUserProvider).value?.uid;
    final players = ref.watch(playersProvider(widget.groupId));
    final links = ref.watch(guardianLinksProvider(widget.groupId));
    final myRequests =
        ref.watch(myGuardianRequestsProvider(widget.groupId)).value ??
        const <GuardianRequest>[];
    final requested = {
      for (final r in myRequests)
        if (r.status == GuardianRequestStatus.pending) r.playerId,
    };
    final allLinks = links.value ?? const <GuardianLink>[];
    final mine = {
      for (final l in allLinks)
        if (l.uid.value == me) l.playerId,
    };
    // Already linked by an admin (PLAYER-1): nothing to ask.
    if (!_checkedLinks && links.hasValue) {
      _checkedLinks = true;
      if (mine.isNotEmpty) {
        _leaveOnceIn();
      }
    }
    final as = _as;
    // "I'm a player" lists players nobody claimed as themselves yet.
    final list = (players.value ?? const <Player>[])
        .where(
          (p) =>
              !mine.contains(p.id) &&
              (as != PlayerRelation.self || selfLinkOf(p.id, allLinks) == null),
        )
        .toList();
    final myName = ref.watch(myMembershipProvider(widget.groupId))?.displayName;
    final self = as == PlayerRelation.self;
    // One player at most (PLAYER-3): with a claim as the player or a player
    // of their own already waiting, they can't ask again.
    final selfTaken =
        self &&
        (me == null ||
            !canStillBeAPlayer(
              UserId(me),
              links: allLinks,
              requests: myRequests,
              pendingPlayers:
                  ref.watch(myPendingPlayersProvider(widget.groupId)).value ??
                  const [],
            ));
    // Who's ticked and still to be asked for: not someone who was asked for
    // or linked, or left the roster, since the tick.
    final picked =
        _asking ??
        [
          if (!selfTaken)
            for (final p in list)
              if (_picked.contains(p.id) && !requested.contains(p.id)) p,
        ];
    _ticked = picked;
    // The button that asks, once there's someone to ask for (#227): at the
    // foot of the screen, or at the list's end where that's too short for it.
    final barFits = BottomActionBar.fits(context);
    final ask = as == null || _adding || picked.isEmpty
        ? null
        : FilledButton(
            onPressed: _saving ? null : () => unawaited(_claim(picked)),
            // Screen readers hear it come up, and who it asks for as that
            // changes; it's far down the page from the tick.
            child: Semantics(
              liveRegion: true,
              child: Text(_askLabel(l10n, picked), textAlign: TextAlign.center),
            ),
          );

    Widget body;
    if (as == null) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.whoAreYouHelp),
          const SizedBox(height: Space.md),
          _Choice(
            icon: AppIcons.roster,
            title: l10n.whoImAPlayer,
            subtitle: l10n.whoImAPlayerHelp,
            onTap: () => setState(() => _as = PlayerRelation.self),
          ),
          _Choice(
            icon: AppIcons.family,
            title: l10n.whoImHereForAPlayer,
            subtitle: l10n.whoImHereForAPlayerHelp,
            onTap: () => setState(() => _as = PlayerRelation.guardian),
          ),
          _Choice(
            icon: AppIcons.group,
            title: l10n.imACoachOrAdult,
            onTap: _notHereForAPlayer,
          ),
        ],
      );
    } else if (_adding) {
      body = ProposePlayerForm(
        relation: as,
        name: self ? myName : null,
        saving: _saving,
        // Someone adding themselves isn't also the player they ticked.
        onSubmit: (p) => unawaited(_propose(p, self ? const [] : picked)),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(self ? l10n.whoPickYourself : l10n.whoAreYouHereForHelp),
          // How they're listed on their players' cards (#95).
          if (!self) ...[
            const SizedBox(height: Space.md),
            GuardianTitleField(
              value: _title,
              onChanged: (t) => setState(() => _title = t),
            ),
          ],
          if (selfTaken) ...[
            const SizedBox(height: Space.sm),
            Text(l10n.whoAlreadyAskedAsPlayer),
          ],
          const SizedBox(height: Space.md),
          if (!players.hasValue) const LinearProgressIndicator(),
          if (players.hasValue && list.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.sm),
              child: Text(l10n.whoNobodyToPick),
            ),
          for (final p in list)
            Builder(
              builder: (row) => CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: requested.contains(p.id) || _picked.contains(p.id),
                onChanged: requested.contains(p.id) || selfTaken || _saving
                    ? null
                    : (v) => _tick(p, row, on: v ?? false),
                title: Text(p.displayName),
                subtitle: requested.contains(p.id)
                    ? Text(l10n.guardianRequestPending)
                    : p.jerseyNumber == null
                    ? null
                    : Text('#${p.jerseyNumber}'),
              ),
            ),
          const SizedBox(height: Space.md),
          if (ask != null && !barFits) ...[
            ask,
            const SizedBox(height: Space.sm),
          ],
          OutlinedButton(
            onPressed: _saving || selfTaken
                ? null
                : () => setState(() => _adding = true),
            child: Text(self ? l10n.addMyself : l10n.addMyPlayer),
          ),
        ],
      );
    }

    return PopScope(
      // The phone's own Back closes the whole screen.
      canPop: picked.isEmpty || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_back(picked, leave: _leave));
      },
      child: Scaffold(
        appBar: CampAppBar(
          title: Text(l10n.whoAreYouHereFor),
          // Its first step, opened with nothing under it (a link), still
          // has the way up to the team's chat (#14).
          leading: as == null
              ? upButton(context)
              : BackButton(
                  // From adding a player, to the list and its ticks; from
                  // the list, to the three choices, without them.
                  onPressed: _adding
                      ? () => setState(() => _adding = false)
                      : () => unawaited(
                          _back(
                            picked,
                            leave: () => setState(() {
                              _as = null;
                              _picked.clear();
                            }),
                          ),
                        ),
                ),
        ),
        bottomNavigationBar: ask != null && barFits
            ? BottomActionBar(maxWidth: 560 - 2 * Space.xl, child: ask)
            : null,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              // The bar with the button is above the phone's own already
              // (#239).
              padding: ask != null && barFits
                  ? const EdgeInsets.all(Space.xl)
                  : const EdgeInsets.all(Space.xl).aboveSystemBar(context),
              children: [body],
            ),
          ),
        ),
      ),
    );
  }
}

/// One of the three answers to "Who are you here for?" (PLAYER-3).
class _Choice extends StatelessWidget {
  const new({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: Space.sm),
    // In the card's colors: Candy Pop's are white under navy (#72).
    child: GumdropSurface(
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle!),
        trailing: const Icon(AppIcons.chevronRight),
        onTap: onTap,
      ),
    ),
  );
}
