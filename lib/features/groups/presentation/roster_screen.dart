import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/core/widgets/adaptive_sheet.dart';
import 'package:battleplan/core/widgets/avatar.dart';
import 'package:battleplan/core/widgets/camo.dart';
import 'package:battleplan/core/widgets/card_dialog.dart';
import 'package:battleplan/core/widgets/confirm_dialog.dart';
import 'package:battleplan/core/widgets/info_tag.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/core/widgets/skeleton.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/core/widgets/system_bar.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/auth/auth.dart';
import 'package:battleplan/features/chat/chat.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/groups/presentation/gumdrop_rows.dart';
import 'package:battleplan/features/groups/presentation/roster_requests.dart';
import 'package:battleplan/features/groups/presentation/team_card.dart';
import 'package:battleplan/features/ledger/application/providers.dart'
    show myLedgerLevelProvider;
import 'package:battleplan/features/players/application/providers.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/players/domain/player_details.dart';
import 'package:battleplan/features/players/players.dart';
import 'package:battleplan/features/safety/application/providers.dart';
import 'package:battleplan/features/safety/safety.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// TEAM-3, the Team tab at `/g/:groupId/team` (SPEC §5.3): the team's card
/// with Invite, Dues, and for the owner and treasurers Ledger, then
/// Players, Coaches, Admins and Members,
/// searchable by name, each person with their photo or initials. A group's
/// is People: its admins and members. `/g/:groupId/roster`, where it was a
/// page of Team info's, goes here. Every team
/// has players, each with who's linked: the member who is the player and
/// their guardians. Admins see pending players and claims at the top with
/// Approve and Decline (PLAYER-4); anyone can add a player (pending until
/// an admin approves, unless they're an admin), and members not linked yet
/// get "Who are you here for?" (PLAYER-3). The team's admins see "Age 12"
/// on each player with a date of birth (PLAYER-12). Players are listed by
/// jersey number or by name (TEAM-10), people by name with the owner
/// first. Tapping a person opens their card with only the actions you're
/// allowed, and the phone and email they share with the team (TEAM-10).
class RosterScreen extends ConsumerStatefulWidget {
  const new({required this.groupId, super.key});

  final GroupId groupId;

  @override
  ConsumerState<RosterScreen> createState() => _RosterScreenState();
}

class _RosterScreenState extends ConsumerState<RosterScreen> {
  String _query = '';

  /// The search box's text, kept here with [_query], so the box still shows
  /// what filters the roster after the list reloads and the box is built
  /// again.
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final roster = ref.watch(rosterProvider(widget.groupId));
    final me = ref.watch(myMembershipProvider(widget.groupId));
    final group = ref.watch(settledGroupProvider(widget.groupId)).value;
    // A basic group has no players, guardians, or coaches (TEAM-14): its
    // people are its admins and members.
    final hasPlayers = group?.hasPlayers ?? true;
    final players = hasPlayers
        ? ref.watch(playersProvider(widget.groupId)).value ?? const <Player>[]
        : const <Player>[];
    // Super admins act as the owner here, from the admin panel (ADMIN-3).
    final superAdmin = ref.watch(authUserProvider).value?.isSuperAdmin ?? false;
    final isAdmin = (me?.isAdmin ?? false) || superAdmin;
    // Pending players: all of them for admins, and the ones I added for
    // everyone else (PLAYER-4).
    final pending = !hasPlayers
        ? const <Player>[]
        : (isAdmin
                      ? ref.watch(pendingPlayersProvider(widget.groupId))
                      : ref.watch(myPendingPlayersProvider(widget.groupId)))
                  .value ??
              const <Player>[];
    // Claims sit at the top for admins (PLAYER-4).
    final requests = isAdmin && hasPlayers
        ? ref.watch(pendingGuardianRequestsProvider(widget.groupId)).value ??
              const <GuardianRequest>[]
        : const <GuardianRequest>[];
    final links = hasPlayers
        ? ref.watch(guardianLinksProvider(widget.groupId)).value ??
              const <GuardianLink>[]
        : const <GuardianLink>[];
    // Where I stand on "Who are you here for?" (PLAYER-3), as the chat's
    // card and the schedule's cards test it.
    final pick = ref.watch(myPlayerPickProvider(widget.groupId));
    // A read-only member (TEAM-18) adds and invites nobody.
    final takesPart = superAdmin || (me != null && !me.isReadOnly);
    // Not on an archived team, which is read-only for everyone (TEAM-9).
    final canAdd = hasPlayers && takesPart && !(group?.isArchived ?? false);
    // Ages for the team's admins and super admins, from one list of the
    // team's player details (PLAYER-12); nobody else's app asks for it.
    final details = isAdmin && hasPlayers
        ? ref.watch(teamPlayerDetailsProvider(widget.groupId)).value ??
              const <PlayerId, PlayerDetails>{}
        : const <PlayerId, PlayerDetails>{};
    final today = DateTime.now();
    final order = ref.watch(rosterViewProvider);
    final id = widget.groupId.value;
    // A tab, under the team's header (SPEC §5.3): no bar of its own. Its
    // coral + adds players, as Schedule's adds an event: anyone can add a
    // player, and a member's waits for an admin (PLAYER-4).
    return Scaffold(
      floatingActionButton: canAdd
          ? FloatingActionButton(
              // The team's tabs stay built side by side, and Schedule and
              // Documents have one too: no shared hero tag between them.
              heroTag: null,
              tooltip: isAdmin ? l10n.addPlayers : l10n.addPlayer,
              onPressed: () => unawaited(context.push('/g/$id/players/add')),
              child: const Icon(AppIcons.add, size: 28, weight: 700),
            )
          : null,
      body: PageGround(
        plain: true,
        child: roster.when(
          loading: () => const SkeletonList(),
          error: (_, _) => LoadError(
            onRetry: () => ref.invalidate(rosterProvider(widget.groupId)),
          ),
          data: (members) {
            final q = _query.trim().toLowerCase();
            Membership? memberOf(String? uid) =>
                members.where((m) => m.uid.value == uid).firstOrNull;
            String? nameOf(String? uid) => memberOf(uid)?.displayName;
            // An adult player with their own account, linked to an active
            // player as the player (`self`), shows once (#8): on the player's
            // row, not again with the coaches, admins or members. One whose
            // player is pending or gone shows as a member, as before.
            final activePlayers = {for (final p in players) p.id};
            final selfOf = <PlayerId, Membership>{
              for (final l in links)
                if (l.isSelf && activePlayers.contains(l.playerId))
                  l.playerId: ?memberOf(l.uid.value),
            };
            final onPlayerRows = {for (final m in selfOf.values) m.uid};
            final shown = members
                .where((m) => !onPlayerRows.contains(m.uid))
                .where(
                  (m) => q.isEmpty || m.displayName.toLowerCase().contains(q),
                )
                .toList();
            // By name (the roster comes that way), the owner first. Coaches
            // have their own section (TEAM-3), their role on its chip.
            // A group has no coaches (TEAM-14).
            bool coach(Membership m) => hasPlayers && m.isCoach;
            final coaches = [
              ...shown.where((m) => coach(m) && m.role == MemberRole.owner),
              ...shown.where((m) => coach(m) && m.role != MemberRole.owner),
            ];
            final admins = [
              ...shown.where((m) => !coach(m) && m.role == MemberRole.owner),
              ...shown.where((m) => !coach(m) && m.role == MemberRole.admin),
            ];
            final others = shown.where((m) => !m.isAdmin && !coach(m)).toList();
            // A team can keep its people to its admins (TEAM-3): members
            // still see the players, the coaches, and their own card, which
            // has Leave team.
            final seePeople =
                isAdmin || (group?.settings.membersCanSeePeople ?? true);
            if (!seePeople) {
              admins.removeWhere((m) => m.uid != me?.uid);
              others.removeWhere((m) => m.uid != me?.uid);
            }
            bool matches(Player p) =>
                q.isEmpty ||
                p.displayName.toLowerCase().contains(q) ||
                (selfOf[p.id]?.displayName.toLowerCase().contains(q) ?? false);
            // Players come by number (sortPlayers); by name on request.
            final shownPlayers = players.where(matches).toList();
            if (order == RosterOrder.name) {
              shownPlayers.sort(
                (a, b) => a.displayName.toLowerCase().compareTo(
                  b.displayName.toLowerCase(),
                ),
              );
            }
            // A claim from someone no longer on the team isn't shown (TEAM-8):
            // the server drops it when they leave.
            final claims = requests
                .where((r) => members.any((m) => m.uid == r.uid))
                .toList();
            final toDecide = isAdmin ? pending : const <Player>[];
            final mine = isAdmin
                ? const <Player>[]
                : pending.where(matches).toList();
            // Each group of rows between hairlines, level with the title
            // (SPEC §7.3).
            Widget card(List<Widget> rows) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.page),
              child: SettingsCard(children: rows),
            );
            final memberRows = [
              (l10n.rosterCoaches, coaches),
              (l10n.rosterAdmins, admins),
              (l10n.rosterMembers, others),
            ];
            return ListView(
              // Clear of the coral + at the end.
              padding: EdgeInsets.only(bottom: Space.xl + (canAdd ? 72 : 0))
                  .aboveSystemBar(context),
              children: [
                // The team, with Invite and Dues (SPEC §5.3): who owes what
                // for admins, my own for everyone else (DUES-1).
                if (group != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Space.page,
                      14,
                      Space.page,
                      6,
                    ),
                    child: TeamCard(
                      group: group,
                      actions: [
                        if (takesPart)
                          (
                            icon: AppIcons.invite,
                            label: l10n.inviteMenu,
                            onTap: () =>
                                unawaited(context.push('/g/$id/invite')),
                          ),
                        // Dues, unless the admins turned them off (TEAM-17).
                        if (group.has(TeamFeature.dues))
                          (
                            icon: AppIcons.payments,
                            label: l10n.duesMenu(group.duesWord),
                            onTap: () => unawaited(context.push('/g/$id/dues')),
                          ),
                        // The ledger (LEDGER-1), only for its owner and the
                        // treasurers the owner adds, and only once the admins
                        // turn it on (TEAM-17): nobody else learns there's
                        // one.
                        if (ref.watch(myLedgerLevelProvider(group.id)) != null)
                          (
                            icon: AppIcons.ledger,
                            label: l10n.ledgerTitle,
                            onTap: () =>
                                unawaited(context.push('/g/$id/ledger')),
                          ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Space.page,
                    10,
                    Space.page - 8,
                    4,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _search,
                          style: gumdropFieldText(context),
                          decoration: gumdropField(
                            hint: l10n.searchByName,
                          ).copyWith(prefixIcon: const Icon(AppIcons.search)),
                          onChanged: (v) => setState(() => _query = v),
                        ),
                      ),
                      // By number or by name (TEAM-10).
                      if (hasPlayers)
                        PopupMenuButton<RosterOrder>(
                          tooltip: l10n.sortRoster,
                          icon: const Icon(AppIcons.sort),
                          initialValue: order,
                          onSelected: (o) =>
                              ref.read(rosterViewProvider.notifier).order = o,
                          itemBuilder: (_) => [
                            CheckedPopupMenuItem(
                              value: RosterOrder.number,
                              checked: order == RosterOrder.number,
                              child: Text(l10n.sortByNumber),
                            ),
                            CheckedPopupMenuItem(
                              value: RosterOrder.name,
                              checked: order == RosterOrder.name,
                              child: Text(l10n.sortByName),
                            ),
                          ],
                        )
                      else
                        const SizedBox(width: 8),
                    ],
                  ),
                ),
                if (toDecide.isNotEmpty || claims.isNotEmpty) ...[
                  _Section(title: l10n.playerRequestsTitle),
                  // One plain sentence each, oldest first (PLAYER-4, #23).
                  // Keyed, so a row's spinner stays with its request when a
                  // decided one above it leaves the list.
                  card([
                    for (final r in _oldestFirst([
                      for (final p in toDecide)
                        RosterRequest.player(
                          pending: p,
                          requester: memberOf(p.proposedBy),
                          requesterName:
                              nameOf(p.proposedBy) ?? l10n.formerMember,
                        ),
                      for (final r in claims)
                        RosterRequest.claim(
                          claim: r,
                          claimed: players
                              .where((p) => p.id == r.playerId)
                              .firstOrNull,
                          requester: memberOf(r.uid.value),
                          requesterName:
                              nameOf(r.uid.value) ?? l10n.formerMember,
                          linked: [
                            for (final l in links)
                              if (l.playerId == r.playerId)
                                if (nameOf(l.uid.value) case final name?)
                                  (
                                    name: name,
                                    relation: l.relation,
                                    title: l.title,
                                  ),
                          ],
                        ),
                    ]))
                      RequestTile(key: ValueKey(r.key), request: r),
                  ]),
                ],
                // Not linked to a player yet: the way to "Who are you here
                // for?", bold until they've answered (Not now, or a coach or
                // another adult), and it stays so they can link later. Once
                // they've asked, who they're waiting on, where it used to
                // vanish (owner's go 2026-11-16); it still opens the screen,
                // for a second player.
                if (pick.unlinked || pick.stage == PlayerPickStage.waiting) ...[
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.page),
                    child: SettingsCard(
                      children: [
                        if (pick.stage == PlayerPickStage.waiting)
                          SettingsRow(
                            icon: AppIcons.time,
                            title: playerPickWaitingText(l10n, pick),
                            onTap: () =>
                                openPlayerPick(context, widget.groupId),
                          )
                        else
                          SettingsRow(
                            icon: AppIcons.invite,
                            highlighted: pick.stage == PlayerPickStage.ask,
                            title: l10n.whoAreYouHereFor,
                            subtitle: l10n.whoAreYouHereForRosterHint,
                            subtitleLines: 3,
                            onTap: () =>
                                openPlayerPick(context, widget.groupId),
                          ),
                      ],
                    ),
                  ),
                ],
                if (hasPlayers) _Section(title: l10n.rosterPlayers),
                if (!hasPlayers)
                  const SizedBox.shrink()
                else if (players.isEmpty && mine.isEmpty)
                  // Inline where the players go, so the team card, Invite and
                  // Dues stay above it (#3): "No players yet", and the way to
                  // add them, Add players for admins, and the player they're
                  // here for for members (PLAYER-4).
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Space.page,
                      vertical: Space.sm,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.adminNoPlayers,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: GumdropColors.of(context)
                                    .textMutedOnPage,
                              ),
                        ),
                        if (canAdd) ...[
                          const SizedBox(height: Space.md),
                          FilledButton(
                            onPressed: () =>
                                unawaited(context.push('/g/$id/players/add')),
                            child: Text(
                              isAdmin
                                  ? l10n.teamSetupPlayers
                                  : l10n.rosterAddYourPlayer,
                            ),
                          ),
                        ],
                      ],
                    ),
                  )
                else if (mine.isNotEmpty || shownPlayers.isNotEmpty)
                  card([
                    // My own players waiting for an admin (PLAYER-4).
                    for (final p in mine)
                      ListTile(
                        leading: _JerseyDisc(
                          number: p.jerseyNumber,
                          name: p.displayName,
                        ),
                        title: Text(p.displayName),
                        subtitle: Text(l10n.playerPending),
                      ),
                    for (final p in shownPlayers)
                      _PlayerRow(
                        player: p,
                        age: details[p.id]?.ageAt(today),
                        // TEAM-3: number, name, and who's linked: their
                        // guardians, as the player is the row itself (#8).
                        linked: [
                          for (final l in links)
                            if (l.playerId == p.id && !l.isSelf)
                              ?nameOf(l.uid.value),
                        ],
                        // Their account's role (#8), as their member row had
                        // it. With "Everyone can see who's on the team" off,
                        // members see the players anyway, and the coaches
                        // with their roles, so a player who's only an admin
                        // shows here without the tag: nothing about the
                        // admins shows that Players didn't already.
                        tag: switch (selfOf[p.id]) {
                          final m? when seePeople || coach(m) =>
                            memberTag(l10n, m) ??
                                (coach(m) ? l10n.memberCoach : null),
                          _ => null,
                        },
                      ),
                  ]),
                for (final (title, people) in memberRows)
                  if (people.isNotEmpty) ...[
                    _Section(title: title),
                    card([
                      for (final m in people)
                        _MemberRow(
                          member: m,
                          me: me,
                          who: whoLabel(l10n, m.uid, links, players),
                        ),
                    ]),
                  ],
                if (!seePeople)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Space.page,
                      vertical: Space.lg,
                    ),
                    child: Text(
                      l10n.rosterPeopleHidden,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: GumdropColors.of(context).textMutedOnPage,
                      ),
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

/// Who's who on the roster (PLAYER-8): "Player #12" for a member who is a
/// player, and "Parent of Emma #7, Liam #23" for a guardian, both when
/// they're both. Null when they aren't linked.
String? whoLabel(
  AppLocalizations l10n,
  UserId uid,
  List<GuardianLink> links,
  List<Player> players,
) {
  Player? playerOf(GuardianLink l) =>
      players.where((p) => p.id == l.playerId).firstOrNull;
  final mine = linksOf(uid, links);
  final self = mine.where((l) => l.isSelf).map(playerOf).nonNulls.firstOrNull;
  final guarded = [
    for (final l in mine)
      if (!l.isSelf) ?playerOf(l)?.label,
  ];
  final parts = [
    if (self?.jerseyNumber case final number? when number.isNotEmpty)
      l10n.rosterPlayerNumber(number)
    else if (self != null)
      l10n.rosterPlayerLabel,
    if (guarded.isNotEmpty) l10n.parentOf(guarded.join(', ')),
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

/// A player: number, name, age for admins (PLAYER-12), and who's linked
/// (TEAM-3); for a player with their own account, that account's role
/// (#8).
class _PlayerRow extends StatelessWidget {
  const new({required this.player, required this.linked, this.age, this.tag});

  final Player player;
  final List<String> linked;

  /// Null without a date of birth, and for everyone but admins.
  final int? age;

  /// Owner, Admin or Coach, for a player on the team with their own
  /// account; null for everyone else.
  final String? tag;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final details = [
      if (age case final age?) l10n.playerAge(age),
      if (linked.isNotEmpty) linked.join(', '),
    ];
    return ListTile(
      leading: _JerseyDisc(
        number: player.jerseyNumber,
        name: player.displayName,
      ),
      title: Text(player.displayName),
      subtitle: details.isEmpty ? null : Text(details.join(' · ')),
      trailing: tag == null ? null : InfoTag(text: tag!),
      onTap: () => context.push(
        '/g/${player.groupId.value}/team/players/${player.id.value}',
        extra: BackLabel(AppLocalizations.of(context).tabTeam),
      ),
    );
  }
}

/// A member's photo, or initials when they have none (TEAM-3).
class MemberAvatar extends ConsumerWidget {
  const new({required this.member, this.size = 40, super.key});

  final Membership member;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = member.photoPath;
    final url = path == null
        ? null
        : ref.watch(teamPhotoUrlProvider(path)).value;
    return Avatar(
      name: member.displayName,
      colorKey: member.uid.value,
      color: member.avatarColor,
      imageUrl: url,
      size: size,
    );
  }
}

/// [requests] by when they were asked, oldest first; ones read without a
/// time keep their order, after the rest.
List<RosterRequest> _oldestFirst(List<RosterRequest> requests) {
  final indexed = requests.indexed.toList()
    ..sort((a, b) {
      final (x, y) = (a.$2.at, b.$2.at);
      if (x != null && y != null && x != y) return x.compareTo(y);
      if (x == null && y != null) return 1;
      if (x != null && y == null) return -1;
      return a.$1.compareTo(b.$1);
    });
  return [for (final (_, r) in indexed) r];
}

class _Section extends StatelessWidget {
  const new({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Space.page, 18, Space.page, 10),
    child: PageHeading(title),
  );
}

/// A player's jersey number on a 42 px plain disc (design §3.9): the
/// field's fill and an outline, not coral, which is "you", or the team's
/// color, which stays on its badge (SPEC §7.1, §7.2). Without a number,
/// their initials, a size smaller so they don't read as one (#8).
class _JerseyDisc extends StatelessWidget {
  const new({required this.number, required this.name});

  final String? number;
  final String name;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    final text = Theme.of(context).textTheme;
    final hasNumber = number?.trim().isNotEmpty ?? false;
    return Container(
      width: 42,
      height: 42,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.well,
        shape: BoxShape.circle,
        border: Border.all(color: c.outline, width: InkLine.width),
      ),
      child: Text(
        hasNumber ? number!.trim() : Avatar.initialsOf(name),
        style: (hasNumber ? text.labelLarge : text.labelMedium)?.copyWith(
          color: c.textOnPage,
        ),
      ),
    );
  }
}

/// Role badge text: Owner or Admin. A direct conversation's people
/// (CHAT-19) aren't on a roster.
String? roleBadge(AppLocalizations l10n, MemberRole role) => switch (role) {
  MemberRole.owner => l10n.roleOwner,
  MemberRole.admin => l10n.roleAdmin,
  MemberRole.member || MemberRole.participant => null,
};

/// The one tag on a person's row of the roster: Owner, Admin, or
/// Read-only (TEAM-18), which everyone on the team sees (the owner,
/// 2026-12-24: "users that are read-only should be labeled as such in the
/// member list. its okay if everyone else can see that they're in
/// read-only mode").
String? memberTag(AppLocalizations l10n, Membership m) =>
    roleBadge(l10n, m.role) ?? (m.isReadOnly ? l10n.memberReadOnly : null);

class _MemberRow extends StatelessWidget {
  const new({required this.member, required this.me, this.who});

  final Membership member;
  final Membership? me;

  /// Who's who from their player links ([whoLabel]), for their row and
  /// card (TEAM-3, PLAYER-8).
  final String? who;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final badge = memberTag(l10n, member);
    final details = [
      if (member.title?.isNotEmpty ?? false) member.title!,
      // PLAYER-8: "Player #12", "Parent of Emma #7".
      ?who,
      if (member.pending) l10n.notJoinedYet,
    ];
    return ListTile(
      leading: MemberAvatar(member: member),
      title: Text(member.displayName),
      subtitle: details.isEmpty ? null : Text(details.join(' · ')),
      trailing: badge == null ? null : InfoTag(text: badge),
      // Over the whole app, tabs included, as it was when the roster was a
      // page of its own: the card has room for every row, and the header's
      // switcher, in view above it under its shade (#154), can't change
      // the team under it: a tap there closes the card.
      onTap: () => showAdaptiveSheet<void>(
        context,
        useRootNavigator: true,
        builder: (_) => MemberCard(member: member, me: me, who: who),
      ),
    );
  }
}

/// A person's card (TEAM-3): photo, name, title, role, who's who, the
/// phone and email they share with the team with call, text, and email
/// buttons (TEAM-10), and the actions the viewer is allowed (SPEC §3),
/// Report and Block included. On my own card I share or stop sharing my
/// phone and email.
class MemberCard extends ConsumerWidget {
  const new({
    required this.member,
    required this.me,
    this.who,
    this.openedFrom,
    super.key,
  });

  final Membership member;
  final Membership? me;

  /// The screen the card is over, which their page's back names; the
  /// roster when null.
  final String? openedFrom;

  /// "Player #12", "Parent of Emma #7" ([whoLabel]), or null.
  final String? who;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final repo = ref.read(memberRepositoryProvider);
    // The Team tab's name: People on a basic group (TEAM-14).
    final rosterLabel =
        ref.watch(
              groupProvider(this.member.groupId)
                  .select((g) => g.value?.hasPlayers),
            ) ??
            true
        ? l10n.tabTeam
        : l10n.groupPeople;
    // Kept live, so sharing my contact info shows on the card at once.
    final member =
        ref
            .watch(rosterProvider(this.member.groupId))
            .value
            ?.where((m) => m.uid == this.member.uid)
            .firstOrNull ??
        this.member;
    final viewer = me;
    final isSelf = viewer?.uid == member.uid;
    // A super admin can do what the owner can (SPEC §3).
    final superAdmin = ref.watch(authUserProvider).value?.isSuperAdmin ?? false;
    final viewerIsOwner = viewer?.role == MemberRole.owner || superAdmin;
    final viewerIsAdmin = (viewer?.isAdmin ?? false) || superAdmin;
    final targetIsOwner = member.role == MemberRole.owner;
    final targetIsAdmin = member.role == MemberRole.admin;

    final canPromote = viewerIsAdmin && member.role == MemberRole.member;
    final canDemote = viewerIsOwner && targetIsAdmin;
    final canEditTitle = viewerIsAdmin;
    final canRemove =
        !isSelf &&
        !targetIsOwner &&
        (viewerIsOwner || (viewerIsAdmin && !targetIsAdmin));

    Future<void> run(Future<void> Function() action, String done) async {
      Navigator.of(context).pop();
      try {
        await action();
        if (context.mounted) showAppSnackBar(context, done);
      } on AppFailure catch (e) {
        if (context.mounted) {
          showAppSnackBar(context, switch (e) {
            PermissionDenied() => l10n.notAllowed,
            // Resending a setup email past the day's email limit.
            RateLimited() => l10n.setupEmailNotSent,
            // To an address BattlePlan never emails (#215).
            ActionRefused(reason: 'email-blocked') => l10n.emailBlocked,
            _ => l10n.errorMemberAction,
          });
        }
      }
    }

    // A switch on the card: it stays open, and the switch moves when the
    // roster says so.
    Future<void> change(Future<void> Function() action) async {
      try {
        await action();
      } on AppFailure catch (e) {
        if (!context.mounted) return;
        showAppSnackBar(
          context,
          e is PermissionDenied ? l10n.notAllowed : l10n.errorMemberAction,
        );
      }
    }

    final badge = roleBadge(l10n, member.role);
    // Nobody coaches a basic group (TEAM-14).
    final hasPlayers =
        ref.watch(
          groupProvider(member.groupId).select((g) => g.value?.hasPlayers),
        ) ??
        true;
    final coach = hasPlayers && member.isCoach;
    // Who sees a person's account email and profile phone (TEAM-3, tasks
    // 621 and 622; the owner, 2026-12-21: "The card for members and
    // coaches should show their email address", then "for team admins and
    // coaches, show phone number on the member and coach cards as well"):
    // the team's admins and coaches, and super admins. The server
    // (`memberAccountContact`) tells no one else, so nobody else asks.
    final seesAccountContact =
        viewerIsAdmin || (hasPlayers && (viewer?.isCoach ?? false));
    // A play maker (#63): admins make plays anyway, so only for others.
    final canMakePlays = hasPlayers && !member.isAdmin;
    final playMaker = canMakePlays && member.playMaker;
    // Read-only (TEAM-18): a plain member's, in a basic group too.
    final canBeReadOnly = member.role == MemberRole.member;
    // It scrolls when it's taller than its sheet or dialog (an admin's
    // card, with the phone and email someone shares, on a small phone or
    // with large text), so its last rows, Leave team, Remove from team,
    // Report, and Block, can always be reached.
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Space.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MemberAvatar(member: member, size: 72),
            const SizedBox(height: Space.md),
            Text(
              member.displayName,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (member.title?.isNotEmpty ?? false) Text(member.title!),
            if (badge != null || coach || playMaker || member.isReadOnly) ...[
              const SizedBox(height: Space.sm),
              Wrap(
                spacing: Space.sm,
                runSpacing: Space.sm,
                alignment: WrapAlignment.center,
                children: [
                  if (coach) InfoTag(text: l10n.memberCoach),
                  if (playMaker) InfoTag(text: l10n.memberPlayMaker),
                  if (member.isReadOnly) InfoTag(text: l10n.memberReadOnly),
                  if (badge != null) InfoTag(text: badge),
                ],
              ),
            ],
            if (who case final label?) ...[
              const SizedBox(height: Space.sm),
              Text(label),
            ],
            const SizedBox(height: Space.lg),
            // Their page (TEAM-15), and a direct message (CHAT-19) to
            // someone who has joined and isn't blocked.
            if (!isSelf)
              Wrap(
                alignment: WrapAlignment.center,
                spacing: Space.sm,
                runSpacing: Space.sm,
                children: [
                  if (!member.pending &&
                      !ref.watch(blockedIdsProvider).contains(member.uid.value))
                    MessageButton(uid: member.uid, name: member.displayName),
                  OutlinedButton.icon(
                    onPressed: () {
                      // The card closes first; its context goes with it.
                      final router = GoRouter.of(context);
                      Navigator.of(context).pop();
                      unawaited(
                        router.push(
                          personPageLocation(
                            member.uid,
                            teamId: member.groupId,
                          ),
                          extra: BackLabel(openedFrom ?? rosterLabel),
                        ),
                      );
                    },
                    icon: const Icon(AppIcons.person),
                    label: Text(l10n.viewProfile),
                  ),
                ],
              ),
            if (!isSelf) const SizedBox(height: Space.md),
            _SharedContact(
              member: member,
              isSelf: isSelf,
              account: seesAccountContact
                  ? ref
                        .watch(
                          memberAccountContactProvider(
                            member.groupId,
                            member.uid,
                          ),
                        )
                        .value
                  : null,
            ),
            if (canPromote)
              ListTile(
                title: Text(l10n.makeAdmin),
                onTap: () => run(
                  () => repo.updateMember(
                    member.groupId,
                    member.uid,
                    role: MemberRole.admin,
                  ),
                  l10n.madeAdminDone(member.displayName),
                ),
              ),
            if (canDemote)
              ListTile(
                title: Text(l10n.removeAdmin),
                onTap: () => run(
                  () => repo.updateMember(
                    member.groupId,
                    member.uid,
                    role: MemberRole.member,
                  ),
                  l10n.removedAdminDone(member.displayName),
                ),
              ),
            if (canEditTitle)
              ListTile(
                title: Text(l10n.editTitle),
                onTap: () async {
                  final title = await askText(
                    context,
                    title: l10n.editTitle,
                    label: l10n.titleLabel,
                    helper: l10n.titleHelp,
                  );
                  if (title == null || !context.mounted) return;
                  await run(
                    () => repo.updateMember(
                      member.groupId,
                      member.uid,
                      title: title.trim(),
                      clearTitle: title.trim().isEmpty,
                    ),
                    l10n.profileSaved,
                  );
                },
              ),
            // A parent who also coaches (TEAM-3): with the coaches on the
            // roster, and answering for themselves on events (PLAYER-6).
            // Read-only turned it off and keeps it off, so it's gray then.
            if (canEditTitle && hasPlayers)
              SwitchListTile(
                title: Text(l10n.memberCoach),
                subtitle: Text(l10n.memberCoachHelp),
                value: member.isCoach,
                onChanged: member.isReadOnly
                    ? null
                    : (coach) => change(
                        () => repo.updateMember(
                          member.groupId,
                          member.uid,
                          coach: coach,
                        ),
                      ),
              ),
            // Someone who draws and changes the team's plays without being
            // an admin (BOARD-4, #63): an assistant coach, a captain.
            if (canEditTitle && canMakePlays)
              SwitchListTile(
                title: Text(l10n.memberPlayMaker),
                subtitle: Text(l10n.memberPlayMakerHelp),
                value: member.playMaker,
                onChanged: member.isReadOnly
                    ? null
                    : (on) => change(
                        () => repo.updateMember(
                          member.groupId,
                          member.uid,
                          playMaker: on,
                        ),
                      ),
              ),
            // Someone who only looks on (TEAM-18, #218): a grandparent, or
            // someone who got out of hand in the chat.
            if (canEditTitle && canBeReadOnly)
              SwitchListTile(
                title: Text(l10n.memberReadOnly),
                subtitle: Text(l10n.memberReadOnlyHelp),
                value: member.isReadOnly,
                onChanged: (on) => change(
                  () => repo.updateMember(
                    member.groupId,
                    member.uid,
                    readOnly: on,
                  ),
                ),
              ),
            if (viewerIsAdmin && member.pending)
              ListTile(
                title: Text(l10n.resendSetupEmail),
                onTap: () => run(
                  () => repo.resendSetupEmail(member.groupId, member.uid),
                  l10n.setupEmailSent,
                ),
              ),
            if (canRemove)
              ListTile(
                title: Text(
                  l10n.removeFromTeam,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                onTap: () async {
                  final ok = await showConfirmDialog(
                    context,
                    title: l10n.removeFromTeamTitle(member.displayName),
                    confirmLabel: l10n.removeFromTeam,
                    cancelLabel: l10n.cancel,
                    destructive: true,
                  );
                  if (!ok || !context.mounted) return;
                  unawaited(
                    run(
                      () => repo.removeMember(member.groupId, member.uid),
                      l10n.removedDone(member.displayName),
                    ),
                  );
                },
              ),
            // Leaving isn't on my own card, where it was too easy to tap:
            // it's the last row of Team settings' Just for you, on a page
            // of its own (TEAM-8, #159).
            // Report or block someone else (SAFE-1, SAFE-2).
            if (me != null && member.uid != me!.uid) ...[
              ListTile(
                title: Text(l10n.reportMessage),
                onTap: () {
                  Navigator.of(context).pop();
                  unawaited(
                    showReportSheet(
                      context,
                      ref,
                      groupId: member.groupId,
                      targetType: ReportTargetType.user,
                      targetId: member.uid.value,
                    ),
                  );
                },
              ),
              if (ref.watch(blockedIdsProvider).contains(member.uid.value))
                ListTile(
                  title: Text(l10n.unblock),
                  onTap: () => unawaited(unblock(context, ref, member.uid)),
                )
              else
                ListTile(
                  title: Text(l10n.blockPerson(member.displayName)),
                  onTap: () => unawaited(
                    confirmBlock(
                      context,
                      ref,
                      uid: member.uid,
                      name: member.displayName,
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The phone and email someone shares with the team (TEAM-10), with call,
/// text, and email buttons; on my own card, sharing them, changing them,
/// and stopping. Sharing needs an open team; stopping always works. They
/// come from their own record, which the rules hide when the roster hides
/// the person (#45); a membership from before that still carries them.
/// For the team's admins and coaches, also the number on their profile
/// and the email of their account (TEAM-3, tasks 621 and 622).
class _SharedContact extends ConsumerWidget {
  const new({required this.member, required this.isSelf, this.account});

  final Membership member;
  final bool isSelf;

  /// The number on their profile and the email of their account, which
  /// only the team's admins and coaches and super admins are given
  /// (`memberAccountContact`), or null for everyone else, and while it
  /// loads.
  final AccountContact? account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final name = member.displayName;
    final group = ref.watch(settledGroupProvider(member.groupId)).value;
    final open = group != null && !group.isArchived;
    final contact = _contact(ref);
    final shares = contact.phone != null || contact.email != null;
    Future<void> launch(Uri uri) async {
      final opened = await ref.read(linkOpenerProvider).open(uri);
      if (!opened && context.mounted) {
        showAppSnackBar(context, l10n.linkOpenFailed);
      }
    }

    // A number with Call and Text. The number itself opens the phone's
    // dialer with it ready to call, as Call does (task 621; the owner,
    // 2026-12-21: "show phone number on the member and coach cards as well
    // with a link that will open it on a phone and get it ready to dial").
    Widget phoneRow(String phone, String label) => ListTile(
      leading: const Icon(AppIcons.call),
      title: Text(phone),
      subtitle: Text(label),
      onTap: () => unawaited(launch(Uri(scheme: 'tel', path: dialable(phone)))),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: l10n.callContact(name),
            icon: const Icon(AppIcons.call),
            onPressed: () =>
                unawaited(launch(Uri(scheme: 'tel', path: dialable(phone)))),
          ),
          IconButton(
            tooltip: l10n.textContact(name),
            icon: const Icon(AppIcons.sms),
            onPressed: () =>
                unawaited(launch(Uri(scheme: 'sms', path: dialable(phone)))),
          ),
        ],
      ),
    );

    Widget emailRow(String email, String label) => ListTile(
      leading: const Icon(AppIcons.email),
      title: _EmailText(email),
      subtitle: Text(label),
      trailing: IconButton(
        tooltip: l10n.emailContact(name),
        icon: const Icon(AppIcons.send),
        onPressed: () => unawaited(launch(Uri(scheme: 'mailto', path: email))),
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (contact.phone case final phone?)
          phoneRow(phone, l10n.contactPhoneLabel),
        // Their profile's number, for admins and coaches (task 622), left
        // out when it's the one they share, just above, which everyone who
        // sees the card sees anyway: the same digits, however written.
        if (account?.phone case final phone?
            when contact.phone == null ||
                dialable(phone) != dialable(contact.phone!))
          phoneRow(phone, l10n.accountPhoneLabel),
        if (contact.email case final email?)
          emailRow(email, l10n.contactEmailLabel),
        // Their account's email, for admins and coaches (task 621), left
        // out the same way when it's the one they share, letter case aside.
        if (account?.email case final email?
            when email.toLowerCase() != contact.email?.toLowerCase())
          emailRow(email, l10n.accountEmailLabel),
        if (isSelf && open)
          ListTile(
            leading: const Icon(AppIcons.contactInfo),
            title: Text(shares ? l10n.editContactInfo : l10n.shareContactInfo),
            subtitle: Text(l10n.contactInfoHelp(group.name)),
            onTap: () => unawaited(_edit(context, ref, group.name)),
          )
        else if (isSelf && shares)
          ListTile(
            leading: const Icon(AppIcons.contactInfo),
            title: Text(l10n.stopSharingContact),
            onTap: () => unawaited(_save(context, ref, null, null)),
          ),
      ],
    );
  }

  /// What they share: their record (#45), else what their membership
  /// carried before it, until the one-time move clears that.
  SharedContact _contact(WidgetRef ref) {
    final saved = ref
        .watch(memberContactProvider(member.groupId, member.uid))
        .value;
    return saved ?? (phone: member.contactPhone, email: member.contactEmail);
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, String team) async {
    final account = ref.read(authUserProvider).value?.email;
    // The one number on my profile (#157).
    final profilePhone = ref.read(myProfileProvider).value?.phone;
    final saved = ref
        .read(memberContactProvider(member.groupId, member.uid))
        .value;
    final contact =
        saved ?? (phone: member.contactPhone, email: member.contactEmail);
    final shares = contact.phone != null || contact.email != null;
    final result = await showCardDialog<({String? phone, String? email})>(
      context: context,
      builder: (_) => _ContactDialog(
        team: team,
        // Offered from the profile and the account when nothing's shared
        // yet.
        phone: shares ? contact.phone : profilePhone,
        email: shares ? contact.email : account,
        canStop: shares,
      ),
    );
    if (result == null || !context.mounted) return;
    await _save(context, ref, result.phone, result.email, toProfile: true);
  }

  Future<void> _save(
    BuildContext context,
    WidgetRef ref,
    String? phone,
    String? email, {
    bool toProfile = false,
  }) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(memberRepositoryProvider)
          .setContact(member.groupId, member.uid, phone: phone, email: email);
      // A new number here is the profile's too (#157), and the server
      // puts it on my other teams that show a phone. Blank leaves the
      // profile's as it is: this team just doesn't get one.
      final profile = ref.read(myProfileProvider).value;
      if (toProfile &&
          phone != null &&
          profile != null &&
          phone != profile.phone) {
        await ref.read(userRepositoryProvider).setPhone(profile.uid, phone);
      }
      if (context.mounted) {
        showAppSnackBar(
          context,
          phone == null && email == null
              ? l10n.contactStopped
              : l10n.contactSaved,
        );
      }
    } on AppFailure {
      if (context.mounted) showAppSnackBar(context, l10n.contactSaveFailed);
    }
  }
}

/// An email address on a card, which wraps after its @ when the line is
/// too narrow, "sam.rivera@" over "example.com", rather than wherever a
/// letter runs out of room (task 621: at larger text on a phone, "...co"
/// over "m"). A zero-width space after the @ is the place to wrap; it
/// doesn't show, screen readers hear the address as it is, and the email
/// button opens the real one.
class _EmailText extends StatelessWidget {
  const new(this.email);

  final String email;

  @override
  Widget build(BuildContext context) =>
      Text(email.replaceFirst('@', '@\u200B'), semanticsLabel: email);
}

/// My phone and email for this team (TEAM-10), either left blank to keep
/// it to myself. Pops the two (null for blank), or both null for Stop
/// sharing.
class _ContactDialog extends StatefulWidget {
  const new({
    required this.team,
    required this.canStop,
    this.phone,
    this.email,
  });

  final String team;
  final String? phone;
  final String? email;

  /// Something is shared already, so Stop sharing is offered.
  final bool canStop;

  @override
  State<_ContactDialog> createState() => _ContactDialogState();
}

class _ContactDialogState extends State<_ContactDialog> {
  final _form = GlobalKey<FormState>();
  late final _phone = TextEditingController(text: widget.phone);
  late final _email = TextEditingController(text: widget.email);

  @override
  void dispose() {
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  String? _blank(String v) => v.trim().isEmpty ? null : v.trim();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Scrolls when the keyboard leaves it too little room (#158: on a
    // phone it drew its counters and Stop sharing over each other), with
    // room between the help and the boxes, no character counts (the limits
    // are enforced, and the errors say them), and Stop sharing under the
    // boxes, so Cancel and Save keep one row.
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.contactInfoTitle),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.contactInfoHelp(widget.team)),
            const SizedBox(height: Space.lg),
            TextFormField(
              controller: _phone,
              autofocus: true,
              keyboardType: TextInputType.phone,
              maxLength: Limits.contactPhoneMax,
              decoration: InputDecoration(
                labelText: l10n.contactPhoneLabel,
                counterText: '',
                // One number for every team (#157).
                helperText: l10n.contactPhoneFromProfile,
                helperMaxLines: 3,
              ),
              validator: (v) => v == null || v.trim().isEmpty
                  ? null
                  : hasDialableDigits(v) &&
                        v.trim().length <= Limits.contactPhoneMax
                  ? null
                  : l10n.contactPhoneInvalid(Limits.contactPhoneMax),
            ),
            const SizedBox(height: Space.md),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              maxLength: Limits.contactEmailMax,
              decoration: InputDecoration(
                labelText: l10n.contactEmailLabel,
                counterText: '',
              ),
              validator: (v) => v == null || v.trim().isEmpty
                  ? null
                  : looksLikeEmail(v.trim())
                  ? null
                  : l10n.contactEmailInvalid,
            ),
            if (widget.canStop) ...[
              const SizedBox(height: Space.sm),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: () =>
                      Navigator.of(context).pop((phone: null, email: null)),
                  child: Text(l10n.stopSharingContact),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () {
            if (!(_form.currentState?.validate() ?? false)) return;
            Navigator.of(context)
                .pop((phone: _blank(_phone.text), email: _blank(_email.text)));
          },
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
