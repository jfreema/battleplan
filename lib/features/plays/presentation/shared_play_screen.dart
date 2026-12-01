import 'dart:async';

import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/core/widgets/camp_app_bar.dart';
import 'package:battleplan/core/widgets/empty_state.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/core/widgets/plays_icon.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/my_team.dart';
import 'package:battleplan/features/plays/application/providers.dart';
import 'package:battleplan/features/plays/domain/play_rules.dart';
import 'package:battleplan/features/plays/domain/play_share.dart';
import 'package:battleplan/features/plays/presentation/play_board.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Where a shared play opens: `/teams/play/CODE`, and with `?team=ID` from
/// a team's Import a play, to add it to that team.
String sharedPlayPath(String code, {GroupId? team}) =>
    '/teams/play/$code${team == null ? '' : '?team=${team.value}'}';

/// What a coach sees after Share with another team (BOARD-6, #141): what
/// the link does, the code for typing it in, and Share link (or Copy link
/// where there's no share sheet).
class ShareWithTeamDialog extends ConsumerWidget {
  const new({required this.code, required this.title, super.key});

  final String code;

  /// The play's name, for the share sheet's subject.
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final link = ref.watch(linkServiceProvider).app(sharedPlayPath(code));
    final sharer = ref.watch(sharerProvider);
    final canShare = sharer.canShareLink(link);

    Future<void> copy() async {
      await Clipboard.setData(ClipboardData(text: link.toString()));
      if (context.mounted) showAppSnackBar(context, l10n.linkCopied);
    }

    Future<void> share() async {
      final shared = await sharer.shareLink(
        link,
        subject: l10n.playShareTeamSubject(title),
      );
      // It said it could and then couldn't: copy, and say so.
      if (!shared) await copy();
    }

    return AlertDialog(
      title: Text(l10n.playShareTeam),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.playShareTeamBody),
            const SizedBox(height: Space.md),
            Text(l10n.playShareTeamCode),
            const SizedBox(height: Space.sm),
            Center(
              child: SelectableText(
                showShareCode(code),
                style: theme.textTheme.headlineSmall?.copyWith(
                  letterSpacing: 2,
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.done),
        ),
        if (canShare)
          FilledButton.icon(
            onPressed: () => unawaited(share()),
            icon: const Icon(AppIcons.share),
            label: Text(l10n.share),
          )
        else
          FilledButton.icon(
            onPressed: () => unawaited(copy()),
            icon: const Icon(AppIcons.copy),
            label: Text(l10n.copyLink),
          ),
      ],
    );
  }
}

/// Import a play (BOARD-6): a box for the code another coach sent. Closes
/// with the code, once it's one.
class ImportPlayDialog extends StatefulWidget {
  const new({super.key});

  @override
  State<ImportPlayDialog> createState() => _ImportPlayDialogState();
}

class _ImportPlayDialogState extends State<ImportPlayDialog> {
  final _code = TextEditingController();
  bool _bad = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _find() {
    final code = parseShareCode(_code.text);
    if (code == null) {
      setState(() => _bad = true);
    } else {
      Navigator.pop(context, code);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.playImport),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.playImportHelp),
          const SizedBox(height: Space.md),
          TextField(
            controller: _code,
            autofocus: true,
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              labelText: l10n.playImportCode,
              border: const OutlineInputBorder(),
              errorText: _bad ? l10n.playImportBadCode : null,
              errorMaxLines: 3,
            ),
            onChanged: (_) {
              if (_bad) setState(() => _bad = false);
            },
            onSubmitted: (_) => _find(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _find, child: Text(l10n.playImportFind)),
      ],
    );
  }
}

/// A play another coach shared (BOARD-6, #141), opened from their link or
/// with its code: the board, step by step, its notes, who shared it, and
/// Add to for each team the person may draw plays for (or just [team],
/// from that team's Import a play). Adding saves a copy of the team's own
/// and opens it there.
class SharedPlayScreen extends ConsumerStatefulWidget {
  const new({required this.code, this.team, super.key});

  final String code;

  /// The team it's being imported to; null from a link, to pick one.
  final GroupId? team;

  @override
  ConsumerState<SharedPlayScreen> createState() => _SharedPlayScreenState();
}

class _SharedPlayScreenState extends ConsumerState<SharedPlayScreen> {
  int _step = 0;

  /// The team a copy is being saved to.
  GroupId? _adding;

  Future<void> _addTo(Group group, SharedPlay shared) async {
    final l10n = AppLocalizations.of(context);
    final uid = ref.read(authUserProvider).value?.uid;
    if (uid == null || _adding != null) return;
    setState(() => _adding = group.id);
    try {
      final id = await ref
          .read(playRepositoryProvider)
          .create(group.id, UserId(uid), shared.play);
      if (!mounted) return;
      showAppSnackBar(context, l10n.sharedPlayAdded(group.name));
      context.go('/g/${group.id.value}/plays/${id.value}');
    } on AppFailure {
      if (mounted) {
        setState(() => _adding = null);
        showAppSnackBar(context, l10n.sharedPlayAddFailed);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final async = ref.watch(sharedPlayProvider(widget.code));
    final shared = async.value;
    if (shared == null) {
      return Scaffold(
        appBar: CampAppBar(title: Text(l10n.sharedPlayTitle)),
        body: async.isLoading
            ? const Center(child: CircularProgressIndicator())
            : async.hasError
            ? LoadError(
                message: l10n.sharedPlayLoadFailed,
                onRetry: () => ref.invalidate(sharedPlayProvider(widget.code)),
              )
            : EmptyState(
                art: const PlaysIcon(colorful: true, size: 64),
                message: l10n.sharedPlayGone,
              ),
      );
    }
    final play = shared.play;
    final step = _step.clamp(0, play.steps.length - 1);
    // The teams the person draws plays for, the one asked for alone.
    final superAdmin = ref.watch(authUserProvider).value?.isSuperAdmin ?? false;
    final teams = [
      for (final t in ref.watch(myTeamsProvider).value ?? const <MyTeam>[])
        if (canEditPlays(t.group, t.membership, superAdmin: superAdmin) &&
            (widget.team == null || t.group.id == widget.team))
          t.group,
    ];
    return Scaffold(
      appBar: CampAppBar(
        title: Text(play.title, overflow: TextOverflow.ellipsis),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: Space.sm),
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * 0.55,
                  ),
                  child: Center(
                    child: PlayBoardView(
                      board: play.board,
                      variant: play.variant,
                      elements: play.steps[step].elements,
                      semanticLabel: l10n.playBoardLabel(
                        boardName(l10n, play.board),
                      ),
                      edgeToEdge: MediaQuery.sizeOf(context).width < 600,
                    ),
                  ),
                ),
                if (play.steps.length > 1)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        tooltip: l10n.playStepBack,
                        icon: const Icon(AppIcons.stepBack),
                        onPressed: step > 0
                            ? () => setState(() => _step = step - 1)
                            : null,
                      ),
                      Text(l10n.playStepOf(step + 1, play.steps.length)),
                      IconButton(
                        tooltip: l10n.playStepNext,
                        icon: const Icon(AppIcons.stepNext),
                        onPressed: step < play.steps.length - 1
                            ? () => setState(() => _step = step + 1)
                            : null,
                      ),
                    ],
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Space.lg,
                    Space.sm,
                    Space.lg,
                    Space.lg,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (shared.sharedByName.isNotEmpty)
                        Text(
                          l10n.sharedPlayBy(shared.sharedByName),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: GumdropColors.of(context).textMutedOnPage,
                          ),
                        ),
                      if (play.note.isNotEmpty) ...[
                        const SizedBox(height: Space.sm),
                        Text(play.note),
                      ],
                      const SizedBox(height: Space.lg),
                      if (teams.isEmpty)
                        Text(l10n.sharedPlayNoTeam)
                      else ...[
                        Text(l10n.sharedPlayPickTeam),
                        const SizedBox(height: Space.sm),
                        for (final team in teams)
                          Padding(
                            padding: const EdgeInsets.only(bottom: Space.sm),
                            child: FilledButton.icon(
                              onPressed: _adding == null
                                  ? () => unawaited(_addTo(team, shared))
                                  : null,
                              icon: const Icon(AppIcons.add),
                              label: Text(l10n.sharedPlayAddTo(team.name)),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
