import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/schemes.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/links.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/core/services/time_zones.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/core/widgets/viewer_zone.dart';
import 'package:battleplan/features/admin/application/providers.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/admin/presentation/admin_widgets.dart';
import 'package:battleplan/features/admin/presentation/announcement_banner.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// ADMIN-7 at `/admin/settings`: whether anyone can create teams and how
/// many a day, the default storage quota and largest upload, the support
/// email, the color scheme new people see (#142) and the one the website
/// is in (#192), and the announcement banner (text, severity, end). Checked
/// here before saving, and again by the server.
class PlatformSettingsScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<PlatformSettingsScreen> createState() =>
      _PlatformSettingsScreenState();
}

class _PlatformSettingsScreenState
    extends ConsumerState<PlatformSettingsScreen> {
  final _perDay = TextEditingController();
  final _quota = TextEditingController();
  final _upload = TextEditingController();
  final _emails = TextEditingController();
  final _support = TextEditingController();
  final _bannerText = TextEditingController();
  bool _allowCreation = true;
  bool _emailAlerts = true;
  bool _bannerOn = false;
  BannerSeverity _severity = BannerSeverity.info;
  DateTime? _expiresAt;

  /// The scheme people who haven't picked one see (#142); null is the
  /// app's own.
  TeamScheme? _defaultScheme;

  /// The scheme the website is in for a visitor who hasn't picked one
  /// there (#192); null is the pages' own.
  TeamScheme? _websiteScheme;

  /// Filled from the saved settings once they arrive.
  bool _loaded = false;
  bool _saving = false;
  Set<ConfigProblem> _problems = const {};

  @override
  void dispose() {
    _perDay.dispose();
    _quota.dispose();
    _upload.dispose();
    _emails.dispose();
    _support.dispose();
    _bannerText.dispose();
    super.dispose();
  }

  void _load(AppConfig c) {
    _loaded = true;
    _allowCreation = c.allowUserGroupCreation;
    _emailAlerts = c.emailAdminAlerts;
    // As the Boot Camp Mix scheme it's drawn in; one the app doesn't
    // offer anymore shows as that.
    _defaultScheme = c.defaultScheme?.look;
    _websiteScheme = c.websiteScheme?.look;
    _perDay.text = '${c.maxGroupsCreatedPerUserPerDay}';
    _quota.text = '${c.defaultStorageQuotaMb}';
    _upload.text = '${c.maxUploadMb}';
    // The server's default for this project until one is set (#47).
    final prod = ref.read(linkServiceProvider).host == LinkService.prodHost;
    _emails.text = '${c.emailsPerDay ?? defaultEmailsPerDay(prod: prod)}';
    _support.text = c.supportEmail;
    final banner = c.announcementBanner;
    // An expired banner reads as none: it's no longer shown.
    _bannerOn = banner != null && banner.isLiveAt(DateTime.now());
    if (banner != null) {
      _bannerText.text = banner.text;
      _severity = banner.severity;
      _expiresAt = banner.expiresAt;
    }
  }

  AppConfig _read() => AppConfig(
    allowUserGroupCreation: _allowCreation,
    maxGroupsCreatedPerUserPerDay: int.tryParse(_perDay.text.trim()) ?? 0,
    defaultStorageQuotaMb: int.tryParse(_quota.text.trim()) ?? 0,
    maxUploadMb: int.tryParse(_upload.text.trim()) ?? 0,
    emailsPerDay: int.tryParse(_emails.text.trim()) ?? 0,
    supportEmail: _support.text.trim(),
    emailAdminAlerts: _emailAlerts,
    defaultScheme: _defaultScheme,
    websiteScheme: _websiteScheme,
    announcementBanner: _bannerOn
        ? Announcement(
            text: _bannerText.text.trim(),
            severity: _severity,
            // No end chosen fails the check below.
            expiresAt: _expiresAt ?? DateTime.fromMillisecondsSinceEpoch(0),
          )
        : null,
  );

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final config = _read();
    final problems = configProblems(config, DateTime.now());
    setState(() => _problems = problems);
    if (problems.isNotEmpty) return;
    setState(() => _saving = true);
    // The storage limit is every team's without its own (STORE-1), so a
    // save can move teams to it; say how many.
    var moved = 0;
    final saved = await runAdminAction(
      context,
      () async =>
          moved = await ref.read(adminRepositoryProvider).updateConfig(config),
    );
    if (saved && mounted) {
      showAppSnackBar(
        context,
        moved == 0
            ? l10n.adminSettingsSaved
            : l10n.adminSettingsSavedTeams(moved, config.defaultStorageQuotaMb),
      );
    }
    if (mounted) setState(() => _saving = false);
  }

  /// The day and time it ends, in the viewer's zone (SET-7).
  Future<void> _pickEnd() async {
    final zone = ViewerZone.read(context);
    final now = wallClockIn(zone, DateTime.now());
    final initial = wallClockIn(
      zone,
      _expiresAt ?? DateTime.now().add(const Duration(days: 7)),
    );
    final today = DateTime(now.year, now.month, now.day);
    final day = await showDatePicker(
      context: context,
      firstDate: today,
      lastDate: DateTime(now.year, now.month, now.day + 366),
      initialDate: initial.isBefore(now)
          ? today
          : DateTime(initial.year, initial.month, initial.day),
      currentDate: today,
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) return;
    setState(
      () => _expiresAt = zone == null
          ? DateTime(day.year, day.month, day.day, time.hour, time.minute)
          : ZonedTime.instantOf(
              zone,
              DateTime.utc(day.year, day.month, day.day),
              time.hour * 60 + time.minute,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final config = ref.watch(appConfigProvider);
    if (!_loaded && config.value != null) _load(config.value!);
    String? error(ConfigProblem p, String text) =>
        _problems.contains(p) ? text : null;

    Widget number(
      TextEditingController c,
      String label,
      String help,
      String? errorText,
    ) => Padding(
      padding: const EdgeInsets.only(bottom: Space.md),
      child: TextField(
        controller: c,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: label,
          helperText: help,
          helperMaxLines: 3,
          errorText: errorText,
          errorMaxLines: 3,
        ),
      ),
    );

    return AdminScaffold(
      section: AdminSection.settings,
      title: l10n.adminSettings,
      body: !_loaded
          ? config.hasError
                ? LoadError(onRetry: () => ref.invalidate(appConfigProvider))
                : const Center(child: CircularProgressIndicator())
          : AdminBody(
              maxWidth: 640,
              children: [
                AdminSectionCard(
                  title: l10n.adminTeams,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.adminAllowCreation),
                      subtitle: Text(l10n.adminAllowCreationHelp),
                      value: _allowCreation,
                      onChanged: (v) => setState(() => _allowCreation = v),
                    ),
                    number(
                      _perDay,
                      l10n.adminTeamsPerDay,
                      l10n.adminRangeHelp(1, Limits.groupsPerUserMax),
                      error(
                        ConfigProblem.groupsPerDay,
                        l10n.adminRangeError(1, Limits.groupsPerUserMax),
                      ),
                    ),
                  ],
                ),
                AdminSectionCard(
                  title: l10n.storageSection,
                  children: [
                    number(
                      _quota,
                      l10n.adminDefaultQuota,
                      l10n.adminRangeHelp(1, Limits.storageQuotaMaxMb),
                      error(
                        ConfigProblem.defaultQuota,
                        l10n.adminRangeError(1, Limits.storageQuotaMaxMb),
                      ),
                    ),
                    number(
                      _upload,
                      l10n.adminMaxUpload,
                      l10n.adminRangeHelp(1, Limits.maxUploadMb),
                      error(
                        ConfigProblem.maxUpload,
                        l10n.adminRangeError(1, Limits.maxUploadMb),
                      ),
                    ),
                  ],
                ),
                // The color scheme someone sees before they pick one
                // (#142): new accounts, mostly. A pick always wins, and so
                // does a team's own default.
                AdminSectionCard(
                  title: l10n.adminLook,
                  children: [
                    DropdownButtonFormField<TeamScheme?>(
                      key: const Key('defaultScheme'),
                      initialValue: _defaultScheme,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: l10n.adminDefaultScheme,
                        helperText: l10n.adminDefaultSchemeHelp,
                        helperMaxLines: 4,
                      ),
                      items: [
                        DropdownMenuItem(
                          child: Text(
                            l10n.adminDefaultSchemeApp(
                              defaultTeamScheme.label(l10n),
                            ),
                          ),
                        ),
                        for (final scheme in bootCampSchemes)
                          DropdownMenuItem(
                            value: scheme,
                            child: Text(scheme.label(l10n)),
                          ),
                      ],
                      onChanged: (v) => setState(() => _defaultScheme = v),
                    ),
                    const SizedBox(height: Space.md),
                    // The website's, for a visitor who hasn't tapped one of
                    // the twelve on its landing page (#192). The pages are
                    // static, so they ask the server and follow in a few
                    // minutes (website/scheme.js).
                    DropdownButtonFormField<TeamScheme?>(
                      key: const Key('websiteScheme'),
                      initialValue: _websiteScheme,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: l10n.adminWebsiteScheme,
                        helperText: l10n.adminWebsiteSchemeHelp,
                        helperMaxLines: 5,
                      ),
                      items: [
                        DropdownMenuItem(
                          child: Text(
                            l10n.adminWebsiteSchemeOwn(
                              websiteOwnScheme.label(l10n),
                            ),
                          ),
                        ),
                        for (final scheme in bootCampSchemes)
                          DropdownMenuItem(
                            value: scheme,
                            child: Text(scheme.label(l10n)),
                          ),
                      ],
                      onChanged: (v) => setState(() => _websiteScheme = v),
                    ),
                  ],
                ),
                // The one daily email budget (#47): every email counts
                // toward it, and invites and RSVP emails stop at 70%.
                AdminSectionCard(
                  title: l10n.adminEmailSection,
                  children: [
                    number(
                      _emails,
                      l10n.adminEmailsPerDay,
                      l10n.adminEmailsPerDayHelp,
                      error(
                        ConfigProblem.emailsPerDay,
                        l10n.adminRangeError(1, Limits.emailsPerDayMax),
                      ),
                    ),
                  ],
                ),
                // Emails to super admins about new accounts and teams
                // (ADMIN-9). Reports always email (SAFE-4).
                AdminSectionCard(
                  title: l10n.adminAlerts,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.adminEmailAlerts),
                      subtitle: Text(l10n.adminEmailAlertsHelp),
                      value: _emailAlerts,
                      onChanged: (v) => setState(() => _emailAlerts = v),
                    ),
                  ],
                ),
                AdminSectionCard(
                  title: l10n.contactSupport,
                  children: [
                    TextField(
                      controller: _support,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        labelText: l10n.adminSupportEmail,
                        errorText: error(
                          ConfigProblem.supportEmail,
                          l10n.emailInvalid,
                        ),
                      ),
                    ),
                  ],
                ),
                AdminSectionCard(
                  title: l10n.adminBanner,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.adminBannerOn),
                      subtitle: Text(l10n.adminBannerHelp),
                      value: _bannerOn,
                      onChanged: (v) => setState(() => _bannerOn = v),
                    ),
                    if (_bannerOn) ...[
                      TextField(
                        controller: _bannerText,
                        maxLength: announcementTextMax,
                        minLines: 1,
                        maxLines: 4,
                        decoration: InputDecoration(
                          labelText: l10n.adminBannerText,
                          errorText: error(
                            ConfigProblem.bannerText,
                            l10n.adminBannerTextError(announcementTextMax),
                          ),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: Space.sm),
                      Text(
                        l10n.adminBannerSeverity,
                        style: theme.textTheme.labelLarge,
                      ),
                      const SizedBox(height: Space.xs),
                      SegmentedButton<BannerSeverity>(
                        segments: [
                          for (final s in BannerSeverity.values)
                            ButtonSegment(
                              value: s,
                              label: Text(severityLabel(l10n, s)),
                            ),
                        ],
                        selected: {_severity},
                        onSelectionChanged: (s) =>
                            setState(() => _severity = s.first),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(AppIcons.time),
                        title: Text(l10n.adminBannerEnds),
                        subtitle: Text(
                          _expiresAt == null
                              ? l10n.adminBannerNoEnd
                              : adminDateTime(
                                  l10n,
                                  _expiresAt,
                                  zone: ViewerZone.of(context),
                                ),
                          style: _problems.contains(ConfigProblem.bannerExpiry)
                              ? TextStyle(color: theme.colorScheme.error)
                              : null,
                        ),
                        trailing: TextButton(
                          onPressed: () => unawaited(_pickEnd()),
                          child: Text(l10n.adminBannerPickEnd),
                        ),
                      ),
                      if (_problems.contains(ConfigProblem.bannerExpiry))
                        Text(
                          l10n.adminBannerEndError,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                    ],
                  ],
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: _saving ? null : () => unawaited(_save()),
                    child: Text(l10n.save),
                  ),
                ),
                const SizedBox(height: Space.lg),
                // The oldest app version that may open (ADMIN-13, #193).
                // It's kept in Remote Config, not in these settings, so it
                // has a page and a Save of its own, under this page's.
                AdminSectionCard(
                  title: l10n.adminMinVersions,
                  children: [
                    ListTile(
                      key: const Key('minVersions'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.adminMinVersionsLink),
                      subtitle: Text(l10n.adminMinVersionsLinkHelp),
                      trailing: const Icon(AppIcons.chevronRight),
                      onTap: () =>
                          unawaited(context.push('/admin/settings/versions')),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}
