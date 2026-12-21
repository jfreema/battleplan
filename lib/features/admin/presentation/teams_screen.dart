import 'dart:async';

import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/widgets/card_dialog.dart';
import 'package:battleplan/core/widgets/confirm_dialog.dart';
import 'package:battleplan/core/widgets/empty_state.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/core/widgets/skeleton.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/core/widgets/viewer_zone.dart';
import 'package:battleplan/features/admin/application/providers.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/admin/presentation/admin_tags.dart';
import 'package:battleplan/features/admin/presentation/admin_widgets.dart';
import 'package:battleplan/features/groups/groups.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// How long typing pauses before a search goes to the server.
const searchDelay = Duration(milliseconds: 400);

/// ADMIN-2 at `/admin/teams`: every team, searchable by name, filtered by
/// status and by tag, and sorted by any column either way (owner's request
/// 2026-11-14; newest first by default). A table on wide screens, whose
/// column headings sort it; a list on phones, with a Sort by menu.
///
/// Each team has a checkbox (#203; the owner, 2026-12-20: "in the list of
/// teams, put a checkbox next to each team and show options like "delete,
/// archive, and tag" and anything else that would be useful."). Once one
/// is checked, a bar over the list says how many and acts on them all:
/// Archive, Restore, Add tag, Remove tag, Copy owners' emails, and Delete,
/// each asking first where it takes something away. Select all checks
/// every team loaded. Searching or filtering clears the checks, so an
/// action never reaches a team that isn't on the screen.
class AdminTeamsScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<AdminTeamsScreen> createState() => _AdminTeamsScreenState();
}

class _AdminTeamsScreenState extends ConsumerState<AdminTeamsScreen> {
  AdminTeamQuery _query = const AdminTeamQuery();
  Timer? _debounce;

  /// The checked teams (#203), by id, as their rows were when checked.
  final Map<GroupId, AdminTeamRow> _selected = {};

  /// A new search or filter, which clears the checks (#203); a new sort
  /// keeps them, as it shows the same teams.
  void _filter(AdminTeamQuery query) => setState(() {
    _query = query;
    _selected.clear();
  });

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  /// Sorts by [sort]: the same column again flips the direction; a new one
  /// starts A to Z for text, or newest or largest first.
  void _sortBy(AdminTeamSort sort) => setState(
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

  void _toggle(AdminTeamRow t, {required bool on}) => setState(() {
    if (on) {
      _selected[t.id] = t;
    } else {
      _selected.remove(t.id);
    }
  });

  /// Checks every team loaded, or with them all checked, none.
  void _toggleAll(List<AdminTeamRow> rows) => setState(() {
    if (rows.every((t) => _selected.containsKey(t.id))) {
      _selected.clear();
    } else {
      for (final t in rows) {
        _selected[t.id] = t;
      }
    }
  });

  /// After a bulk action: the lists, tags and totals read again, and the
  /// changed teams' pages too.
  void _refresh(Iterable<GroupId> ids) {
    for (final id in ids) {
      ref.invalidate(adminTeamProvider(id));
    }
    ref
      ..invalidate(adminTeamsProvider)
      ..invalidate(adminTagsProvider(AdminTagKind.team))
      ..invalidate(adminTotalsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final teams = ref.watch(adminTeamsProvider(_query));
    final wide = isWide(context);
    void open(AdminTeamRow t) =>
        unawaited(context.push('/admin/teams/${t.id.value}'));

    final controls = Wrap(
      spacing: Space.md,
      runSpacing: Space.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 280,
          child: TextField(
            decoration: InputDecoration(
              hintText: l10n.adminSearchTeams,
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
          runSpacing: Space.xs,
          children: [
            for (final status in <TeamStatus?>[null, ...TeamStatus.values])
              ChoiceChip(
                label: Text(
                  status == null
                      ? l10n.adminFilterAll
                      : teamStatusLabel(l10n, status),
                ),
                selected: _query.status == status,
                onSelected: (_) => _filter(_query.copyWith(status: status)),
              ),
          ],
        ),
        AdminTagFilter(
          kind: AdminTagKind.team,
          value: _query.tag,
          onChanged: (tag) => _filter(_query.copyWith(tag: tag)),
        ),
        if (!wide)
          AdminSortMenu<AdminTeamSort>(
            value: _query.sort,
            values: AdminTeamSort.values,
            label: (s) => _sortLabel(l10n, s),
            ascending: _query.ascending,
            onSort: _sortBy,
          ),
      ],
    );

    return AdminScaffold(
      section: AdminSection.teams,
      title: l10n.adminTeams,
      body: AdminBody(
        children: [
          controls,
          const SizedBox(height: Space.lg),
          switch (teams) {
            // A page that comes back empty with a cursor still has more
            // to look through: then it's Load more, not "No teams"
            // (ADMIN-2).
            AsyncValue(:final AdminList<AdminTeamRow> value)
                when value.items.isEmpty && value.reachedEnd =>
              EmptyState(icon: AppIcons.group, message: l10n.adminNoTeams),
            AsyncValue(:final AdminList<AdminTeamRow> value) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (value.items.isNotEmpty)
                  _BulkBar(
                    selected: [..._selected.values],
                    allSelected: value.items.every(
                      (t) => _selected.containsKey(t.id),
                    ),
                    onToggleAll: () => _toggleAll(value.items),
                    onClear: () => setState(_selected.clear),
                    onDone: (ids) {
                      setState(_selected.clear);
                      _refresh(ids);
                    },
                  ),
                if (wide && value.items.isNotEmpty)
                  _TeamsTable(
                    rows: value.items,
                    sort: _query.sort,
                    ascending: _query.ascending,
                    onSort: _sortBy,
                    onOpen: open,
                    selected: _selected.keys.toSet(),
                    onToggle: _toggle,
                    onToggleAll: () => _toggleAll(value.items),
                  )
                else
                  for (final t in value.items)
                    _TeamTile(
                      team: t,
                      onTap: () => open(t),
                      selected: _selected.containsKey(t.id),
                      onToggle: (on) => _toggle(t, on: on),
                    ),
                if (!value.reachedEnd)
                  LoadMoreButton(
                    loading: value.loadingMore,
                    onPressed: () => ref
                        .read(adminTeamsProvider(_query).notifier)
                        .loadMore(),
                  ),
              ],
            ),
            AsyncError() => LoadError(
              onRetry: () => ref.invalidate(adminTeamsProvider(_query)),
            ),
            _ => const SkeletonList(),
          },
        ],
      ),
    );
  }
}

/// A sort's name: its column's heading.
String _sortLabel(AppLocalizations l10n, AdminTeamSort s) => switch (s) {
  AdminTeamSort.name => l10n.adminColName,
  AdminTeamSort.sport => l10n.sportLabel,
  AdminTeamSort.owner => l10n.adminColOwner,
  AdminTeamSort.members => l10n.rosterMembers,
  AdminTeamSort.activity => l10n.adminColLastActivity,
  AdminTeamSort.storage => l10n.storageSection,
  AdminTeamSort.status => l10n.adminColStatus,
  AdminTeamSort.created => l10n.adminColCreated,
  AdminTeamSort.tags => l10n.adminTags,
};

/// Wide screens: a checkbox (#203), then name, sport, owner, members, last
/// activity, storage, status, created, and tags (ADMIN-2). Tapping a
/// heading sorts by it, and tapping it again flips the direction; tapping
/// a row opens the team, and its checkbox checks it. The heading's
/// checkbox checks every row, or none.
class _TeamsTable extends StatelessWidget {
  const new({
    required this.rows,
    required this.sort,
    required this.ascending,
    required this.onSort,
    required this.onOpen,
    required this.selected,
    required this.onToggle,
    required this.onToggleAll,
  });

  final List<AdminTeamRow> rows;
  final AdminTeamSort sort;
  final bool ascending;
  final ValueChanged<AdminTeamSort> onSort;
  final ValueChanged<AdminTeamRow> onOpen;
  final Set<GroupId> selected;
  final void Function(AdminTeamRow, {required bool on}) onToggle;
  final VoidCallback onToggleAll;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final checked = rows.where((t) => selected.contains(t.id)).length;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        // The table's own checkboxes would take the row's tap, which
        // opens the team; these are cells of their own instead.
        showCheckboxColumn: false,
        // The checkbox, then the columns in AdminTeamSort's order.
        sortColumnIndex: sort.index + 1,
        sortAscending: ascending,
        columns: [
          DataColumn(
            label: Checkbox(
              tristate: true,
              value: checked == 0
                  ? false
                  : checked == rows.length
                  ? true
                  : null,
              semanticLabel: l10n.adminSelectAll,
              onChanged: (_) => onToggleAll(),
            ),
          ),
          for (final s in AdminTeamSort.values)
            DataColumn(
              label: Text(_sortLabel(l10n, s)),
              numeric: s == AdminTeamSort.members || s == AdminTeamSort.storage,
              onSort: (_, _) => onSort(s),
            ),
        ],
        rows: [
          for (final t in rows)
            DataRow(
              selected: selected.contains(t.id),
              onSelectChanged: (_) => onOpen(t),
              cells: [
                DataCell(
                  Checkbox(
                    value: selected.contains(t.id),
                    semanticLabel: l10n.adminSelectTeam(t.name),
                    onChanged: (on) => onToggle(t, on: on ?? false),
                  ),
                ),
                DataCell(Text(t.name)),
                DataCell(Text(sportName(l10n, t.sport))),
                DataCell(Text(t.ownerName)),
                DataCell(Text('${t.memberCount}')),
                DataCell(
                  Text(
                    adminDate(
                      l10n,
                      t.lastMessageAt,
                      zone: ViewerZone.of(context),
                    ),
                  ),
                ),
                DataCell(Text(formatBytes(t.storageBytes))),
                DataCell(TeamStatusChip(status: t.status)),
                DataCell(
                  Text(
                    adminDate(l10n, t.createdAt, zone: ViewerZone.of(context)),
                  ),
                ),
                DataCell(
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 240),
                    child: AdminTagChips(tags: t.tags),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Phones: the same facts as a list row, with its checkbox first (#203)
/// and its tags under them.
class _TeamTile extends StatelessWidget {
  const new({
    required this.team,
    required this.onTap,
    required this.selected,
    required this.onToggle,
  });

  final AdminTeamRow team;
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
        semanticLabel: l10n.adminSelectTeam(team.name),
        onChanged: (on) => onToggle(on ?? false),
      ),
      title: Row(
        children: [
          Icon(AppIcons.sport(team.sport), size: 20),
          const SizedBox(width: Space.xs),
          Expanded(child: Text(team.name)),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              if (team.ownerName.isNotEmpty) team.ownerName,
              l10n.membersCount(team.memberCount),
              formatBytes(team.storageBytes),
              l10n.adminLastActive(
                adminDate(
                  l10n,
                  team.lastMessageAt,
                  zone: ViewerZone.of(context),
                ),
              ),
            ].join(' · '),
          ),
          if (team.tags.isNotEmpty) ...[
            const SizedBox(height: Space.xs),
            AdminTagChips(tags: team.tags),
          ],
        ],
      ),
      trailing: TeamStatusChip(status: team.status),
      onTap: onTap,
    );
  }
}

/// The bar over the list (#203): Select all, and once a team is checked,
/// how many, and what to do with them all. Each action goes through the
/// checked teams one by one with a progress dialog, then says how it went
/// and which, if any, didn't work.
class _BulkBar extends ConsumerWidget {
  const new({
    required this.selected,
    required this.allSelected,
    required this.onToggleAll,
    required this.onClear,
    required this.onDone,
  });

  final List<AdminTeamRow> selected;
  final bool allSelected;
  final VoidCallback onToggleAll;
  final VoidCallback onClear;

  /// After an action, with the teams it went through.
  final ValueChanged<List<GroupId>> onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final repo = ref.read(adminRepositoryProvider);
    final ids = [for (final t in selected) t.id];
    final count = selected.length;

    /// Runs [action] on each checked team, then says how it went with
    /// [done] for the ones that worked.
    Future<void> each(
      Future<void> Function(AdminTeamRow) action,
      String Function(int) done,
    ) async {
      final worked = await _runEach(context, selected, action);
      if (!context.mounted) return;
      _report(context, l10n, selected, worked, done);
      onDone(ids);
    }

    Future<void> archive({required bool hidden}) async {
      final ok = await showConfirmDialog(
        context,
        title: hidden
            ? l10n.adminArchiveTeamsTitle(count)
            : l10n.adminRestoreTeamsTitle(count),
        message: hidden
            ? l10n.adminArchiveTeamsBody
            : l10n.adminRestoreTeamsBody,
        confirmLabel: hidden ? l10n.adminBulkArchive : l10n.adminBulkRestore,
        cancelLabel: l10n.cancel,
      );
      if (!ok || !context.mounted) return;
      await each(
        (t) => repo.setGroupHidden(t.id, hidden: hidden),
        hidden ? l10n.adminTeamsArchived : l10n.adminTeamsRestored,
      );
    }

    Future<void> delete() async {
      // As a team's own Delete, typed to confirm (ADMIN-3), but the word
      // DELETE in place of each name.
      final confirmed = await confirmByTyping(
        context,
        title: l10n.adminDeleteTeamsTitle(count),
        message: l10n.adminDeleteTeamsBody,
        expected: l10n.adminDeleteWord,
        confirmLabel: l10n.adminBulkDelete,
      );
      if (!confirmed || !context.mounted) return;
      // Each without its own email; then one for them all (ADMIN-9).
      final worked = await _runEach(
        context,
        selected,
        (t) => repo.deleteGroup(t.id, t.name, alert: false),
      );
      if (worked.isNotEmpty) {
        try {
          for (final batch in _batches(worked)) {
            await repo.alertTeamsDeleted(batch);
          }
        } on AppFailure {
          // The teams are deleted either way; the email is only news.
        }
      }
      if (!context.mounted) return;
      _report(context, l10n, selected, worked, l10n.adminTeamsDeleted);
      onDone(ids);
    }

    Future<void> addTag() async {
      final tag = await askTag(context, kind: AdminTagKind.team, count: count);
      if (tag == null || !context.mounted) return;
      var changed = 0;
      final ok = await runAdminAction(context, () async {
        for (final batch in _batches(ids)) {
          changed += await repo.editTags(
            AdminTagKind.team,
            [for (final id in batch) id.value],
            add: [tag],
          );
        }
      });
      if (!context.mounted) return;
      if (ok) showAppSnackBar(context, l10n.adminTagAdded(changed));
      onDone(ids);
    }

    Future<void> removeTag() async {
      // The tags the checked teams have, A to Z, each once.
      final tags = <String, String>{
        for (final t in selected)
          for (final tag in t.tags) tag.toLowerCase(): tag,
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
      var changed = 0;
      final ok = await runAdminAction(context, () async {
        for (final batch in _batches(ids)) {
          changed += await repo.editTags(
            AdminTagKind.team,
            [for (final id in batch) id.value],
            remove: [tag],
          );
        }
      });
      if (!context.mounted) return;
      if (ok) showAppSnackBar(context, l10n.adminTagRemoved(changed));
      onDone(ids);
    }

    Future<void> copyEmails() async {
      final owners = <AdminOwnerEmail>[];
      final ok = await runAdminAction(context, () async {
        for (final batch in _batches(ids)) {
          owners.addAll(await repo.ownerEmails(batch));
        }
      });
      if (!ok || !context.mounted) return;
      // Each address once, however many of the teams they own.
      final emails = {
        for (final e in owners.map((o) => o.email).nonNulls) e.toLowerCase(): e,
      }.values.toList();
      final missing = owners.where((o) => o.email == null).length;
      if (emails.isNotEmpty) {
        await Clipboard.setData(ClipboardData(text: emails.join(', ')));
      }
      if (!context.mounted) return;
      showAppSnackBar(
        context,
        [
          l10n.adminEmailsCopied(emails.length),
          if (missing > 0) l10n.adminEmailsMissing(missing),
        ].join(' '),
      );
    }

    final danger = GumdropColors.of(context).card.cherry.text;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.sm),
      child: Wrap(
        spacing: Space.sm,
        runSpacing: Space.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          TextButton.icon(
            onPressed: onToggleAll,
            icon: Icon(allSelected ? AppIcons.close : AppIcons.check),
            label: Text(
              allSelected ? l10n.adminClearSelection : l10n.adminSelectAll,
            ),
          ),
          if (count > 0) ...[
            Text(
              l10n.adminSelectedCount(count),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            OutlinedButton.icon(
              onPressed: () => unawaited(archive(hidden: true)),
              icon: const Icon(AppIcons.archive),
              label: Text(l10n.adminBulkArchive),
            ),
            OutlinedButton.icon(
              onPressed: () => unawaited(archive(hidden: false)),
              icon: const Icon(AppIcons.unarchive),
              label: Text(l10n.adminBulkRestore),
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
              label: Text(l10n.adminCopyOwnerEmails),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: danger),
              onPressed: () => unawaited(delete()),
              icon: const Icon(AppIcons.delete),
              label: Text(l10n.adminBulkDelete),
            ),
            if (!allSelected)
              TextButton(
                onPressed: onClear,
                child: Text(l10n.adminClearSelection),
              ),
          ],
        ],
      ),
    );
  }
}

/// [ids] in batches the server takes in one call (#203).
Iterable<List<GroupId>> _batches(List<GroupId> ids) sync* {
  for (var i = 0; i < ids.length; i += adminTagTargetsMax) {
    yield ids.sublist(
      i,
      i + adminTagTargetsMax > ids.length ? ids.length : i + adminTagTargetsMax,
    );
  }
}

/// Runs [action] on each of [teams] in turn under a dialog that counts
/// them off, and returns the ids of those it worked for. One that fails
/// doesn't stop the rest.
Future<List<GroupId>> _runEach(
  BuildContext context,
  List<AdminTeamRow> teams,
  Future<void> Function(AdminTeamRow) action,
) async {
  final progress = ValueNotifier<int>(0);
  final worked = <GroupId>[];
  // showDialog puts the dialog on the root navigator.
  final navigator = Navigator.of(context, rootNavigator: true);
  final dialog = showCardDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: ValueListenableBuilder<int>(
          valueListenable: progress,
          builder: (context, done, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LinearProgressIndicator(
                value: teams.isEmpty ? null : done / teams.length,
              ),
              const SizedBox(height: Space.md),
              Text(
                AppLocalizations.of(context).adminWorking(done, teams.length),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  try {
    for (final t in teams) {
      try {
        await action(t);
        worked.add(t.id);
      } on AppFailure {
        // Named in the report afterward.
      }
      progress.value++;
    }
  } finally {
    navigator.pop();
    await dialog;
    progress.dispose();
  }
  return worked;
}

/// Says how a bulk action went: [done] with how many worked, then the
/// names of any that didn't.
void _report(
  BuildContext context,
  AppLocalizations l10n,
  List<AdminTeamRow> teams,
  List<GroupId> worked,
  String Function(int) done,
) {
  final failed = [
    for (final t in teams)
      if (!worked.contains(t.id)) t.name,
  ];
  showAppSnackBar(
    context,
    [
      if (worked.isNotEmpty) done(worked.length),
      if (failed.isNotEmpty)
        l10n.adminTeamsFailed(failed.length, failed.join(', ')),
    ].join(' '),
  );
}
