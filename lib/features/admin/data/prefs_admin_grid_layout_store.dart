import 'dart:convert';

import 'package:battleplan/features/admin/domain/grid_layout.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Super Admin Panel's table layouts (#204) in SharedPreferences
/// (localStorage on the web): one JSON map of table name to its layout.
class PrefsAdminGridLayoutStore implements AdminGridLayoutStore {
  new(this._prefs);

  final SharedPreferencesWithCache _prefs;

  /// The one key it uses, for the cache's allow list in bootstrap.
  static const key = 'adminGridLayouts';

  Map<String, dynamic> _all() {
    final raw = _prefs.getString(key);
    if (raw == null) return {};
    try {
      return switch (jsonDecode(raw)) {
        final Map<String, dynamic> all => all,
        _ => {},
      };
    } on FormatException {
      return {};
    }
  }

  @override
  AdminGridLayout load(String table) => AdminGridLayout.fromJson(_all()[table]);

  @override
  Future<void> save(String table, AdminGridLayout layout) async {
    final all = _all();
    if (layout.isEmpty) {
      all.remove(table);
    } else {
      all[table] = layout.toJson();
    }
    await _prefs.setString(key, jsonEncode(all));
  }
}
