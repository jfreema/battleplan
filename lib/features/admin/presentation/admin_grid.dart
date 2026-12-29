import 'dart:math' as math;

import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/widgets/system_bar.dart';
import 'package:battleplan/features/admin/application/providers.dart';
import 'package:battleplan/features/admin/domain/grid_layout.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';

/// The Super Admin Panel's tables on wide screens (#204; the owner,
/// 2026-12-21: "this teams page on the web version is hard to navigate.
/// its hard to move horizontally to see more columns. when i am able to
/// move to the right i cant move all the way back to the let to see where
/// im at. please figure this out and fix it. i would also like to be able
/// to resize columns on the web and ipad views." and "also would like a
/// column picker that lets me select which columns to show or hide.").
///
/// Teams, Users and the Audit log were DataTables in a sideways scroll
/// inside the page's own scroll: the sideways scrollbar sat under the last
/// row, off the screen; a mouse wheel couldn't go sideways at all; and on
/// a Mac, a trackpad swipe that reached either end went on to the browser,
/// which took it as Back or Forward. Here instead:
///
/// * The table is its own scrolling area, as tall as the room on the
///   screen (or its rows, if fewer), with both scrollbars always shown and
///   draggable, so both are on the screen at once.
/// * The heading row stays at the top and the first column (the name, and
///   the checkbox before it) at the left, so each row says what it is
///   however far the rest has moved.
/// * A trackpad moves it both ways at once, a mouse wheel up and down, and
///   with Shift held, sideways. Sideways scrolling it has no room for is
///   kept, never handed to the browser. A finger on an iPad drags it any
///   way.
/// * Dragging the edge of a heading resizes its column, on the web and on
///   an iPad; double-clicking (or double-tapping) the edge puts it back.
///   [AdminColumnsButton] shows or hides columns. Both are kept on the
///   device, per table ([adminGridLayoutsProvider]).
///
/// Tapping a row opens it, as before; a row's checkbox checks it, and the
/// heading's checks them all ([AdminGridChecks]). Each column's heading
/// sorts by it when the column has [AdminGridColumn.onSort].
class AdminGrid<T> extends ConsumerStatefulWidget {
  const new({
    required this.table,
    required this.columns,
    required this.rows,
    required this.onOpen,
    this.checks,
    super.key,
  });

  /// The name its layout is kept under: 'teams', 'users' or 'audit'.
  final String table;

  /// Every column it can show, in order; the first is always shown and
  /// stays at the left.
  final List<AdminGridColumn<T>> columns;
  final List<T> rows;
  final ValueChanged<T> onOpen;

  /// The checkbox before each row, when its rows can be checked (#203).
  final AdminGridChecks<T>? checks;

  @override
  ConsumerState<AdminGrid<T>> createState() => _AdminGridState<T>();
}

/// One column of an [AdminGrid] (#204).
class AdminGridColumn<T> {
  const new({
    required this.id,
    required this.label,
    required this.cell,
    this.width = 160,
    this.numeric = false,
    this.shownByDefault = true,
    this.onSort,
    this.sortedAscending,
  });

  /// What the table's layout keeps it under: the same as long as the
  /// column means the same.
  final String id;

  /// Its heading, and its name in Columns.
  final String label;

  /// What it shows for a row: one line, cut short with an ellipsis when
  /// the column is narrower (the grid sets the text style for that).
  final Widget Function(BuildContext context, T row) cell;

  /// Its width until it's resized.
  final double width;

  /// A number, set to the right as numbers line up.
  final bool numeric;

  /// Whether it shows until Columns says otherwise. The columns the tables
  /// had before #204 are; the ones Columns added aren't.
  final bool shownByDefault;

  /// Sorts by it; null for a column the list can't be sorted by.
  final VoidCallback? onSort;

  /// Which way the list is sorted by it, or null when it isn't.
  final bool? sortedAscending;
}

/// The checkboxes of an [AdminGrid] whose rows can be checked (#203).
class AdminGridChecks<T> {
  const new({
    required this.isChecked,
    required this.onChanged,
    required this.onAll,
    required this.label,
  });

  final bool Function(T row) isChecked;
  final void Function(T row, {required bool on}) onChanged;

  /// The heading's checkbox: checks every row, or with them all checked,
  /// none.
  final VoidCallback onAll;

  /// What a screen reader says for a row's checkbox.
  final String Function(T row) label;
}

/// The columns of [columns] that [layout] shows: the first always, the
/// rest as Columns left them, or as each says by default.
List<AdminGridColumn<T>> shownColumns<T>(
  List<AdminGridColumn<T>> columns,
  AdminGridLayout layout,
) => [
  for (final (i, c) in columns.indexed)
    if (i == 0 || (layout.shown[c.id] ?? c.shownByDefault)) c,
];

/// [column]'s width in [layout]: as it was resized, else its own.
double columnWidth(AdminGridColumn<Object?> column, AdminGridLayout layout) =>
    (layout.widths[column.id] ?? column.width).clamp(
      adminColumnMinWidth,
      adminColumnMaxWidth,
    );

/// The checkbox column's width: a checkbox's tap target and a little room.
const _checkWidth = 56.0;

/// Room past the last column and under the last row for the scrollbars,
/// so they never cover a cell at either end.
const _barRoom = 16.0;

/// The part of a heading's edge that's dragged to resize its column.
const _handleWidth = 16.0;

/// The table's height where nothing above it sets one.
const _unboundedHeight = 640.0;

/// How much a screen reader's increase or decrease resizes a column.
const _resizeStep = 24.0;

class _AdminGridState<T> extends ConsumerState<AdminGrid<T>> {
  /// Where the tables were scrolled sideways ([adminGridSidewaysAt]).
  late final Map<String, double> _sidewaysAt = ref.read(
    adminGridSidewaysAtProvider,
  );

  final _vertical = ScrollController();

  /// A new table starts sideways where the last one of its kind was, and
  /// at the top.
  late final _horizontal = ScrollController(
    initialScrollOffset: _sidewaysAt[widget.table] ?? 0,
  );

  /// The row the mouse is over, by its index in [AdminGrid.rows].
  int? _hovered;

  @override
  void didUpdateWidget(AdminGrid<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_hovered case final h? when h >= widget.rows.length) _hovered = null;
  }

  @override
  void deactivate() {
    // Here, not in dispose: by then the table's scrollables have let go of
    // the controller.
    if (_horizontal.hasClients) _sidewaysAt[widget.table] = _horizontal.offset;
    super.deactivate();
  }

  @override
  void dispose() {
    _vertical.dispose();
    _horizontal.dispose();
    super.dispose();
  }

  /// Whether [controller] can move by [delta] at all.
  static bool _hasRoom(ScrollController controller, double delta) {
    if (delta == 0 || !controller.hasClients) return false;
    final p = controller.position;
    return delta < 0
        ? p.pixels > p.minScrollExtent
        : p.pixels < p.maxScrollExtent;
  }

  /// A wheel or trackpad over a cell: moves the table both ways at once.
  /// The table's own two scrollables would each take only their own way,
  /// and only one of them an event, so a trackpad swipe that was a little
  /// sideways stuck the table sideways. This registers before them, being
  /// deeper in the tree, so it wins.
  void _scrollBoth(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    var delta = event.scrollDelta;
    // A mouse wheel goes sideways with Shift held, as Flutter's lists do;
    // a trackpad already has both ways.
    if (event.kind == PointerDeviceKind.mouse &&
        HardwareKeyboard.instance.isShiftPressed) {
      delta = Offset(delta.dy, delta.dx);
    }
    final dx = _hasRoom(_horizontal, delta.dx) ? delta.dx : 0.0;
    final dy = _hasRoom(_vertical, delta.dy) ? delta.dy : 0.0;
    // Nothing to move: left to [_keepSideways].
    if (dx == 0 && dy == 0) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (e) {
      if (dx != 0) _horizontal.position.pointerScroll(dx);
      if (dy != 0) _vertical.position.pointerScroll(dy);
      (e as PointerScrollEvent).respond(allowPlatformDefault: false);
    });
  }

  /// Sideways scrolling over the table that nothing in it took, because
  /// it's at that end already: kept here, so the browser never takes the
  /// rest of a swipe as Back or Forward and leaves the page. Up and down is
  /// left alone. This is around the table, so it registers last and wins
  /// only when nothing else did.
  void _keepSideways(PointerSignalEvent event) {
    if (event is PointerScrollEvent && event.scrollDelta.dx != 0) {
      GestureBinding.instance.pointerSignalResolver.register(
        event,
        (e) => (e as PointerScrollEvent).respond(allowPlatformDefault: false),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final layout = ref.watch(adminGridLayoutsProvider(widget.table));
    final layouts = ref.read(adminGridLayoutsProvider(widget.table).notifier);
    final columns = shownColumns(widget.columns, layout);
    final checks = widget.checks;
    final rows = widget.rows;

    // The checkbox column, when there is one, comes before the rest.
    final lead = checks == null ? 0 : 1;
    final colCount = lead + columns.length;
    final rowCount = 1 + rows.length;
    double widthAt(int col) =>
        col < lead ? _checkWidth : columnWidth(columns[col - lead], layout);

    // Rows grow with the text size, so large text still fits on one line.
    final scaler = MediaQuery.textScalerOf(context);
    final headHeight = math.max<double>(56, scaler.scale(20) + 32);
    final rowHeight = math.max<double>(52, scaler.scale(20) + 28);
    final contentWidth =
        [for (var c = 0; c < colCount; c++) widthAt(c)]
            .fold<double>(0, (a, b) => a + b) +
        _barRoom;
    final contentHeight = headHeight + rows.length * rowHeight + _barRoom;

    final line = BorderSide(color: theme.dividerColor);
    final headStyle = theme.textTheme.titleSmall;
    final dataStyle = theme.textTheme.bodyMedium;
    final checkedColor = scheme.primary.withValues(alpha: 0.10);
    final hoverColor = scheme.onSurface.withValues(alpha: 0.05);

    TableSpan columnSpan(int index, int pinned) => TableSpan(
      extent: FixedTableSpanExtent(widthAt(index)),
      padding: index == colCount - 1
          ? const SpanPadding(trailing: _barRoom)
          : null,
      // A line where the columns that stay put end and the rest scroll.
      foregroundDecoration: index == pinned - 1
          ? TableSpanDecoration(border: TableSpanBorder(trailing: line))
          : null,
    );

    TableSpan rowSpan(int index) {
      if (index == 0) {
        return TableSpan(
          extent: FixedTableSpanExtent(headHeight),
          backgroundDecoration: TableSpanDecoration(
            color: scheme.surface,
            border: TableSpanBorder(trailing: line),
          ),
        );
      }
      final i = index - 1;
      final row = rows[i];
      final checked = checks?.isChecked(row) ?? false;
      return TableSpan(
        extent: FixedTableSpanExtent(rowHeight),
        padding: index == rowCount - 1
            ? const SpanPadding(trailing: _barRoom)
            : null,
        backgroundDecoration: TableSpanDecoration(
          color: checked
              ? checkedColor
              : _hovered == i
              ? hoverColor
              : null,
          border: TableSpanBorder(trailing: line),
          // The highlight stops at the row, not in the scrollbar's room.
          consumeSpanPadding: false,
        ),
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = i),
        onExit: (_) {
          if (_hovered == i) setState(() => _hovered = null);
        },
        recognizerFactories: {
          TapGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                TapGestureRecognizer.new,
                (t) => t.onTap = () => widget.onOpen(row),
              ),
        },
      );
    }

    Widget heading(int col) {
      if (col < lead) {
        final checked = rows.where(checks!.isChecked).length;
        return Center(
          child: Checkbox(
            tristate: true,
            value: checked == 0
                ? false
                : checked == rows.length
                ? true
                : null,
            semanticLabel: l10n.adminSelectAll,
            onChanged: (_) => checks.onAll(),
          ),
        );
      }
      final column = columns[col - lead];
      return _Heading(
        column: column,
        style: headStyle,
        resizeLabel: l10n.adminResizeColumn(column.label),
        onResize: (dx) => layouts.setWidth(
          column.id,
          columnWidth(
                column,
                ref.read(adminGridLayoutsProvider(widget.table)),
              ) +
              dx,
          keep: false,
        ),
        onResizeEnd: layouts.keepWidths,
        onResizeStep: (dx) => layouts.setWidth(
          column.id,
          columnWidth(
                column,
                ref.read(adminGridLayoutsProvider(widget.table)),
              ) +
              dx,
        ),
        onReset: () => layouts.resetWidth(column.id),
      );
    }

    Widget cell(int col, T row) {
      if (col < lead) {
        return Center(
          child: Checkbox(
            value: checks!.isChecked(row),
            semanticLabel: checks.label(row),
            onChanged: (on) => checks.onChanged(row, on: on ?? false),
          ),
        );
      }
      final column = columns[col - lead];
      Widget child = Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.md),
        child: Align(
          alignment: column.numeric
              ? AlignmentDirectional.centerEnd
              : AlignmentDirectional.centerStart,
          child: DefaultTextStyle.merge(
            style: dataStyle,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            child: column.cell(context, row),
          ),
        ),
      );
      // The first column is where a screen reader opens the row, as the
      // row's tap does for everyone else.
      if (col == lead) {
        child = Semantics(
          button: true,
          onTap: () => widget.onOpen(row),
          child: child,
        );
      }
      return child;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        // The first column stays put unless it, with the checkboxes, would
        // take most of the width; then only the checkboxes do.
        final firstWidth = [
          for (var c = 0; c <= lead && c < colCount; c++) widthAt(c),
        ].fold<double>(0, (a, b) => a + b);
        final pinned =
            colCount > lead && firstWidth <= constraints.maxWidth * 0.6
            ? lead + 1
            : lead;
        final maxHeight = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : _unboundedHeight;
        final table = TableView.builder(
          verticalDetails: ScrollableDetails.vertical(controller: _vertical),
          horizontalDetails: ScrollableDetails.horizontal(
            controller: _horizontal,
          ),
          // A finger drags it any way at once.
          diagonalDragBehavior: DiagonalDragBehavior.free,
          pinnedRowCount: 1,
          pinnedColumnCount: pinned,
          columnCount: colCount,
          rowCount: rowCount,
          columnBuilder: (i) => columnSpan(i, pinned),
          rowBuilder: rowSpan,
          cellBuilder: (context, v) => TableViewCell(
            child: Listener(
              onPointerSignal: _scrollBoth,
              child: ClipRect(
                child: v.row == 0
                    ? heading(v.column)
                    : cell(v.column, rows[v.row - 1]),
              ),
            ),
          ),
        );
        return Align(
          alignment: AlignmentDirectional.topStart,
          child: SizedBox(
            width: math.min(contentWidth, constraints.maxWidth),
            height: math.min(contentHeight, maxHeight),
            child: Listener(
              onPointerSignal: _keepSideways,
              child: Scrollbar(
                controller: _vertical,
                thumbVisibility: true,
                trackVisibility: true,
                notificationPredicate: (n) => n.metrics.axis == Axis.vertical,
                child: Scrollbar(
                  controller: _horizontal,
                  thumbVisibility: true,
                  trackVisibility: true,
                  notificationPredicate: (n) =>
                      n.metrics.axis == Axis.horizontal,
                  child: table,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A column's heading: its name, which sorts by it when it can, with an
/// arrow for the way it's sorted; and at its end, the edge that's dragged
/// to resize it.
class _Heading extends StatelessWidget {
  const new({
    required this.column,
    required this.style,
    required this.resizeLabel,
    required this.onResize,
    required this.onResizeEnd,
    required this.onResizeStep,
    required this.onReset,
  });

  final AdminGridColumn<Object?> column;
  final TextStyle? style;
  final String resizeLabel;
  final ValueChanged<double> onResize;
  final VoidCallback onResizeEnd;
  final ValueChanged<double> onResizeStep;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final sorted = column.sortedAscending;
    Widget label = Padding(
      padding: const EdgeInsetsDirectional.only(
        start: Space.md,
        end: _handleWidth,
      ),
      child: Row(
        mainAxisAlignment: column.numeric
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        children: [
          Flexible(
            child: Text(
              column.label,
              style: style,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (sorted != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: Space.xs),
              child: Icon(
                sorted ? AppIcons.arrowUp : AppIcons.arrowDown,
                size: 18,
              ),
            ),
        ],
      ),
    );
    if (column.onSort case final sort?) {
      label = InkWell(onTap: sort, child: label);
    }
    return Stack(
      children: [
        Positioned.fill(child: label),
        PositionedDirectional(
          end: 0,
          top: 0,
          bottom: 0,
          width: _handleWidth,
          child: _ResizeHandle(
            label: resizeLabel,
            onDrag: onResize,
            onEnd: onResizeEnd,
            onStep: onResizeStep,
            onReset: onReset,
          ),
        ),
      ],
    );
  }
}

/// The edge of a heading (#204): a thin line that thickens under the
/// mouse or a finger, dragged to resize the column, double-clicked to put
/// it back. A screen reader's increase and decrease widen and narrow it.
class _ResizeHandle extends StatefulWidget {
  const new({
    required this.label,
    required this.onDrag,
    required this.onEnd,
    required this.onStep,
    required this.onReset,
  });

  final String label;
  final ValueChanged<double> onDrag;
  final VoidCallback onEnd;
  final ValueChanged<double> onStep;
  final VoidCallback onReset;

  @override
  State<_ResizeHandle> createState() => _ResizeHandleState();
}

class _ResizeHandleState extends State<_ResizeHandle> {
  bool _hovered = false;
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final active = _hovered || _dragging;
    // Dragging toward the column's end widens it, whichever way text runs.
    final sign = Directionality.of(context) == TextDirection.rtl ? -1.0 : 1.0;
    return Semantics(
      // Its own element for a screen reader, apart from the heading.
      container: true,
      label: widget.label,
      onIncrease: () => widget.onStep(_resizeStep),
      onDecrease: () => widget.onStep(-_resizeStep),
      child: MouseRegion(
        cursor: SystemMouseCursors.resizeColumn,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          dragStartBehavior: DragStartBehavior.down,
          onHorizontalDragStart: (_) => setState(() => _dragging = true),
          onHorizontalDragUpdate: (d) =>
              widget.onDrag(sign * (d.primaryDelta ?? 0)),
          onHorizontalDragEnd: (_) {
            setState(() => _dragging = false);
            widget.onEnd();
          },
          onHorizontalDragCancel: () {
            setState(() => _dragging = false);
            widget.onEnd();
          },
          onDoubleTap: widget.onReset,
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FractionallySizedBox(
              heightFactor: active ? 1 : 0.5,
              child: SizedBox(
                width: active ? 3 : 1,
                child: ColoredBox(
                  color: active
                      ? theme.colorScheme.primary
                      : theme.dividerColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Columns, over one of the panel's tables (#204): a menu with a checkbox
/// for each of [columns] but the first, which is always shown, and Reset
/// columns, which puts every column back as at first, shown or hidden and
/// at its first width. It stays open while columns are picked.
class AdminColumnsButton extends ConsumerWidget {
  const new({required this.table, required this.columns, super.key});

  final String table;
  final List<AdminGridColumn<Object?>> columns;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final layout = ref.watch(adminGridLayoutsProvider(table));
    final layouts = ref.read(adminGridLayoutsProvider(table).notifier);
    final shown = shownColumns(columns, layout).toSet();
    return MenuAnchor(
      menuChildren: [
        for (final (i, c) in columns.indexed)
          CheckboxMenuButton(
            value: shown.contains(c),
            closeOnActivate: false,
            onChanged: i == 0
                ? null
                : (on) => layouts.setShown(c.id, shown: on ?? false),
            child: Text(c.label),
          ),
        const Divider(height: 1),
        MenuItemButton(
          leadingIcon: const Icon(AppIcons.reset),
          onPressed: layout.isEmpty ? null : layouts.reset,
          child: Text(l10n.adminColumnsReset),
        ),
      ],
      builder: (context, controller, _) => Tooltip(
        message: l10n.adminColumnsHelp,
        child: OutlinedButton.icon(
          onPressed: () =>
              controller.isOpen ? controller.close() : controller.open(),
          icon: const Icon(AppIcons.tune),
          label: Text(l10n.adminColumns),
        ),
      ),
    );
  }
}

/// A list page whose table is its own scrolling area (#204): [header]
/// (the search, filters and bulk actions) over the table, then [footer]
/// (Load more), so the table's scrollbars stay on the screen. On a screen
/// too short for that, at very large text, the page scrolls instead and
/// the table keeps a fixed height.
class AdminTableBody extends StatelessWidget {
  const new({
    required this.header,
    required this.table,
    this.footer,
    super.key,
  });

  final List<Widget> header;
  final Widget table;
  final Widget? footer;

  /// Below this height, the page scrolls.
  static const _minTableRoom = 520.0;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final padding = EdgeInsets.all(Space.gutter(width)).aboveSystemBar(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxHeight < _minTableRoom) {
          return ListView(
            padding: padding,
            children: [
              ...header,
              SizedBox(height: _minTableRoom * 0.8, child: table),
              ?footer,
            ],
          );
        }
        return Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...header,
              Flexible(child: table),
              ?footer,
            ],
          ),
        );
      },
    );
  }
}
