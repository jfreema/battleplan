import 'dart:async';

import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/team_theme.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/widgets/adaptive_sheet.dart';
import 'package:battleplan/core/widgets/empty_state.dart';
import 'package:battleplan/core/widgets/focus_ring_ink.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/core/widgets/skeleton.dart';
import 'package:battleplan/core/widgets/viewer_zone.dart';
import 'package:battleplan/features/admin/application/providers.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/admin/presentation/admin_widgets.dart';
import 'package:battleplan/features/groups/groups.dart';
import 'package:battleplan/features/notifications/domain/bell_target.dart';
import 'package:battleplan/features/notifications/notifications.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// ADMIN-14 at `/admin/email-problems` (#39): every email that failed in
/// the last 90 days, newest first, 30 at a time, as plain rows between
/// hairlines: what it was and who it was to, the address with the team
/// and who caused it, then the error in plain words with the provider's
/// or Firebase's code after it, and when. A row opens its details: the
/// whole error, Open person, Open team, Block this address, and Copy
/// details. A row at the top opens Blocked emails (ADMIN-21, #215).
///
/// A notification opens the page at one failure ([focusId]): its row is
/// scrolled to and tinted once. One that isn't on the first page is read
/// on its own and shown first.
class AdminEmailProblemsScreen extends ConsumerStatefulWidget {
  const new({this.focusId, super.key});

  /// The failure a notification opened, `?id=`.
  final String? focusId;

  @override
  ConsumerState<AdminEmailProblemsScreen> createState() =>
      _AdminEmailProblemsScreenState();
}

class _AdminEmailProblemsScreenState
    extends ConsumerState<AdminEmailProblemsScreen> {
  /// How long the opened row stays tinted before it fades.
  static const _tintFor = Duration(seconds: 3);

  final GlobalKey _focusKey = GlobalKey();

  /// Whether the opened row is tinted now, and whether it has been shown:
  /// it's scrolled to and tinted once, not again when the list changes.
  bool _tinted = false;
  bool _shown = false;
  Timer? _fade;

  @override
  void dispose() {
    _fade?.cancel();
    super.dispose();
  }

  /// Scrolls the opened row into view and tints it, the first time it's
  /// on the page.
  void _showFocus() {
    if (_shown) return;
    _shown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _focusKey.currentContext;
      if (!mounted || row == null) return;
      setState(() => _tinted = true);
      Scrollable.ensureVisible(
        row,
        alignment: 0.2,
        duration: Motion.of(context, Motion.normal),
        curve: Motion.curve,
      );
      _fade = Timer(_tintFor, () {
        if (mounted) setState(() => _tinted = false);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final problems = ref.watch(adminEmailProblemsProvider);
    final focusId = widget.focusId;
    // The opened one, read on its own only when the first page lacks it.
    final onPage =
        focusId == null ||
        (problems.value?.items.any((f) => f.id == focusId) ?? true);
    final opened = onPage
        ? null
        : ref.watch(adminEmailProblemProvider(focusId)).value;

    return AdminScaffold(
      section: AdminSection.emailProblems,
      title: l10n.adminEmailProblems,
      // They're all here, so the bell's lines about them are done (#222).
      body: ClearsBell(
        target: problems.hasValue ? const BellTarget.emailFailures() : null,
        child: AdminBody(
          maxWidth: 840,
          children: [
            const _BlockedEmailsLink(),
            switch (problems) {
              AsyncValue(:final AdminList<EmailFailure> value)
                  when value.items.isEmpty && opened == null =>
                EmptyState(
                  icon: AppIcons.email,
                  message: l10n.adminEmailProblemsEmpty,
                ),
              AsyncValue(:final AdminList<EmailFailure> value) => () {
                final rows = [
                  ?opened,
                  ...value.items.where((f) => f.id != opened?.id),
                ];
                if (focusId != null && rows.any((f) => f.id == focusId)) {
                  _showFocus();
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, f) in rows.indexed) ...[
                      if (i > 0) const Divider(height: 1),
                      _ProblemRow(
                        key: f.id == focusId ? _focusKey : ValueKey(f.id),
                        failure: f,
                        opened: f.id == focusId,
                        tinted: f.id == focusId && _tinted,
                      ),
                    ],
                    if (!value.reachedEnd)
                      LoadMoreButton(
                        loading: value.loadingMore,
                        onPressed: () => ref
                            .read(adminEmailProblemsProvider.notifier)
                            .loadMore(),
                      ),
                  ],
                );
              }(),
              AsyncError() => LoadError(
                onRetry: () => ref.invalidate(adminEmailProblemsProvider),
              ),
              _ => const SkeletonList(),
            },
          ],
        ),
      ),
    );
  }
}

/// "Setup email", "Invite": what an email was, in the words the server's
/// notification uses.
String emailKindLabel(AppLocalizations l10n, EmailFailureKind kind) =>
    switch (kind) {
      EmailFailureKind.setup => l10n.emailKindSetup,
      EmailFailureKind.accountSetup => l10n.emailKindAccountSetup,
      EmailFailureKind.passwordReset => l10n.emailKindPasswordReset,
      EmailFailureKind.securityNotice => l10n.emailKindSecurityNotice,
      EmailFailureKind.superAdminAlert => l10n.emailKindSuperAdminAlert,
      EmailFailureKind.invite => l10n.emailKindInvite,
      EmailFailureKind.addedToTeam => l10n.emailKindAddedToTeam,
      EmailFailureKind.rsvpReminder => l10n.emailKindRsvpReminder,
      EmailFailureKind.other => l10n.emailKindOther,
    };

/// "Setup email · Pat Lee": what it was and who it was to, by name, or by
/// address when its sender knew no name.
String _headline(AppLocalizations l10n, EmailFailure f) =>
    l10n.adminEmailProblemRow(emailKindLabel(l10n, f.kind), f.name ?? f.to);

/// "pat@example.com · Thunder · from Sam Rivera": the address (unless
/// it's the headline already), the team, and who caused it, as far as
/// they're known; '' when none is.
String _about(AppLocalizations l10n, EmailFailure f) => [
  if (f.name != null) f.to,
  ?f.teamName,
  if (f.byName case final by?) l10n.adminEmailProblemFrom(by),
].join(' · ');

/// The way to Blocked emails (ADMIN-21, #215), on a card over the
/// problems: the addresses BattlePlan never emails, and so never fails to.
class _BlockedEmailsLink extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card.outlined(
      margin: const EdgeInsets.only(bottom: Space.lg),
      child: GumdropSurface(
        child: ListTile(
          key: const Key('blockedEmails'),
          leading: const Icon(AppIcons.block),
          title: Text(l10n.adminBlockedEmails),
          subtitle: Text(l10n.adminBlockedEmailsLinkHelp),
          trailing: const Icon(AppIcons.chevronRight),
          onTap: () => unawaited(context.push('/admin/email-problems/blocked')),
        ),
      ),
    );
  }
}

/// One failed email: three lines and when, on the page between hairlines.
/// The whole row is one button that opens its details.
class _ProblemRow extends ConsumerWidget {
  const new({
    required this.failure,
    required this.opened,
    required this.tinted,
    super.key,
  });

  final EmailFailure failure;

  /// The one a notification opened: said so to a screen reader, which
  /// can't see the tint.
  final bool opened;

  /// Tinted, for the moment after it's opened.
  final bool tinted;

  /// Opens the details, then blocks the address if they asked to (#215),
  /// once they've said yes: the page says how it went.
  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final block = await showAdaptiveSheet<bool>(
      context,
      // Under the row on a wide screen, a sheet on a phone.
      anchor: context,
      builder: (_) => _ProblemDetails(failure: failure),
    );
    if (block != true || !context.mounted) return;
    final l10n = AppLocalizations.of(context);
    final done = await confirmAndRun(
      context,
      title: l10n.adminBlockTitle(failure.to),
      message: l10n.adminBlockBody,
      confirmLabel: l10n.adminBlock,
      action: () => ref.read(adminRepositoryProvider).blockEmail(failure.to),
      done: l10n.adminBlockedDone(failure.to),
    );
    if (done && context.mounted) ref.invalidate(adminBlockedEmailsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final c = GumdropColors.of(context);
    final f = failure;
    final headline = _headline(l10n, f);
    final about = _about(l10n, f);
    final at = f.createdAt;
    final when = at == null
        ? null
        : relativeTime(l10n, at, DateTime.now(), zone: ViewerZone.of(context));
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: c.textMutedOnPage,
    );
    final small = theme.textTheme.bodySmall?.copyWith(
      fontSize: 14,
      color: c.textMutedOnPage,
    );
    return Semantics(
      container: true,
      button: true,
      label: [
        if (opened) l10n.adminEmailProblemOpened,
        headline,
        if (about.isNotEmpty) about,
        f.plain,
        if (f.code.isNotEmpty) l10n.adminEmailProblemCode(f.code),
        ?when,
      ].join(', '),
      hint: l10n.adminEmailProblemHint,
      excludeSemantics: true,
      onTap: () => unawaited(_open(context, ref)),
      child: AnimatedContainer(
        duration: Motion.of(context, Motion.slow),
        curve: Motion.curve,
        // The scheme's well: a quiet tint every text here reads on.
        color: tinted ? c.well : c.well.withValues(alpha: 0),
        child: FocusRingInk(
          onTap: () => unawaited(_open(context, ref)),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.sm,
              vertical: Space.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        headline,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: AppFonts.bold,
                          color: c.textOnPage,
                        ),
                      ),
                    ),
                    if (when != null) ...[
                      const SizedBox(width: Space.md),
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(when, style: small),
                      ),
                    ],
                  ],
                ),
                if (about.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(about, style: muted),
                ],
                const SizedBox(height: Space.xs),
                Text.rich(
                  TextSpan(
                    text: f.plain,
                    children: [
                      if (f.code.isNotEmpty)
                        TextSpan(text: '  ${f.code}', style: small),
                    ],
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: c.textOnPage,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A failed email's details, in a sheet on a phone and a panel under its
/// row on a wide screen: who it was to, the team, who caused it, when,
/// the error in plain words over the provider's or Firebase's own code and
/// message, then Open person and Open team (the Super Admin Panel's pages
/// for them, when they're known), Block this address (#215), which closes
/// it with true for the row to ask and do, and Copy details.
class _ProblemDetails extends StatelessWidget {
  const new({required this.failure});

  final EmailFailure failure;

  /// Everything here as lines of text, for a support note or a search of
  /// the provider's log.
  String _text(BuildContext context, AppLocalizations l10n) {
    final f = failure;
    final at = adminDateTime(l10n, f.createdAt, zone: ViewerZone.of(context));
    return [
      _headline(l10n, f),
      '${l10n.adminEmailProblemTo}: ${f.to}',
      if (f.teamName case final team?) '${l10n.adminEmailProblemTeam}: $team',
      if (f.byName case final by?) '${l10n.adminEmailProblemSentBy}: $by',
      '${l10n.adminEmailProblemWhen}: $at',
      '${l10n.adminEmailProblemError}: ${f.plain}',
      if (f.code.isNotEmpty) l10n.adminEmailProblemCode(f.code),
      if (f.message.isNotEmpty) f.message,
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final c = GumdropColors.of(context);
    final f = failure;
    final muted = theme.textTheme.bodyMedium?.copyWith(color: c.textMuted);
    // Closes the details, then opens [path] over the page.
    void go(String path) {
      final router = GoRouter.of(context);
      Navigator.of(context).pop();
      unawaited(router.push<void>(path));
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          Space.xl,
          Space.md,
          Space.xl,
          Space.xl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            CardHeading(_headline(l10n, f)),
            const SizedBox(height: Space.md),
            _Fact(label: l10n.adminEmailProblemTo, value: f.to),
            if (f.teamName case final team?)
              _Fact(label: l10n.adminEmailProblemTeam, value: team),
            if (f.byName case final by?)
              _Fact(label: l10n.adminEmailProblemSentBy, value: by),
            _Fact(
              label: l10n.adminEmailProblemWhen,
              value: adminDateTime(
                l10n,
                f.createdAt,
                zone: ViewerZone.of(context),
              ),
            ),
            const SizedBox(height: Space.md),
            Text(l10n.adminEmailProblemError, style: muted),
            const SizedBox(height: 2),
            Text(f.plain, style: theme.textTheme.bodyLarge),
            const SizedBox(height: Space.sm),
            // The provider's or Firebase's own words, to search a log for.
            if (f.code.isNotEmpty)
              Text(l10n.adminEmailProblemCode(f.code), style: muted),
            // Plain text, not selectable: Copy details copies all of it,
            // and a screen reader reads these as words, not as fields.
            Text(
              f.message.isEmpty ? l10n.adminEmailProblemNoMessage : f.message,
              style: muted,
            ),
            const SizedBox(height: Space.lg),
            if (f.uid case final uid?) ...[
              OutlinedButton.icon(
                onPressed: () => go('/admin/users/${uid.value}'),
                icon: const Icon(AppIcons.person),
                label: Text(l10n.adminOpenUser),
              ),
              const SizedBox(height: Space.sm),
            ],
            if (f.groupId case final groupId?) ...[
              OutlinedButton.icon(
                onPressed: () => go('/admin/teams/${groupId.value}'),
                icon: const Icon(AppIcons.group),
                label: Text(l10n.adminOpenTeam),
              ),
              const SizedBox(height: Space.sm),
            ],
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).pop(true),
              icon: const Icon(AppIcons.block),
              label: Text(l10n.adminBlockThis),
            ),
            const SizedBox(height: Space.sm),
            OutlinedButton.icon(
              onPressed: () {
                // The page says it's copied once the details close: a
                // message under a sheet wouldn't be seen.
                final messenger = ScaffoldMessenger.of(context);
                final text = _text(context, l10n);
                Navigator.of(context).pop();
                unawaited(Clipboard.setData(ClipboardData(text: text)));
                messenger
                  ..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(content: Text(l10n.textCopied)));
              },
              icon: const Icon(AppIcons.copy),
              label: Text(l10n.adminEmailProblemCopy),
            ),
          ],
        ),
      ),
    );
  }
}

/// "To" over "pat@example.com": one fact of a failed email, its label
/// muted over its value.
class _Fact extends StatelessWidget {
  const new({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = GumdropColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(color: c.textMuted),
          ),
          Text(value, style: theme.textTheme.bodyLarge),
        ],
      ),
    );
  }
}
