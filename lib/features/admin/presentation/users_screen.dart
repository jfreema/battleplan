import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/widgets/avatar.dart';
import 'package:battleplan/core/widgets/card_dialog.dart';
import 'package:battleplan/core/widgets/confirm_dialog.dart';
import 'package:battleplan/core/widgets/empty_state.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/core/widgets/skeleton.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/core/widgets/viewer_zone.dart';
import 'package:battleplan/features/admin/application/providers.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/admin/domain/play_test.dart';
import 'package:battleplan/features/admin/presentation/admin_bulk.dart';
import 'package:battleplan/features/admin/presentation/admin_grid.dart';
import 'package:battleplan/features/admin/presentation/admin_tags.dart';
import 'package:battleplan/features/admin/presentation/admin_widgets.dart';
import 'package:battleplan/features/admin/presentation/teams_screen.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// ADMIN-4 at `/admin/users`: everyone, searchable by name or email,
/// filtered by Added, Active, Disabled, Super admin, or the app they opened
/// last (iOS, Android, Web, #169), and by tag (#203), and sorted by any
/// column either way (owner's request 2026-11-14), tags included, with
/// Create user. A table on wide screens,
/// whose column headers sort it, its last column the app they opened last;
/// a list on phones, with a Sort by menu.
///
/// The table is an [AdminGrid] (#204), as the teams table is: the headings
/// and each name always in view, columns resized by dragging a heading's
/// edge, and Columns to show or hide them, with how each person signs in
/// and their user ID to add.
///
/// Each person has a checkbox, as each team has (the owner, 2026-12-21:
/// "add checkboxes next to usernames in the super admin users page.
/// similar to how it was done for teams."). Once one is checked, a bar over
/// the list says how many and acts on them all, as the teams list's does
/// (#203): Disable, Enable, Add tag, Remove tag, Copy emails, and Delete,
/// each asking first where it takes something away. Select all checks
/// everyone loaded. Searching or filtering clears the checks, so an action
/// never reaches someone who isn't on the screen.
class AdminUsersScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends ConsumerState<AdminUsersScreen> {
  AdminUserQuery _query = const AdminUserQuery();
  Timer? _debounce;

  /// The checked people, by uid, as their rows were when checked.
  final Map<UserId, AdminUserRow> _selected = {};

  /// A new search or filter, which clears the checks; a new sort keeps
  /// them, as it shows the same people.
  void _filter(AdminUserQuery query) => setState(() {
    _query = query;
    _selected.clear();
  });

  void _toggle(AdminUserRow u, {required bool on}) => setState(() {
    if (on) {
      _selected[u.uid] = u;
    } else {
      _selected.remove(u.uid);
    }
  });

  /// Checks everyone loaded, or with them all checked, no one.
  void _toggleAll(List<AdminUserRow> rows) => setState(() {
    if (rows.every((u) => _selected.containsKey(u.uid))) {
      _selected.clear();
    } else {
      for (final u in rows) {
        _selected[u.uid] = u;
      }
    }
  });

  /// After a bulk action: the checks cleared, and the list, tags and
  /// totals read again, with the changed people's pages.
  void _done(Iterable<UserId> uids) {
    setState(_selected.clear);
    for (final uid in uids) {
      ref.invalidate(adminUserProvider(uid));
    }
    ref
      ..invalidate(adminUsersProvider)
      ..invalidate(adminTagsProvider(AdminTagKind.user))
      ..invalidate(adminTotalsProvider);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  /// Sorts by [sort]: the same column again flips the direction; a new one
  /// starts A to Z, or newest first for dates.
  void _sortBy(AdminUserSort sort) => setState(
    () => _query = _query.copyWith(
      sort: sort,
      ascending: sort == _query.sort ? !_query.ascending : sort.ascendingFirst,
    ),
  );

  void _search(String text) {
    _debounce?.cancel();
    _debounce = Timer(searchDelay, () {
      if (mounted) _filter(_query.copyWith(query: text));
    });
  }

  Future<void> _create() async {
    final l10n = AppLocalizations.of(context);
    final input = await showCardDialog<_NewUser>(
      context: context,
      builder: (_) => const _CreateUserDialog(),
    );
    if (input == null || !mounted) return;
    var uid = '';
    var blocked = false;
    final ok = await runAdminAction(context, () async {
      final r = await ref
          .read(adminRepositoryProvider)
          .createUser(
            email: input.email,
            displayName: input.name,
            groupId: input.team?.id,
            role: input.team == null ? null : input.role,
          );
      uid = r.uid.value;
      blocked = r.emailBlocked;
    });
    if (!ok || !mounted) return;
    // No email goes to a blocked address (#215), so it doesn't say one did.
    showAppSnackBar(
      context,
      blocked
          ? l10n.adminUserCreatedBlocked(input.email)
          : l10n.adminUserCreated(input.email),
    );
    ref
      ..invalidate(adminUsersProvider)
      ..invalidate(adminTotalsProvider);
    if (uid.isNotEmpty) unawaited(context.push('/admin/users/$uid'));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final users = ref.watch(adminUsersProvider(_query));
    final wide = isWide(context);
    void open(AdminUserRow u) =>
        unawaited(context.push('/admin/users/${u.uid.value}'));
    final columns = _columns(
      context,
      sort: _query.sort,
      ascending: _query.ascending,
      onSort: _sortBy,
    );

    final controls = Wrap(
      spacing: Space.md,
      runSpacing: Space.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 280,
          child: TextField(
            decoration: InputDecoration(
              hintText: l10n.adminSearchUsers,
              prefixIcon: const Icon(AppIcons.search),
              isDense: true,
            ),
            onChanged: _search,
            onSubmitted: (v) {
              _debounce?.cancel();
              _filter(_query.copyWith(query: v));
            },
          ),
        ),
        Wrap(
          spacing: Space.xs,
          children: [
            for (final f in <AdminUserFilter?>[null, ...AdminUserFilter.values])
              ChoiceChip(
                label: Text(_filterLabel(l10n, f)),
                selected: _query.filter == f,
                onSelected: (_) => _filter(_query.copyWith(filter: f)),
              ),
          ],
        ),
        AdminTagFilter(
          kind: AdminTagKind.user,
          value: _query.tag,
          onChanged: (tag) => _filter(_query.copyWith(tag: tag)),
        ),
        if (wide)
          AdminColumnsButton(table: usersTable, columns: columns)
        else
          AdminSortMenu<AdminUserSort>(
            value: _query.sort,
            values: AdminUserSort.values,
            label: (s) => _sortLabel(l10n, s),
            ascending: _query.ascending,
            onSort: _sortBy,
          ),
      ],
    );

    final list = users.value;
    // The bar over the list, once there's someone in it.
    Widget? bulkBar(List<AdminUserRow> rows) => rows.isEmpty
        ? null
        : _UserBulkBar(
            selected: [..._selected.values],
            allSelected: rows.every((u) => _selected.containsKey(u.uid)),
            onToggleAll: () => _toggleAll(rows),
            onClear: () => setState(_selected.clear),
            onDone: _done,
          );
    return AdminScaffold(
      section: AdminSection.users,
      title: l10n.adminUsers,
      actions: [
        if (wide)
          TextButton.icon(
            onPressed: () => unawaited(_create()),
            icon: const Icon(AppIcons.add),
            label: Text(l10n.adminCreateUser),
          ),
      ],
      floatingActionButton: wide
          ? null
          : FloatingActionButton(
              tooltip: l10n.adminCreateUser,
              onPressed: () => unawaited(_create()),
              child: const Icon(AppIcons.add),
            ),
      body: wide
          ? AdminTableBody(
              header: [
                controls,
                const SizedBox(height: Space.lg),
                ?bulkBar(list?.items ?? const []),
              ],
              table: switch (users) {
                AsyncValue(:final AdminList<AdminUserRow> value)
                    when value.items.isEmpty =>
                  EmptyState(icon: AppIcons.person, message: l10n.adminNoUsers),
                AsyncValue(:final AdminList<AdminUserRow> value) =>
                  AdminGrid<AdminUserRow>(
                    table: usersTable,
                    columns: columns,
                    rows: value.items,
                    onOpen: open,
                    checks: AdminGridChecks(
                      isChecked: (u) => _selected.containsKey(u.uid),
                      onChanged: _toggle,
                      onAll: () => _toggleAll(value.items),
                      label: (u) => l10n.adminSelectUser(u.displayName),
                    ),
                  ),
                AsyncError() => LoadError(
                  onRetry: () => ref.invalidate(adminUsersProvider(_query)),
                ),
                _ => const SkeletonList(),
              },
              footer: switch (list) {
                final list? when !list.reachedEnd => LoadMoreButton(
                  loading: list.loadingMore,
                  onPressed: () =>
                      ref.read(adminUsersProvider(_query).notifier).loadMore(),
                ),
                _ => null,
              },
            )
          : AdminBody(
              children: [
                controls,
                const SizedBox(height: Space.lg),
                switch (users) {
                  AsyncValue(:final AdminList<AdminUserRow> value)
                      when value.items.isEmpty =>
                    EmptyState(
                      icon: AppIcons.person,
                      message: l10n.adminNoUsers,
                    ),
                  AsyncValue(:final AdminList<AdminUserRow> value) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ?bulkBar(value.items),
                      for (final u in value.items)
                        _UserTile(
                          user: u,
                          onTap: () => open(u),
                          selected: _selected.containsKey(u.uid),
                          onToggle: (on) => _toggle(u, on: on),
                        ),
                      if (!value.reachedEnd)
                        LoadMoreButton(
                          loading: value.loadingMore,
                          onPressed: () => ref
                              .read(adminUsersProvider(_query).notifier)
                              .loadMore(),
                        ),
                    ],
                  ),
                  AsyncError() => LoadError(
                    onRetry: () => ref.invalidate(adminUsersProvider(_query)),
                  ),
                  _ => const SkeletonList(),
                },
              ],
            ),
    );
  }
}

/// A sort's name: its column's heading.
String _sortLabel(AppLocalizations l10n, AdminUserSort s) => switch (s) {
  AdminUserSort.name => l10n.adminColName,
  AdminUserSort.email => l10n.emailLabel,
  AdminUserSort.status => l10n.adminColStatus,
  AdminUserSort.joined => l10n.adminColJoined,
  AdminUserSort.lastActive => l10n.adminColLastActive,
  AdminUserSort.app => l10n.adminColApp,
  AdminUserSort.tags => l10n.adminTags,
};

String _filterLabel(AppLocalizations l10n, AdminUserFilter? f) => switch (f) {
  null => l10n.adminFilterAll,
  AdminUserFilter.added => l10n.adminStatusAdded,
  AdminUserFilter.active => l10n.adminStatusActive,
  AdminUserFilter.disabled => l10n.adminStatusDisabled,
  AdminUserFilter.superAdmin => l10n.adminSuperAdmin,
  AdminUserFilter.ios => l10n.adminPlatformIos,
  AdminUserFilter.android => l10n.adminPlatformAndroid,
  AdminUserFilter.web => l10n.adminPlatformWeb,
};

/// The name the users table's layout is kept under (#204).
const usersTable = 'users';

/// The users table's columns (ADMIN-4, #204): name, email, status, joined,
/// last active, the app they opened last and tags, as it always had; then,
/// for Columns to add, how they sign in and their user ID, which the
/// server doesn't sort by.
List<AdminGridColumn<AdminUserRow>> _columns(
  BuildContext context, {
  required AdminUserSort sort,
  required bool ascending,
  required ValueChanged<AdminUserSort> onSort,
}) {
  final l10n = AppLocalizations.of(context);
  final zone = ViewerZone.of(context);
  AdminGridColumn<AdminUserRow> column(
    String id,
    String label,
    Widget Function(AdminUserRow u) cell, {
    AdminUserSort? sortBy,
    double width = 150,
    bool shown = true,
  }) => AdminGridColumn(
    id: id,
    label: label,
    cell: (_, u) => cell(u),
    width: width,
    shownByDefault: shown,
    onSort: sortBy == null ? null : () => onSort(sortBy),
    sortedAscending: sortBy != null && sortBy == sort ? ascending : null,
  );
  return [
    column(
      'name',
      l10n.adminColName,
      (u) => Row(
        children: [
          Flexible(child: Text(u.displayName)),
          if (u.superAdmin) ...[
            const SizedBox(width: Space.xs),
            Icon(AppIcons.admin, size: 18, semanticLabel: l10n.adminSuperAdmin),
          ],
          // A label only; the account is like any other (#52).
          if (likelyPlayTestAccount(u.email)) ...[
            const SizedBox(width: Space.sm),
            const Flexible(child: PlayTestTag()),
          ],
        ],
      ),
      sortBy: AdminUserSort.name,
      width: 240,
    ),
    column(
      'email',
      l10n.emailLabel,
      (u) => Text(u.email ?? ''),
      sortBy: AdminUserSort.email,
      width: 250,
    ),
    column(
      'status',
      l10n.adminColStatus,
      (u) => UserStatusChip(status: u.status),
      sortBy: AdminUserSort.status,
      width: 120,
    ),
    column(
      'joined',
      l10n.adminColJoined,
      (u) => Text(adminDate(l10n, u.createdAt, zone: zone)),
      sortBy: AdminUserSort.joined,
      width: 140,
    ),
    column(
      'lastActive',
      l10n.adminColLastActive,
      (u) => Text(adminDate(l10n, u.lastActiveAt, zone: zone)),
      sortBy: AdminUserSort.lastActive,
    ),
    column(
      'app',
      l10n.adminColApp,
      (u) => Text(appSeenLabel(l10n, u.app)),
      sortBy: AdminUserSort.app,
      width: 170,
    ),
    column(
      'tags',
      l10n.adminTags,
      (u) => AdminTagChips(tags: u.tags, oneLine: true),
      sortBy: AdminUserSort.tags,
      width: 200,
    ),
    // For Columns to add (#204).
    column(
      'signInMethods',
      l10n.adminColSignsInWith,
      (u) => Text(
        u.signInMethods.isEmpty
            ? '—'
            : u.signInMethods.map((m) => signInMethodName(l10n, m)).join(', '),
      ),
      width: 200,
      shown: false,
    ),
    column(
      'uid',
      l10n.adminColUserId,
      (u) => Text(u.uid.value),
      width: 240,
      shown: false,
    ),
  ];
}

/// Phones: a person as a list row, with their checkbox first, as a
/// team's row has, and their picture beside their name.
class _UserTile extends StatelessWidget {
  const new({
    required this.user,
    required this.onTap,
    required this.selected,
    required this.onToggle,
  });

  final AdminUserRow user;
  final VoidCallback onTap;
  final bool selected;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      selected: selected,
      leading: Checkbox(
        value: selected,
        semanticLabel: l10n.adminSelectUser(user.displayName),
        onChanged: (on) => onToggle(on ?? false),
      ),
      title: Row(
        children: [
          // Smaller than it was as the row's lead, so the name keeps its
          // room beside the checkbox.
          Avatar(name: user.displayName, colorKey: user.uid.value, size: 24),
          const SizedBox(width: Space.sm),
          // The name, then the super admin mark and the Play test tag
          // beside it, or under it when there's no room (large text, #52).
          Expanded(
            child: Wrap(
              spacing: Space.xs,
              runSpacing: Space.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(user.displayName),
                if (user.superAdmin)
                  Icon(
                    AppIcons.admin,
                    size: 18,
                    semanticLabel: l10n.adminSuperAdmin,
                  ),
                if (likelyPlayTestAccount(user.email)) const PlayTestTag(),
              ],
            ),
          ),
        ],
      ),
      // The email, and the app they opened last (#169).
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(user.email ?? ''),
          if (user.app case final app?) Text(appSeenLabel(l10n, app)),
          if (user.tags.isNotEmpty) ...[
            const SizedBox(height: Space.xs),
            AdminTagChips(tags: user.tags),
          ],
        ],
      ),
      trailing: UserStatusChip(status: user.status),
      onTap: onTap,
    );
  }
}

/// The bar over the list: Select all, and once someone is checked, how
/// many, and what to do with them all, as the teams list's bar (#203).
/// Disable, Enable and Delete go through them one at a time under a
/// progress dialog, with the op each person's own page uses, then say how
/// it went and who, if anyone, it didn't work for. Your own account is left
/// out of Disable and Delete, which the server refuses for it.
class _UserBulkBar extends ConsumerWidget {
  const new({
    required this.selected,
    required this.allSelected,
    required this.onToggleAll,
    required this.onClear,
    required this.onDone,
  });

  final List<AdminUserRow> selected;
  final bool allSelected;
  final VoidCallback onToggleAll;
  final VoidCallback onClear;

  /// After an action, with the people it went through.
  final ValueChanged<List<UserId>> onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final repo = ref.read(adminRepositoryProvider);
    final me = ref.watch(authUserProvider).value?.uid;
    final uids = [for (final u in selected) u.uid];
    final count = selected.length;
    final isMe = selected.any((u) => u.uid.value == me);

    /// The checked people [pick] keeps. When that's nobody, says why:
    /// [none], or [self] when your own account was all that was checked.
    List<AdminUserRow>? only(
      bool Function(AdminUserRow) pick,
      String none, {
      String? self,
    }) {
      final rows = selected.where(pick).toList();
      if (rows.isNotEmpty) return rows;
      showAppSnackBar(context, isMe && count == 1 ? self ?? none : none);
      return null;
    }

    /// Whether [u] is someone else: you're left out of Disable and Delete,
    /// which the server refuses for your own account.
    bool notMe(AdminUserRow u) => u.uid.value != me;

    /// Runs [action] on each of [rows], then says how it went with [done]
    /// for the ones that worked, and that you were left out, if you were.
    Future<void> each(
      List<AdminUserRow> rows,
      Future<void> Function(AdminUserRow) action,
      String Function(int) done, {
      bool leftMeOut = false,
    }) async {
      final worked = await runAdminEach(context, rows, action);
      if (!context.mounted) return;
      reportAdminEach(
        context,
        items: rows,
        worked: worked,
        name: (u) => u.displayName,
        done: done,
        extra: leftMeOut ? l10n.adminSelfLeftOut : null,
      );
      onDone(uids);
    }

    Future<void> disable({required bool disabled}) async {
      // Only those it changes: an account already disabled isn't disabled
      // again (it'd be audited again), nor an enabled one enabled. You
      // can't disable yourself, and you're enabled already.
      final rows = only(
        (u) => notMe(u) && (u.status == UserStatus.disabled) != disabled,
        disabled ? l10n.adminNoneToDisable : l10n.adminNoneToEnable,
        self: disabled ? l10n.adminSelfOnly : null,
      );
      if (rows == null) return;
      final ok = await showConfirmDialog(
        context,
        title: disabled
            ? l10n.adminDisableUsersTitle(rows.length)
            : l10n.adminEnableUsersTitle(rows.length),
        message: disabled ? l10n.adminDisableBody : null,
        confirmLabel: disabled ? l10n.adminDisable : l10n.adminEnable,
        cancelLabel: l10n.cancel,
        destructive: disabled,
      );
      if (!ok || !context.mounted) return;
      await each(
        rows,
        (u) => repo.setUserDisabled(u.uid, disabled: disabled),
        disabled ? l10n.adminUsersDisabled : l10n.adminUsersEnabled,
        leftMeOut: disabled && isMe,
      );
    }

    Future<void> delete() async {
      final rows = only(notMe, l10n.adminSelfOnly);
      if (rows == null) return;
      // As the teams' Delete, typed to confirm (ADMIN-3).
      final confirmed = await confirmByTyping(
        context,
        title: l10n.adminDeleteUsersTitle(rows.length),
        message: l10n.adminDeleteUsersBody,
        expected: l10n.adminDeleteWord,
        confirmLabel: l10n.adminBulkDelete,
      );
      if (!confirmed || !context.mounted) return;
      await each(
        rows,
        (u) => repo.deleteUser(u.uid),
        l10n.adminUsersDeleted,
        leftMeOut: isMe,
      );
    }

    Future<void> editTag({String? add, String? remove}) async {
      var changed = 0;
      final ok = await runAdminAction(context, () async {
        for (final batch in adminBatches(uids)) {
          changed += await repo.editTags(
            AdminTagKind.user,
            [for (final uid in batch) uid.value],
            add: [?add],
            remove: [?remove],
          );
        }
      });
      if (!context.mounted) return;
      if (ok) {
        showAppSnackBar(
          context,
          add != null
              ? l10n.adminTagAdded(changed)
              : l10n.adminTagRemoved(changed),
        );
      }
      onDone(uids);
    }

    Future<void> addTag() async {
      final tag = await askTag(context, kind: AdminTagKind.user, count: count);
      if (tag == null || !context.mounted) return;
      await editTag(add: tag);
    }

    Future<void> removeTag() async {
      // The tags the checked people have, A to Z, each once.
      final tags = <String, String>{
        for (final u in selected)
          for (final tag in u.tags) tag.toLowerCase(): tag,
      };
      if (tags.isEmpty) {
        showAppSnackBar(context, l10n.adminNoTagsToRemove);
        return;
      }
      final keys = tags.keys.toList()..sort();
      final tag = await askTagToRemove(
        context,
        tags: [for (final k in keys) tags[k]!],
        count: count,
      );
      if (tag == null || !context.mounted) return;
      await editTag(remove: tag);
    }

    Future<void> copyEmails() async {
      // Each address once, as it was first seen, from the rows: nothing
      // to ask the server.
      final byKey = <String, String>{};
      for (final u in selected) {
        if (u.email case final e? when e.isNotEmpty) {
          byKey.putIfAbsent(e.toLowerCase(), () => e);
        }
      }
      final emails = byKey.values.toList();
      final missing = selected.where((u) => u.email?.isEmpty ?? true).length;
      if (emails.isNotEmpty) {
        await Clipboard.setData(ClipboardData(text: emails.join(', ')));
      }
      if (!context.mounted) return;
      showAppSnackBar(
        context,
        [
          l10n.adminEmailsCopied(emails.length),
          if (missing > 0) l10n.adminPeopleNoEmail(missing),
        ].join(' '),
      );
    }

    final danger = GumdropColors.of(context).card.cherry.text;
    return AdminBulkBar(
      count: count,
      allSelected: allSelected,
      onToggleAll: onToggleAll,
      onClear: onClear,
      actions: [
        OutlinedButton.icon(
          onPressed: () => unawaited(disable(disabled: true)),
          icon: const Icon(AppIcons.block),
          label: Text(l10n.adminDisable),
        ),
        OutlinedButton.icon(
          onPressed: () => unawaited(disable(disabled: false)),
          icon: const Icon(AppIcons.check),
          label: Text(l10n.adminEnable),
        ),
        OutlinedButton.icon(
          onPressed: () => unawaited(addTag()),
          icon: const Icon(AppIcons.tag),
          label: Text(l10n.adminAddTag),
        ),
        OutlinedButton.icon(
          onPressed: () => unawaited(removeTag()),
          icon: const Icon(AppIcons.close),
          label: Text(l10n.adminRemoveTag),
        ),
        OutlinedButton.icon(
          onPressed: () => unawaited(copyEmails()),
          icon: const Icon(AppIcons.copy),
          label: Text(l10n.adminCopyEmails),
        ),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: danger),
          onPressed: () => unawaited(delete()),
          icon: const Icon(AppIcons.delete),
          label: Text(l10n.adminBulkDelete),
        ),
      ],
    );
  }
}

/// What Create user collects (ADMIN-4).
typedef _NewUser = ({
  String name,
  String email,
  AdminTeamRow? team,
  MemberRole role,
});

/// Name, email, and optionally a team and role. The account gets a setup
/// email; nobody sets its password (AUTH-6).
class _CreateUserDialog extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_CreateUserDialog> createState() => _CreateUserDialogState();
}

class _CreateUserDialogState extends ConsumerState<_CreateUserDialog> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  AdminTeamRow? _team;
  MemberRole _role = MemberRole.member;
  bool _tried = false;

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  void _submit() {
    setState(() => _tried = true);
    final name = _name.text.trim();
    final email = _email.text.trim();
    if (name.isEmpty || !_emailPattern.hasMatch(email)) return;
    Navigator.of(context)
        .pop<_NewUser>((name: name, email: email, team: _team, role: _role));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final nameBad = _tried && _name.text.trim().isEmpty;
    final emailBad = _tried && !_emailPattern.hasMatch(_email.text.trim());
    return AlertDialog(
      title: Text(l10n.adminCreateUser),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.adminCreateUserHelp),
            const SizedBox(height: Space.md),
            TextField(
              controller: _name,
              autofocus: true,
              maxLength: Limits.groupNameMax,
              decoration: InputDecoration(
                labelText: l10n.adminColName,
                errorText: nameBad ? l10n.nameRequired : null,
                counterText: '',
              ),
            ),
            const SizedBox(height: Space.sm),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: l10n.emailLabel,
                errorText: emailBad ? l10n.emailInvalid : null,
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: Space.md),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.adminAddToTeamOptional),
              subtitle: Text(_team?.name ?? l10n.adminNoTeamChosen),
              trailing: _team == null
                  ? const Icon(AppIcons.chevronRight)
                  : IconButton(
                      tooltip: l10n.adminClearTeam,
                      icon: const Icon(AppIcons.close),
                      onPressed: () => setState(() => _team = null),
                    ),
              onTap: () async {
                final team = await pickTeam(context);
                if (team != null) setState(() => _team = team);
              },
            ),
            if (_team != null)
              RolePicker(
                value: _role,
                onChanged: (r) => setState(() => _role = r),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _submit, child: Text(l10n.adminCreateUser)),
      ],
    );
  }
}

/// Member or Admin, for adding someone to a team. Ownership moves only by
/// transfer.
class RolePicker extends StatelessWidget {
  const new({required this.value, required this.onChanged, super.key});

  final MemberRole value;
  final ValueChanged<MemberRole> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SegmentedButton<MemberRole>(
      segments: [
        ButtonSegment(
          value: MemberRole.member,
          label: Text(l10n.adminRoleMember),
        ),
        ButtonSegment(value: MemberRole.admin, label: Text(l10n.roleAdmin)),
      ],
      selected: {value},
      onSelectionChanged: (s) => onChanged(s.first),
    );
  }
}

/// Finds a team by name for adding someone to it (ADMIN-4).
Future<AdminTeamRow?> pickTeam(BuildContext context) =>
    showCardDialog<AdminTeamRow>(
      context: context,
      builder: (_) => const _TeamPickerDialog(),
    );

class _TeamPickerDialog extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_TeamPickerDialog> createState() => _TeamPickerDialogState();
}

class _TeamPickerDialogState extends ConsumerState<_TeamPickerDialog> {
  String _query = '';
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final teamsQuery = adminTeamsProvider(
      AdminTeamQuery(query: _query, sort: AdminTeamSort.activity),
    );
    final teams = ref.watch(teamsQuery);
    return AlertDialog(
      title: Text(l10n.adminChooseTeam),
      content: SizedBox(
        width: 420,
        height: 360,
        child: Column(
          children: [
            TextField(
              autofocus: true,
              decoration: InputDecoration(
                hintText: l10n.adminSearchTeams,
                prefixIcon: const Icon(AppIcons.search),
                isDense: true,
              ),
              onChanged: (v) {
                _debounce?.cancel();
                _debounce = Timer(searchDelay, () {
                  if (mounted) setState(() => _query = v);
                });
              },
              onSubmitted: (v) {
                _debounce?.cancel();
                setState(() => _query = v);
              },
            ),
            const SizedBox(height: Space.sm),
            Expanded(
              child: switch (teams) {
                AsyncValue(:final AdminList<AdminTeamRow> value) =>
                  value.items.isEmpty
                      ? Center(child: Text(l10n.adminNoTeams))
                      : ListView(
                          children: [
                            for (final t in value.items)
                              ListTile(
                                leading: Icon(AppIcons.sport(t.sport)),
                                title: Text(t.name),
                                subtitle: Text(
                                  l10n.membersCount(t.memberCount),
                                ),
                                onTap: () => Navigator.of(context).pop(t),
                              ),
                          ],
                        ),
                AsyncError() => LoadError(
                  inline: true,
                  onRetry: () => ref.invalidate(teamsQuery),
                ),
                _ => const SkeletonList(rows: 4),
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
      ],
    );
  }
}
