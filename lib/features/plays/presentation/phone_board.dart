import 'dart:math' as math;

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/camp_round_border.dart';
import 'package:battleplan/core/design/candy.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_buttons.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/gumdrop_style.dart';
import 'package:battleplan/core/design/team_theme.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/widgets/camp_lettering.dart';
import 'package:battleplan/core/widgets/focus_ring_ink.dart';
import 'package:battleplan/core/widgets/sweater_knit.dart';
import 'package:battleplan/features/plays/domain/board_edit.dart';
import 'package:battleplan/features/plays/domain/board_view.dart';
import 'package:battleplan/features/plays/domain/play.dart';
import 'package:battleplan/features/plays/presentation/board_field.dart';
import 'package:battleplan/features/plays/presentation/board_painter.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// An action in a menu: its name, and what it does (null when it can't
/// be done now).
typedef PlayAction = ({String label, VoidCallback? onPressed});

/// More: the editor's [actions] that have no button of their own.
class PlayMoreButton extends StatelessWidget {
  const new({required this.actions, super.key});

  final List<PlayAction> actions;

  @override
  Widget build(BuildContext context) => PopupMenuButton<VoidCallback>(
    tooltip: AppLocalizations.of(context).playMore,
    // The app's dots, not the platform's (#14).
    icon: const Icon(AppIcons.more),
    onSelected: (action) => action(),
    itemBuilder: (_) => _items(actions),
  );
}

List<PopupMenuEntry<VoidCallback>> _items(List<PlayAction> actions) => [
  for (final a in actions)
    PopupMenuItem(
      value: a.onPressed,
      enabled: a.onPressed != null,
      child: Text(a.label),
    ),
];

/// A phone's whiteboard or play editor (BOARD-2; Fresh Coat, #209, from the
/// owner's "i like the whole screen plays screen"): the field fills the
/// phone, edge to edge and under the status bar, with [top] floating over
/// its top and [foot] over its foot.
///
/// The [drawing], what a play is drawn on, has all the room between the two,
/// and the field is drawn to fill it ([BoardView.phone]), corners, end lines
/// and all. What's around it runs on to every edge ([BoardGroundPainter]):
/// the ballpark's grass, a gym's floor, the rest of a half court. It shows
/// between the buttons too, which float with no panel behind them (#210,
/// the owner's pick 1 of the mockups of 2026-12-22, on every sport's board).
class PhoneBoard extends StatelessWidget {
  const new({
    required this.board,
    required this.variant,
    required this.drawing,
    required this.top,
    required this.foot,
    super.key,
  });

  final PlayBoard board;
  final BoardVariant variant;
  final Widget Function(BoardView view) drawing;
  final Widget top;
  final Widget foot;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final colors = BoardColors.of(GumdropColors.of(context));
    // A sweater scheme's Christmas lights, across the top as they are over
    // its headers (#200).
    final sweater = colors.sweater;
    final lights = sweater?.touches.lights;
    // The status bar's clock is on the field itself, whatever the scheme:
    // white on grass and on knitting, dark on a wooden floor.
    final light = switch (board) {
      _ when sweater != null => true,
      PlayBoard.basketball || PlayBoard.volleyball => false,
      PlayBoard.blank => dark,
      _ => true,
    };
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: light ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: ClipRect(
        child: CustomMultiChildLayout(
          delegate: _PhoneBoardDelegate(insets: MediaQuery.paddingOf(context)),
          children: [
            // First, so the floating pieces are over it.
            LayoutId(
              id: _Piece.board,
              child: LayoutBuilder(
                builder: (context, box) {
                  final view = BoardView.phone(
                    board,
                    variant,
                    width: box.maxWidth,
                    height: box.maxHeight,
                  );
                  return CustomPaint(
                    painter: BoardGroundPainter(
                      board: board,
                      variant: variant,
                      view: view,
                      colors: colors,
                      dark: dark,
                      reach: MediaQuery.sizeOf(context).longestSide,
                    ),
                    // The field stays as it is while the play is drawn on.
                    child: RepaintBoundary(child: drawing(view)),
                  );
                },
              ),
            ),
            if (sweater != null && lights != null)
              LayoutId(
                id: _Piece.lights,
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: LightStringPainter(lights, sweater.ink),
                  ),
                ),
              ),
            LayoutId(id: _Piece.top, child: top),
            LayoutId(id: _Piece.foot, child: foot),
          ],
        ),
      ),
    );
  }
}

enum _Piece { board, lights, top, foot }

class _PhoneBoardDelegate extends MultiChildLayoutDelegate {
  new({required this.insets});

  /// The status bar's room, the home indicator's, and a notch's.
  final EdgeInsets insets;

  /// The least room under the foot.
  static const double _margin = 12;

  /// The least room between the drawing and what floats.
  static const double _gap = 6;

  @override
  void performLayout(Size size) {
    if (hasChild(_Piece.lights)) {
      layoutChild(
        _Piece.lights,
        BoxConstraints.tightFor(width: size.width, height: LightString.height),
      );
    }
    final across = math.max<double>(0, size.width - insets.horizontal);
    final top = layoutChild(_Piece.top, BoxConstraints.tightFor(width: across));
    positionChild(_Piece.top, Offset(insets.left, insets.top));
    // From side to side, so its tools slide off the screen's edge.
    final foot = layoutChild(
      _Piece.foot,
      BoxConstraints.tightFor(width: across),
    );
    final footTop =
        size.height - math.max(insets.bottom, _margin) - foot.height;
    positionChild(_Piece.foot, Offset(insets.left, footTop));
    final above = insets.top + top.height + _gap;
    final room = math.max<double>(1, footTop - _gap - above);
    layoutChild(
      _Piece.board,
      BoxConstraints.tight(Size(math.max(1, across), room)),
    );
    positionChild(_Piece.board, Offset(insets.left, above));
  }

  @override
  bool shouldRelayout(_PhoneBoardDelegate old) => old.insets != insets;
}

/// Glossy round buttons in the panel color, in an ink outline (#85, #87,
/// #98): what floats over the field. [accent] is Play's red, or Save's
/// "you".
ButtonStyle _round(
  BuildContext context, {
  double size = 42,
  GumdropAccent? accent,
}) {
  final c = GumdropColors.of(context);
  final face = accent?.face ?? c.surface;
  final icon = accent == null ? c.card.textOnPage : c.inkOn(accent);
  return ButtonStyle(
    backgroundColor: WidgetStatePropertyAll(face),
    // On the panel color, so in the panel's lettering (#86).
    iconColor: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.disabled)
          ? c.roles.palette.disabledIcon
          : icon,
    ),
    shape: WidgetStateProperty.resolveWith(
      (s) => CampRoundBorder(
        side: s.contains(WidgetState.focused)
            ? BorderSide(color: c.card.textOnPage, width: 3)
            : BorderSide(color: c.ink, width: InkLine.width),
        lip: accent == null ? c.raisedLip : Candy.lipOf(face),
        ink: c.ink,
        highlight: Candy.highlightOn(face),
        shine: Candy.ballShineOn(face),
      ),
    ),
    fixedSize: WidgetStatePropertyAll(Size.square(size)),
    minimumSize: WidgetStatePropertyAll(Size.square(size)),
    padding: const WidgetStatePropertyAll(EdgeInsets.zero),
    iconSize: WidgetStatePropertyAll(size * 0.52),
    tapTargetSize: MaterialTapTargetSize.padded,
  );
}

/// Over the field's top: the way back, the playbook's tag over the play's
/// or the board's [name], and what can be done: undo and redo while it's
/// drawn on, a saved play's Edit or Save, and More.
class PhoneBoardTop extends StatelessWidget {
  const new({
    required this.name,
    required this.more,
    this.history,
    this.onBack,
    this.onRename,
    this.boards = const [],
    this.edit,
    this.save,
    super.key,
  });

  final String name;

  /// Null where a header over the board has the way back.
  final VoidCallback? onBack;

  /// Undo and redo, each null when there's nothing to: on a board that's
  /// drawn on, not on a play that's only shown.
  final ({VoidCallback? undo, VoidCallback? redo})? history;

  /// What's in More, which is left out when there's nothing.
  final List<PlayAction> more;

  /// A saved play's: its name is a tap away from another.
  final VoidCallback? onRename;

  /// The whiteboard's: what a tap on the name offers, the saved plays and
  /// a new board, as the team's name offers my other teams.
  final List<PlayAction> boards;

  /// A shown play's Edit, for those who may.
  final PlayAction? edit;

  /// A saved play's Save.
  final PlayAction? save;

  /// Under this, redo waits in More, so the name has room.
  static const double _roomForRedo = 360;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final back = onBack;
    final change = edit;
    final keep = save;
    return IconButtonTheme(
      data: IconButtonThemeData(style: _round(context)),
      // More's icon follows the menu theme, not the button theme (#87).
      child: PopupMenuTheme(
        data: PopupMenuTheme.of(context).copyWith(iconColor: c.card.textOnPage),
        child: LayoutBuilder(
          builder: (context, box) {
            final redo = box.maxWidth >= _roomForRedo;
            final menu = [
              ...more,
              if (history case final h? when !redo)
                (label: l10n.playRedo, onPressed: h.redo),
            ];
            return Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Row(
                  children: [
                    if (back != null)
                      IconButton(
                        tooltip: MaterialLocalizations.of(context)
                            .backButtonTooltip,
                        icon: const Icon(AppIcons.back),
                        onPressed: back,
                      ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: _BoardName(
                          name: name,
                          onTap: onRename,
                          boards: boards,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    if (history case final h?) ...[
                      IconButton(
                        tooltip: l10n.playUndo,
                        icon: const Icon(AppIcons.undo),
                        onPressed: h.undo,
                      ),
                      if (redo)
                        IconButton(
                          tooltip: l10n.playRedo,
                          icon: const Icon(AppIcons.redo),
                          onPressed: h.redo,
                        ),
                    ],
                    if (change != null)
                      IconButton(
                        tooltip: change.label,
                        icon: const Icon(AppIcons.edit),
                        onPressed: change.onPressed,
                      ),
                    if (menu.isNotEmpty) PlayMoreButton(actions: menu),
                    if (keep != null)
                      IconButton(
                        tooltip: keep.label,
                        onPressed: keep.onPressed,
                        style: _round(context, accent: c.you),
                        icon: const Icon(AppIcons.save),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// "Playbook" on its tag over the play's name in outlined letters, which
/// read on any field: a button, for another name or another board.
class _BoardName extends StatelessWidget {
  const new({required this.name, required this.onTap, required this.boards});

  final String name;
  final VoidCallback? onTap;
  final List<PlayAction> boards;

  /// The name's sizes, largest first; at the last one it has two lines, and
  /// ends in "…" past those.
  static const List<double> _sizes = [26, 23, 20, 18];

  /// The ▾ that says a tap opens more, as the team's name has.
  static const double _chevron = 20;

  static TextStyle _at(BuildContext context, double size) =>
      Theme.of(context).textTheme.headlineMedium!.copyWith(
        fontSize: size,
        height: 1.15,
        letterSpacing: AppFonts.bubblySpacing(size),
        shadows: const [],
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final menu = boards.isNotEmpty;
    final lettering = LayoutBuilder(
      builder: (context, box) {
        // Less the outline's and the shadow's room, and the ▾'s.
        final room = box.maxWidth - 6 - (menu ? _chevron : 0);
        var style = _at(context, _sizes.last);
        var lines = 2;
        for (final size in _sizes) {
          final at = _at(context, size);
          final painter = TextPainter(
            text: TextSpan(text: name, style: at),
            maxLines: 1,
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout();
          final fits = painter.width <= room;
          painter.dispose();
          if (fits) {
            style = at;
            lines = 1;
            break;
          }
        }
        // A finger's height, whatever the name's size.
        return ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: kMinInteractiveDimension,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 2, bottom: 5),
                child: CampTag(l10n.headerPlaybook),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 2, right: 4),
                      child: OutlinedText(
                        name,
                        header: true,
                        maxLines: lines,
                        overflow: TextOverflow.ellipsis,
                        style: style,
                      ),
                    ),
                  ),
                  if (menu) const _OutlinedChevron(),
                ],
              ),
            ],
          ),
        );
      },
    );
    if (menu) {
      return PopupMenuButton<VoidCallback>(
        tooltip: l10n.playBoardsMenu,
        position: PopupMenuPosition.under,
        borderRadius: BorderRadius.circular(12),
        onSelected: (action) => action(),
        itemBuilder: (_) => _items(boards),
        child: lettering,
      );
    }
    return Semantics(
      button: onTap != null,
      child: FocusRingInk(
        onTap: onTap,
        radius: BorderRadius.circular(12),
        child: lettering,
      ),
    );
  }
}

/// The name's ▾: white in an ink outline, like the letters beside it, so
/// it shows on any field.
class _OutlinedChevron extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      Icon(
        AppIcons.expand,
        size: _BoardName._chevron,
        weight: 700,
        color: GumdropColors.of(context).ink,
        shadows: [
          for (final (x, y) in const [
            (-1.5, 0.0),
            (1.5, 0.0),
            (0.0, -1.5),
            (0.0, 1.5),
            (1.5, 2.5),
          ])
            Shadow(color: GumdropColors.of(context).ink, offset: Offset(x, y)),
        ],
      ),
      const Icon(
        AppIcons.expand,
        size: _BoardName._chevron,
        weight: 700,
        color: Colors.white,
      ),
    ],
  );
}

/// Floating over the field's foot: the steps (BOARD-3), or what to do with
/// the picked thing, over the [tools].
class PhoneBoardFoot extends StatelessWidget {
  const new({
    required this.edit,
    required this.playing,
    required this.selected,
    required this.note,
    required this.onShow,
    required this.onAdd,
    required this.onPlay,
    required this.onEditSelected,
    required this.onDeleteSelected,
    required this.tools,
    this.onSaved,
    super.key,
  });

  final BoardEdit edit;
  final bool playing;
  final BoardElement? selected;

  /// The play's notes: a line of them under its step.
  final String note;
  final ValueChanged<int> onShow;
  final VoidCallback onAdd;
  final VoidCallback onPlay;
  final VoidCallback onEditSelected;
  final VoidCallback onDeleteSelected;
  final Widget tools;

  /// Opens the saved plays: on the whiteboard, by name until there are
  /// steps, and then in the name's menu and in More.
  final VoidCallback? onSaved;

  @override
  Widget build(BuildContext context) => _Floating(
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          // One height for every state, so the field doesn't move when
          // something's picked.
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 58),
            child: IconButtonTheme(
              data: IconButtonThemeData(style: _round(context)),
              child: TextButtonTheme(
                data: TextButtonThemeData(
                  style: GumdropButtons.of(context).secondary(
                    height: 46,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                ),
                child: _row(context),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        tools,
      ],
    ),
  );

  Widget _row(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // A push button with its name, half the row or all of it.
    Widget push(String label, IconData icon, VoidCallback? onPressed) =>
        Expanded(
          child: TextButton.icon(
            onPressed: onPressed,
            icon: Icon(icon),
            label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        );
    const gap = SizedBox(width: 10);
    final s = selected;
    if (s != null) {
      // What to do with the picked thing.
      return Row(
        children: [
          if (s is MarkerElement || s is NoteElement) ...[
            push(
              s is MarkerElement ? l10n.playLabel : l10n.playEditNote,
              AppIcons.edit,
              onEditSelected,
            ),
            gap,
          ],
          push(l10n.playDeleteItem, AppIcons.delete, onDeleteSelected),
        ],
      );
    }
    final add = edit.canAddStep && !playing ? onAdd : null;
    final total = edit.steps.length;
    if (total < 2) {
      // Until there are steps, "Add step" says what they are. The saved
      // plays are there by name too: an icon alone in More wasn't found
      // (the owner's report, 2026-10-27).
      return Row(
        children: [
          if (onSaved case final open?) ...[
            push(l10n.playsSavedShort, AppIcons.savedPlays, open),
            gap,
          ],
          push(l10n.playAddStep, AppIcons.add, add),
        ],
      );
    }
    return _StepsRow(
      step: edit.step,
      total: total,
      note: note,
      playing: playing,
      onPlay: onPlay,
      onShow: onShow,
      after: IconButton(
        tooltip: l10n.playAddStep,
        icon: const Icon(AppIcons.add),
        onPressed: add,
      ),
    );
  }
}

/// What floats over the field's foot, in the colors of what's on a panel:
/// each button and card has its own face in an ink outline, so it reads on
/// any field without a panel behind it (#210).
class _Floating extends StatelessWidget {
  const new({required this.builder});

  /// Its insides, built in the card's colors.
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) =>
      GumdropSurface(child: Builder(builder: builder));
}

/// The steps (BOARD-3): Play in red, which one this is, and the ones before
/// and [after] it, on round buttons.
class _StepsRow extends StatelessWidget {
  const new({
    required this.step,
    required this.total,
    required this.playing,
    required this.onPlay,
    required this.onShow,
    this.note = '',
    this.after,
  });

  /// The step shown, from 0.
  final int step;
  final int total;
  final String note;
  final bool playing;
  final VoidCallback onPlay;
  final ValueChanged<int> onShow;
  final Widget? after;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        IconButton(
          tooltip: playing ? l10n.playStopPlaying : l10n.playPlaySteps,
          style: _round(
            context,
            size: 50,
            accent: GumdropColors.of(context).cherry,
          ),
          icon: Icon(playing ? AppIcons.stop : AppIcons.play, fill: 1),
          onPressed: onPlay,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StepName(step: step + 1, total: total, note: note),
        ),
        const SizedBox(width: 4),
        IconButton(
          tooltip: l10n.playStepBack,
          icon: const Icon(AppIcons.stepBack),
          onPressed: step > 0 ? () => onShow(step - 1) : null,
        ),
        IconButton(
          tooltip: l10n.playStepNext,
          icon: const Icon(AppIcons.stepNext),
          onPressed: step < total - 1 ? () => onShow(step + 1) : null,
        ),
        ?after,
      ],
    );
  }
}

/// A button at a shown play's foot: its picture over its name, the main one
/// in the "you" color.
typedef FootAction = ({
  Widget icon,
  String label,
  VoidCallback? onPressed,
  bool main,
});

/// Floating over the field's foot while a play is shown (BOARD-4, #209): its
/// steps, its notes on a card, and what can be done with it (BOARD-5), side
/// by side.
class PhonePlayFoot extends StatelessWidget {
  const new({
    required this.step,
    required this.total,
    required this.note,
    required this.playing,
    required this.onPlay,
    required this.onShow,
    required this.onNote,
    required this.actions,
    super.key,
  });

  /// The step shown, from 0.
  final int step;
  final int total;
  final String note;
  final bool playing;
  final VoidCallback onPlay;
  final ValueChanged<int> onShow;

  /// Opens the notes whole, when there's more of them than fits here.
  final VoidCallback onNote;
  final List<FootAction> actions;

  @override
  Widget build(BuildContext context) => _Floating(
    builder: (context) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          if (total > 1)
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 58),
              child: IconButtonTheme(
                data: IconButtonThemeData(style: _round(context)),
                child: _StepsRow(
                  step: step,
                  total: total,
                  playing: playing,
                  onPlay: onPlay,
                  onShow: onShow,
                ),
              ),
            ),
          if (note.trim().isNotEmpty)
            _Card(
              child: _Notes(note: note.trim(), onMore: onNote),
            ),
          // All as tall as the one whose name takes the most lines.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                for (final a in actions) Expanded(child: _FootButton(a)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// What words that run on are read on, over the field: a small panel in the
/// ink outline and shadow of every panel (#209).
class _Card extends StatelessWidget {
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    final corners = BorderRadius.circular(_radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        boxShadow: GumdropStyle.of(context)
            .panelShadows(shadow: c.pageShadow, ink: c.ink),
      ),
      child: Material(
        color: c.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: c.ink, width: InkLine.width),
          borderRadius: corners,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: child,
        ),
      ),
    );
  }

  static const double _radius = 15;
}

/// The first lines of a play's notes; when there are more, a tap opens them
/// all, which its arrow says.
class _Notes extends StatelessWidget {
  const new({required this.note, required this.onMore});

  final String note;
  final VoidCallback onMore;

  static const int _lines = 2;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    final style = Theme.of(context).textTheme.bodyLarge!
        .copyWith(height: 1.25, color: c.textPrimary);
    final text = Text(
      note,
      maxLines: _lines,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    return LayoutBuilder(
      builder: (context, box) {
        final painter = TextPainter(
          text: TextSpan(text: note, style: style),
          maxLines: _lines,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: math.max(0, box.maxWidth - 8));
        final whole = !painter.didExceedMaxLines;
        painter.dispose();
        const padding = EdgeInsets.symmetric(horizontal: 4, vertical: 2);
        if (whole) return Padding(padding: padding, child: text);
        return Semantics(
          button: true,
          child: FocusRingInk(
            onTap: onMore,
            radius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: padding,
                child: Row(
                  children: [
                    Expanded(child: text),
                    const SizedBox(width: 6),
                    Icon(AppIcons.expand, size: 24, color: c.textPrimary),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// One of a shown play's buttons: its picture over its name, so three stand
/// side by side on the smallest phone with their names in full.
class _FootButton extends StatelessWidget {
  const new(this.action);

  final FootAction action;

  @override
  Widget build(BuildContext context) {
    final buttons = GumdropButtons.of(context);
    const height = 64.0;
    const small = Size(0, height);
    const padding = EdgeInsets.symmetric(horizontal: 4, vertical: 4);
    final name = buttons.style.label(
      const TextStyle(fontSize: 15, height: 1.15, fontWeight: AppFonts.bold),
    );
    return TextButton(
      style: action.main
          ? buttons.accent(
              buttons.colors.you,
              height: height,
              minimumSize: small,
              padding: padding,
              textStyle: name,
            )
          : buttons.secondary(
              height: height,
              minimumSize: small,
              padding: padding,
              textStyle: name,
            ),
      onPressed: action.onPressed,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 3,
        children: [
          SizedBox.square(dimension: 22, child: Center(child: action.icon)),
          Text(action.label, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

/// "Step 2 of 3" in outlined bubbly letters, which read on any field, "2/3"
/// where that doesn't fit; or, where the play has notes, over the start of
/// them on a card.
class _StepName extends StatelessWidget {
  const new({required this.step, required this.total, required this.note});

  final int step;
  final int total;
  final String note;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final theme = Theme.of(context).textTheme;
    final notes = note.trim();
    final style = theme.titleLarge!.copyWith(
      fontSize: 21,
      height: 1.15,
      letterSpacing: AppFonts.bubblySpacing(21),
      color: c.textPrimary,
      shadows: const [],
    );
    final whole = l10n.playStepOf(step, total);
    final name = LayoutBuilder(
      builder: (context, box) {
        final painter = TextPainter(
          text: TextSpan(text: whole, style: style),
          maxLines: 1,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        // A little smaller is still easy to read; much smaller isn't.
        final fits = painter.width * 0.8 <= box.maxWidth;
        painter.dispose();
        final text = fits ? whole : l10n.playStepShort(step, total);
        return FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: notes.isEmpty
              ? Padding(
                  // The outline's room and the shadow's.
                  padding: const EdgeInsets.fromLTRB(2, 2, 5, 5),
                  child: OutlinedText(
                    text,
                    semanticsLabel: whole,
                    maxLines: 1,
                    style: style,
                  ),
                )
              : Text(text, semanticsLabel: whole, maxLines: 1, style: style),
        );
      },
    );
    if (notes.isEmpty) return name;
    return _Card(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          name,
          Text(
            notes,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.bodyMedium?.copyWith(height: 1.2, color: c.textMuted),
          ),
        ],
      ),
    );
  }
}
