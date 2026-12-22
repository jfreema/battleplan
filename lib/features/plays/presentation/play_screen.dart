import 'dart:async';

import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/core/widgets/camo.dart';
import 'package:battleplan/core/widgets/camp_app_bar.dart';
import 'package:battleplan/core/widgets/card_dialog.dart';
import 'package:battleplan/core/widgets/confirm_dialog.dart';
import 'package:battleplan/core/widgets/empty_state.dart';
import 'package:battleplan/core/widgets/plays_icon.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/chat/application/providers.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/plays/application/providers.dart';
import 'package:battleplan/features/plays/domain/play.dart';
import 'package:battleplan/features/plays/domain/play_gif.dart';
import 'package:battleplan/features/plays/domain/play_rules.dart';
import 'package:battleplan/features/plays/presentation/board_field.dart';
import 'package:battleplan/features/plays/presentation/board_painter.dart';
import 'package:battleplan/features/plays/presentation/phone_board.dart';
import 'package:battleplan/features/plays/presentation/play_board.dart';
import 'package:battleplan/features/plays/presentation/play_image.dart';
import 'package:battleplan/features/plays/presentation/shared_play_screen.dart';
import 'package:battleplan/features/plays/presentation/step_player.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// One play, for everyone on the team (BOARD-3, BOARD-4): the board, step
/// by step, and its notes, with Post to chat and Save as GIF under it
/// (BOARD-5), and Share, which sends the GIF through the share sheet.
/// Admins edit, duplicate, and delete it, and share a copy with another
/// team (BOARD-6).
class PlayScreen extends ConsumerStatefulWidget {
  const new({required this.groupId, required this.playId, super.key});

  final GroupId groupId;
  final PlayId playId;

  @override
  ConsumerState<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends ConsumerState<PlayScreen>
    with SingleTickerProviderStateMixin {
  int _step = 0;
  late final _player = StepPlayer(this);

  /// While posting: the picture is being drawn.
  bool _posting = false;

  /// While the GIF is being made: how far along, 0 to 1.
  double? _gifProgress;

  /// The GIF being made is to share rather than save.
  bool _gifToShare = false;

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  /// Plays the steps, the players and the ball gliding between them.
  Future<void> _playSteps(Play play) async {
    if (_player.playing) {
      setState(_player.stop);
      return;
    }
    final start = _step >= play.steps.length - 1 ? 0 : _step;
    setState(() => _step = start);
    await _player.play(
      play.steps,
      start: start,
      onStep: (i) => setState(() => _step = i),
    );
    if (mounted) setState(() {});
  }

  /// Puts the play on the coach's whiteboard to show or change it there:
  /// back to the whiteboard if it's underneath, else onto it.
  Future<void> _toWhiteboard(Play play) async {
    await ref.read(whiteboardStoreProvider).save(widget.groupId, (
      board: play.board,
      variant: play.variant,
      title: '',
      note: play.note,
      steps: play.steps,
    ));
    ref.read(whiteboardRevisionProvider.notifier).bump();
    if (!mounted) return;
    final router = GoRouter.of(context);
    final whiteboard = '/g/${widget.groupId.value}/plays';
    while (router.state.uri.path != whiteboard && router.canPop()) {
      router.pop();
    }
    if (router.state.uri.path != whiteboard) router.go(whiteboard);
  }

  /// Posts the play to the team's chat, and goes to the chat to see it
  /// (BOARD-5): a picture of its last step, with its name, that opens the
  /// play.
  Future<void> _postToChat(Play play) async {
    if (_posting) return;
    final l10n = AppLocalizations.of(context);
    // The team's chat stays alive from here until it's on screen, even if
    // it wasn't open yet, so the post goes out from the chat that shows it.
    final chat = chatMessagesProvider(widget.groupId);
    final keep = ref.listenManual(chat, (_, _) {});
    final colors = BoardColors.of(GumdropColors.of(context));
    setState(() => _posting = true);
    try {
      final photo = await playImage(play, colors: colors);
      if (!mounted) return;
      final messages = ref.read(chat.notifier);
      context.go('/g/${widget.groupId.value}/chat');
      await messages.sendPhotos(
        [photo],
        caption: play.title,
        playId: play.id.value,
      );
    } on Object {
      if (mounted) showAppSnackBar(context, l10n.playPostFailed);
    } finally {
      keep.close();
      if (mounted) setState(() => _posting = false);
    }
  }

  /// Makes the play's GIF and saves it to the phone's photos, or, in a
  /// browser, shares or downloads it (BOARD-5).
  Future<void> _saveGif(Play play) async {
    if (_gifProgress != null) return;
    final l10n = AppLocalizations.of(context);
    final saver = ref.read(photoSaverProvider);
    final sharer = ref.read(sharerProvider);
    final colors = BoardColors.of(GumdropColors.of(context));
    setState(() {
      _gifProgress = 0;
      _gifToShare = false;
    });
    try {
      final gif = await playGif(
        play,
        colors: colors,
        onProgress: (p) {
          if (mounted) setState(() => _gifProgress = p);
        },
      );
      final name = playGifName(play.title);
      if (saver.available) {
        final saved = await saver.saveImage(gif, name: name);
        if (mounted) {
          showAppSnackBar(
            context,
            saved ? l10n.playGifSaved : l10n.playGifSaveFailed,
          );
        }
      } else if (!await sharer.shareFile(
        gif,
        name: '$name.gif',
        mimeType: 'image/gif',
      )) {
        if (mounted) showAppSnackBar(context, l10n.playGifFailed);
      }
    } on Object {
      if (mounted) showAppSnackBar(context, l10n.playGifFailed);
    } finally {
      if (mounted) setState(() => _gifProgress = null);
    }
  }

  /// Makes the play's GIF and sends it through the share sheet (BOARD-5),
  /// to a text, an email, or another app; a browser without one downloads
  /// it.
  Future<void> _shareGif(Play play) async {
    if (_gifProgress != null) return;
    final l10n = AppLocalizations.of(context);
    final sharer = ref.read(sharerProvider);
    final colors = BoardColors.of(GumdropColors.of(context));
    setState(() {
      _gifProgress = 0;
      _gifToShare = true;
    });
    try {
      final gif = await playGif(
        play,
        colors: colors,
        onProgress: (p) {
          if (mounted) setState(() => _gifProgress = p);
        },
      );
      final shared = await sharer.shareFile(
        gif,
        name: '${playGifName(play.title)}.gif',
        mimeType: 'image/gif',
      );
      if (!shared && mounted) showAppSnackBar(context, l10n.playShareFailed);
    } on Object {
      if (mounted) showAppSnackBar(context, l10n.playShareFailed);
    } finally {
      if (mounted) setState(() => _gifProgress = null);
    }
  }

  Future<void> _duplicate(Play play) async {
    final l10n = AppLocalizations.of(context);
    final uid = ref.read(authUserProvider).value?.uid;
    if (uid == null) return;
    try {
      final id = await ref.read(playRepositoryProvider).create(
        play.groupId,
        UserId(uid),
        (
          board: play.board,
          variant: play.variant,
          title: l10n.playCopyOf(play.title),
          note: play.note,
          steps: play.steps,
        ),
      );
      if (!mounted) return;
      unawaited(context.push('/g/${widget.groupId.value}/plays/${id.value}'));
    } on AppFailure {
      if (mounted) showAppSnackBar(context, l10n.playSaveFailed);
    }
  }

  /// Shares a copy of the play with other teams (BOARD-6, #141): saves
  /// the copy under a new code, then shows the link and the code to send
  /// another coach.
  Future<void> _shareWithTeam(Play play) async {
    final l10n = AppLocalizations.of(context);
    final uid = ref.read(authUserProvider).value?.uid;
    if (uid == null) return;
    // By their name on the team, which the rules check; a super admin who
    // isn't on it, by their own.
    final name =
        ref.read(myMembershipProvider(widget.groupId))?.displayName ??
        ref.read(myProfileProvider).value?.displayName ??
        '';
    final String code;
    try {
      code = await ref
          .read(playRepositoryProvider)
          .share(play, UserId(uid), name);
    } on AppFailure {
      if (mounted) showAppSnackBar(context, l10n.playShareTeamFailed);
      return;
    }
    if (!mounted) return;
    await showCardDialog<void>(
      context: context,
      builder: (_) => ShareWithTeamDialog(code: code, title: play.title),
    );
  }

  Future<void> _delete(Play play) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showConfirmDialog(
      context,
      title: l10n.playDeleteTitle(play.title),
      confirmLabel: l10n.playDelete,
      cancelLabel: l10n.cancel,
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(playRepositoryProvider).delete(play.id);
      if (mounted) context.pop();
    } on AppFailure {
      if (mounted) showAppSnackBar(context, l10n.playDeleteFailed);
    }
  }

  void _edit(Play play) => unawaited(
    context.push('/g/${widget.groupId.value}/plays/${play.id.value}/edit'),
  );

  /// What's in More, for those who edit plays.
  List<PlayAction> _more(Play play) {
    final l10n = AppLocalizations.of(context);
    return [
      (
        label: l10n.playToWhiteboard,
        onPressed: () => unawaited(_toWhiteboard(play)),
      ),
      (label: l10n.playDuplicate, onPressed: () => unawaited(_duplicate(play))),
      (
        label: l10n.playShareTeam,
        onPressed: () => unawaited(_shareWithTeam(play)),
      ),
      (label: l10n.playDelete, onPressed: () => unawaited(_delete(play))),
    ];
  }

  /// The play on a phone (#209, as the owner's mockup had it): the field is
  /// the whole screen, with the play's name and the way back over its top
  /// and its steps, notes and buttons over its foot.
  Widget _onPhone(
    Play play, {
    required int step,
    required bool canEdit,
    required bool canPost,
  }) {
    final l10n = AppLocalizations.of(context);
    final making = _gifProgress != null;
    final progress = SizedBox.square(
      dimension: 18,
      child: CircularProgressIndicator(strokeWidth: 2, value: _gifProgress),
    );
    return Scaffold(
      body: PhoneBoard(
        board: play.board,
        variant: play.variant,
        drawing: (view) => Semantics(
          label: l10n.playBoardLabel(boardName(l10n, play.board)),
          image: true,
          // While playing, the play is drawn anew each frame.
          child: AnimatedBuilder(
            animation: _player.controller,
            builder: (context, _) => CustomPaint(
              painter: PlayPainter(
                board: play.board,
                variant: play.variant,
                view: view,
                elements: _player.elements(
                  play.steps,
                  play.steps[step].elements,
                ),
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
        top: PhoneBoardTop(
          name: play.title,
          onBack: (ModalRoute.of(context)?.impliesAppBarDismissal ?? false)
              ? () => Navigator.maybePop(context)
              : null,
          edit: canEdit
              ? (label: l10n.playEdit, onPressed: () => _edit(play))
              : null,
          more: canEdit ? _more(play) : const [],
        ),
        panel: PhonePlayPanel(
          step: step,
          total: play.steps.length,
          note: play.note,
          playing: _player.playing,
          onPlay: () => unawaited(_playSteps(play)),
          onShow: (i) => setState(() => _step = i),
          onNote: () => unawaited(_showNotes(play)),
          actions: [
            if (canPost)
              (
                icon: const Icon(AppIcons.send),
                label: l10n.playPostToChat,
                onPressed: _posting ? null : () => unawaited(_postToChat(play)),
                main: true,
              ),
            (
              icon: making && !_gifToShare
                  ? progress
                  : const Icon(AppIcons.download),
              label: making && !_gifToShare
                  ? l10n.playMakingGif
                  : l10n.playSaveGif,
              onPressed: making ? null : () => unawaited(_saveGif(play)),
              main: false,
            ),
            (
              icon: making && _gifToShare
                  ? progress
                  : const Icon(AppIcons.share),
              label: making && _gifToShare ? l10n.playMakingGif : l10n.share,
              onPressed: making ? null : () => unawaited(_shareGif(play)),
              main: false,
            ),
          ],
        ),
      ),
    );
  }

  /// The play's notes, whole, on a card.
  Future<void> _showNotes(Play play) => showCardDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(play.title),
      content: SingleChildScrollView(child: Text(play.note.trim())),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialog).pop(),
          child: Text(MaterialLocalizations.of(dialog).closeButtonLabel),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(playProvider(widget.playId));
    final play = async.value;
    final group = ref.watch(settledGroupProvider(widget.groupId)).value;
    final me = ref.watch(myMembershipProvider(widget.groupId));
    final superAdmin = ref.watch(authUserProvider).value?.isSuperAdmin ?? false;
    final canEdit =
        group != null && canEditPlays(group, me, superAdmin: superAdmin);
    final canPost = group != null && me != null && !group.isArchived;
    if (play == null) {
      return Scaffold(
        appBar: const CampAppBar(),
        body: async.isLoading
            ? const Center(child: CircularProgressIndicator())
            : EmptyState(
                art: const PlaysIcon(colorful: true, size: 64),
                message: l10n.playGone,
              ),
      );
    }
    final step = _step.clamp(0, play.steps.length - 1);
    if (MediaQuery.sizeOf(context).width < Breakpoints.phoneBoard) {
      return _onPhone(play, step: step, canEdit: canEdit, canPost: canPost);
    }
    return Scaffold(
      appBar: CampAppBar(
        title: Text(play.title, overflow: TextOverflow.ellipsis),
        actions: [
          if (canEdit) ...[
            IconButton(
              tooltip: l10n.playEdit,
              icon: const Icon(AppIcons.edit),
              onPressed: () => _edit(play),
            ),
            PlayMoreButton(actions: _more(play)),
          ],
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            // On what the whiteboard has round its board.
            final board = PageGround(
              child: Padding(
                padding: const EdgeInsets.all(Space.md),
                child: Center(
                  // While playing, the board repaints each frame.
                  child: AnimatedBuilder(
                    animation: _player.controller,
                    builder: (context, _) => PlayBoardView(
                      board: play.board,
                      variant: play.variant,
                      elements: _player.elements(
                        play.steps,
                        play.steps[step].elements,
                      ),
                      semanticLabel: l10n.playBoardLabel(
                        boardName(l10n, play.board),
                      ),
                    ),
                  ),
                ),
              ),
            );
            final steps = play.steps.length < 2
                ? null
                : Row(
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
                      const SizedBox(width: Space.sm),
                      IconButton.filledTonal(
                        // Ink on the cream (or navy) face: the theme's icon color is the
                        // page's, which is the face's own on a colored page (Olive, Candy).
                        style: IconButton.styleFrom(
                          foregroundColor: Theme.of(context)
                              .colorScheme
                              .onSecondaryContainer,
                        ),
                        tooltip: _player.playing
                            ? l10n.playStopPlaying
                            : l10n.playPlaySteps,
                        icon: Icon(
                          _player.playing ? AppIcons.stop : AppIcons.play,
                        ),
                        onPressed: () => unawaited(_playSteps(play)),
                      ),
                    ],
                  );
            // Post to chat for the team's members, and Save as GIF and
            // Share for everyone (BOARD-5).
            final making = _gifProgress != null;
            final progress = SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                value: _gifProgress,
              ),
            );
            final actions = Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.md,
                Space.xs,
                Space.md,
                Space.sm,
              ),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: Space.sm,
                runSpacing: Space.sm,
                children: [
                  if (canPost)
                    FilledButton.icon(
                      onPressed: _posting
                          ? null
                          : () => unawaited(_postToChat(play)),
                      icon: const Icon(AppIcons.send),
                      label: Text(l10n.playPostToChat),
                    ),
                  OutlinedButton.icon(
                    onPressed: making ? null : () => unawaited(_saveGif(play)),
                    icon: making && !_gifToShare
                        ? progress
                        : const Icon(AppIcons.download),
                    label: Text(
                      making && !_gifToShare
                          ? l10n.playMakingGif
                          : l10n.playSaveGif,
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: making ? null : () => unawaited(_shareGif(play)),
                    icon: making && _gifToShare
                        ? progress
                        : const Icon(AppIcons.share),
                    label: Text(
                      making && _gifToShare ? l10n.playMakingGif : l10n.share,
                    ),
                  ),
                ],
              ),
            );
            final note = play.note.isEmpty
                ? null
                : Padding(
                    padding: const EdgeInsets.all(Space.lg),
                    child: Text(play.note),
                  );
            // On a wide screen the notes sit beside the board.
            if (box.maxWidth >= 900 && note != null) {
              return Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        Expanded(child: board),
                        ?steps,
                        actions,
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 320,
                    child: SingleChildScrollView(child: note),
                  ),
                ],
              );
            }
            return Column(
              children: [
                Expanded(child: board),
                ?steps,
                actions,
                if (note != null)
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: box.maxHeight * 0.3),
                    child: SingleChildScrollView(child: note),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
