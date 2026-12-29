import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_colors.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_buttons.dart';
import 'package:battleplan/core/design/team_theme.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/services/time_zones.dart';
import 'package:battleplan/core/theme_override.dart';
import 'package:battleplan/core/widgets/back_chevron.dart';
import 'package:battleplan/core/widgets/camp_app_bar.dart';
import 'package:battleplan/core/widgets/camp_lettering.dart';
import 'package:battleplan/core/widgets/card_dialog.dart';
import 'package:battleplan/core/widgets/confirm_dialog.dart';
import 'package:battleplan/core/widgets/info_tag.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/core/widgets/system_bar.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// The panel's sections, in the order the rail and drawer list them
/// (ARCH §5.4 `/admin/...`).
enum AdminSection {
  dashboard('/admin'),
  teams('/admin/teams'),
  users('/admin/users'),
  reports('/admin/reports'),
  emailProblems('/admin/email-problems'),
  audit('/admin/audit'),
  plans('/admin/plans'),
  themes('/admin/themes'),
  dues('/admin/dues-tags'),
  backups('/admin/backups'),
  killSwitches('/admin/kill-switches'),
  settings('/admin/settings');

  new(this.path);

  final String path;
}

/// The Super Admin Panel's frame (ADMIN, "designed for a desktop browser
/// but works on phones"): a left rail of sections on wide screens, a menu
/// on phones. Back is at the top left on every page, as everywhere in the
/// app (#68, owner's request 2026-11-18): to the page before, or out of the
/// panel when there's none. On phones the menu is at the top right, on
/// every page, its sections sliding in from that side, so any section is
/// two taps away.
class AdminScaffold extends StatelessWidget {
  const new({
    required this.section,
    required this.title,
    required this.body,
    this.actions = const [],
    this.floatingActionButton,
    super.key,
  });

  final AdminSection section;
  final String title;
  final Widget body;
  final List<Widget> actions;
  final Widget? floatingActionButton;

  static IconData _icon(AdminSection s) => switch (s) {
    AdminSection.dashboard => AppIcons.dashboard,
    AdminSection.teams => AppIcons.group,
    AdminSection.users => AppIcons.person,
    AdminSection.reports => AppIcons.report,
    AdminSection.emailProblems => AppIcons.email,
    AdminSection.audit => AppIcons.history,
    AdminSection.plans => AppIcons.plans,
    AdminSection.themes => AppIcons.colorScheme,
    AdminSection.dues => AppIcons.payments,
    AdminSection.backups => AppIcons.backup,
    AdminSection.killSwitches => AppIcons.killSwitches,
    AdminSection.settings => AppIcons.tune,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.wide;
    final canPop = context.canPop();
    void open(AdminSection s) {
      if (s != section || canPop) context.go(s.path);
    }

    final appBar = CampAppBar(
      // Back to the page before; with none, out of the panel, to the team
      // and tab last open, or Teams (#68).
      leading: BackChevron(
        onPressed: canPop ? null : () => context.go('/'),
        semanticLabel: canPop ? null : l10n.adminExit,
      ),
      // The panel's name on a mustard tag over the page's in outlined
      // bubbly letters, on the camouflage (#85, #104).
      toolbarHeight: 62,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          CampTag(l10n.adminPanel),
          OutlinedText(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.headlineMedium!.copyWith(
              // Nine tenths of the stencil's 30 (Team Shirt, #104).
              fontSize: 27,
              height: 34 / 27,
              letterSpacing: AppFonts.bubblySpacing(27),
            ),
          ),
        ],
      ),
      actions: [
        ...actions,
        // The sections, from the top right on a phone.
        if (!wide)
          Builder(
            builder: (context) => IconButton(
              tooltip: MaterialLocalizations.of(context).openAppDrawerTooltip,
              icon: const Icon(AppIcons.menu),
              onPressed: () => Scaffold.of(context).openEndDrawer(),
            ),
          ),
      ],
    );
    if (wide) {
      return Scaffold(
        appBar: appBar,
        floatingActionButton: floatingActionButton,
        body: Row(
          children: [
            NavigationRail(
              // Ten sections are taller than a short window (720 px): the
              // rail scrolls there instead of overflowing.
              scrollable: true,
              selectedIndex: section.index,
              labelType: NavigationRailLabelType.all,
              onDestinationSelected: (i) => open(AdminSection.values[i]),
              destinations: [
                for (final s in AdminSection.values)
                  NavigationRailDestination(
                    icon: Icon(_icon(s)),
                    selectedIcon: Icon(_icon(s), fill: 1),
                    label: Text(adminSectionLabel(l10n, s)),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: body),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: appBar,
      floatingActionButton: floatingActionButton,
      endDrawer: NavigationDrawer(
        selectedIndex: section.index,
        onDestinationSelected: (i) {
          Navigator.of(context).pop();
          open(AdminSection.values[i]);
        },
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.xl,
              Space.lg,
              Space.lg,
              Space.sm,
            ),
            child: Text(
              l10n.adminPanel,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          for (final s in AdminSection.values)
            NavigationDrawerDestination(
              icon: Icon(_icon(s)),
              selectedIcon: Icon(_icon(s), fill: 1),
              // The drawer's row doesn't shrink its label, so a long
              // one at a large text size ends in an ellipsis rather
              // than overflowing.
              label: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 220),
                child: Text(
                  adminSectionLabel(l10n, s),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
        ],
      ),
      body: body,
    );
  }
}

String adminSectionLabel(AppLocalizations l10n, AdminSection s) => switch (s) {
  AdminSection.dashboard => l10n.adminDashboard,
  AdminSection.teams => l10n.adminTeams,
  AdminSection.users => l10n.adminUsers,
  AdminSection.reports => l10n.reportsTitle,
  AdminSection.emailProblems => l10n.adminEmailProblems,
  AdminSection.audit => l10n.adminAuditLog,
  AdminSection.plans => l10n.adminPlans,
  AdminSection.themes => l10n.adminThemes,
  AdminSection.dues => l10n.adminDueTags,
  AdminSection.backups => l10n.adminBackups,
  AdminSection.killSwitches => l10n.adminKillSwitches,
  AdminSection.settings => l10n.adminSettings,
};

/// True at 840 px and up, where lists become tables (ADMIN).
bool isWide(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= Breakpoints.wide;

/// What to tell a super admin when an admin action fails.
String adminFailureText(AppLocalizations l10n, Object failure) =>
    switch (failure) {
      LastSuperAdmin() => l10n.adminLastSuperAdmin,
      PermissionDenied() => l10n.notAllowed,
      Offline() => l10n.signInOffline,
      NotFound() => l10n.adminNotFound,
      InvalidInput() => l10n.methodInvalid,
      EmailAlreadyInUse() => l10n.adminEmailInUse,
      OwnerMustTransfer() => l10n.adminOwnerMustTransfer,
      ActionRefused(:final reason) => switch (reason) {
        'already-member' => l10n.adminAlreadyMember,
        'cannot-delete-self' || 'cannot-disable-self' => l10n.adminNotYourself,
        'name-mismatch' => l10n.adminNameMismatch,
        'owner' => l10n.adminOwnerMustTransfer,
        'nothing-to-delete' => l10n.adminNothingToDelete,
        // The theme editor (#82).
        'no-room' => l10n.adminThemesFull(customSchemes.length),
        'theme-needs-name' => l10n.adminThemeNameError,
        'unreadable-theme' => l10n.adminThemeUnreadable,
        // Backups (ADMIN-11, #162).
        'backups-not-set-up' => l10n.adminBackupsNotSetUpError,
        'restore-running' => l10n.adminRestoreRunning,
        'team-being-deleted' => l10n.adminTeamBeingDeleted,
        'no-people' => l10n.adminRestoreNoPeople,
        'bad-name' => l10n.adminRestoreBadName,
        'restore-incomplete' => l10n.adminRestoreIncomplete,
        'bad-backup' => l10n.adminBackupUnreadable,
        // The minimum app versions (ADMIN-13, #193).
        'min-versions-not-set-up' => l10n.adminMinVersionsNotSetUpError,
        'min-versions-unavailable' => l10n.adminMinVersionsUnavailable,
        'min-versions-changed' => l10n.adminMinVersionsChanged,
        // Tags (#203).
        'too-many-tags' => l10n.adminTooManyTags(adminTagsPerItemMax),
        // Blocked emails (ADMIN-21, #215): an email to one, or an entry the
        // list can't take.
        'email-blocked' => l10n.adminEmailBlocked,
        'not-an-address' => l10n.adminBlockedNotAnAddress,
        'already-blocked' => l10n.adminBlockedAlready,
        'list-full' => l10n.adminBlockedFull(Limits.blockedEmailsMax),
        _ => l10n.errorAdminAction,
      },
      _ => l10n.errorAdminAction,
    };

/// Runs an admin action and says how it went: [done] on success, or what
/// went wrong. Returns true when it worked.
Future<bool> runAdminAction(
  BuildContext context,
  Future<void> Function() action, {
  String? done,
}) async {
  final l10n = AppLocalizations.of(context);
  try {
    await action();
    if (done != null && context.mounted) showAppSnackBar(context, done);
    return true;
  } on AppFailure catch (e) {
    if (context.mounted) showAppSnackBar(context, adminFailureText(l10n, e));
    return false;
  }
}

/// Asks before an admin action (ADMIN-8), then runs it as
/// [runAdminAction] does. Returns true when it was confirmed and worked.
Future<bool> confirmAndRun(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  required Future<void> Function() action,
  String? message,
  String? done,
  bool destructive = false,
}) async {
  final ok = await showConfirmDialog(
    context,
    title: title,
    message: message,
    confirmLabel: confirmLabel,
    cancelLabel: AppLocalizations.of(context).cancel,
    destructive: destructive,
  );
  if (!ok || !context.mounted) return false;
  return await runAdminAction(context, action, done: done);
}

/// "iOS", "Android", "Web": the platform an app runs on (#169).
String platformName(AppLocalizations l10n, DevicePlatform platform) =>
    switch (platform) {
      DevicePlatform.ios => l10n.adminPlatformIos,
      DevicePlatform.android => l10n.adminPlatformAndroid,
      DevicePlatform.web => l10n.adminPlatformWeb,
    };

/// "iOS 1.5.4 (661)", or "Web 1.5.4" for a build with no number: an app
/// someone opened (#169).
String appVersionLabel(
  AppLocalizations l10n, {
  required DevicePlatform platform,
  required String version,
  required String build,
}) => build.isEmpty
    ? l10n.adminAppVersionNoBuild(platformName(l10n, platform), version)
    : l10n.adminAppVersion(platformName(l10n, platform), version, build);

/// [app]'s label, or a dash when no app has said (#169).
String appSeenLabel(AppLocalizations l10n, AdminAppSeen? app) => app == null
    ? '—'
    : appVersionLabel(
        l10n,
        platform: app.platform,
        version: app.version,
        build: app.build,
      );

/// A way to sign in by its server name (ADMIN-4): "Google" for
/// google.com, and so on; one this build doesn't know, as it's named.
String signInMethodName(AppLocalizations l10n, String id) => switch (id) {
  'password' => l10n.adminMethodPassword,
  'google.com' => l10n.adminMethodGoogle,
  'apple.com' => l10n.adminMethodApple,
  'emailLink' => l10n.adminMethodEmailLink,
  _ => id,
};

/// "Oct 6, 2026", or a dash for no date; in the viewer's [zone] (SET-7).
String adminDate(AppLocalizations l10n, DateTime? d, {String? zone}) =>
    d == null
    ? '—'
    : DateFormat.yMMMd(l10n.localeName).format(wallClockIn(zone, d));

/// "Oct 6, 2026, 3:04 PM", or a dash; in the viewer's [zone] (SET-7).
String adminDateTime(AppLocalizations l10n, DateTime? d, {String? zone}) =>
    d == null
    ? '—'
    : DateFormat.yMMMd(l10n.localeName).add_jm().format(wallClockIn(zone, d));

/// A small colored label: a team's or a person's status.
class StatusChip extends StatelessWidget {
  const new({required this.label, required this.color, super.key});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Space.sm, vertical: 2),
      decoration: BoxDecoration(
        color: Color.alphaBlend(color.withValues(alpha: 0.14), scheme.surface),
        borderRadius: BorderRadius.circular(Corners.pill),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: scheme.onSurface),
      ),
    );
  }
}

/// Active, Archived, Read-only, or Suspended (ADMIN-2).
class TeamStatusChip extends StatelessWidget {
  const new({required this.status, super.key});

  final TeamStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return StatusChip(
      label: teamStatusLabel(l10n, status),
      color: switch (status) {
        TeamStatus.active => AppColors.of(context).going,
        // The panel's Archive (#203): gone for its people until restored.
        TeamStatus.hidden => AppColors.of(context).maybe,
        TeamStatus.archived => scheme.outline,
        TeamStatus.suspended => scheme.error,
      },
    );
  }
}

/// A status's name in the panel (ADMIN-2). The panel's own Archive (#203)
/// is "Archived"; the owner's archive (TEAM-9), which only makes a team
/// read-only, is "Read-only" here, though its people's apps call it
/// archived.
String teamStatusLabel(AppLocalizations l10n, TeamStatus s) => switch (s) {
  TeamStatus.active => l10n.adminStatusActive,
  TeamStatus.hidden => l10n.adminStatusArchived,
  TeamStatus.archived => l10n.adminStatusReadOnly,
  TeamStatus.suspended => l10n.adminStatusSuspended,
};

/// Added (not joined yet), Active, or Disabled (ADMIN-4).
/// "Play test" beside a likely Google Play test account (ADMIN-4, #52): a
/// flat, muted tag, never a warning, heard as "likely Google Play test
/// account". Nothing about the account is treated differently.
///
/// A team's (#204), in the teams list, says why on hover with [note]: its
/// owner's email looks like one.
class PlayTestTag extends StatelessWidget {
  const new({this.note, super.key});

  /// Said on hover (or a long press), when the tag stands for something
  /// other than the person beside it.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tag = Semantics(
      label: l10n.adminPlayTestSpoken,
      child: ExcludeSemantics(child: InfoTag(text: l10n.adminPlayTestTag)),
    );
    return switch (note) {
      // On hover only: a screen reader hears the tag's own words, and
      // the team's name, not the note first.
      final note? => Tooltip(
        message: note,
        excludeFromSemantics: true,
        child: tag,
      ),
      null => tag,
    };
  }
}

class UserStatusChip extends StatelessWidget {
  const new({required this.status, super.key});

  final UserStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return StatusChip(
      label: userStatusLabel(l10n, status),
      color: switch (status) {
        UserStatus.provisioned => AppColors.of(context).maybe,
        UserStatus.active => AppColors.of(context).going,
        UserStatus.disabled => scheme.error,
      },
    );
  }
}

String userStatusLabel(AppLocalizations l10n, UserStatus s) => switch (s) {
  UserStatus.provisioned => l10n.adminStatusAdded,
  UserStatus.active => l10n.adminStatusActive,
  UserStatus.disabled => l10n.adminStatusDisabled,
};

/// A titled block on a detail page, in the card's colors: Candy Pop's are
/// navy on its white cards (#86, #88).
class AdminSectionCard extends StatelessWidget {
  const new({
    required this.title,
    required this.children,
    this.trailing,
    super.key,
  });

  final String title;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Card.outlined(
    margin: const EdgeInsets.only(bottom: Space.lg),
    child: GumdropSurface(
      child: Padding(
        padding: const EdgeInsets.all(Space.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  // In the card's own theme, under the surface.
                  child: Builder(
                    builder: (context) => Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: Space.sm),
            ...children,
          ],
        ),
      ),
    ),
  );
}

/// A list's sort on phones (ADMIN-2, ADMIN-4, ADMIN-6): **Sort by** a
/// column, and a button showing the direction that flips it. Wide screens
/// sort by tapping the table's headings instead. Its own Wrap, so the
/// button drops to the next line on a narrow phone instead of overflowing.
class AdminSortMenu<T extends Object> extends StatelessWidget {
  const new({
    required this.value,
    required this.values,
    required this.label,
    required this.ascending,
    required this.onSort,
    super.key,
  });

  final T value;
  final List<T> values;
  final String Function(T) label;
  final bool ascending;

  /// Called with a new column, or with [value] again to flip it.
  final ValueChanged<T> onSort;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Wrap(
      spacing: Space.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(l10n.adminSortBy),
        DropdownButton<T>(
          value: value,
          onChanged: (s) {
            if (s != null && s != value) onSort(s);
          },
          items: [
            for (final s in values)
              DropdownMenuItem(value: s, child: Text(label(s))),
          ],
        ),
        TextButton.icon(
          onPressed: () => onSort(value),
          icon: Icon(ascending ? AppIcons.arrowUp : AppIcons.arrowDown),
          label: Text(
            ascending ? l10n.adminSortAscending : l10n.adminSortDescending,
          ),
        ),
      ],
    );
  }
}

/// "Load more" under a paged list, while there's more.
class LoadMoreButton extends StatelessWidget {
  const new({required this.loading, required this.onPressed, super.key});

  final bool loading;
  final Future<void> Function() onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(Space.lg),
      child: Center(
        child: loading
            ? const CircularProgressIndicator()
            : TextButton(
                style: GumdropButtons.of(context).link(),
                onPressed: () => unawaited(
                  onPressed().catchError((Object e) {
                    if (context.mounted) {
                      showAppSnackBar(context, adminFailureText(l10n, e));
                    }
                  }),
                ),
                child: Text(l10n.adminLoadMore),
              ),
      ),
    );
  }
}

/// A page's content, at a readable width and padded.
class AdminBody extends StatelessWidget {
  const new({required this.children, this.maxWidth = 1100, super.key});

  final List<Widget> children;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: ListView(
          padding: EdgeInsets.all(Space.gutter(width)).aboveSystemBar(context),
          children: children,
        ),
      ),
    );
  }
}

/// Asks for a note before an action (ADMIN-5, ADMIN-8): the dialog says
/// what will happen, and [confirmLabel] stays off until a [required] note
/// is written. Returns the note, '' when an optional one is left blank, or
/// null when canceled.
Future<String?> askNote(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  String? message,
  bool required = false,
  bool destructive = false,
}) => showCardDialog<String>(
  context: context,
  builder: (_) => _NoteDialog(
    title: title,
    message: message,
    confirmLabel: confirmLabel,
    required: required,
    destructive: destructive,
  ),
);

class _NoteDialog extends StatefulWidget {
  const new({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.required,
    required this.destructive,
  });

  final String title;
  final String? message;
  final String confirmLabel;
  final bool required;
  final bool destructive;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final ready = !widget.required || _note.text.trim().isNotEmpty;
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.message case final m?) ...[
            Text(m),
            const SizedBox(height: Space.md),
          ],
          TextField(
            controller: _note,
            autofocus: true,
            minLines: 2,
            maxLines: 5,
            maxLength: reportNoteMax,
            decoration: InputDecoration(
              labelText: widget.required
                  ? l10n.adminNoteRequired
                  : l10n.adminNoteOptional,
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          style: widget.destructive
              ? FilledButton.styleFrom(
                  backgroundColor: scheme.error,
                  foregroundColor: scheme.onError,
                )
              : null,
          onPressed: ready
              ? () => Navigator.of(context).pop(_note.text.trim())
              : null,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

/// Asks to type [expected] (a team's name) before something that can't be
/// undone (ADMIN-3, ADMIN-8). [confirmLabel] stays off until it matches.
Future<bool> confirmByTyping(
  BuildContext context, {
  required String title,
  required String message,
  required String expected,
  required String confirmLabel,
}) async =>
    await showCardDialog<bool>(
      context: context,
      builder: (_) => _TypeToConfirmDialog(
        title: title,
        message: message,
        expected: expected,
        confirmLabel: confirmLabel,
      ),
    ) ??
    false;

class _TypeToConfirmDialog extends StatefulWidget {
  const new({
    required this.title,
    required this.message,
    required this.expected,
    required this.confirmLabel,
  });

  final String title;
  final String message;
  final String expected;
  final String confirmLabel;

  @override
  State<_TypeToConfirmDialog> createState() => _TypeToConfirmDialogState();
}

class _TypeToConfirmDialogState extends State<_TypeToConfirmDialog> {
  final _typed = TextEditingController();

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final matches = _typed.text.trim() == widget.expected.trim();
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.message),
          const SizedBox(height: Space.md),
          TextField(
            controller: _typed,
            autofocus: true,
            decoration: InputDecoration(
              labelText: l10n.adminTypeName(widget.expected),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          ),
          onPressed: matches ? () => Navigator.of(context).pop(true) : null,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
