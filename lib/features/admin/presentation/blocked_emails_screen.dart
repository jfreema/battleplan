import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/widgets/confirm_dialog.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/core/widgets/viewer_zone.dart';
import 'package:battleplan/features/admin/application/providers.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/admin/presentation/admin_widgets.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Blocked emails (ADMIN-21, #215), at `/admin/email-problems/blocked`; the
/// owner, 2026-12-22: "add a blacklist of outbound emails in the super
/// admin panel in the emails section", "so that i can add to the list
/// through the app instead of having to add more coding tasks. i should be
/// able to add actual emails or wildcards for domains (*@example.com and/or
/// *example.com)". A box to block one more, the list, newest first, each
/// with Unblock, and what's always blocked. Each change works as it's
/// made, with no Save. The server checks what's typed and does the
/// blocking.
class AdminBlockedEmailsScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<AdminBlockedEmailsScreen> createState() =>
      _AdminBlockedEmailsScreenState();
}

class _AdminBlockedEmailsScreenState
    extends ConsumerState<AdminBlockedEmailsScreen> {
  final _typed = TextEditingController();

  /// Why what's in the box can't go on the list, until it's changed.
  String? _error;

  /// Whether a change is on its way to the server.
  bool _saving = false;

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  /// Puts what's in the box on the list. Everyone at a big email provider
  /// is asked about first, then sent again as [sure].
  Future<void> _block({bool sure = false}) async {
    final typed = _typed.text.trim();
    if (typed.isEmpty || _saving) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    var ask = false;
    try {
      final kept = await ref
          .read(adminBlockedEmailsProvider.notifier)
          .block(typed, sure: sure);
      if (!mounted) return;
      _typed.clear();
      showAppSnackBar(context, l10n.adminBlockedDone(kept));
    } on ActionRefused catch (e) {
      if (!mounted) return;
      ask = e.reason == 'common-domain';
      // Under the box, where it can be put right.
      if (!ask) setState(() => _error = adminFailureText(l10n, e));
    } on AppFailure catch (e) {
      if (mounted) showAppSnackBar(context, adminFailureText(l10n, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!ask || !mounted) return;
    final yes = await showConfirmDialog(
      context,
      // The domain alone, however it was typed.
      title: l10n.adminBlockedCommonTitle(
        typed.replaceFirst(RegExp('^[*@]+'), '').toLowerCase(),
      ),
      message: l10n.adminBlockedCommonBody,
      confirmLabel: l10n.adminBlock,
      cancelLabel: l10n.cancel,
      destructive: true,
    );
    if (yes && mounted) await _block(sure: true);
  }

  /// Takes [entry] off the list. It doesn't ask: it's as easily put back.
  Future<void> _unblock(BlockedEmail entry) async {
    setState(() => _saving = true);
    await runAdminAction(
      context,
      () =>
          ref.read(adminBlockedEmailsProvider.notifier).unblock(entry.pattern),
      done: AppLocalizations.of(context).adminUnblockedDone(entry.pattern),
    );
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final blocked = ref.watch(adminBlockedEmailsProvider);
    final list = blocked.value;
    return AdminScaffold(
      section: AdminSection.emailProblems,
      title: l10n.adminBlockedEmails,
      body: list == null
          ? blocked.hasError
                ? LoadError(
                    onRetry: () => ref.invalidate(adminBlockedEmailsProvider),
                  )
                : const Center(child: CircularProgressIndicator())
          : AdminBody(
              maxWidth: 720,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.lg),
                  child: Text(l10n.adminBlockedIntro),
                ),
                AdminSectionCard(
                  title: l10n.adminBlockedAdd,
                  children: [
                    TextField(
                      key: const Key('blockEmail'),
                      controller: _typed,
                      decoration: InputDecoration(
                        labelText: l10n.adminBlockedField,
                        helperText: l10n.adminBlockedHelp,
                        helperMaxLines: 8,
                        errorText: _error,
                        errorMaxLines: 4,
                      ),
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.done,
                      autocorrect: false,
                      enableSuggestions: false,
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(
                          Limits.blockedEmailLengthMax,
                        ),
                      ],
                      // Block waits for something to block, and a mistake
                      // that's being fixed is no longer one.
                      onChanged: (_) => setState(() => _error = null),
                      onSubmitted: (_) => unawaited(_block()),
                    ),
                    const SizedBox(height: Space.md),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton.icon(
                        onPressed: _saving || _typed.text.trim().isEmpty
                            ? null
                            : () => unawaited(_block()),
                        icon: const Icon(AppIcons.block),
                        label: Text(l10n.adminBlock),
                      ),
                    ),
                  ],
                ),
                AdminSectionCard(
                  title: l10n.adminBlockedList,
                  children: [
                    if (list.entries.isEmpty) Text(l10n.adminBlockedNone),
                    for (final entry in list.entries)
                      _EntryTile(
                        key: ValueKey('blocked-${entry.pattern}'),
                        entry: entry,
                        onUnblock: _saving
                            ? null
                            : () => unawaited(_unblock(entry)),
                      ),
                  ],
                ),
                if (list.always.isNotEmpty)
                  AdminSectionCard(
                    title: l10n.adminBlockedAlways,
                    children: [
                      Text(
                        l10n.adminBlockedAlwaysHelp(
                          [
                            for (final entry in list.always)
                              if (entry.domain case final domain?)
                                if (domain.contains('.'))
                                  domain
                                else
                                  // "*test" is every name ending in .test.
                                  '.$domain',
                          ].join(', '),
                        ),
                      ),
                    ],
                  ),
                AdminSectionCard(
                  title: l10n.adminBlockedNotCovered,
                  children: [Text(l10n.adminBlockedNotCoveredHelp)],
                ),
              ],
            ),
    );
  }
}

/// One entry: what was blocked, who that takes in when it's a domain, when
/// and by whom, and Unblock.
class _EntryTile extends ConsumerWidget {
  const new({required this.entry, required this.onUnblock, super.key});

  final BlockedEmail entry;

  /// Null while a change is being saved.
  final VoidCallback? onUnblock;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final by = entry.by?.value;
    final me = ref.watch(authUserProvider.select((a) => a.value?.uid));
    // Their name, from their profile; the person reading is "you".
    final who = by == null
        ? null
        : by == me
        ? l10n.adminKillByYou
        : ref.watch(adminPersonNameProvider(by)).value ?? by;
    final when = entry.at == null
        ? null
        : adminDateTime(l10n, entry.at, zone: ViewerZone.of(context));
    final lines = [
      if (entry.domain case final domain?)
        if (entry.subdomains)
          l10n.adminBlockedDomainAndSub(domain)
        else
          l10n.adminBlockedDomain(domain),
      if (when != null)
        if (who == null)
          l10n.adminBlockedOn(when)
        else
          l10n.adminBlockedByOn(when, who),
    ];
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(entry.pattern),
      subtitle: lines.isEmpty ? null : Text(lines.join('\n')),
      trailing: TextButton(
        onPressed: onUnblock,
        child: Text(
          l10n.adminUnblock,
          semanticsLabel: l10n.adminUnblockLabel(entry.pattern),
        ),
      ),
    );
  }
}
