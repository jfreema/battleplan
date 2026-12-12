import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/version.dart';
import 'package:battleplan/core/widgets/confirm_dialog.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/features/admin/application/providers.dart';
import 'package:battleplan/features/admin/domain/min_versions.dart';
import 'package:battleplan/features/admin/presentation/admin_widgets.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// ADMIN-13 at `/admin/settings/versions` (#193): the oldest version of
/// the app that may still open, for iOS, Android and the web each, picked
/// from the versions people have opened lately. An app older than its
/// platform's minimum shows Update required and nothing else, so raising
/// one asks first and says how many people it sends to update.
class AdminMinVersionsScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<AdminMinVersionsScreen> createState() =>
      _AdminMinVersionsScreenState();
}

class _AdminMinVersionsScreenState
    extends ConsumerState<AdminMinVersionsScreen> {
  /// What's picked on the page, once the saved minimums arrive.
  Map<DevicePlatform, String>? _picked;

  /// The minimums as the last save here left them, which the page shows
  /// from then on in place of what it read when it opened.
  MinVersionSettings? _latest;

  /// Raised when the page reads the minimums afresh, so each drop-down
  /// starts again from what's saved.
  int _round = 0;
  bool _saving = false;

  /// "1.5.11", or "No minimum".
  String _name(AppLocalizations l10n, String version) =>
      version == noMinimumVersion ? l10n.adminMinVersionNone : version;

  /// What picking [version] for [platform] does, under its drop-down.
  String _effect(
    AppLocalizations l10n,
    MinVersionSettings saved,
    DevicePlatform platform,
    String version,
  ) {
    if (compareVersions(version, noMinimumVersion) <= 0) {
      return l10n.adminMinVersionAnyHelp;
    }
    final people = saved.olderPeople(platform, version);
    return people == 0
        ? l10n.adminMinVersionNobodyHelp(saved.days)
        : l10n.adminMinVersionPeopleHelp(people, saved.days);
  }

  Future<void> _save(MinVersionSettings saved) async {
    final l10n = AppLocalizations.of(context);
    final picked = _picked!;
    final raised = [
      for (final p in minVersionPlatforms)
        if (compareVersions(picked[p]!, saved.versionOf(p)) > 0) p,
    ];
    Future<void> save() async {
      final next = await ref
          .read(adminRepositoryProvider)
          .setMinVersions(picked);
      if (!mounted) return;
      setState(() {
        _latest = next;
        _picked = _versionsOf(next);
      });
    }

    // Lowering a minimum shuts nobody out, so only raising one asks.
    if (raised.isNotEmpty) {
      final ok = await showConfirmDialog(
        context,
        title: l10n.adminMinVersionRaiseTitle,
        message: [
          for (final p in raised)
            l10n.adminMinVersionRaiseLine(
              platformName(l10n, p),
              _name(l10n, saved.versionOf(p)),
              picked[p]!,
              saved.olderPeople(p, picked[p]!),
            ),
          l10n.adminMinVersionRaiseWarning,
        ].join('\n\n'),
        confirmLabel: l10n.adminMinVersionRaise,
        cancelLabel: l10n.cancel,
      );
      if (!ok || !mounted) return;
    }
    setState(() => _saving = true);
    final done = await runAdminAction(
      context,
      save,
      done: l10n.adminMinVersionsSaved,
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      // A refused save may mean they changed meanwhile: read them again
      // and start from what's saved.
      if (!done) {
        _latest = null;
        _picked = null;
        _round++;
      }
    });
    if (!done) ref.invalidate(adminMinVersionsProvider);
  }

  /// [platform]'s list: what the server offers, and always the version
  /// that's saved and the one that's picked, so the drop-down has its
  /// value whatever the server sent.
  List<MinVersionChoice> _choices(
    MinVersionSettings saved,
    DevicePlatform platform,
  ) {
    final choices = [...?saved.choices[platform]];
    for (final version in [saved.versionOf(platform), _picked![platform]!]) {
      if (!choices.any((c) => c.version == version)) {
        choices.add(MinVersionChoice(version: version));
      }
    }
    return choices;
  }

  static Map<DevicePlatform, String> _versionsOf(MinVersionSettings s) => {
    for (final p in minVersionPlatforms) p: s.versionOf(p),
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(adminMinVersionsProvider);
    // After a refused save the page waits for a fresh read.
    final saved =
        _latest ?? (settings.isLoading && _round > 0 ? null : settings.value);
    if (saved != null && saved.status == MinVersionsStatus.ok) {
      _picked ??= _versionsOf(saved);
    }

    Widget message(String text) => AdminBody(
      maxWidth: 640,
      children: [
        AdminSectionCard(title: l10n.adminMinVersions, children: [Text(text)]),
      ],
    );

    return AdminScaffold(
      section: AdminSection.settings,
      // Short enough for a phone's title bar at large text.
      title: l10n.adminMinVersionsTitle,
      body: saved == null
          ? settings.hasError
                ? LoadError(
                    onRetry: () => ref.invalidate(adminMinVersionsProvider),
                  )
                : const Center(child: CircularProgressIndicator())
          : switch (saved.status) {
              MinVersionsStatus.notSetUp => message(
                l10n.adminMinVersionsNotSetUp,
              ),
              MinVersionsStatus.unavailable => message(
                l10n.adminMinVersionsUnavailable,
              ),
              MinVersionsStatus.ok => AdminBody(
                maxWidth: 640,
                children: [
                  AdminSectionCard(
                    // A new card after a fresh read, so each drop-down
                    // starts again from what's saved.
                    key: ValueKey(_round),
                    title: l10n.adminMinVersions,
                    children: [
                      Text(
                        l10n.adminMinVersionsHelp(saved.days),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: Space.lg),
                      for (final platform in minVersionPlatforms)
                        Padding(
                          padding: const EdgeInsets.only(bottom: Space.md),
                          child: DropdownButtonFormField<String>(
                            key: Key('minVersion-${platform.value}'),
                            initialValue: _picked![platform],
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: platformName(l10n, platform),
                              helperText: _effect(
                                l10n,
                                saved,
                                platform,
                                _picked![platform]!,
                              ),
                              helperMaxLines: 4,
                            ),
                            items: [
                              for (final choice in _choices(saved, platform))
                                DropdownMenuItem(
                                  value: choice.version,
                                  child: Text(
                                    choice.people == 0
                                        ? _name(l10n, choice.version)
                                        : l10n.adminMinVersionChoice(
                                            choice.version,
                                            choice.people,
                                          ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: _saving
                                ? null
                                : (v) => setState(
                                    () => _picked = {
                                      ..._picked!,
                                      platform: v ?? noMinimumVersion,
                                    },
                                  ),
                          ),
                        ),
                    ],
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      onPressed:
                          _saving ||
                              minVersionPlatforms.every(
                                (p) => _picked![p] == saved.versionOf(p),
                              )
                          ? null
                          : () => unawaited(_save(saved)),
                      child: Text(l10n.save),
                    ),
                  ),
                ],
              ),
            },
    );
  }
}
