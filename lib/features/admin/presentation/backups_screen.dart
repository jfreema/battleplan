import 'dart:async';
import 'dart:math' as math;

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/widgets/card_dialog.dart';
import 'package:battleplan/core/widgets/empty_state.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/core/widgets/skeleton.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/core/widgets/viewer_zone.dart';
import 'package:battleplan/features/admin/application/backup_providers.dart';
import 'package:battleplan/features/admin/domain/backups.dart';
import 'package:battleplan/features/admin/presentation/admin_widgets.dart';
import 'package:battleplan/features/groups/groups.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The longest team name (TEAM-1), which a restored copy's name keeps to.
const int _nameMax = 50;

/// ADMIN-11 at `/admin/backups` (#162): whether backups are set up and
/// where they go, the last nightly run, and every team with backups, in
/// this environment or, picked at the top, another one sharing the bucket.
/// A team opens its backups, to back up or restore.
class AdminBackupsScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<AdminBackupsScreen> createState() => _AdminBackupsScreenState();
}

class _AdminBackupsScreenState extends ConsumerState<AdminBackupsScreen> {
  /// The environment picked, or null for this one.
  String? _env;

  /// The name search, kept here so it stays put when the page above it
  /// changes, as it does when another environment is picked.
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Backs up every team now, as the nightly run does, after asking.
  Future<void> _runNow(BackupStatus status) async {
    final l10n = AppLocalizations.of(context);
    await confirmAndRun(
      context,
      title: l10n.adminBackupsRunNow,
      message: l10n.adminBackupsRunNowMessage,
      confirmLabel: l10n.adminBackupNow,
      action: () async {
        final run = await ref.read(backupRepositoryProvider).runNow();
        if (!mounted) return;
        showAppSnackBar(
          context,
          [
            l10n.adminBackupsRunTeams(run.teams),
            if (run.failed > 0) l10n.adminBackupsRunFailed(run.failed),
          ].join(' · '),
        );
        ref
          ..invalidate(backupStatusProvider)
          ..invalidate(backedUpTeamsProvider(status.env));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final status = ref.watch(backupStatusProvider);
    return AdminScaffold(
      section: AdminSection.backups,
      title: l10n.adminBackups,
      body: switch (status) {
        AsyncValue(:final BackupStatus value) => AdminBody(
          maxWidth: 900,
          children: [
            _StatusCard(
              status: value,
              onRunNow: () => unawaited(_runNow(value)),
            ),
            if (value.setUp) ..._teams(context, value),
          ],
        ),
        AsyncError() => LoadError(
          onRetry: () => ref.invalidate(backupStatusProvider),
        ),
        _ => const SkeletonList(),
      },
    );
  }

  /// The environment picker, the search, and the teams.
  List<Widget> _teams(BuildContext context, BackupStatus status) {
    final l10n = AppLocalizations.of(context);
    final envs = ref.watch(backupEnvironmentsProvider).value ?? [status.env];
    final env = _env ?? status.env;
    final teams = ref.watch(backedUpTeamsProvider(env));
    final search = _search.text.trim().toLowerCase();
    return [
      // Only when the bucket holds another environment's backups too.
      if (envs.length > 1) ...[
        Text(
          l10n.adminBackupsEnvironment,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: Space.xs),
        Wrap(
          spacing: Space.xs,
          runSpacing: Space.xs,
          children: [
            for (final e in envs)
              ChoiceChip(
                label: Text(
                  e == status.env ? l10n.adminBackupsThisEnvironment(e) : e,
                ),
                selected: e == env,
                onSelected: (_) => setState(() => _env = e),
              ),
          ],
        ),
        if (env != status.env) ...[
          const SizedBox(height: Space.sm),
          Text(l10n.adminBackupsOtherEnvironment),
        ],
        const SizedBox(height: Space.md),
      ],
      SizedBox(
        width: 320,
        child: TextField(
          controller: _search,
          decoration: InputDecoration(
            hintText: l10n.adminBackupsSearch,
            prefixIcon: const Icon(AppIcons.search),
            isDense: true,
          ),
          onChanged: (_) => setState(() {}),
        ),
      ),
      const SizedBox(height: Space.md),
      switch (teams) {
        AsyncValue(:final List<BackedUpTeam> value) when value.isEmpty =>
          EmptyState(icon: AppIcons.backup, message: l10n.adminBackupsNone),
        AsyncValue(:final List<BackedUpTeam> value) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final t in value)
              if (search.isEmpty || t.name.toLowerCase().contains(search))
                _BackedUpTeamTile(
                  team: t,
                  onTap: () => unawaited(
                    context.push(
                      Uri(
                        path: '/admin/backups/$env/${t.groupId.value}',
                        queryParameters: t.live == false
                            ? const {'deleted': '1'}
                            : null,
                      ).toString(),
                    ),
                  ),
                ),
          ],
        ),
        AsyncError() => LoadError(
          onRetry: () => ref.invalidate(backedUpTeamsProvider(env)),
        ),
        _ => const SkeletonList(),
      },
    ];
  }
}

/// Set up or not, where backups go, how long they're kept, and the last
/// nightly run, with Back up every team now.
class _StatusCard extends StatelessWidget {
  const new({required this.status, required this.onRunNow});

  final BackupStatus status;
  final VoidCallback onRunNow;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final zone = ViewerZone.of(context);
    final run = status.lastRun;
    return AdminSectionCard(
      title: l10n.adminBackups,
      children: [
        if (!status.setUp)
          Text(l10n.adminBackupsNotSetUp)
        else ...[
          Text(
            l10n.adminBackupsIntro(
              status.provider ?? 'S3',
              [
                status.bucket ?? '',
                if (status.endpointHost case final host?) '($host)',
              ].join(' '),
              status.retentionDays,
            ),
          ),
          const SizedBox(height: Space.sm),
          Text(
            run?.startedAt == null
                ? l10n.adminBackupsNeverRun
                : [
                    l10n.adminBackupsLastRun(
                      adminDateTime(l10n, run!.startedAt, zone: zone),
                    ),
                    l10n.adminBackupsRunTeams(run.teams),
                    if (run.failed > 0) l10n.adminBackupsRunFailed(run.failed),
                  ].join(' · '),
          ),
          if (run != null && run.startedAt != null && run.finishedAt == null)
            Text(l10n.adminBackupsRunUnfinished),
          if (run?.cutShort ?? false) Text(l10n.adminBackupsRunCutShort),
          const SizedBox(height: Space.md),
          OutlinedButton.icon(
            onPressed: onRunNow,
            icon: const Icon(AppIcons.backup),
            label: Text(l10n.adminBackupsRunNow),
          ),
        ],
      ],
    );
  }
}

/// A backed-up team: its name, its last backup, and Deleted once it's
/// gone from this environment.
class _BackedUpTeamTile extends StatelessWidget {
  const new({required this.team, required this.onTap});

  final BackedUpTeam team;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        team.kind == GroupKind.group
            ? AppIcons.group
            : AppIcons.sport(team.sport ?? Sport.other),
      ),
      title: Text(team.name),
      subtitle: Text(
        l10n.adminBackupLast(
          adminDateTime(l10n, team.lastBackupAt, zone: ViewerZone.of(context)),
        ),
      ),
      trailing: team.live == false
          ? StatusChip(
              label: l10n.adminBackupDeleted,
              color: Theme.of(context).colorScheme.error,
            )
          : const Icon(AppIcons.chevronRight),
      onTap: onTap,
    );
  }
}

/// ADMIN-11 at `/admin/backups/<env>/<groupId>`, or from a team's own page
/// at `/admin/teams/<groupId>/backups` for this environment ([env] null):
/// one team's backups, newest first, each with Restore; and Back up now
/// for a team that's here. [deleted] says the team is gone from this
/// environment, as the list knew it.
class AdminTeamBackupsScreen extends ConsumerWidget {
  const new({required this.groupId, this.env, this.deleted = false, super.key});

  final GroupId groupId;
  final String? env;
  final bool deleted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final status = ref.watch(backupStatusProvider);
    final here = status.value?.env;
    final env = this.env ?? here;
    final backups = env == null
        ? null
        : ref.watch(teamBackupsProvider(env, groupId));
    final name = backups?.value?.firstOrNull?.teamName;

    Future<void> backUpNow() async {
      final ok = await runAdminAction(
        context,
        () => ref.read(backupRepositoryProvider).backUpNow(groupId),
        done: l10n.adminBackupNowDone,
      );
      if (ok && env != null) ref.invalidate(teamBackupsProvider(env, groupId));
    }

    return AdminScaffold(
      section: AdminSection.backups,
      title: name ?? l10n.adminBackups,
      body: switch ((status, backups)) {
        (AsyncError(), _) || (_, AsyncError()) => LoadError(
          onRetry: () {
            ref.invalidate(backupStatusProvider);
            if (env != null) ref.invalidate(teamBackupsProvider(env, groupId));
          },
        ),
        (AsyncData(value: final s), _) when !s.setUp => AdminBody(
          children: [Text(l10n.adminBackupsNotSetUp)],
        ),
        (AsyncData(value: final s), AsyncData(value: final rows)) => AdminBody(
          maxWidth: 900,
          children: [
            if (env == s.env && !deleted) ...[
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilledButton.icon(
                  onPressed: () => unawaited(backUpNow()),
                  icon: const Icon(AppIcons.backup),
                  label: Text(l10n.adminBackupNow),
                ),
              ),
              const SizedBox(height: Space.lg),
            ],
            if (rows.isEmpty)
              EmptyState(
                icon: AppIcons.backup,
                message: l10n.adminBackupNoBackups,
              )
            else
              for (final b in rows)
                _BackupTile(
                  backup: b,
                  onRestore: () => unawaited(
                    _restore(
                      context,
                      ref,
                      env: env!,
                      here: s.env,
                      groupId: groupId,
                      backup: b,
                      deleted: deleted,
                    ),
                  ),
                ),
          ],
        ),
        _ => const SkeletonList(),
      },
    );
  }
}

/// One backup: when, why, what it holds, and Restore.
class _BackupTile extends StatelessWidget {
  const new({required this.backup, required this.onRestore});

  final TeamBackup backup;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card.outlined(
      margin: const EdgeInsets.only(bottom: Space.sm),
      child: Padding(
        padding: const EdgeInsets.all(Space.md),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    adminDateTime(
                      l10n,
                      backup.takenAt,
                      zone: ViewerZone.of(context),
                    ),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Text(
                    [
                      backupReasonLabel(l10n, backup.reason),
                      formatBytes(backup.bytes),
                    ].join(' · '),
                  ),
                  Text(backupCountsText(l10n, backup.counts)),
                ],
              ),
            ),
            const SizedBox(width: Space.sm),
            OutlinedButton.icon(
              onPressed: onRestore,
              icon: const Icon(AppIcons.restoreBackup),
              label: Text(l10n.adminBackupRestore),
            ),
          ],
        ),
      ),
    );
  }
}

String backupReasonLabel(AppLocalizations l10n, BackupReason r) => switch (r) {
  BackupReason.nightly => l10n.adminBackupReasonNightly,
  BackupReason.manual => l10n.adminBackupReasonManual,
  BackupReason.beforeRestore => l10n.adminBackupReasonBeforeRestore,
};

/// "12 people · 340 messages · 25 events · 8 plays · 30 photos and files".
String backupCountsText(AppLocalizations l10n, BackupCounts counts) => [
  l10n.adminBackupPeople(counts['people'] ?? 0),
  l10n.adminBackupMessages(counts['messages'] ?? 0),
  l10n.adminBackupEvents(counts['events'] ?? 0),
  l10n.adminBackupPlays(counts['plays'] ?? 0),
  l10n.adminBackupFiles(counts['files'] ?? 0),
].join(' · ');

/// Restores [backup] after the restore dialog's choices and typed name,
/// with a wait while the server works, then says how it went.
Future<void> _restore(
  BuildContext context,
  WidgetRef ref, {
  required String env,
  required String here,
  required GroupId groupId,
  required TeamBackup backup,
  required bool deleted,
}) async {
  final request = await showCardDialog<RestoreRequest>(
    context: context,
    builder: (_) => RestoreDialog(
      env: env,
      groupId: groupId,
      backup: backup,
      otherEnv: env != here,
      deleted: deleted,
    ),
  );
  if (request == null || !context.mounted) return;
  final l10n = AppLocalizations.of(context);
  final navigator = Navigator.of(context);
  // The wait: it can't be closed, so the page stays to hear the result.
  unawaited(
    showCardDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _RestoringDialog(),
    ),
  );
  RestoreOutcome? outcome;
  Object? failure;
  try {
    outcome = await ref.read(backupRepositoryProvider).restore(request);
  } on AppFailure catch (e) {
    failure = e;
  }
  navigator.pop();
  if (!context.mounted) return;
  if (failure != null) {
    showAppSnackBar(context, adminFailureText(l10n, failure));
    return;
  }
  // The list shows the safety backup, and a deleted team as here again.
  ref
    ..invalidate(teamBackupsProvider(env, groupId))
    ..invalidate(backedUpTeamsProvider(here))
    ..invalidate(backedUpTeamsProvider(env));
  final done = outcome!;
  final open = await showCardDialog<bool>(
    context: context,
    builder: (_) => _RestoredDialog(
      name: request.target == RestoreTarget.copy
          ? request.newName!.trim()
          : backup.teamName,
      outcome: done,
    ),
  );
  if ((open ?? false) && context.mounted) {
    context.go('/admin/teams/${done.groupId.value}');
  }
}

/// The restore's choices (ADMIN-11): put the team back as it was, or make
/// a new team from the backup with a name of its own; whether people who
/// left since come back; and the backup's team name typed to confirm.
/// Pops a [RestoreRequest], or null when canceled.
class RestoreDialog extends StatefulWidget {
  const new({
    required this.env,
    required this.groupId,
    required this.backup,
    this.otherEnv = false,
    this.deleted = false,
    super.key,
  });

  final String env;
  final GroupId groupId;
  final TeamBackup backup;

  /// The backup is another environment's.
  final bool otherEnv;

  /// The team is gone from this environment.
  final bool deleted;

  @override
  State<RestoreDialog> createState() => _RestoreDialogState();
}

class _RestoreDialogState extends State<RestoreDialog> {
  RestoreTarget _target = RestoreTarget.same;
  bool _bringBack = false;
  final _typed = TextEditingController();
  TextEditingController? _newName;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // "Thunder (restored)", the team's name cut short to keep it to 50.
    _newName ??= TextEditingController(
      text: _copyName(AppLocalizations.of(context), widget.backup.teamName),
    );
  }

  @override
  void dispose() {
    _typed.dispose();
    _newName?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final name = widget.backup.teamName;
    final newName = _newName!.text.trim();
    final ready =
        _typed.text.trim() == name.trim() &&
        (_target == RestoreTarget.same ||
            (newName.isNotEmpty && newName.length <= _nameMax));
    final sameHint = widget.otherEnv
        ? l10n.adminRestoreOtherEnvHint
        : widget.deleted
        ? l10n.adminRestoreDeletedHint
        : l10n.adminRestoreInPlaceHint;
    return AlertDialog(
      title: Text(l10n.adminRestoreTitle(name)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.adminRestoreFrom(
                adminDateTime(
                  l10n,
                  widget.backup.takenAt,
                  zone: ViewerZone.read(context),
                ),
              ),
            ),
            const SizedBox(height: Space.sm),
            RadioGroup<RestoreTarget>(
              groupValue: _target,
              onChanged: (t) => setState(() => _target = t ?? _target),
              child: Column(
                children: [
                  RadioListTile<RestoreTarget>(
                    contentPadding: EdgeInsets.zero,
                    value: RestoreTarget.same,
                    title: Text(l10n.adminRestoreInPlace),
                    subtitle: Text(sameHint),
                  ),
                  RadioListTile<RestoreTarget>(
                    contentPadding: EdgeInsets.zero,
                    value: RestoreTarget.copy,
                    title: Text(l10n.adminRestoreAsNew),
                    subtitle: Text(l10n.adminRestoreAsNewHint),
                  ),
                ],
              ),
            ),
            if (_target == RestoreTarget.copy)
              TextField(
                controller: _newName,
                maxLength: _nameMax,
                decoration: InputDecoration(
                  labelText: l10n.adminRestoreNewName,
                ),
                onChanged: (_) => setState(() {}),
              ),
            // Someone who left, or was removed, stays out unless this is
            // on. Only over a team that's here: a new team, or one that
            // was deleted, gets everyone.
            if (_target == RestoreTarget.same && !widget.deleted)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _bringBack,
                onChanged: (v) => setState(() => _bringBack = v ?? false),
                title: Text(l10n.adminRestoreBringBack),
                subtitle: Text(l10n.adminRestoreBringBackHint),
              ),
            const SizedBox(height: Space.sm),
            TextField(
              controller: _typed,
              decoration: InputDecoration(labelText: l10n.adminTypeName(name)),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          ),
          onPressed: ready
              ? () => Navigator.of(context).pop(
                  RestoreRequest(
                    env: widget.env,
                    groupId: widget.groupId,
                    backupId: widget.backup.id,
                    target: _target,
                    confirmName: _typed.text.trim(),
                    newName: _target == RestoreTarget.copy ? newName : null,
                    bringBackPeople:
                        _target == RestoreTarget.same &&
                        !widget.deleted &&
                        _bringBack,
                  ),
                )
              : null,
          child: Text(l10n.adminBackupRestore),
        ),
      ],
    );
  }
}

/// "Thunder (restored)", with the name cut short so the whole fits in a
/// team name's 50 characters.
String _copyName(AppLocalizations l10n, String name) {
  final room = _nameMax - l10n.adminRestoreNewNameDefault('').length;
  final trimmed = name.trim();
  return l10n.adminRestoreNewNameDefault(
    trimmed.substring(0, math.min(trimmed.length, math.max(room, 0))).trim(),
  );
}

/// The wait while the server restores.
class _RestoringDialog extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: Space.lg),
            Expanded(child: Text(l10n.adminRestoring)),
          ],
        ),
      ),
    );
  }
}

/// How a restore went: what came back, who's in and out, and what's
/// missing. Pops true for Open team.
class _RestoredDialog extends StatelessWidget {
  const new({required this.name, required this.outcome});

  final String name;
  final RestoreOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final o = outcome;
    final lines = [
      backupCountsText(l10n, o.counts),
      if (o.removed > 0) l10n.adminRestoreRemoved(o.removed),
      if (o.peopleKept > 0) l10n.adminRestoreKept(o.peopleKept),
      if (o.peopleLeftOut > 0) l10n.adminRestoreLeftOut(o.peopleLeftOut),
      if (o.peopleGone > 0) l10n.adminRestoreGone(o.peopleGone),
      if (o.peopleAdded > 0) l10n.adminRestoreAdded(o.peopleAdded),
      if (o.filesMissing > 0) l10n.adminRestoreMissing(o.filesMissing),
      if (o.safetyBackupId != null) l10n.adminRestoreSafety,
    ];
    return AlertDialog(
      title: Text(l10n.adminRestoreDoneTitle(name)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.xs),
              child: Text(line),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.done),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.adminRestoreOpenTeam),
        ),
      ],
    );
  }
}
