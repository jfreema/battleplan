/// The God admin panel's screens (SPEC §6.11). The router imports this
/// library deferred, so on the web regular users never download it
/// (ARCH §5.6); everything else in the app stays out of it.
library;

export 'admin_reports_screen.dart' show AdminReportsScreen;
export 'audit_screen.dart' show AdminAuditScreen;
export 'backups_screen.dart' show AdminBackupsScreen, AdminTeamBackupsScreen;
export 'blocked_emails_screen.dart' show AdminBlockedEmailsScreen;
export 'dashboard_screen.dart' show AdminDashboardScreen;
export 'due_tags_screen.dart' show AdminDueTagsScreen;
export 'email_problems_screen.dart' show AdminEmailProblemsScreen;
export 'kill_switches_screen.dart' show AdminKillSwitchesScreen;
export 'min_versions_screen.dart' show AdminMinVersionsScreen;
export 'plans_screen.dart' show AdminPlanScreen, AdminPlansScreen;
export 'platform_settings_screen.dart' show PlatformSettingsScreen;
export 'special_themes_screen.dart' show AdminSpecialThemeScreen;
export 'team_detail_screen.dart' show AdminTeamScreen;
export 'teams_screen.dart' show AdminTeamsScreen;
export 'theme_editor_screen.dart'
    show AdminThemeEditorScreen, AdminThemesScreen;
export 'user_detail_screen.dart' show AdminUserScreen;
export 'users_screen.dart' show AdminUsersScreen;
