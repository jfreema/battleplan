import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/camp_round_border.dart';
import 'package:battleplan/core/design/candy.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/widgets/camo.dart';
import 'package:battleplan/core/widgets/camp_app_bar.dart';
import 'package:battleplan/core/widgets/card_dialog.dart';
import 'package:battleplan/core/widgets/confirm_dialog.dart';
import 'package:battleplan/core/widgets/full_screen_tab.dart';
import 'package:battleplan/core/widgets/plays_icon.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/players/application/providers.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/plays/application/providers.dart';
import 'package:battleplan/features/plays/domain/board_edit.dart';
import 'package:battleplan/features/plays/domain/board_layout.dart';
import 'package:battleplan/features/plays/domain/board_view.dart';
import 'package:battleplan/features/plays/domain/play.dart';
import 'package:battleplan/features/plays/presentation/board_field.dart';
import 'package:battleplan/features/plays/presentation/board_painter.dart';
import 'package:battleplan/features/plays/presentation/pass_arrow_icon.dart';
import 'package:battleplan/features/plays/presentation/phone_board.dart';
import 'package:battleplan/features/plays/presentation/play_board.dart';
import 'package:battleplan/features/plays/presentation/plays_screen.dart';
import 'package:battleplan/features/plays/presentation/step_player.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// What a finger, pencil, or mouse does on the board (BOARD-2).
enum BoardTool {
  move,
  team,
  opponent,
  ball,
  run,
  pass,
  block,
  draw,
  text,
  erase,
}

/// How far from a marker or line a touch still picks it: a fingertip.
const double _reachPixels = 28;

/// Draws a play (SPEC BOARD-1 to BOARD-3): the board fills the screen,
/// made for a tablet's touch and a laptop's mouse alike. Tools sit in a
/// rail beside the board on wide screens. On a phone the field runs to
/// every edge, with its controls floating over it ([PhoneBoard], #209).
///
/// As the [whiteboard], it's the coach's board: kept on this device until
/// it's cleared, a new board a tap away, and saved to the team's plays only
/// when asked. On a saved play, Save writes it and leaving with changes
/// asks first.
class PlayEditorScreen extends ConsumerStatefulWidget {
  const new({
    required this.groupId,
    required this.initial,
    this.playId,
    this.whiteboard = false,
    this.freshBoard = false,
    super.key,
  });

  final GroupId groupId;

  /// The saved play being changed, or null.
  final PlayId? playId;
  final bool whiteboard;

  /// The whiteboard starts as a new board, nothing drawn yet: a different
  /// board needs no asking.
  final bool freshBoard;

  /// What the board starts with.
  final PlayDraft initial;

  @override
  ConsumerState<PlayEditorScreen> createState() => _PlayEditorState();
}

class _PlayEditorState extends ConsumerState<PlayEditorScreen>
    with SingleTickerProviderStateMixin {
  late BoardEdit _edit = BoardEdit(steps: widget.initial.steps);
  late PlayBoard _board = widget.initial.board;
  late BoardVariant _variant = widget.initial.variant;
  late final _player = StepPlayer(this);
  late bool _untouched = widget.freshBoard;
  late String _title = widget.initial.title;
  late String _note = widget.initial.note;
  BoardTool _tool = BoardTool.move;
  String? _selected;
  bool _dirty = false;
  bool _saving = false;

  /// While dragging: where it began, what's dragged, and the last point.
  BoardEdit? _dragStart;
  String? _dragId;
  BoardPoint? _dragLast;

  /// An arrow or line being drawn, in the points of the view it's drawn on.
  List<BoardPoint>? _drawing;

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  PlayDraft get _draftNow => (
    board: _board,
    variant: _variant,
    title: _title,
    note: _note,
    steps: _edit.steps,
  );

  /// [next] on the board. The whiteboard keeps it on the device, except
  /// each move while dragging ([persist] false; the drag's end does).
  void _set(BoardEdit next, {bool dirty = true, bool persist = true}) {
    setState(() {
      _edit = next;
      _dirty = _dirty || dirty;
      _untouched = _untouched && !dirty;
    });
    if (widget.whiteboard && persist) {
      unawaited(
        ref.read(whiteboardStoreProvider).save(widget.groupId, _draftNow),
      );
    }
  }

  BoardElement? _byId(String? id) {
    for (final e in _edit.elements) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// The next free number for a team marker: 1, 2, 3...
  String _nextNumber() {
    final used = {
      for (final e in _edit.elements)
        if (e is MarkerElement && e.side == MarkerSide.team) e.label,
    };
    var n = 1;
    while (used.contains('$n')) {
      n++;
    }
    return '$n';
  }

  // ---- Touch ---------------------------------------------------------------------
  //
  // A touch is on the [BoardView] the field is shown in, 0 to 1 across and
  // down it and [width] pixels across: what's near it is what looks near
  // it, and what it draws or drags goes into the play in the field's points.

  /// The element under a finger at [p].
  BoardElement? _hit(BoardPoint p, BoardView view, double width) => hitTest(
    [for (final e in _edit.elements) view.showElement(e)],
    p,
    view.aspect,
    tolerance: _reachPixels / width,
  );

  /// A tap at [p].
  Future<void> _tap(BoardPoint p, BoardView view, double width) async {
    if (_player.playing) return;
    final l10n = AppLocalizations.of(context);
    final hit = _hit(p, view, width);
    final at = view.fieldAt(p);
    switch (_tool) {
      case BoardTool.move:
        setState(() => _selected = hit?.id);
      case BoardTool.erase:
        if (hit != null) {
          _set(_edit.remove(hit.id));
          _selected = null;
        }
      case BoardTool.team || BoardTool.opponent || BoardTool.ball:
        if (!_edit.hasRoom) {
          showAppSnackBar(context, l10n.playFull(Limits.playElementsMax));
          return;
        }
        final side = switch (_tool) {
          BoardTool.team => MarkerSide.team,
          BoardTool.opponent => MarkerSide.opponent,
          _ => MarkerSide.ball,
        };
        _set(
          _edit.add(
            BoardElement.marker(
              id: newElementId(),
              at: at,
              side: side,
              label: side == MarkerSide.team ? _nextNumber() : '',
            ),
          ),
        );
      case BoardTool.text:
        final text = await askPlayText(
          context,
          title: l10n.playNoteOnBoard,
          label: l10n.playNoteOnBoardLabel,
          maxLength: Limits.playTextMax,
        );
        if (text == null || text.isEmpty || !mounted) return;
        _set(
          _edit.add(BoardElement.note(id: newElementId(), at: at, text: text)),
        );
      case BoardTool.run || BoardTool.pass || BoardTool.block || BoardTool.draw:
        break;
    }
  }

  void _panStart(BoardPoint p, BoardView view, double width) {
    if (_player.playing) return;
    switch (_tool) {
      case BoardTool.move:
        final hit = _hit(p, view, width);
        if (hit == null) return;
        setState(() {
          // A drag moves it; only a tap picks it, so the step's controls
          // stay in reach on a phone (and what was picked stays picked).
          if (_selected != hit.id) _selected = null;
          _dragStart = _edit;
          _dragId = hit.id;
          _dragLast = p;
        });
      case BoardTool.run || BoardTool.pass || BoardTool.block || BoardTool.draw:
        if (!_edit.hasRoom) return;
        setState(() => _drawing = [p]);
      case BoardTool.team ||
          BoardTool.opponent ||
          BoardTool.ball ||
          BoardTool.text ||
          BoardTool.erase:
        break;
    }
  }

  void _panUpdate(BoardPoint p, BoardView view) {
    if (_drawing case final path?) {
      setState(() => _drawing = [...path, p]);
      return;
    }
    final last = _dragLast;
    final dragged = _byId(_dragId);
    if (last == null || dragged == null) return;
    final moved = moveElement(
      view.showElement(dragged),
      p.x - last.x,
      p.y - last.y,
    );
    _set(_edit.moveLive(view.fieldElement(moved)), persist: false);
    _dragLast = p;
  }

  void _panEnd(BoardView view, double width) {
    if (_drawing case final path?) {
      setState(() => _drawing = null);
      final points = simplifyPath(path, view.aspect);
      // A tap-length scribble isn't an arrow.
      if (boardDistance(points.first, points.last, view.aspect) * width < 12 &&
          points.length <= 2) {
        return;
      }
      _set(_edit.add(_drawn(newElementId(), points, view)));
      return;
    }
    if (_dragStart case final start?) {
      _set(_edit.commitFrom(start));
    }
    setState(() {
      _dragStart = null;
      _dragId = null;
      _dragLast = null;
    });
  }

  /// What the tool in hand draws along [path] in [view].
  BoardElement _drawn(String id, List<BoardPoint> path, BoardView view) {
    final points = [for (final p in path) view.fieldAt(p)];
    return _tool == BoardTool.draw
        ? BoardElement.line(id: id, points: points)
        : BoardElement.arrow(
            id: id,
            kind: switch (_tool) {
              BoardTool.pass => ArrowKind.pass,
              BoardTool.block => ArrowKind.block,
              _ => ArrowKind.run,
            },
            points: points,
          );
  }

  // ---- Selection ------------------------------------------------------------------

  Future<void> _editSelected() async {
    final l10n = AppLocalizations.of(context);
    final e = _byId(_selected);
    switch (e) {
      case MarkerElement():
        final next = await _MarkerLabelSheet.show(context, widget.groupId, e);
        if (next != null && mounted) _set(_edit.replace(next));
      case NoteElement():
        final text = await askPlayText(
          context,
          title: l10n.playNoteOnBoard,
          label: l10n.playNoteOnBoardLabel,
          maxLength: Limits.playTextMax,
          initial: e.text,
        );
        if (text == null || !mounted) return;
        _set(
          text.isEmpty
              ? _edit.remove(e.id)
              : _edit.replace(e.copyWith(text: text)),
        );
      case ArrowElement() || LineElement() || null:
        break;
    }
  }

  void _deleteSelected() {
    final id = _selected;
    if (id == null) return;
    _set(_edit.remove(id));
    setState(() => _selected = null);
  }

  // ---- Saving ---------------------------------------------------------------------

  Future<void> _rename() async {
    final l10n = AppLocalizations.of(context);
    final title = await askPlayText(
      context,
      title: l10n.playName,
      label: l10n.playNameLabel,
      maxLength: Limits.playTitleMax,
      initial: _title,
    );
    if (title == null || title.isEmpty || !mounted) return;
    setState(() {
      _title = title;
      _dirty = true;
    });
  }

  Future<void> _editNote() async {
    final l10n = AppLocalizations.of(context);
    final note = await askPlayText(
      context,
      title: l10n.playNotes,
      label: l10n.playNotesLabel,
      maxLength: Limits.playNoteMax,
      initial: _note,
      multiline: true,
    );
    if (note == null || !mounted) return;
    setState(() {
      _note = note;
      _dirty = true;
    });
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    if (_title.trim().isEmpty || widget.whiteboard) {
      await _rename();
      if (_title.trim().isEmpty || !mounted) return;
    }
    final uid = ref.read(authUserProvider).value?.uid;
    if (uid == null) return;
    setState(() => _saving = true);
    final draft = _draftNow;
    try {
      final repo = ref.read(playRepositoryProvider);
      final g = widget.groupId.value;
      if (widget.playId case final id?) {
        await repo.update(id, draft);
        if (!mounted) return;
        setState(() => _dirty = false);
        context.pop();
      } else if (widget.whiteboard) {
        // The whiteboard keeps its drawing; the team gets a copy.
        await repo.create(widget.groupId, UserId(uid), draft);
        if (!mounted) return;
        showAppSnackBar(context, l10n.playSaved(_title));
      } else {
        final id = await repo.create(widget.groupId, UserId(uid), draft);
        if (!mounted) return;
        setState(() => _dirty = false);
        context.pushReplacement('/g/$g/plays/${id.value}');
      }
    } on AppFailure catch (e) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        e is PermissionDenied ? l10n.notAllowed : l10n.playSaveFailed,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _openSaved() =>
      unawaited(context.push('/g/${widget.groupId.value}/plays/saved'));

  /// A different board, or a fresh one (the whiteboard's eraser for
  /// everything): asks first when there's drawing to lose.
  Future<void> _newBoard() async {
    final l10n = AppLocalizations.of(context);
    final choice = await showNewPlaySheet(context, _board);
    if (choice == null || !mounted) return;
    if (!_untouched) {
      final ok = await showConfirmDialog(
        context,
        title: l10n.playNewBoardTitle,
        message: l10n.playNewBoardBody,
        confirmLabel: l10n.playNewBoardConfirm,
        cancelLabel: l10n.cancel,
        destructive: true,
      );
      if (!ok || !mounted) return;
    }
    final draft = draftFor(choice);
    setState(() {
      _board = draft.board;
      _variant = draft.variant;
      _title = '';
      _note = '';
      _selected = null;
    });
    _set(BoardEdit(steps: draft.steps), dirty: false);
    setState(() => _untouched = true);
  }

  /// Plays the steps from this one (or the first, from the last), the
  /// players and the ball gliding between them; again to stop.
  Future<void> _playSteps() async {
    if (_player.playing) {
      setState(_player.stop);
      return;
    }
    setState(() => _selected = null);
    final start = _edit.step == _edit.steps.length - 1 ? 0 : _edit.step;
    _set(_edit.show(start), dirty: false, persist: false);
    await _player.play(
      _edit.steps,
      start: start,
      onStep: (i) => _set(_edit.show(i), dirty: false, persist: false),
    );
    if (mounted) setState(() {});
  }

  Future<bool> _confirmLeave() async {
    if (!_dirty) return true;
    final l10n = AppLocalizations.of(context);
    return await showConfirmDialog(
      context,
      title: l10n.playDiscardTitle,
      message: l10n.playDiscardBody,
      confirmLabel: l10n.playDiscard,
      cancelLabel: l10n.playKeepEditing,
      destructive: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selected = _byId(_selected);
    final undo = _edit.canUndo ? () => _set(_edit.undo()) : null;
    final redo = _edit.canRedo ? () => _set(_edit.redo()) : null;
    // A laptop's keys: undo, redo, delete, and Escape to let go.
    final shortcuts = <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): ?undo,
      const SingleActivator(LogicalKeyboardKey.keyZ, control: true): ?undo,
      const SingleActivator(LogicalKeyboardKey.keyZ, meta: true, shift: true):
          ?redo,
      const SingleActivator(
        LogicalKeyboardKey.keyZ,
        control: true,
        shift: true,
      ): ?redo,
      const SingleActivator(LogicalKeyboardKey.keyY, control: true): ?redo,
      if (selected != null) ...{
        const SingleActivator(LogicalKeyboardKey.delete): _deleteSelected,
        const SingleActivator(LogicalKeyboardKey.backspace): _deleteSelected,
      },
      const SingleActivator(LogicalKeyboardKey.escape): () =>
          setState(() => _selected = null),
    };
    // On a phone the field is the whole screen, everything else floating
    // over it (BOARD-2, #209); a tablet or laptop has room for bars.
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.phoneBoard;
    final saveLabel = widget.whiteboard ? l10n.playSaveToTeam : l10n.save;
    final many = _edit.steps.length > 1;
    void onSaveTapped() => unawaited(_save());
    final saved = (label: l10n.playsSaved, onPressed: _openSaved);
    final newBoard = (
      label: l10n.playNewBoard,
      onPressed: () => unawaited(_newBoard()),
    );
    // What's in More. A phone's whiteboard keeps saving, the saved plays
    // and a new board here too, and a phone's step is removed here.
    final more = <PlayAction>[
      if (widget.whiteboard && phone) ...[
        (label: saveLabel, onPressed: _saving ? null : onSaveTapped),
        saved,
        newBoard,
      ],
      if (!widget.whiteboard)
        (label: l10n.playRename, onPressed: () => unawaited(_rename())),
      (label: l10n.playNotes, onPressed: () => unawaited(_editNote())),
      if (phone && many)
        (label: l10n.playRemoveStep, onPressed: () => _set(_edit.removeStep())),
      (label: l10n.playClearStep, onPressed: () => _set(_edit.clear())),
    ];
    void onShow(int i) => _set(_edit.show(i), dirty: false);
    void onAdd() => _set(_edit.addStep());
    void onRemove() => _set(_edit.removeStep());
    void onPlay() => unawaited(_playSteps());
    void onEditSelected() => unawaited(_editSelected());

    return PopScope(
      canPop: widget.whiteboard || !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmLeave() && context.mounted) {
          setState(() => _dirty = false);
          context.pop();
        }
      },
      child: CallbackShortcuts(
        bindings: shortcuts,
        child: Focus(
          autofocus: true,
          child: Scaffold(
            // A text box over the board doesn't squeeze the field.
            resizeToAvoidBottomInset: !phone,
            appBar: phone
                ? null
                : CampAppBar(
                    title: widget.whiteboard
                        ? Text(l10n.tabPlays)
                        : InkWell(
                            onTap: () => unawaited(_rename()),
                            child: Text(
                              _title.isEmpty ? l10n.playUntitled : _title,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                    actions: [
                      if (widget.whiteboard) ...[
                        IconButton(
                          tooltip: l10n.playNewBoard,
                          icon: const PlaysIcon(),
                          onPressed: () => unawaited(_newBoard()),
                        ),
                        // Named, not just an icon, so it's found; snug, so
                        // the bar fits half an iPad (#85).
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: Space.sm,
                            ),
                          ),
                          onPressed: _openSaved,
                          icon: const Icon(AppIcons.savedPlays),
                          label: Text(l10n.playsSaved),
                        ),
                      ],
                      IconButton(
                        tooltip: l10n.playUndo,
                        icon: const Icon(AppIcons.undo),
                        onPressed: undo,
                      ),
                      IconButton(
                        tooltip: l10n.playRedo,
                        icon: const Icon(AppIcons.redo),
                        onPressed: redo,
                      ),
                      PlayMoreButton(actions: more),
                      // A little in from the edge: the push button's own
                      // shadow takes a few pixels at its right (#85).
                      Padding(
                        padding: const EdgeInsets.only(right: Space.sm),
                        child: FilledButton(
                          onPressed: _saving ? null : () => unawaited(_save()),
                          child: Text(saveLabel),
                        ),
                      ),
                    ],
                  ),
            body: phone
                ? _phoneBoard(
                    selected: selected,
                    onUndo: undo,
                    onRedo: redo,
                    more: more,
                    boards: widget.whiteboard ? [saved, newBoard] : const [],
                    save: widget.whiteboard
                        ? null
                        : (
                            label: saveLabel,
                            onPressed: _saving ? null : onSaveTapped,
                          ),
                    onShow: onShow,
                    onAdd: onAdd,
                    onPlay: onPlay,
                  )
                : SafeArea(
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final wide = box.maxWidth >= 720;
                        final board = _boardArea();
                        final tools = _Tools(
                          tool: _tool,
                          board: _board,
                          vertical: wide,
                          onTool: _pickTool,
                        );
                        final steps = _StepsBar(
                          edit: _edit,
                          playing: _player.playing,
                          onPlay: onPlay,
                          selected: selected,
                          onShow: onShow,
                          onAdd: onAdd,
                          onRemove: onRemove,
                          onEditSelected: onEditSelected,
                          onDeleteSelected: _deleteSelected,
                        );
                        if (wide) {
                          return Row(
                            children: [
                              tools,
                              const VerticalDivider(width: 1),
                              Expanded(
                                child: Column(
                                  children: [
                                    Expanded(child: board),
                                    steps,
                                  ],
                                ),
                              ),
                            ],
                          );
                        }
                        return Column(
                          children: [
                            Expanded(child: board),
                            steps,
                            tools,
                          ],
                        );
                      },
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  void _pickTool(BoardTool t) => setState(() {
    _tool = t;
    if (t != BoardTool.move) _selected = null;
  });

  /// A phone's board (#209): the field to every edge, its controls over it.
  Widget _phoneBoard({
    required BoardElement? selected,
    required VoidCallback? onUndo,
    required VoidCallback? onRedo,
    required List<PlayAction> more,
    required List<PlayAction> boards,
    required PlayAction? save,
    required ValueChanged<int> onShow,
    required VoidCallback onAdd,
    required VoidCallback onPlay,
  }) {
    final l10n = AppLocalizations.of(context);
    // The whiteboard is its tab: back to the one I came from. A saved play
    // goes back to the play, asking first when there are changes.
    final back =
        FullScreenTab.backOf(context) ??
        ((ModalRoute.of(context)?.impliesAppBarDismissal ?? false)
            ? () => Navigator.maybePop(context)
            : null);
    return PhoneBoard(
      board: _board,
      variant: _variant,
      drawing: _drawnBoard,
      top: PhoneBoardTop(
        name: _title.isNotEmpty
            ? _title
            : widget.whiteboard
            ? boardName(l10n, _board)
            : l10n.playUntitled,
        onBack: back,
        history: (undo: onUndo, redo: onRedo),
        onRename: widget.whiteboard ? null : () => unawaited(_rename()),
        boards: boards,
        save: save,
        more: more,
      ),
      foot: PhoneBoardFoot(
        edit: _edit,
        playing: _player.playing,
        selected: selected,
        note: _note,
        onShow: onShow,
        onAdd: onAdd,
        onPlay: onPlay,
        onSaved: widget.whiteboard ? _openSaved : null,
        onEditSelected: () => unawaited(_editSelected()),
        onDeleteSelected: _deleteSelected,
        tools: _Tools(
          tool: _tool,
          board: _board,
          vertical: false,
          compact: true,
          onTool: _pickTool,
        ),
      ),
    );
  }

  /// The board, as big as it fits, on the page, framed in ink all round
  /// (#87).
  Widget _boardArea() => PageGround(
    child: Padding(
      padding: const EdgeInsets.all(Space.md),
      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(
              color: GumdropColors.of(context).ink,
              width: InkLine.width,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(InkLine.width),
            child: _drawnBoard(BoardView.flat(_board, _variant)),
          ),
        ),
      ),
    ),
  );

  /// The board itself as [view] shows it, drawn and touched.
  Widget _drawnBoard(BoardView view) => AspectRatio(
    aspectRatio: view.aspect,
    child: LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final width = size.width;
        BoardPoint at(Offset o) => (
          x: (o.dx / size.width).clamp(0.0, 1.0),
          y: (o.dy / size.height).clamp(0.0, 1.0),
        );
        final path = _drawing;
        return GestureDetector(
          key: const ValueKey('playBoard'),
          behavior: HitTestBehavior.opaque,
          // Report where a drag began, not where it was recognized:
          // arrows start at the finger.
          dragStartBehavior: DragStartBehavior.down,
          onTapUp: (d) => unawaited(_tap(at(d.localPosition), view, width)),
          onDoubleTap: _selected == null
              ? null
              : () => unawaited(_editSelected()),
          onPanStart: (d) => _panStart(at(d.localPosition), view, width),
          onPanUpdate: (d) => _panUpdate(at(d.localPosition), view),
          onPanEnd: (_) => _panEnd(view, width),
          // Square, inside its ink (#87); on a phone's full screen a player
          // at the edge stands whole on the ground around it.
          child: ClipRect(
            clipBehavior: view.onPhone ? Clip.none : Clip.hardEdge,
            // While playing, the board repaints each frame.
            child: AnimatedBuilder(
              animation: _player.controller,
              builder: (context, child) => CustomPaint(
                size: size,
                painter: PlayPainter(
                  board: _board,
                  variant: _variant,
                  elements: _player.elements(_edit.steps, _edit.elements),
                  // What's being dragged is ringed while it moves.
                  selectedId: _dragId ?? _selected,
                  draft: path == null || path.length < 2
                      ? null
                      : _drawn('_', path, view),
                  view: view,
                  colors: BoardColors.of(GumdropColors.of(context)),
                  dark: Theme.of(context).brightness == Brightness.dark,
                ),
                child: child,
              ),
              child: Semantics(
                label: AppLocalizations.of(context).playBoardLabel(
                  boardName(AppLocalizations.of(context), _board),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// The tools: big enough for a finger, with their names for mice and
/// screen readers.
class _Tools extends StatelessWidget {
  const new({
    required this.tool,
    required this.board,
    required this.vertical,
    required this.onTool,
    this.compact = false,
  });

  final BoardTool tool;
  final PlayBoard board;
  final bool vertical;
  final ValueChanged<BoardTool> onTool;

  /// A phone's: a finger's size, no more, floating over the field's foot
  /// with no panel behind them (#210).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final football = board == PlayBoard.football;
    // The mockup's tools (#87): the ball is the board's sport's, and a pass
    // is a dashed arrow, as it's drawn on the board.
    final items = <(BoardTool, Widget, String)>[
      (BoardTool.move, const Icon(AppIcons.toolMove), l10n.toolMove),
      (
        BoardTool.team,
        const Icon(AppIcons.toolTeam),
        football ? l10n.toolOffense : l10n.toolTeam,
      ),
      (
        BoardTool.opponent,
        const Icon(AppIcons.toolOpponent),
        football ? l10n.toolDefense : l10n.toolOpponent,
      ),
      (BoardTool.ball, Icon(AppIcons.toolBallOn(board)), l10n.toolBall),
      (BoardTool.run, const Icon(AppIcons.toolRun), l10n.toolRun),
      (BoardTool.pass, const PassArrowIcon(), l10n.toolPass),
      (BoardTool.block, const Icon(AppIcons.toolBlock), l10n.toolBlock),
      (BoardTool.draw, const Icon(AppIcons.toolDraw), l10n.toolDraw),
      (BoardTool.text, const Icon(AppIcons.toolText), l10n.toolText),
      (BoardTool.erase, const Icon(AppIcons.toolErase), l10n.toolErase),
    ];
    final side = compact ? kMinInteractiveDimension : 52.0;
    // Boot Camp Mix (#85): round buttons in the panel color in an ink
    // outline (#87), glossy balls on a lip (#98), on the tools row's own
    // color; the tool in hand is mustard with ink on it, straight like
    // everything else (Fresh Coat, #209).
    final c = GumdropColors.of(context);
    final mustard = c.roles.palette.mustard;
    final toolStyle = ButtonStyle(
      backgroundColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? mustard : c.surface,
      ),
      // The panel's lettering on the panel color (#86).
      foregroundColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.ink : c.card.textOnPage,
      ),
      iconColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.ink : c.card.textOnPage,
      ),
      shape: WidgetStateProperty.resolveWith((s) {
        final face = s.contains(WidgetState.selected) ? mustard : c.surface;
        return CampRoundBorder(
          side: BorderSide(color: c.ink, width: InkLine.width),
          lip: Candy.lipOf(face),
          ink: c.ink,
          highlight: Candy.highlightOn(face),
          shine: Candy.ballShineOn(face),
        );
      }),
    );
    final buttons = [
      for (final (t, icon, label) in items)
        Padding(
          padding: EdgeInsets.all(compact ? 3 : Space.xs),
          // One button to a screen reader, its name and its tap together.
          child: MergeSemantics(
            child: Tooltip(
              message: label,
              child: Semantics(
                selected: t == tool,
                button: true,
                label: label,
                child: IconButton.filledTonal(
                  isSelected: t == tool,
                  style: toolStyle,
                  iconSize: compact ? 23 : 24,
                  constraints: BoxConstraints.tightFor(
                    width: side,
                    height: side,
                  ),
                  onPressed: () => onTool(t),
                  icon: icon,
                ),
              ),
            ),
          ),
        ),
    ];
    // On the tools row's color, ruled off from the board in ink. The icons
    // are a little bolder, as the mockup's are (#87).
    final rule = BorderSide(color: c.ink, width: InkLine.width);
    if (compact) {
      // Bare, floating over the field, off the phone's edge as they scroll
      // (#210).
      return IconTheme.merge(
        data: const IconThemeData(weight: 600),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          // The row is as wide as the phone, and the buttons' undersides
          // hang a little below it: cut, they'd have flat feet.
          clipBehavior: Clip.none,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          child: Row(children: buttons),
        ),
      );
    }
    return IconTheme.merge(
      data: const IconThemeData(weight: 600),
      child: vertical
          ? DecoratedBox(
              decoration: BoxDecoration(
                color: c.roles.palette.toolsRow,
                border: Border(left: rule),
              ),
              child: SizedBox(
                width: 72,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: Space.sm),
                  child: Column(children: buttons),
                ),
              ),
            )
          : DecoratedBox(
              decoration: BoxDecoration(
                color: c.roles.palette.toolsRow,
                border: Border(top: rule),
              ),
              child: SizedBox(
                height: 68,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: Space.sm),
                  child: Row(children: buttons),
                ),
              ),
            ),
    );
  }
}

/// The steps (BOARD-3), and what to do with the picked element.
class _StepsBar extends StatelessWidget {
  const new({
    required this.edit,
    required this.playing,
    required this.onPlay,
    required this.selected,
    required this.onShow,
    required this.onAdd,
    required this.onRemove,
    required this.onEditSelected,
    required this.onDeleteSelected,
  });

  final BoardEdit edit;
  final bool playing;
  final VoidCallback onPlay;
  final BoardElement? selected;
  final ValueChanged<int> onShow;
  final VoidCallback onAdd;
  final VoidCallback onRemove;
  final VoidCallback onEditSelected;
  final VoidCallback onDeleteSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final s = selected;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.md),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: Space.md,
        children: [
          // The steps, then what to do with them.
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: l10n.playStepBack,
                icon: const Icon(AppIcons.stepBack),
                onPressed: edit.step > 0 ? () => onShow(edit.step - 1) : null,
              ),
              Text(l10n.playStepOf(edit.step + 1, edit.steps.length)),
              IconButton(
                tooltip: l10n.playStepNext,
                icon: const Icon(AppIcons.stepNext),
                onPressed: edit.step < edit.steps.length - 1
                    ? () => onShow(edit.step + 1)
                    : null,
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (edit.steps.length > 1)
                IconButton.filledTonal(
                  // Ink on the cream (or navy) face: the theme's icon color is the
                  // page's, which is the face's own on a colored page (Olive, Candy).
                  style: IconButton.styleFrom(
                    foregroundColor: Theme.of(context)
                        .colorScheme
                        .onSecondaryContainer,
                  ),
                  tooltip: playing ? l10n.playStopPlaying : l10n.playPlaySteps,
                  icon: Icon(playing ? AppIcons.stop : AppIcons.play),
                  onPressed: onPlay,
                ),
              TextButton.icon(
                onPressed: edit.canAddStep && !playing ? onAdd : null,
                icon: const Icon(AppIcons.add),
                label: Text(l10n.playAddStep),
              ),
              if (edit.steps.length > 1)
                IconButton(
                  tooltip: l10n.playRemoveStep,
                  icon: const Icon(AppIcons.delete),
                  onPressed: onRemove,
                ),
            ],
          ),
          if (s != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (s is MarkerElement || s is NoteElement)
                  TextButton.icon(
                    onPressed: onEditSelected,
                    icon: const Icon(AppIcons.edit),
                    label: Text(
                      s is MarkerElement ? l10n.playLabel : l10n.playEditNote,
                    ),
                  ),
                TextButton.icon(
                  onPressed: onDeleteSelected,
                  icon: const Icon(AppIcons.delete),
                  label: Text(l10n.playDeleteItem),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// A marker's label: typed (a number or a position), or a roster player's
/// (BOARD-2). The label is only drawn on the play; nothing is saved on the
/// player (BOARD-4).
class _MarkerLabelSheet extends ConsumerStatefulWidget {
  const new({required this.groupId, required this.marker});

  final GroupId groupId;
  final MarkerElement marker;

  static Future<MarkerElement?> show(
    BuildContext context,
    GroupId groupId,
    MarkerElement marker,
  ) => showCardSheet<MarkerElement>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _MarkerLabelSheet(groupId: groupId, marker: marker),
  );

  @override
  ConsumerState<_MarkerLabelSheet> createState() => _MarkerLabelState();
}

class _MarkerLabelState extends ConsumerState<_MarkerLabelSheet> {
  late final _label = TextEditingController(text: widget.marker.label);

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  void _done(String label, {PlayerId? player}) =>
      Navigator.of(context)
          .pop(widget.marker.copyWith(label: label.trim(), playerId: player));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final players = widget.marker.side == MarkerSide.team
        ? ref.watch(playersProvider(widget.groupId)).value ?? const <Player>[]
        : const <Player>[];
    return Padding(
      padding: EdgeInsets.fromLTRB(
        Space.xl,
        0,
        Space.xl,
        Space.xl + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.playLabel, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: Space.md),
          TextField(
            controller: _label,
            autofocus: true,
            maxLength: Limits.playLabelMax,
            decoration: InputDecoration(
              labelText: l10n.playLabelField,
              helperText: l10n.playLabelHelp,
            ),
            onSubmitted: _done,
          ),
          if (players.isNotEmpty) ...[
            const SizedBox(height: Space.md),
            Text(l10n.playLabelPlayer),
            const SizedBox(height: Space.sm),
            Wrap(
              spacing: Space.sm,
              runSpacing: Space.sm,
              children: [
                for (final p in players)
                  ActionChip(
                    label: Text(
                      [
                        p.displayName,
                        if (p.jerseyNumber case final n?) '#$n',
                      ].join(' '),
                    ),
                    onPressed: () => _done(
                      markerLabelFor(p.displayName, p.jerseyNumber),
                      player: p.id,
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: Space.lg),
          FilledButton(
            onPressed: () => _done(_label.text),
            child: Text(l10n.save),
          ),
        ],
      ),
    );
  }
}

/// What a marker for a roster player says: their number, or else their
/// first name, as short as a marker holds.
String markerLabelFor(String name, String? number) {
  if (number != null && number.trim().isNotEmpty) return number.trim();
  final first = name.trim().split(RegExp(r'\s+')).first;
  return first.length > Limits.playLabelMax
      ? first.substring(0, Limits.playLabelMax)
      : first;
}
