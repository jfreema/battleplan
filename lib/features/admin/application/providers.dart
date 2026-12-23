import 'dart:async';

import 'package:battleplan/core/camp_theme.dart';
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/theme_readability.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/theme_override.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/admin/domain/admin_repository.dart';
import 'package:battleplan/features/admin/domain/grid_layout.dart';
import 'package:battleplan/features/admin/domain/min_versions.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/chat/domain/message.dart' show PageCursor;
import 'package:battleplan/features/groups/domain/plans.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'providers.freezed.dart';
part 'providers.g.dart';

/// Overridden in app/providers.dart.
@Riverpod(keepAlive: true)
AdminRepository adminRepository(Ref ref) =>
    throw UnimplementedError('Wired in app/providers.dart');

/// Where the panel's table layouts are kept (#204): this device's
/// SharedPreferences, wired in app/providers.dart; in memory until then.
@Riverpod(keepAlive: true)
AdminGridLayoutStore adminGridLayoutStore(Ref ref) =>
    MemoryAdminGridLayoutStore();

/// The narrowest a column of the panel's tables can be made (#204).
const adminColumnMinWidth = 56.0;

/// The widest a column of the panel's tables can be made (#204).
const adminColumnMaxWidth = 800.0;

/// How one of the panel's tables is laid out on this device (#204): the
/// columns shown or hidden in Columns, and the widths they were dragged to.
/// Changes show at once; widths are kept when a drag ends, not on every
/// step of it.
@Riverpod(keepAlive: true)
class AdminGridLayouts extends _$AdminGridLayouts {
  @override
  AdminGridLayout build(String table) =>
      ref.watch(adminGridLayoutStoreProvider).load(table);

  Future<void> _save() =>
      ref.read(adminGridLayoutStoreProvider).save(table, state);

  /// Shows or hides [column], and keeps it.
  Future<void> setShown(String column, {required bool shown}) {
    state = state.withShown(column, shown: shown);
    return _save();
  }

  /// Makes [column] [width] wide, between [adminColumnMinWidth] and
  /// [adminColumnMaxWidth]; [keep] saves it, which a drag does at its end.
  Future<void> setWidth(String column, double width, {bool keep = true}) {
    state = state.withWidth(
      column,
      width.clamp(adminColumnMinWidth, adminColumnMaxWidth),
    );
    return keep ? _save() : Future.value();
  }

  /// Keeps the widths as they are now, at the end of a drag.
  Future<void> keepWidths() => _save();

  /// Puts [column] back at its default width.
  Future<void> resetWidth(String column) {
    state = state.withoutWidth(column);
    return _save();
  }

  /// Every column as the table says: shown or hidden, and its width.
  Future<void> reset() {
    state = const AdminGridLayout();
    return _save();
  }
}

/// Where each of the panel's tables was scrolled sideways when it last
/// went away (#204), by its name. A sort, a filter or a search loads a new
/// list, which builds a new table; it starts where the last one was, so
/// the column just sorted by is still on the screen. Up and down starts at
/// the top, where the new order starts. Not kept past the app closing.
@Riverpod(keepAlive: true)
Map<String, double> adminGridSidewaysAt(Ref ref) => {};

/// Platform settings, live while someone is signed in (ADMIN-7). Signed
/// out, the defaults: `config/app` needs a sign-in to read.
@Riverpod(keepAlive: true)
Stream<AppConfig> appConfig(Ref ref) {
  final uid = ref.watch(authUserProvider.select((a) => a.value?.uid));
  if (uid == null) return Stream.value(const AppConfig());
  return ref.watch(adminRepositoryProvider).watchConfig();
}

/// Every theme in `config/app.themes` (#82), as saved: the Super Admin
/// Panel's Themes page lists them all, even one that's hard to read, so it
/// can be put right. None signed out.
@Riverpod(keepAlive: true)
Map<TeamScheme, ThemeOverride> allThemes(Ref ref) =>
    ref.watch(appConfigProvider.select((c) => c.value?.themes ?? const {}));

/// The themes the app draws (#82): [allThemes] but any that's hard to read
/// (#83, `themeReads`), which the editor and the server refused but one saved
/// by hand, or before the checks, could be. What the app root installs in
/// `ThemeCatalog`, and what decides which saved themes the pickers offer
/// and a pick may use.
@Riverpod(keepAlive: true)
Map<TeamScheme, ThemeOverride> themeOverrides(Ref ref) =>
    readableThemes(ref.watch(allThemesProvider));

/// Every scheme's changes in `config/app.campThemes` (#88, #91), as saved: the
/// Super Admin Panel's Themes page shows them all, even colors that are
/// hard to read, so they can be put right. None signed out.
@Riverpod(keepAlive: true)
Map<TeamScheme, CampTheme> allCampThemes(Ref ref) =>
    ref.watch(appConfigProvider.select((c) => c.value?.campThemes ?? const {}));

/// Every scheme's custom colors in the theme editor (#128),
/// `config/app.campCustomColors`, slot by slot. None signed out.
@Riverpod(keepAlive: true)
Map<TeamScheme, CampCustomColors> campCustomColors(Ref ref) => ref.watch(
  appConfigProvider.select((c) => c.value?.campCustomColors ?? const {}),
);

/// The theme editor's colors the app draws (#88): [allCampThemes] but any
/// that's hard to read (`campThemeReads`), which the editor and the server
/// refuse but colors saved by hand could be. What the app root installs in
/// `ThemeCatalog`.
@Riverpod(keepAlive: true)
Map<TeamScheme, CampTheme> campThemes(Ref ref) =>
    readableCampThemes(ref.watch(allCampThemesProvider));

/// The upload limit in bytes for documents and photos (ADMIN-7): the
/// platform setting, capped at the storage rules' limit, which the server
/// enforces whatever this says.
@riverpod
int maxUploadBytes(Ref ref) =>
    (ref.watch(appConfigProvider).value ?? const AppConfig()).maxUploadBytes;

/// What each plan has (#205): its features and limits, from
/// `config/app.plans`, each as the app ships until a super admin changes
/// it. Watched by what a plan decides (Pester mode's switch, the players
/// limit), so a change in the Super Admin Panel's Plans reaches every app
/// at once. As shipped signed out.
@Riverpod(keepAlive: true)
Plans plans(Ref ref) =>
    ref.watch(appConfigProvider.select((c) => c.value?.plans ?? const Plans()));

/// Whether the kill switch [which] stops the signed-in person right now
/// (#206, ADMIN-20): it's on, and isn't one that lets super admins through
/// when they're one. Live, so a switch reaches every open app at once.
/// Off signed out, where `config/app` can't be read.
@riverpod
bool switchedOff(Ref ref, KillSwitch which) {
  final config = ref.watch(appConfigProvider).value ?? const AppConfig();
  final superAdmin = ref.watch(
    authUserProvider.select((a) => a.value?.isSuperAdmin ?? false),
  );
  return config.stops(which, superAdmin: superAdmin);
}

/// Where people write for help (ADMIN-7): the platform setting, or the
/// default address.
@riverpod
String supportEmail(Ref ref) =>
    (ref.watch(appConfigProvider).value ?? const AppConfig()).supportAddress;

/// Announcements dismissed (or ended) this session (ADMIN-7). Each one is
/// its own, so a new or edited banner shows again. A new sign-in starts
/// over.
@Riverpod(keepAlive: true)
class DismissedAnnouncements extends _$DismissedAnnouncements {
  @override
  Set<Announcement> build() {
    ref.watch(authUserProvider.select((a) => a.value?.uid));
    return const {};
  }

  void dismiss(Announcement banner) => state = {...state, banner};
}

/// The banner to show at the top of the app right now, if any (ADMIN-7):
/// set, not expired, and not dismissed this session. It goes away on its
/// own when it expires.
@riverpod
Announcement? liveAnnouncement(Ref ref) {
  final banner = ref.watch(appConfigProvider).value?.announcementBanner;
  final now = DateTime.now();
  if (banner == null || !banner.isLiveAt(now)) return null;
  if (ref.watch(dismissedAnnouncementsProvider).contains(banner)) return null;
  // When it ends, it's put away like a dismissed one. Browsers fire
  // longer timers at once, so a banner that runs for weeks is looked at
  // again daily instead.
  final left = banner.expiresAt.difference(now);
  const day = Duration(days: 1);
  final timer = left > day
      ? Timer(day, ref.invalidateSelf)
      : Timer(
          left,
          () =>
              ref.read(dismissedAnnouncementsProvider.notifier).dismiss(banner),
        );
  ref.onDispose(timer.cancel);
  return banner;
}

/// Records a super admin opening a team's tabs (ADMIN-3), once while the
/// "Viewing as super admin" banner is up.
@riverpod
Future<void> adminGroupOpened(Ref ref, GroupId groupId) =>
    ref.watch(adminRepositoryProvider).openGroup(groupId);

/// ADMIN-1 totals, read when the dashboard opens.
@riverpod
Future<AdminTotals> adminTotals(Ref ref) =>
    ref.watch(adminRepositoryProvider).totals();

/// ADMIN-13: the oldest version of each app that may still open, read
/// when its page opens.
@riverpod
Future<MinVersionSettings> adminMinVersions(Ref ref) =>
    ref.watch(adminRepositoryProvider).minVersions();

/// ADMIN-3: one team's people, players, invites, and counts.
@riverpod
Future<AdminTeamDetail> adminTeam(Ref ref, GroupId groupId) =>
    ref.watch(adminRepositoryProvider).team(groupId);

/// The teams with a special edition color scheme on (#200), by name, read
/// when the Themes page or a special edition's page opens.
@riverpod
Future<List<AdminSpecialTeam>> adminSpecialTeams(Ref ref) =>
    ref.watch(adminRepositoryProvider).specialTeams();

/// How many teams and basic groups are on each plan (#205), read when the
/// Plans page or a plan's page opens.
@riverpod
Future<Map<TeamPlan, int>> adminPlanCounts(Ref ref) =>
    ref.watch(adminRepositoryProvider).planCounts();

/// Every tag on teams or on people (#203), A to Z with how many have it:
/// the tag filter's choices and the tag picker's suggestions. Read when
/// a list or a page that shows them opens, and again after a change.
@riverpod
Future<List<AdminTag>> adminTags(Ref ref, AdminTagKind kind) =>
    ref.watch(adminRepositoryProvider).tags(kind);

/// ADMIN-4: one person's details.
@riverpod
Future<AdminUserDetail> adminUser(Ref ref, UserId uid) =>
    ref.watch(adminRepositoryProvider).user(uid);

/// A person's name for the audit log, from their profile (super admins
/// may read any). Their uid until it loads, or if they're gone.
@riverpod
Stream<String?> adminPersonName(Ref ref, String uid) => ref
    .watch(userRepositoryProvider)
    .watchProfile(uid)
    .map((p) => p?.displayName);

/// A paged admin list: the rows loaded so far, oldest page first, and
/// where the next page starts (ARCH §5.3).
@freezed
abstract class AdminList<T> with _$AdminList<T> {
  const factory({
    required List<T> items,
    PageCursor? next,
    @Default(false) bool loadingMore,
  }) = _AdminList<T>;

  const new _();

  /// Nothing more to load.
  bool get reachedEnd => next == null;

  /// This list with [page] after it.
  AdminList<T> append(AdminPage<T> page) =>
      AdminList(items: [...items, ...page.items], next: page.next);
}

/// The first page of a list.
Future<AdminList<T>> _first<T>(Future<AdminPage<T>> page) async {
  final p = await page;
  return AdminList(items: p.items, next: p.next);
}

/// ADMIN-2: teams matching [query], 50 at a time.
@riverpod
class AdminTeams extends _$AdminTeams {
  @override
  Future<AdminList<AdminTeamRow>> build(AdminTeamQuery query) =>
      _first(ref.watch(adminRepositoryProvider).listTeams(query));

  /// Appends the next page. A failure leaves the list as it was and is
  /// rethrown for the screen to report.
  Future<void> loadMore() async {
    final list = state.value;
    if (list == null || list.reachedEnd || list.loadingMore) return;
    state = AsyncData(list.copyWith(loadingMore: true));
    try {
      final page = await ref
          .read(adminRepositoryProvider)
          .listTeams(query, after: list.next);
      if (ref.mounted) state = AsyncData(list.append(page));
    } on Object {
      if (ref.mounted) state = AsyncData(list);
      rethrow;
    }
  }
}

/// ADMIN-4: people matching [query], 50 at a time.
@riverpod
class AdminUsers extends _$AdminUsers {
  @override
  Future<AdminList<AdminUserRow>> build(AdminUserQuery query) =>
      _first(ref.watch(adminRepositoryProvider).listUsers(query));

  /// Appends the next page, as [AdminTeams.loadMore] does.
  Future<void> loadMore() async {
    final list = state.value;
    if (list == null || list.reachedEnd || list.loadingMore) return;
    state = AsyncData(list.copyWith(loadingMore: true));
    try {
      final page = await ref
          .read(adminRepositoryProvider)
          .listUsers(query, after: list.next);
      if (ref.mounted) state = AsyncData(list.append(page));
    } on Object {
      if (ref.mounted) state = AsyncData(list);
      rethrow;
    }
  }
}

/// ADMIN-5: reports in [status] from every team, newest first.
@riverpod
class AdminReports extends _$AdminReports {
  @override
  Future<AdminList<AdminReport>> build(ReportStatus status) =>
      _first(ref.watch(adminRepositoryProvider).listReports(status));

  /// Appends the next page, as [AdminTeams.loadMore] does.
  Future<void> loadMore() async {
    final list = state.value;
    if (list == null || list.reachedEnd || list.loadingMore) return;
    state = AsyncData(list.copyWith(loadingMore: true));
    try {
      final page = await ref
          .read(adminRepositoryProvider)
          .listReports(status, after: list.next);
      if (ref.mounted) state = AsyncData(list.append(page));
    } on Object {
      if (ref.mounted) state = AsyncData(list);
      rethrow;
    }
  }
}

/// ADMIN-14: every email that failed in the last 90 days, newest first,
/// 30 at a time.
@riverpod
class AdminEmailProblems extends _$AdminEmailProblems {
  @override
  Future<AdminList<EmailFailure>> build() =>
      _first(ref.watch(adminRepositoryProvider).emailFailures());

  /// Appends the next page, as [AdminTeams.loadMore] does.
  Future<void> loadMore() async {
    final list = state.value;
    if (list == null || list.reachedEnd || list.loadingMore) return;
    state = AsyncData(list.copyWith(loadingMore: true));
    try {
      final page = await ref
          .read(adminRepositoryProvider)
          .emailFailures(after: list.next);
      if (ref.mounted) state = AsyncData(list.append(page));
    } on Object {
      if (ref.mounted) state = AsyncData(list);
      rethrow;
    }
  }
}

/// ADMIN-14: the one email problem a notification opened, or null when
/// it's gone.
@riverpod
Future<EmailFailure?> adminEmailProblem(Ref ref, String id) =>
    ref.watch(adminRepositoryProvider).emailFailure(id);

/// ADMIN-21 (#215): the addresses BattlePlan never emails. Read when the
/// page opens; each change answers with the list as it is after it.
@riverpod
class AdminBlockedEmails extends _$AdminBlockedEmails {
  @override
  Future<BlockedEmails> build() =>
      ref.watch(adminRepositoryProvider).blockedEmails();

  /// Puts [typed] on the list, as [AdminRepository.blockEmail] does, and
  /// returns the entry as it's kept.
  Future<String> block(String typed, {bool sure = false}) async {
    final r = await ref
        .read(adminRepositoryProvider)
        .blockEmail(typed, sure: sure);
    if (ref.mounted) state = AsyncData(r.list);
    return r.pattern;
  }

  /// Takes [pattern] off the list.
  Future<void> unblock(String pattern) async {
    final list = await ref.read(adminRepositoryProvider).unblockEmail(pattern);
    if (ref.mounted) state = AsyncData(list);
  }
}

/// ADMIN-6: the audit log matching [filter], newest first.
@riverpod
class AdminAudit extends _$AdminAudit {
  @override
  Future<AdminList<AuditEntry>> build(AuditFilter filter) =>
      _first(ref.watch(adminRepositoryProvider).auditLog(filter));

  /// Appends the next page, as [AdminTeams.loadMore] does.
  Future<void> loadMore() async {
    final list = state.value;
    if (list == null || list.reachedEnd || list.loadingMore) return;
    state = AsyncData(list.copyWith(loadingMore: true));
    try {
      final page = await ref
          .read(adminRepositoryProvider)
          .auditLog(filter, after: list.next);
      if (ref.mounted) state = AsyncData(list.append(page));
    } on Object {
      if (ref.mounted) state = AsyncData(list);
      rethrow;
    }
  }
}
