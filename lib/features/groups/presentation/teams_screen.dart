import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_buttons.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/gumdrop_style.dart';
import 'package:battleplan/core/design/schemes.dart';
import 'package:battleplan/core/design/team_theme.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/version.dart';
import 'package:battleplan/core/widgets/about_battleplan.dart';
import 'package:battleplan/core/widgets/camo.dart';
import 'package:battleplan/core/widgets/focus_ring_ink.dart';
import 'package:battleplan/core/widgets/scheme_swatch.dart';
import 'package:battleplan/core/widgets/skeleton.dart';
import 'package:battleplan/core/widgets/system_bar.dart';
import 'package:battleplan/features/admin/admin.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/chat/application/providers.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/domain/my_team.dart';
import 'package:battleplan/features/groups/presentation/color_scheme_screen.dart';
import 'package:battleplan/features/groups/presentation/gumdrop_rows.dart';
import 'package:battleplan/features/groups/presentation/team_switcher.dart';
import 'package:battleplan/features/notifications/notifications.dart';
import 'package:battleplan/features/players/application/providers.dart';
import 'package:battleplan/features/schedule/schedule.dart';
import 'package:battleplan/features/settings/application/providers.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Teams at `/teams`, the top of the app (SPEC §5.1): every team I'm on as
/// a card, with its last message and unread count, then Your schedule
/// (what's next across them, SCHED-2), then Join a team and Create a team,
/// my default color scheme, and About BattlePlan last (#167). With no team
/// yet, it welcomes me and offers those two. A team's back arrow comes here.
class TeamsScreen extends ConsumerWidget {
  const new({required this.appBuild, super.key});

  /// Which build this is, for About at the foot of the page (#167).
  final AppBuild appBuild;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final teams = ref.watch(myTeamsProvider);
    final mine = teams.value ?? const <MyTeam>[];
    final active = mine.where((t) => !t.group.isArchived).toList();
    final archived = mine.where((t) => t.group.isArchived).toList();

    // Back where I was in that team, else its chat.
    void open(GroupId id) {
      final saved = ref.read(localPrefsRepositoryProvider).lastTeamRoute;
      context.go(
        ref.read(lastTeamTabsProvider)[id] ??
            (saved != null && saved.startsWith('/g/${id.value}/')
                ? saved
                : '/g/${id.value}/chat'),
      );
    }

    // Join and Create go back here, to Teams (#14).
    final back = BackLabel(l10n.tabTeams);
    void join() => unawaited(context.push('/join', extra: back));
    void create(GroupKind kind) =>
        unawaited(context.push(createPath(kind), extra: back));
    final joinOrCreate = PageRows(
      children: [
        PageRow(icon: AppIcons.qr, title: l10n.joinTeam, onTap: join),
        PageRow(
          icon: AppIcons.add,
          title: l10n.createTeam,
          onTap: () => create(GroupKind.team),
        ),
        // A basic group (TEAM-14), below teams.
        PageRow(
          icon: AppIcons.group,
          title: l10n.createGroupTitle,
          onTap: () => create(GroupKind.group),
        ),
      ],
    );

    // My default color scheme (SET-2): Teams, Profile, and every team with
    // neither my pick nor a team default.
    final defaultScheme = ref.watch(defaultSchemeControllerProvider);
    void openScheme() => unawaited(context.push('/teams/scheme'));
    final schemeSection = _SchemeSection(
      child: SchemeRow(
        scheme: defaultScheme,
        title: l10n.defaultColorScheme,
        subtitle: l10n.defaultColorSchemeSubtitle(defaultScheme.label(l10n)),
        onTap: openScheme,
      ),
    );

    final Widget body;
    if (teams.isLoading && !teams.hasValue) {
      body = const SkeletonList();
    } else if (mine.isEmpty) {
      final user = ref.watch(authUserProvider).value;
      body = _Welcome(
        onJoin: join,
        onCreate: create,
        scheme: _QuietSchemeRow(scheme: defaultScheme, onTap: openScheme),
        // Creating needs a verified email; joining doesn't (#33).
        verifyEmail: needsVerifiedEmail(user) ? user!.email : null,
      );
    } else {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(
          16,
          10,
          16,
          Space.xl,
        ).aboveSystemBar(context),
        children: [
          for (final t in active) ...[
            _TeamCard(team: t, onTap: () => open(t.group.id)),
            const SizedBox(height: 12),
          ],
          if (archived.isNotEmpty)
            _Archived(
              count: archived.length,
              children: [
                for (final t in archived) ...[
                  _TeamCard(team: t, onTap: () => open(t.group.id)),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          // What's next across my active teams (SCHED-2); with only
          // archived ones there's nothing to come.
          if (active.isNotEmpty) const YourScheduleSection(),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: joinOrCreate,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: schemeSection,
          ),
          // About BattlePlan, last (#167): Admin settings has it too, but
          // only a team's admins can open those.
          _AboutSection(appBuild: appBuild),
        ],
      );
    }

    return Scaffold(
      body: SafeArea(
        top: false,
        bottom: false,
        child: Column(
          children: [
            // The page's name where a team's is, and notifications, which
            // cover every team; before them, the Admin panel for super
            // admins. Messages is a tab beside Teams now (#155).
            TopLevelBar(
              title: l10n.tabTeams,
              // Over the cards' column on a wide screen (#29).
              maxWidth: 560,
              // Good news lives here: the twinkles by its title (#98).
              twinkles: true,
              actions: const [AdminPanelButton(), NotificationBell()],
            ),
            Expanded(
              child: PageGround(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: body,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// My archived teams, under a plain row that opens and closes them.
class _Archived extends StatefulWidget {
  const new({required this.count, required this.children});

  final int count;
  final List<Widget> children;

  @override
  State<_Archived> createState() => _ArchivedState();
}

class _ArchivedState extends State<_Archived> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // On the rows' 20 px gutter, like Join and Create below; the cards
        // reach 4 px past it.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          // On the row's own node, which PageRow merges; in its own ink
          // panel, as Join and Create are (#85).
          child: PageRows(
            children: [
              MergeSemantics(
                child: Semantics(
                  expanded: _open,
                  child: PageRow(
                    icon: AppIcons.archive,
                    title: l10n.archivedTeams,
                    subtitle: '${widget.count}',
                    onTap: () => setState(() => _open = !_open),
                    trailing: Icon(
                      _open ? AppIcons.expandLess : AppIcons.expand,
                      size: 20,
                      weight: 700,
                      color: c.textMutedOnPage,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_open) ...[const SizedBox(height: 8), ...widget.children],
      ],
    );
  }
}

/// One of my teams (SPEC §5.1): an Open Field card with its badge, name
/// and kind, the last message, how many I haven't read (a ring when the
/// team is muted, CHAT-9), and a chevron.
class _TeamCard extends ConsumerWidget {
  const new({required this.team, required this.onTap});

  final MyTeam team;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context).card;
    final style = GumdropStyle.of(context);
    final group = team.group;
    final muted = team.membership.isMutedAt(DateTime.now());
    final preview = group.lastMessagePreview;
    final count = team.hasUnread
        ? ref.watch(unreadCountProvider(group.id)).value
        : null;
    final kind = group.isGroup ? l10n.kindGroup : l10n.kindTeam;
    // Roster requests waiting for me, an admin (PLAYER-4, #23): seen from
    // Teams without opening the team.
    final requests = ref.watch(pendingRequestCountProvider(group.id));
    final Widget? unread = !team.hasUnread
        ? null
        : count != null && count > 0
        ? Container(
            // At least 21 tall, growing with the text size.
            constraints: const BoxConstraints(minWidth: 21, minHeight: 21),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              // Coral, as unread is (SPEC §7.2).
              color: muted ? null : c.you.face,
              borderRadius: BorderRadius.circular(10.5),
              border: muted
                  ? Border.all(color: c.cardOutline, width: 1.5)
                  : null,
            ),
            child: Text(
              unreadLabel(count),
              style: style.label(
                TextStyle(
                  // 12 (#132; 11.5 before).
                  fontSize: TypeScale.label,
                  height: 1,
                  color: muted ? c.textMuted : c.inkOn(c.you),
                ),
              ),
            ),
          )
        : Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: muted ? c.textMuted : c.you.face,
              shape: BoxShape.circle,
            ),
          );
    return Semantics(
      button: true,
      // The shadow outside the Material, which would clip it (#98).
      child: DecoratedBox(
        decoration: style.cardShadow(c.surfaceBorder, ink: c.ink),
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: style.cardDecoration(
              c.surface,
              18,
              side: BorderSide(color: c.surfaceBorder, width: 2),
              lip: 0,
            ),
            child: FocusRingInk(
              onTap: onTap,
              radius: BorderRadius.circular(style.panelRadius),
              child: GumdropSurface(
                child: Padding(
                  // The requests button's own 48 px has room below its line.
                  padding: EdgeInsets.fromLTRB(
                    12,
                    12,
                    8,
                    requests > 0 ? 0 : 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          // The card says the name.
                          ExcludeSemantics(
                            child: GroupBadge(
                              group: group,
                              size: 48,
                              candy: true,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        group.name,
                                        // Two lines for a longer name,
                                        // which the bigger letters
                                        // (#209) would cut short on one.
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        // A team's name is in the bubbly
                                        // letters (Team Shirt, #104).
                                        style: style.display(
                                          TextStyle(
                                            fontSize: 22,
                                            height: 26 / 22,
                                            color: c.textPrimary,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      kind.toUpperCase(),
                                      semanticsLabel: kind,
                                      // 12.5 on the 16 px line it had
                                      // (#132; 11 before).
                                      style: GumdropStyle.caps(
                                        TextStyle(
                                          fontSize: 14,
                                          height: 18 / 14,
                                          color: c.textMuted,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (preview != null)
                                  Text(
                                    preview,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: AppFonts.body,
                                      fontWeight: AppFonts.reading,
                                      fontSize: 16,
                                      height: 20 / 16,
                                      letterSpacing: -0.2,
                                      color: c.textMuted,
                                    ),
                                  ),
                                // The team's next event, and whether it waits
                                // on my answer (#43); nothing on an archived
                                // team or with none in two weeks.
                                TeamCardNextLine(groupId: group.id),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          if (muted) ...[
                            Icon(
                              AppIcons.muted,
                              size: 18,
                              color: c.textMuted,
                              semanticLabel: l10n.teamMutedLabel,
                            ),
                            const SizedBox(width: 6),
                          ],
                          if (unread != null) ...[
                            unread,
                            const SizedBox(width: 8),
                          ],
                          Icon(
                            AppIcons.chevronRight,
                            size: 20,
                            weight: 700,
                            color: c.textMuted,
                          ),
                        ],
                      ),
                      if (requests > 0)
                        Padding(
                          // Under the name, past the badge.
                          padding: const EdgeInsets.only(left: 60 - 8),
                          child: _RequestsButton(
                            count: requests,
                            onTap: () =>
                                context.go('/g/${group.id.value}/team'),
                          ),
                        ),
                    ],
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

/// "2 requests waiting" on a team's card, for its admins (PLAYER-4, #23):
/// coral, the color of "do this" (SPEC §7.2), and its own 48 px button,
/// which opens the team's Team tab, where they're decided. The rest of
/// the card still opens the team where I left it.
class _RequestsButton extends StatelessWidget {
  const new({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    return Semantics(
      container: true,
      child: TextButton.icon(
        style: TextButton.styleFrom(
          foregroundColor: c.you.text,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontFamily: AppFonts.body,
            fontWeight: AppFonts.bold,
            fontSize: 16,
            height: 20 / 16,
          ),
        ),
        onPressed: onTap,
        icon: const Icon(AppIcons.invite, size: 20),
        label: Text(l10n.requestsWaiting(count)),
      ),
    );
  }
}

/// No team yet (SPEC §5.1): what the app is for, then a clear first step
/// (#21). Most new accounts are parents a coach invited, so **Join a Team
/// or Group** is the one main button, in coral, with "Got a link or code
/// from your coach? Start here." under it; **Create a Team** and **Create a
/// Group** follow as outlined buttons, each with a line on what it's for,
/// so a coach can tell a team from a group before picking; and the Default
/// color scheme sits quietly at the foot.
class _Welcome extends StatelessWidget {
  const new({
    required this.onJoin,
    required this.onCreate,
    required this.scheme,
    this.verifyEmail,
  });

  final VoidCallback onJoin;
  final void Function(GroupKind kind) onCreate;

  /// The Default color scheme's quiet row.
  final Widget scheme;

  /// The email to verify before creating a team, while it isn't (#33).
  final String? verifyEmail;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        20,
        Space.xl,
        20,
        Space.xl,
      ).aboveSystemBar(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(AppIcons.teams, size: 64, color: c.textMutedOnPage),
          const SizedBox(height: Space.lg),
          Text(
            l10n.welcomeTitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge?.copyWith(fontSize: 23),
          ),
          const SizedBox(height: Space.md),
          Text(
            l10n.welcomeBody,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontSize: 16,
              fontWeight: AppFonts.reading,
              color: c.textMutedOnPage,
            ),
          ),
          const SizedBox(height: Space.xl),
          _Choice(
            button: FilledButton.icon(
              style: GumdropButtons.of(context).accent(c.coral, height: 56),
              onPressed: onJoin,
              icon: const Icon(AppIcons.qr),
              label: Text(l10n.joinTeam),
            ),
            line: l10n.welcomeJoinLine,
          ),
          const SizedBox(height: Space.xl),
          // Over the Create buttons, which it's about: joining doesn't need
          // it (#33), so it no longer sits between a parent and Join (#21).
          if (verifyEmail case final email?) ...[
            Text(
              l10n.welcomeVerifyEmail(email),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontSize: 16,
                fontWeight: AppFonts.reading,
                color: c.textMutedOnPage,
              ),
            ),
            const SizedBox(height: Space.md),
          ],
          _Choice(
            button: OutlinedButton.icon(
              onPressed: () => onCreate(GroupKind.team),
              icon: const Icon(AppIcons.add),
              label: Text(l10n.createTeam),
            ),
            line: l10n.welcomeTeamLine,
          ),
          const SizedBox(height: Space.lg),
          // A basic group (TEAM-14), below teams.
          _Choice(
            button: OutlinedButton.icon(
              onPressed: () => onCreate(GroupKind.group),
              icon: const Icon(AppIcons.group),
              label: Text(l10n.createGroupTitle),
            ),
            line: l10n.welcomeGroupLine,
          ),
          const SizedBox(height: Space.xxl),
          scheme,
        ],
      ),
    );
  }
}

/// One of the welcome's buttons with its line under it, centered and
/// muted (#21). Screen readers hear them as one button: "Create a Team,
/// For a sports team: players, parents, and Plays."
class _Choice extends StatelessWidget {
  const new({required this.button, required this.line});

  final Widget button;
  final String line;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          button,
          const SizedBox(height: Space.sm),
          // Its own node, so it's read after the button's name, not
          // before it.
          Semantics(
            container: true,
            child: Text(
              line,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: 16,
                height: 22 / 16,
                fontWeight: AppFonts.reading,
                color: c.textMutedOnPage,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The Default color scheme on the welcome (SET-2, #21), kept but quiet:
/// no section label or hairlines, a small swatch, and the scheme's name in
/// muted text, so nothing competes with Join. It opens the same page as
/// the rows' Default color scheme.
class _QuietSchemeRow extends StatelessWidget {
  const new({required this.scheme, required this.onTap});

  final TeamScheme scheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final name = scheme.label(l10n);
    final muted = Theme.of(context).textTheme.bodyMedium?.copyWith(
      fontSize: 16,
      height: 22 / 16,
      fontWeight: AppFonts.reading,
      color: c.textMutedOnPage,
    );
    return Center(
      child: Semantics(
        button: true,
        label: '${l10n.defaultColorScheme}, $name',
        excludeSemantics: true,
        child: FocusRingInk(
          onTap: onTap,
          radius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // The rows' swatch, at half its size.
                  SizedBox(
                    width: 32,
                    height: 22,
                    child: FittedBox(child: SchemeSwatch(scheme)),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: l10n.defaultColorScheme,
                            style: const TextStyle(fontWeight: AppFonts.bold),
                          ),
                          TextSpan(text: ' · $name'),
                        ],
                      ),
                      style: muted,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    AppIcons.chevronRight,
                    size: 18,
                    weight: 700,
                    color: c.textMutedOnPage,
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

/// About BattlePlan at the foot of Teams (#167): its label, then the card
/// Admin settings ends with: the version and build, who made it, that it's
/// free, and Buy Jared a coffee on the web.
class _AboutSection extends StatelessWidget {
  const new({required this.appBuild});

  final AppBuild appBuild;

  @override
  Widget build(BuildContext context) => Padding(
    // In line with the rows and the color scheme over it.
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        SectionLabel(AppLocalizations.of(context).about),
        const SizedBox(height: 10),
        SettingsPanel(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: AboutBattleplan(appBuild: appBuild),
        ),
      ],
    ),
  );
}

/// The Color scheme section under the rows: its caps label, then the
/// Default color scheme row between hairlines.
class _SchemeSection extends StatelessWidget {
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final label = l10n.colorSchemeSection;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        SectionLabel(label),
        const SizedBox(height: 10),
        Container(height: 1, color: c.divider),
        child,
        Container(height: 1, color: c.divider),
      ],
    );
  }
}
