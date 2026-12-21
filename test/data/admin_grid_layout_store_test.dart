// Data-layer tests (SPEC §8.1): the Super Admin Panel's table layouts kept
// on the device (#204).
import 'package:battleplan/features/admin/data/prefs_admin_grid_layout_store.dart';
import 'package:battleplan/features/admin/domain/grid_layout.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  Future<SharedPreferencesWithCache> prefs() =>
      SharedPreferencesWithCache.create(
        cacheOptions: const SharedPreferencesWithCacheOptions(
          allowList: {PrefsAdminGridLayoutStore.key},
        ),
      );

  test('each table keeps its own layout across restarts', () async {
    final store = PrefsAdminGridLayoutStore(await prefs());
    expect(store.load('teams'), const AdminGridLayout());
    const teams = AdminGridLayout(
      shown: {'ownerEmail': true, 'sport': false},
      widths: {'name': 300},
    );
    const users = AdminGridLayout(widths: {'email': 200});
    await store.save('teams', teams);
    await store.save('users', users);

    final again = PrefsAdminGridLayoutStore(await prefs());
    expect(again.load('teams'), teams);
    expect(again.load('users'), users);
    expect(again.load('audit').isEmpty, isTrue);

    // Put back as at first: nothing kept for it.
    await again.save('teams', const AdminGridLayout());
    final raw = (await prefs()).getString(PrefsAdminGridLayoutStore.key);
    expect(raw, '{"users":{"shown":{},"widths":{"email":200.0}}}');
  });

  test('a damaged or unexpected value reads as nothing kept', () async {
    final cache = await prefs();
    final store = PrefsAdminGridLayoutStore(cache);
    for (final raw in ['not json', '[1, 2]', '{"teams": 3}']) {
      await cache.setString(PrefsAdminGridLayoutStore.key, raw);
      expect(store.load('teams').isEmpty, isTrue, reason: raw);
    }
    // And saving over it works.
    await store.save('teams', const AdminGridLayout(shown: {'id': true}));
    expect(store.load('teams').shown, {'id': true});
  });
}
