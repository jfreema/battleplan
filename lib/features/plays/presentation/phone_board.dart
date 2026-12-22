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
import 'package:battleplan/features/plays/domain/board_edit.dart';
import 'package:battleplan/features/plays/domain/board_layout.dart';
import 'package:battleplan/features/plays/domain/play.dart';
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
/// its top and [panel] over its foot.
///
/// The [drawing], the part of the field a play is drawn on, keeps its real
/// proportions, as wide as the screen, or as tall as the room between the
/// two where that's less (a full court). The ground around it runs on to
/// every edge ([BoardGroundPainter]).
class PhoneBoard extends StatelessWidget {
  const new({
    required this.board,
    required this.variant,
    required this.drawing,
    required this.top,
    required this.panel,
    super.key,
  });

  final PlayBoard board;
  final BoardVariant variant;
  final Widget drawing;
  final Widget top;
  final Widget panel;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // The status bar's clock is on the field itself, whatever the scheme:
    // white on grass, dark on a wooden floor.
    final light = switch (board) {
      PlayBoard.basketball || PlayBoard.volleyball => false,
      PlayBoard.blank => dark,
      _ => true,
    };
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: light ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: ClipRect(
        child: CustomMultiChildLayout(
          delegate: _PhoneBoardDelegate(
            aspect: boardAspect(board, variant),
            insets: MediaQuery.paddingOf(context),
          ),
          children: [
            // First, so the floating pieces are over it.
            LayoutId(
              id: _Piece.board,
              child: CustomPaint(
                painter: BoardGroundPainter(
                  board: board,
                  variant: variant,
                  dark: dark,
                  reach: MediaQuery.sizeOf(context).longestSide,
                ),
                // The ground stays as it is while the play is drawn on.
                child: RepaintBoundary(child: drawing),
              ),
            ),
            LayoutId(id: _Piece.top, child: top),
            LayoutId(id: _Piece.panel, child: panel),
          ],
        ),
      ),
    );
  }
}

enum _Piece { board, top, panel }

class _PhoneBoardDelegate extends MultiChildLayoutDelegate {
  new({required this.aspect, required this.insets});

  /// The drawing's width over its height.
  final double aspect;

  /// The status bar's room, the home indicator's, and a notch's.
  final EdgeInsets insets;

  /// The panel's room at each side and under it.
  static const double _margin = 12;

  /// The least room between the drawing and what floats.
  static const double _gap = 6;

  @override
  void performLayout(Size size) {
    final across = math.max<double>(0, size.width - insets.horizontal);
    final top = layoutChild(_Piece.top, BoxConstraints.tightFor(width: across));
    positionChild(_Piece.top, Offset(insets.left, insets.top));
    final panel = layoutChild(
      _Piece.panel,
      BoxConstraints.tightFor(width: math.max<double>(0, across - 2 * _margin)),
    );
    final panelTop =
        size.height - math.max(insets.bottom, _margin) - panel.height;
    positionChild(_Piece.panel, Offset(insets.left + _margin, panelTop));
    final above = insets.top + top.height + _gap;
    final room = math.max<double>(1, panelTop - _gap - above);
    final width = math.max<double>(1, math.min(across, room * aspect));
    final height = width / aspect;
    layoutChild(_Piece.board, BoxConstraints.tight(Size(width, height)));
    positionChild(
      _Piece.board,
      Offset(insets.left + (across - width) / 2, above + (room - height) / 2),
    );
  }

  @override
  bool shouldRelayout(_PhoneBoardDelegate old) =>
      old.aspect != aspect || old.insets != insets;
}

/// Glossy round buttons in the panel color, in an ink outline (#85, #87,
/// #98): what floats over the field, and the panel's own. [accent] is Play's
/// red, or Save's "you".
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
/// or the board's [name], and undo, redo, More, and a saved play's Save.
class PhoneBoardTop extends StatelessWidget {
  const new({
    required this.name,
    required this.onUndo,
    required this.onRedo,
    required this.more,
    this.onBack,
    this.onRename,
    this.boards = const [],
    this.save,
    super.key,
  });

  final String name;

  /// Null where a header over the board has the way back.
  final VoidCallback? onBack;
  final VoidCallback? onUndo;
  final VoidCallback? onRedo;
  final List<PlayAction> more;

  /// A saved play's: its name is a tap away from another.
  final VoidCallback? onRename;

  /// The whiteboard's: what a tap on the name offers, the saved plays and
  /// a new board, as the team's name offers my other teams.
  final List<PlayAction> boards;

  /// A saved play's Save.
  final PlayAction? save;

  /// Under this, redo waits in More, so the name has room.
  static const double _roomForRedo = 360;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final back = onBack;
    final keep = save;
    return IconButtonTheme(
      data: IconButtonThemeData(style: _round(context)),
      // More's icon follows the menu theme, not the button theme (#87).
      child: PopupMenuTheme(
        data: PopupMenuTheme.of(context).copyWith(iconColor: c.card.textOnPage),
        child: LayoutBuilder(
          builder: (context, box) {
            final redo = box.maxWidth >= _roomForRedo;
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
                    IconButton(
                      tooltip: l10n.playUndo,
                      icon: const Icon(AppIcons.undo),
                      onPressed: onUndo,
                    ),
                    if (redo)
                      IconButton(
                        tooltip: l10n.playRedo,
                        icon: const Icon(AppIcons.redo),
                        onPressed: onRedo,
                      ),
                    PlayMoreButton(
                      actions: [
                        ...more,
                        if (!redo) (label: l10n.playRedo, onPressed: onRedo),
                      ],
                    ),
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

  /// The name's sizes, largest first; at the last one it ends in "…".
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
            break;
          }
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style,
                    ),
                  ),
                ),
                if (menu) const _OutlinedChevron(),
              ],
            ),
          ],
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

/// The panel over the field's foot: the steps (BOARD-3), or what to do
/// with the picked thing, over the [tools].
class PhoneBoardPanel extends StatelessWidget {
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

  static const double _radius = 22;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    final style = GumdropStyle.of(context);
    final corners = BorderRadius.circular(_radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        boxShadow: style.panelShadows(shadow: c.pageShadow, ink: c.ink),
      ),
      child: Material(
        color: c.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: c.ink, width: InkLine.width),
          borderRadius: corners,
        ),
        child: GumdropSurface(
          child: Builder(
            // Inside the panel, for the card's colors.
            builder: (context) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    // One height for every state, so the field doesn't
                    // move when something's picked.
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 58),
                      child: IconButtonTheme(
                        data: IconButtonThemeData(style: _round(context)),
                        child: TextButtonTheme(
                          data: TextButtonThemeData(
                            style: GumdropButtons.of(context).secondary(
                              height: 46,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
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
            ),
          ),
        ),
      ),
    );
  }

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
    final c = GumdropColors.of(context);
    final step = edit.step;
    return Row(
      children: [
        IconButton(
          tooltip: playing ? l10n.playStopPlaying : l10n.playPlaySteps,
          style: _round(context, size: 50, accent: c.cherry),
          icon: Icon(playing ? AppIcons.stop : AppIcons.play, fill: 1),
          onPressed: onPlay,
        ),
        gap,
        Expanded(
          child: _StepName(step: step + 1, total: total, note: note),
        ),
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
        IconButton(
          tooltip: l10n.playAddStep,
          icon: const Icon(AppIcons.add),
          onPressed: add,
        ),
      ],
    );
  }
}

/// "Step 2 of 3" in the bubbly letters, "2/3" where that doesn't fit, over
/// the start of the play's notes.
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
    final style = theme.titleLarge!.copyWith(
      fontSize: 21,
      height: 1.15,
      letterSpacing: AppFonts.bubblySpacing(21),
      color: c.textPrimary,
      shadows: const [],
    );
    final whole = l10n.playStepOf(step, total);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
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
            return FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                fits ? whole : l10n.playStepShort(step, total),
                semanticsLabel: whole,
                maxLines: 1,
                style: style,
              ),
            );
          },
        ),
        if (note.trim().isNotEmpty)
          Text(
            note.trim(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.bodyMedium?.copyWith(height: 1.2, color: c.textMuted),
          ),
      ],
    );
  }
}
