/// How a super admin has laid out one of the Super Admin Panel's tables
/// (#204): which columns they've shown or hidden, and how wide they've made
/// them. Kept on the device, one per table, so the Teams, Users and Audit
/// log tables each stay as they were left.
library;

import 'package:freezed_annotation/freezed_annotation.dart' show immutable;

/// One table's layout (#204). Only what was changed is kept: a column with
/// no entry in [shown] shows as its table says it does by default, and one
/// with no entry in [widths] has its default width. So a column added to a
/// table later starts as the table says, whatever was saved before it.
@immutable
final class AdminGridLayout {
  const new({this.shown = const {}, this.widths = const {}});

  /// Read back from [toJson]: anything that isn't the right shape is left
  /// out, so a layout saved by a later build, or damaged, never stops the
  /// table from showing.
  factory fromJson(Object? json) {
    if (json is! Map) return const AdminGridLayout();
    final shown = json['shown'];
    final widths = json['widths'];
    return AdminGridLayout(
      shown: {
        if (shown is Map)
          for (final MapEntry(:key, :value) in shown.entries)
            if (key is String && value is bool) key: value,
      },
      widths: {
        if (widths is Map)
          for (final MapEntry(:key, :value) in widths.entries)
            if (key is String && value is num && value.isFinite && value > 0)
              key: value.toDouble(),
      },
    );
  }

  /// Column id to whether it's shown, for the columns picked in Columns.
  final Map<String, bool> shown;

  /// Column id to its width in logical pixels, for the columns resized.
  final Map<String, double> widths;

  /// Nothing changed: every column as its table says.
  bool get isEmpty => shown.isEmpty && widths.isEmpty;

  AdminGridLayout withShown(String column, {required bool shown}) =>
      AdminGridLayout(shown: {...this.shown, column: shown}, widths: widths);

  AdminGridLayout withWidth(String column, double width) =>
      AdminGridLayout(shown: shown, widths: {...widths, column: width});

  /// The column back at its default width.
  AdminGridLayout withoutWidth(String column) =>
      AdminGridLayout(shown: shown, widths: {...widths}..remove(column));

  Map<String, Object?> toJson() => {'shown': shown, 'widths': widths};

  @override
  bool operator ==(Object other) =>
      other is AdminGridLayout &&
      _same(other.shown, shown) &&
      _same(other.widths, widths);

  @override
  int get hashCode => Object.hash(_hash(shown), _hash(widths));

  static bool _same<V>(Map<String, V> a, Map<String, V> b) =>
      a.length == b.length &&
      a.entries.every((e) => b.containsKey(e.key) && b[e.key] == e.value);

  static int _hash<V>(Map<String, V> m) => Object.hashAllUnordered(
    m.entries.map((e) => Object.hash(e.key, e.value)),
  );
}

/// Where the tables' layouts are kept (#204): this device only, never sent
/// anywhere, as the whiteboard is.
abstract interface class AdminGridLayoutStore {
  /// [table]'s layout, or an empty one when none was kept.
  AdminGridLayout load(String table);

  Future<void> save(String table, AdminGridLayout layout);
}

/// A store that forgets when the app closes: for tests, and until the
/// device's is wired in.
class MemoryAdminGridLayoutStore implements AdminGridLayoutStore {
  final Map<String, AdminGridLayout> _layouts = {};

  @override
  AdminGridLayout load(String table) =>
      _layouts[table] ?? const AdminGridLayout();

  @override
  Future<void> save(String table, AdminGridLayout layout) async =>
      _layouts[table] = layout;
}
