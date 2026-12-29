import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/gumdrop_buttons.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/widgets/empty_state.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/core/widgets/system_bar.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/presentation/gumdrop_rows.dart';
import 'package:battleplan/features/groups/presentation/team_card.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Leave Team at `/g/:groupId/leave` (TEAM-8, #159), from the last row of
/// Team settings' Just for you: the team's card, what leaving does, then
/// Leave Team, in red, and Cancel. The page is the asking: Leave Team
/// leaves, and goes home. The owner can't leave, so for them the page says
/// to transfer ownership first and offers Admin settings instead. It was
/// on my own card on the Team tab, where it was too easy to tap.
class LeaveTeamScreen extends ConsumerStatefulWidget {
  const new({required this.groupId, super.key});

  final GroupId groupId;

  @override
  ConsumerState<LeaveTeamScreen> createState() => _LeaveTeamScreenState();
}

class _LeaveTeamScreenState extends ConsumerState<LeaveTeamScreen> {
  /// Asked the server; the button waits, and the page stays as it is while
  /// the membership goes (it would read "not a member" meanwhile).
  bool _leaving = false;

  Future<void> _leave(Group group) async {
    final l10n = AppLocalizations.of(context);
    // Held now, so home still follows once this page has gone with the
    // membership.
    final router = GoRouter.of(context);
    setState(() => _leaving = true);
    try {
      await ref.read(groupRepositoryProvider).leave(group.id);
      router.go('/');
    } on OwnerMustTransfer {
      if (mounted) {
        setState(() => _leaving = false);
        showAppSnackBar(
          context,
          group.isGroup ? l10n.ownerMustTransferGroup : l10n.ownerMustTransfer,
        );
      }
    } on AppFailure {
      if (mounted) {
        setState(() => _leaving = false);
        showAppSnackBar(
          context,
          group.isGroup ? l10n.errorLeaveGroup : l10n.errorLeaveTeam,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final group = ref.watch(settledGroupProvider(widget.groupId)).value;
    final me = ref.watch(myMembershipProvider(widget.groupId));
    final isGroup = group?.isGroup ?? false;
    final title = isGroup ? l10n.leaveGroupMenu : l10n.leaveTeamMenu;
    final back = backLabelFrom(
      context,
      isGroup ? l10n.groupSettings : l10n.teamSettings,
    );
    if (group == null || (me == null && !_leaving)) {
      return GumdropScaffold(
        maxWidth: 560,
        title: title,
        backLabel: back,
        body: group == null
            ? const SizedBox.shrink()
            : EmptyState(icon: AppIcons.group, message: l10n.notAMember),
      );
    }
    final owner = me?.role == MemberRole.owner;
    final muted = theme.textTheme.bodyLarge?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    // What leaving does (leaveGroup on the server): the chat, schedule,
    // and people go, and so do its notifications, the players I answer
    // for there, my assignments, my shared phone and email, and my
    // calendar link for it.
    final what = [
      l10n.leaveWhatSee,
      if (isGroup) l10n.leaveGroupWhatSignedUp else l10n.leaveTeamWhatPlayers,
      l10n.leaveWhatRejoin,
    ];
    return GumdropScaffold(
      maxWidth: 560,
      title: title,
      backLabel: back,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              Space.page,
              14,
              Space.page,
              Space.xl,
            ).aboveSystemBar(context),
            children: [
              // Which team it is.
              TeamCard(group: group),
              const SizedBox(height: 18),
              Text(
                l10n.leaveTeamTitle(group.name),
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: Space.md),
              for (final line in what) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ExcludeSemantics(child: Text('•  ', style: muted)),
                    Expanded(child: Text(line, style: muted)),
                  ],
                ),
                const SizedBox(height: Space.sm),
              ],
              const SizedBox(height: Space.lg),
              if (owner) ...[
                // The owner hands the team on first (TEAM-8).
                Text(
                  isGroup
                      ? l10n.ownerMustTransferGroup
                      : l10n.ownerMustTransfer,
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: Space.lg),
                FilledButton(
                  onPressed: () => unawaited(
                    context.push('/g/${widget.groupId.value}/settings'),
                  ),
                  child: Text(isGroup ? l10n.groupAdmin : l10n.teamAdmin),
                ),
              ] else
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _leaving ? null : () => context.pop(),
                        child: Text(l10n.cancel),
                      ),
                    ),
                    const SizedBox(width: Space.md),
                    Expanded(
                      child: FilledButton(
                        // Cherry, as Delete team's row is, in every scheme.
                        style: GumdropButtons.of(context)
                            .accent(GumdropColors.of(context).cherry),
                        onPressed: _leaving
                            ? null
                            : () => unawaited(_leave(group)),
                        child: Text(title),
                      ),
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
