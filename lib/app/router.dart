import 'dart:async';

import 'package:battleplan/app/app_services.dart';
import 'package:battleplan/app/home_shell.dart';
import 'package:battleplan/app/route_extra_codec.dart';
import 'package:battleplan/app/update_required_screen.dart';
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/schemes.dart';
import 'package:battleplan/core/design/team_theme.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/links.dart';
import 'package:battleplan/core/open_sheets.dart';
import 'package:battleplan/core/version.dart';
import 'package:battleplan/core/widgets/camp_app_bar.dart';
import 'package:battleplan/core/widgets/empty_state.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/core/widgets/panel_page.dart';
import 'package:battleplan/features/admin/presentation/admin_panel.dart'
    deferred as admin_panel;
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/auth/presentation/activate_screen.dart';
import 'package:battleplan/features/auth/presentation/disabled_screen.dart';
import 'package:battleplan/features/auth/presentation/email_sign_in_screen.dart';
import 'package:battleplan/features/auth/presentation/link_method_screens.dart';
import 'package:battleplan/features/auth/presentation/profile_screen.dart';
import 'package:battleplan/features/auth/presentation/reset_password_screen.dart';
import 'package:battleplan/features/auth/presentation/setup_screen.dart';
import 'package:battleplan/features/auth/presentation/sign_in_methods_screen.dart';
import 'package:battleplan/features/auth/presentation/sign_in_screen.dart';
import 'package:battleplan/features/auth/presentation/your_icon_screen.dart';
import 'package:battleplan/features/chat/presentation/chat_screen.dart';
import 'package:battleplan/features/chat/presentation/chat_search_screen.dart';
import 'package:battleplan/features/chat/presentation/direct_chat_screen.dart';
import 'package:battleplan/features/chat/presentation/messages_screen.dart';
import 'package:battleplan/features/chat/presentation/team_photos_screen.dart';
import 'package:battleplan/features/documents/presentation/document_screen.dart';
import 'package:battleplan/features/documents/presentation/documents_screen.dart';
import 'package:battleplan/features/dues/dues.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/presentation/add_members_screen.dart';
import 'package:battleplan/features/groups/presentation/admin_look_pages.dart';
import 'package:battleplan/features/groups/presentation/color_scheme_screen.dart';
import 'package:battleplan/features/groups/presentation/create_team_screen.dart';
import 'package:battleplan/features/groups/presentation/email_invites_screen.dart';
import 'package:battleplan/features/groups/presentation/enter_code_screen.dart';
import 'package:battleplan/features/groups/presentation/gumdrop_rows.dart'
    show BackLabel;
import 'package:battleplan/features/groups/presentation/invite_screen.dart';
import 'package:battleplan/features/groups/presentation/join_screen.dart';
import 'package:battleplan/features/groups/presentation/leave_team_screen.dart';
import 'package:battleplan/features/groups/presentation/media_screen.dart';
import 'package:battleplan/features/groups/presentation/new_season_screen.dart';
import 'package:battleplan/features/groups/presentation/person_screen.dart';
import 'package:battleplan/features/groups/presentation/roster_screen.dart';
import 'package:battleplan/features/groups/presentation/team_feature_gate.dart';
import 'package:battleplan/features/groups/presentation/team_info_screen.dart';
import 'package:battleplan/features/groups/presentation/team_scheme_theme.dart';
import 'package:battleplan/features/groups/presentation/team_settings_screen.dart';
import 'package:battleplan/features/groups/presentation/team_shell.dart';
import 'package:battleplan/features/groups/presentation/teams_screen.dart';
import 'package:battleplan/features/imports/presentation/import_screen.dart';
import 'package:battleplan/features/ledger/ledger.dart';
import 'package:battleplan/features/notifications/presentation/notification_settings_screen.dart';
import 'package:battleplan/features/notifications/presentation/notifications_screen.dart';
import 'package:battleplan/features/notifications/presentation/push_test_screen.dart';
import 'package:battleplan/features/notifications/presentation/team_notifications_screen.dart';
import 'package:battleplan/features/players/presentation/add_players_screen.dart';
import 'package:battleplan/features/players/presentation/player_card_screen.dart';
import 'package:battleplan/features/players/presentation/player_details_screen.dart';
import 'package:battleplan/features/players/presentation/player_rsvp_history_screen.dart';
import 'package:battleplan/features/players/presentation/who_are_you_screen.dart';
import 'package:battleplan/features/plays/presentation/play_routes.dart';
import 'package:battleplan/features/plays/presentation/play_screen.dart';
import 'package:battleplan/features/plays/presentation/plays_screen.dart';
import 'package:battleplan/features/plays/presentation/shared_play_screen.dart';
import 'package:battleplan/features/safety/presentation/blocked_people_screen.dart';
import 'package:battleplan/features/safety/presentation/reports_screen.dart';
import 'package:battleplan/features/schedule/domain/recurrence.dart';
import 'package:battleplan/features/schedule/presentation/calendar_link_screen.dart';
import 'package:battleplan/features/schedule/presentation/event_assignments.dart';
import 'package:battleplan/features/schedule/presentation/event_details_screen.dart';
import 'package:battleplan/features/schedule/presentation/event_form_screen.dart';
import 'package:battleplan/features/schedule/presentation/event_plan.dart';
import 'package:battleplan/features/schedule/presentation/schedule_screen.dart';
import 'package:battleplan/features/schedule/presentation/your_schedule.dart';
import 'package:battleplan/features/settings/application/providers.dart';
import 'package:battleplan/features/settings/presentation/settings_screen.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show Provider, ProviderListenableSelect;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'router.g.dart';

/// `/emaillogin`, keeping [uri]'s query (where to go back to, `mode`).
String _emailLogin(Uri uri) => Uri(
  path: '/emaillogin',
  queryParameters: uri.queryParameters.isEmpty ? null : uri.queryParameters,
).toString();

/// Paths that don't need a signed-in user.
const _publicPaths = {
  '/sign-in',
  // Email and password, and emailed sign-in links (AUTH-2): not linked
  // from the sign-in screen, for the people who need it.
  '/emaillogin',
  // The website's "Sign up, it's free!" (WEB-1).
  '/sign-up',
  '/reset-password',
  '/update-required',
  '/activate',
  // A refused sign-in for a disabled account (AUTH-11).
  '/disabled',
  // Firebase's email-link path; App Links deliver it to the app.
  '/__/auth/links',
};

/// How many of my teams are still loading, for the router's '/' redirect,
/// which waits for them all.
final _teamsLoading = Provider<int>(
  (ref) =>
      ref
          .watch(myMembershipsProvider)
          .value
          ?.where(
            (m) =>
                ref.watch(groupProvider(m.groupId).select((g) => g.isLoading)),
          )
          .length ??
      0,
);

/// go_router with its guards (ARCH §5.4). The same paths serve web URLs,
/// Universal/App Links, and notification taps.
@Riverpod(keepAlive: true)
GoRouter router(Ref ref) {
  // Re-run redirects when sign-in changes, or what they read: which teams
  // I'm on, and my account's status. Not on every read marker, message, or
  // upload, which change those documents all the time.
  final refresh = ValueNotifier<int>(0);
  String ids(Iterable<GroupId>? list) =>
      ((list?.map((id) => id.value).toList() ?? [])..sort()).join(',');
  ref
    ..listen(authUserProvider, (_, _) => refresh.value++)
    ..listen(
      myMembershipsProvider.select(
        (v) => (v.isLoading, v.hasValue, ids(v.value?.map((m) => m.groupId))),
      ),
      (_, _) => refresh.value++,
    )
    ..listen(
      myProfileProvider.select(
        (v) => (
          v.isLoading,
          v.hasValue,
          v.value?.status,
          v.value?.chooseSignIn,
          v.value?.needsSetup,
        ),
      ),
      (_, _) => refresh.value++,
    )
    ..listen(
      myTeamsProvider.select(
        (v) => (v.hasValue, ids(v.value?.map((t) => t.group.id))),
      ),
      (_, _) => refresh.value++,
    )
    // '/' waits for each of my teams to load; one that loads as unreadable
    // (suspended) never joins myTeams, so watch the loading itself.
    ..listen(_teamsLoading, (_, _) => refresh.value++)
    ..onDispose(refresh.dispose);

  final env = ref.read(appEnvProvider);

  // The top navigator: event pages cover the tabs. One per router, so a
  // new router (a new sign-in in tests) never shares it.
  final rootKey = GlobalKey<NavigatorState>();

  // Whether anyone has signed in since the app started, to tell signing
  // out from arriving signed out.
  var signedInBefore = false;

  final router = GoRouter(
    navigatorKey: rootKey,
    // Every sheet and dialog open, here and in a team's tabs, so a change
    // of team can close them wherever they are (TeamShell, SPEC §5.2).
    observers: [OpenSheets()],
    initialLocation: '/',
    refreshListenable: refresh,
    // Back labels and Invite's "ready!" survive each refresh (#33).
    extraCodec: const RouteExtraCodec(),
    redirect: (context, state) {
      // Universal Links and App Links for /app/... arrive with the prefix the
      // web app's base href removes in browsers (D40).
      final unprefixed = stripAppPrefix(state.uri);
      if (unprefixed != null) return unprefixed.toString();
      // The roster was a page of Team info's at /g/:groupId/roster; it's
      // the Team tab now (SPEC §5.3). Older notifications and links still
      // say roster.
      final team = rosterToTeam(state.uri);
      if (team != null) return team.toString();
      final path = state.uri.path;
      // Email sign-in's old address, from links already sent (AUTH-2).
      if (path == '/sign-in/email') return _emailLogin(state.uri);

      final remote = ref.read(remoteConfigProvider);
      final tooOld =
          compareVersions(
            ref.read(appVersionProvider),
            remote.minSupportedVersion,
          ) <
          0;
      if (tooOld) return path == '/update-required' ? null : '/update-required';
      // New enough, and on that screen all the same: a browser that loaded
      // the page again for the newer web app (the screen's Update, #186)
      // comes back at the address it was sent to, `/app/update-required`.
      // On into the app, or the screen would go on asking for an update
      // that's done.
      if (path == '/update-required') return '/';

      final auth = ref.read(authUserProvider);
      if (auth.isLoading && !auth.hasValue) return null;
      final user = auth.value;

      if (user == null) {
        // Invite links work signed out (ARCH §5.4).
        if (_publicPaths.contains(path) || path.startsWith('/join')) {
          return null;
        }
        // Signing out starts over at sign-in, not back where they were
        // (Settings, say): whoever signs in next may be someone else. A
        // link opened on arriving signed out goes on there after signing
        // in.
        if (signedInBefore) return '/sign-in';
        final from = state.uri.toString();
        return from == '/'
            ? '/sign-in'
            : '/sign-in?from=${Uri.encodeComponent(from)}';
      }

      signedInBefore = true;
      if (path.startsWith('/sign-in') ||
          path == '/sign-up' ||
          path == '/emaillogin') {
        return state.uri.queryParameters['from'] ?? '/';
      }
      if (path == '/activate' || path == '/__/auth/links') {
        // A fresh sign-in by emailed link (AUTH-7) finishes there while
        // signed in: the app sent it to this account's address.
        final pending = ref.read(localPrefsRepositoryProvider);
        final reauth =
            pending.pendingSignInEmail?.toLowerCase() ==
            user.email?.toLowerCase();
        return reauth ? null : '/';
      }
      // Disabled accounts see only the disabled screen (AUTH-11).
      final disabled =
          ref.read(myProfileProvider).value?.status == UserStatus.disabled;
      if (disabled) return path == '/disabled' ? null : '/disabled';
      if (path == '/disabled') return '/';

      // AUTH-7: the emailed link proved the email after Google (or Apple,
      // where it's on) found an existing account; offer to finish linking
      // the method they tried.
      final pendingLink = ref.read(localPrefsRepositoryProvider).pendingLink;
      final linkable = switch (pendingLink?.providerId) {
        'google.com' => true,
        'apple.com' => env.appleSignIn,
        _ => false,
      };
      final finishLink =
          linkable &&
          pendingLink?.email.toLowerCase() == user.email?.toLowerCase();
      if (finishLink) return path == '/finish-link' ? null : '/finish-link';
      if (path == '/finish-link') return '/';

      // AUTH-6: an added account chooses how to sign in from now on, right
      // after its setup link signed it in.
      final chooseSignIn =
          ref.read(myProfileProvider).value?.chooseSignIn ?? false;
      if (chooseSignIn) {
        return path == '/choose-sign-in' ? null : '/choose-sign-in';
      }
      if (path == '/choose-sign-in') return '/';

      // First-run setup (AUTH-5) comes before anything else, also for an
      // account the server hasn't made a profile for yet: Continue makes it
      // with the answers (ensureUserProfile), so a first request that sits
      // on a phone for minutes can't let anyone into the app, or make a
      // team, before the Terms and the 18+ confirmation. While the profile
      // is still loading (it can hold the last account's for a moment),
      // nothing is decided.
      final profileState = ref.read(myProfileProvider);
      final profile = profileState.value;
      final needsSetup =
          !profileState.isLoading &&
          profileState.hasValue &&
          (profile?.needsSetup ?? true);
      // A new account on its way somewhere (an invite link, INV-5 step 2)
      // goes there after setup.
      if (needsSetup && path != '/setup') {
        return path == '/'
            ? '/setup'
            : '/setup?from=${Uri.encodeComponent(state.uri.toString())}';
      }
      if (!needsSetup && path == '/setup') {
        return state.uri.queryParameters['from'] ?? '/';
      }

      if (path.startsWith('/admin') && !user.isSuperAdmin) return '/';

      if (path == '/' || path == '/welcome') {
        // Wait for this user's memberships; right after sign-in the provider
        // still holds the signed-out empty list while it reloads.
        final memberships = ref.read(myMembershipsProvider);
        if (!memberships.hasValue || memberships.isLoading) return null;
        final list = memberships.value!;
        // Teams welcomes someone with no team yet (SPEC §5.1) at
        // `/welcome`, which goes on to a team once there is one: one just
        // joined, or mine arriving a moment late.
        if (path == '/welcome') return list.isEmpty ? null : '/';
        if (list.isEmpty) return '/welcome';
        // Back where I was: Teams, or a team's tab.
        final last = ref.read(localPrefsRepositoryProvider).lastTeamRoute;
        if (last == '/teams') return last;
        final lastGroup = last?.split('/').elementAtOrNull(2);
        if (last != null && list.any((m) => m.groupId.value == lastGroup)) {
          // Only a team its members can read: a suspended one (ADMIN-3)
          // would hold them on its notice, so pick another below.
          final g = ref.read(groupProvider(GroupId(lastGroup!)));
          if (g.isLoading && !g.hasValue) return null;
          if (g.value != null) return last;
        }
        // Otherwise the team with the most recent activity.
        if (list.any((m) => ref.read(groupProvider(m.groupId)).isLoading)) {
          return null;
        }
        // When every team is suspended, the first one's notice offers
        // Settings, Sign out, and joining or creating a team.
        final teams = ref.read(myTeamsProvider).value ?? const [];
        final id = teams.isNotEmpty ? teams.first.group.id : list.first.groupId;
        return '/g/${id.value}/chat';
      }
      return null;
    },
    errorBuilder: (context, state) => Scaffold(
      appBar: const CampAppBar(),
      body: EmptyState(
        icon: AppIcons.error,
        message: AppLocalizations.of(context).notFoundTitle,
        actionLabel: AppLocalizations.of(context).goToMyTeams,
        onAction: () => context.go('/teams'),
      ),
    ),
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(body: SizedBox.shrink()),
      ),
      GoRoute(
        path: '/sign-in',
        // Email only against the emulators, for the seeded accounts.
        builder: (_, _) => SignInScreen(
          emailButton: env.useEmulators,
          appleEnabled: env.appleSignIn,
        ),
        routes: [
          GoRoute(
            path: 'email',
            redirect: (_, state) => _emailLogin(state.uri),
          ),
        ],
      ),
      GoRoute(
        path: '/emaillogin',
        builder: (_, state) => EmailSignInScreen(
          showEmulatorHint: env.useEmulators,
          createAccount: state.uri.queryParameters['mode'] == 'create',
        ),
      ),
      GoRoute(
        path: '/sign-up',
        builder: (_, _) => SignInScreen(
          signUp: true,
          emailButton: env.useEmulators,
          appleEnabled: env.appleSignIn,
        ),
      ),
      GoRoute(path: '/setup', builder: (_, _) => const SetupScreen()),
      GoRoute(path: '/disabled', builder: (_, _) => const DisabledScreen()),
      GoRoute(
        path: '/choose-sign-in',
        builder: (_, _) => ChooseSignInScreen(appleEnabled: env.appleSignIn),
      ),
      GoRoute(
        path: '/finish-link',
        builder: (_, _) => FinishLinkScreen(appleEnabled: env.appleSignIn),
      ),
      GoRoute(
        path: '/reset-password',
        builder: (_, state) => ResetPasswordScreen(
          initialEmail: state.uri.queryParameters['email'],
        ),
      ),
      GoRoute(
        path: '/update-required',
        builder: (_, _) => const UpdateRequiredScreen(),
      ),
      for (final path in ['/activate', '/__/auth/links'])
        GoRoute(
          path: path,
          builder: (_, state) => ActivateScreen(link: state.uri),
        ),
      GoRoute(path: '/join', builder: (_, _) => const EnterCodeScreen()),
      GoRoute(
        path: '/join/:code',
        builder: (_, state) => JoinScreen(
          code: state.pathParameters['code']!,
          autoJoin: state.uri.queryParameters['join'] == '1',
          // Pushed over the code box (#20): "Not this team?" goes back.
          fromCodeBox: state.extra is FromCodeBox,
        ),
      ),
      // The top of the app (SPEC §5.1): Teams, which a team's back arrow
      // comes to, and Profile, switching in place as tabs do. Teams is also
      // the welcome for someone with no team yet.
      GoRoute(
        path: '/welcome',
        pageBuilder: (_, state) => NoTransitionPage(
          key: state.pageKey,
          child: HomeShell(
            tab: 0,
            child: TeamsScreen(appBuild: ref.read(appBuildProvider)),
          ),
        ),
      ),
      GoRoute(
        path: '/teams',
        pageBuilder: (_, state) => NoTransitionPage(
          key: state.pageKey,
          child: HomeShell(
            tab: 0,
            child: TeamsScreen(appBuild: ref.read(appBuildProvider)),
          ),
        ),
        routes: [
          // My default color scheme (SET-2).
          GoRoute(
            path: 'scheme',
            pageBuilder: (_, state) => PanelPage(
              key: state.pageKey,
              child: const ColorSchemeScreen.defaultScheme(),
            ),
          ),
          // A play another coach shared (BOARD-6, #141), from their link
          // or its code; with ?team, to add to that team.
          GoRoute(
            path: 'play/:code',
            builder: (_, state) => SharedPlayScreen(
              code: state.pathParameters['code']!,
              team: switch (state.uri.queryParameters['team']) {
                final String id when id.isNotEmpty => GroupId(id),
                _ => null,
              },
            ),
          ),
          // Your schedule (SCHED-2), from See all on Teams: every active
          // team's events, in my default scheme.
          GoRoute(
            path: 'schedule',
            pageBuilder: (_, state) => PanelPage(
              key: state.pageKey,
              child: const YourScheduleScreen(),
            ),
          ),
          // Every team's calendar link (SCHED-11), from Your schedule's
          // Sync to my calendar (#22).
          GoRoute(
            path: 'calendar',
            pageBuilder: (_, state) => PanelPage(
              key: state.pageKey,
              child: const CalendarLinkScreen(),
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/profile',
        pageBuilder: (_, state) => NoTransitionPage(
          key: state.pageKey,
          child: const HomeShell(tab: 2, child: ProfileScreen()),
        ),
        routes: [
          // My photo, and later my icon's color (SET-1).
          GoRoute(
            path: 'icon',
            pageBuilder: (_, state) =>
                PanelPage(key: state.pageKey, child: const YourIconScreen()),
          ),
        ],
      ),
      // The old themes screen's address, from bookmarks and old builds'
      // links: the default color scheme replaced it (SET-2).
      GoRoute(path: '/themes', redirect: (_, _) => '/teams/scheme'),
      GoRoute(
        path: '/notifications',
        builder: (_, _) => const NotificationsScreen(),
      ),
      // Messages: direct conversations (CHAT-19), one of them, and
      // one opened at a message from a notification (NOTIF-6) or a search
      // (CHAT-20, `?at=` its time). Siblings rather than children, so
      // opening a conversation from a profile goes back to the profile, and
      // a jump doesn't stack a second copy of it. Search covers the
      // conversation.
      //
      // The list is a tab of the top, between Teams and Profile (#155),
      // except from a team's header, whose envelope passes its name as the
      // back label: there it opens over the team, with Back to it, as it
      // always has.
      GoRoute(
        path: '/messages',
        pageBuilder: (_, state) => state.extra is BackLabel
            ? MaterialPage(key: state.pageKey, child: const MessagesScreen())
            : NoTransitionPage(
                key: state.pageKey,
                child: const HomeShell(
                  tab: 1,
                  child: MessagesScreen(inTab: true),
                ),
              ),
      ),
      GoRoute(
        path: '/messages/:groupId',
        builder: (_, state) => DirectChatScreen(
          key: ValueKey('dm-${state.pathParameters['groupId']}'),
          groupId: GroupId(state.pathParameters['groupId']!),
        ),
        routes: [
          GoRoute(
            path: 'search',
            pageBuilder: (_, state) => PanelPage(
              key: state.pageKey,
              child: ChatSearchScreen(
                groupId: GroupId(state.pathParameters['groupId']!),
              ),
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/messages/:groupId/m/:messageId',
        builder: (_, state) => DirectChatScreen(
          key: ValueKey('dm-${state.pathParameters['groupId']}'),
          groupId: GroupId(state.pathParameters['groupId']!),
          initialMessageId: state.pathParameters['messageId'],
          initialMessageAt: _messageAt(state),
        ),
      ),
      // A person's page (TEAM-15); `?team=` is the team it was opened from.
      GoRoute(
        path: '/people/:uid',
        pageBuilder: (_, state) => PanelPage(
          key: state.pageKey,
          child: PersonScreen(
            uid: UserId(state.pathParameters['uid']!),
            fromTeam: switch (state.uri.queryParameters['team']) {
              final id? when id.isNotEmpty => GroupId(id),
              _ => null,
            },
          ),
        ),
      ),
      GoRoute(
        path: '/settings',
        // Settings, event details, and member cards open as dialogs on
        // wide screens (SPEC §5.5).
        pageBuilder: (_, state) => PanelPage(
          key: state.pageKey,
          child: SettingsScreen(
            appBuild: ref.read(appBuildProvider),
            showDevTools: !env.isProd,
          ),
        ),
        routes: [
          // The photo and name moved to Profile (SET-1).
          GoRoute(path: 'profile', redirect: (_, _) => '/profile'),
          GoRoute(
            path: 'sign-in-methods',
            pageBuilder: (_, state) => PanelPage(
              key: state.pageKey,
              child: SignInMethodsScreen(appleEnabled: env.appleSignIn),
            ),
          ),
          GoRoute(
            path: 'blocked',
            pageBuilder: (_, state) => PanelPage(
              key: state.pageKey,
              child: const BlockedPeopleScreen(),
            ),
          ),
          GoRoute(
            path: 'notifications',
            pageBuilder: (_, state) => PanelPage(
              key: state.pageKey,
              child: const NotificationSettingsScreen(),
            ),
          ),
          if (!env.isProd)
            GoRoute(
              path: 'push-test',
              builder: (_, _) => const PushTestScreen(),
            ),
        ],
      ),
      // The God admin panel (ADMIN), for super admins (the redirect above).
      GoRoute(
        path: '/admin',
        builder: (_, _) =>
            _AdminPanel(() => admin_panel.AdminDashboardScreen()),
        routes: [
          GoRoute(
            path: 'teams',
            builder: (_, _) =>
                _AdminPanel(() => admin_panel.AdminTeamsScreen()),
            routes: [
              GoRoute(
                path: ':groupId',
                builder: (_, state) => _AdminPanel(
                  () => admin_panel.AdminTeamScreen(
                    groupId: GroupId(state.pathParameters['groupId']!),
                  ),
                ),
                routes: [
                  // The team's backups, from its page (ADMIN-11, #162).
                  GoRoute(
                    path: 'backups',
                    builder: (_, state) => _AdminPanel(
                      () => admin_panel.AdminTeamBackupsScreen(
                        groupId: GroupId(state.pathParameters['groupId']!),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: 'users',
            builder: (_, _) =>
                _AdminPanel(() => admin_panel.AdminUsersScreen()),
            routes: [
              GoRoute(
                path: ':uid',
                builder: (_, state) => _AdminPanel(
                  () => admin_panel.AdminUserScreen(
                    uid: UserId(state.pathParameters['uid']!),
                  ),
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'reports',
            builder: (_, _) =>
                _AdminPanel(() => admin_panel.AdminReportsScreen()),
          ),
          // Email problems (ADMIN-14, #39): every email that failed. A
          // notification opens it at one failure, `?id=`.
          GoRoute(
            path: 'email-problems',
            builder: (_, state) => _AdminPanel(
              () => admin_panel.AdminEmailProblemsScreen(
                focusId: state.uri.queryParameters['id'],
              ),
            ),
            routes: [
              // The addresses BattlePlan never emails (ADMIN-21, #215).
              GoRoute(
                path: 'blocked',
                builder: (_, _) =>
                    _AdminPanel(() => admin_panel.AdminBlockedEmailsScreen()),
              ),
            ],
          ),
          GoRoute(
            path: 'audit',
            builder: (_, state) => _AdminPanel(
              () => admin_panel.AdminAuditScreen(
                actorId: state.uri.queryParameters['actor'],
                groupId: state.uri.queryParameters['group'],
              ),
            ),
          ),
          // Team backups (ADMIN-11, #162): every backed-up team, then one
          // team's backups in an environment, to back up or restore.
          GoRoute(
            path: 'backups',
            builder: (_, _) =>
                _AdminPanel(() => admin_panel.AdminBackupsScreen()),
            routes: [
              GoRoute(
                path: ':env/:groupId',
                builder: (_, state) => _AdminPanel(
                  () => admin_panel.AdminTeamBackupsScreen(
                    env: state.pathParameters['env'],
                    groupId: GroupId(state.pathParameters['groupId']!),
                    deleted: state.uri.queryParameters['deleted'] == '1',
                  ),
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'settings',
            builder: (_, _) =>
                _AdminPanel(() => admin_panel.PlatformSettingsScreen()),
            routes: [
              // The oldest version of each app that may still open
              // (ADMIN-13, #193), from Platform settings.
              GoRoute(
                path: 'versions',
                builder: (_, _) =>
                    _AdminPanel(() => admin_panel.AdminMinVersionsScreen()),
              ),
            ],
          ),
          // Plans (#205): Free, Pro and Premium, then one plan's features
          // and limits. Any other plan's address goes to the list.
          GoRoute(
            path: 'plans',
            builder: (_, _) =>
                _AdminPanel(() => admin_panel.AdminPlansScreen()),
            routes: [
              GoRoute(
                path: ':plan',
                redirect: (_, state) =>
                    TeamPlan.tryParse(state.pathParameters['plan']) == null
                    ? '/admin/plans'
                    : null,
                builder: (_, state) => _AdminPanel(
                  () => admin_panel.AdminPlanScreen(
                    plan: TeamPlan.tryParse(state.pathParameters['plan'])!,
                  ),
                ),
              ),
            ],
          ),
          // Kill switches (#206): each turns something off for everyone
          // at once.
          GoRoute(
            path: 'kill-switches',
            builder: (_, _) =>
                _AdminPanel(() => admin_panel.AdminKillSwitchesScreen()),
          ),
          // The dues tags' words, colors and days, for everyone (#176).
          GoRoute(
            path: 'dues-tags',
            builder: (_, _) =>
                _AdminPanel(() => admin_panel.AdminDueTagsScreen()),
          ),
          // The theme editor (#82; Boot Camp Mix's since #88): the
          // schemes, then one's colors. Any other scheme's address, from
          // the first editor's bookmarks, goes to the list.
          GoRoute(
            path: 'themes',
            builder: (_, _) =>
                _AdminPanel(() => admin_panel.AdminThemesScreen()),
            routes: [
              // A special edition scheme's page (#200): the teams it's on
              // for, and turning it on and off. Any other address goes to
              // the list.
              GoRoute(
                path: 'special/:scheme',
                redirect: (_, state) =>
                    specialEditionSchemes.contains(
                      TeamScheme.tryParse(state.pathParameters['scheme']),
                    )
                    ? null
                    : '/admin/themes',
                builder: (_, state) => _AdminPanel(
                  () => admin_panel.AdminSpecialThemeScreen(
                    scheme: TeamScheme.tryParse(
                      state.pathParameters['scheme'],
                    )!,
                  ),
                ),
              ),
              GoRoute(
                path: ':scheme',
                redirect: (_, state) =>
                    bootCampSchemes.contains(
                      TeamScheme.tryParse(state.pathParameters['scheme']),
                    )
                    ? null
                    : '/admin/themes',
                builder: (_, state) => _AdminPanel(
                  () => admin_panel.AdminThemeEditorScreen(
                    scheme: TeamScheme.tryParse(
                      state.pathParameters['scheme'],
                    )!,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      // Create a Team, or with `?kind=group`, Create a Group (TEAM-14).
      GoRoute(
        path: '/g/new',
        builder: (_, state) => CreateTeamScreen(
          kind: state.uri.queryParameters['kind'] == 'group'
              ? GroupKind.group
              : GroupKind.team,
        ),
      ),
      GoRoute(
        path: '/g/:groupId',
        redirect: (_, state) {
          final id = state.pathParameters['groupId']!;
          final s = state.uri.pathSegments;
          if (s.length == 2) return '/g/$id/chat';
          // A basic group has no Plays, players, or "who are you here
          // for" (TEAM-14): its chat instead.
          final group = ref.read(groupProvider(GroupId(id))).value;
          final playersOnly = switch (s.sublist(2)) {
            ['plays', ...] ||
            ['who', ...] ||
            ['players', 'add', ...] ||
            ['team', 'players', ...] => true,
            _ => false,
          };
          return (group?.isGroup ?? false) && playersOnly
              ? '/g/$id/chat'
              : null;
        },
        routes: _inTeamScheme([
          // The Documents tab was `docs` before M7; a device may still
          // remember that as its last tab.
          GoRoute(
            path: 'docs',
            redirect: (_, state) =>
                '/g/${state.pathParameters['groupId']}/documents',
          ),
          // The roster was a page of Team info's here until 2026-11-10; it's
          // the Team tab now (SPEC §5.3). The top-level redirect sends these
          // to `team` (rosterToTeam). They stay routes, as `docs` does, so a
          // roster location that another redirect makes (an /app/ link, or
          // sign-in's `from`) still matches and goes on to the Team tab
          // rather than to "Page not found".
          GoRoute(
            path: 'roster',
            redirect: (_, state) => rosterToTeam(state.uri)?.toString(),
            routes: [
              GoRoute(
                path: 'players/:playerId',
                redirect: (_, state) => rosterToTeam(state.uri)?.toString(),
                routes: [
                  for (final page in ['history', 'details'])
                    GoRoute(
                      path: page,
                      redirect: (_, state) =>
                          rosterToTeam(state.uri)?.toString(),
                    ),
                ],
              ),
            ],
          ),
          // Side panels on wide screens, like the other settings pages
          // (SPEC §5.5; full screen until #14, 2026-11-16).
          GoRoute(
            path: 'invite',
            pageBuilder: (_, state) => PanelPage(
              key: state.pageKey,
              child: InviteScreen(
                groupId: GroupId(state.pathParameters['groupId']!),
              ),
            ),
            routes: [
              GoRoute(
                path: 'email',
                pageBuilder: (_, state) => PanelPage(
                  key: state.pageKey,
                  child: EmailInvitesScreen(
                    groupId: GroupId(state.pathParameters['groupId']!),
                  ),
                ),
              ),
            ],
          ),
          // Team settings, from the gear in the team's header (SPEC §5.1).
          // Its path is still `info`, from when it was Team info.
          GoRoute(
            path: 'info',
            pageBuilder: (_, state) => PanelPage(
              key: state.pageKey,
              child: TeamInfoScreen(
                groupId: GroupId(state.pathParameters['groupId']!),
              ),
            ),
          ),
          // Admin settings (TEAM-5), once Team admin and before that Team
          // settings; its path is still `settings`.
          GoRoute(
            path: 'settings',
            // Typing in the name or description and leaving asks first
            // (#32): a go from the rail or the team header lands here.
            onExit: (_, _) => TeamSettingsScreen.mayLeave(),
            pageBuilder: (_, state) => PanelPage(
              key: state.pageKey,
              child: TeamSettingsScreen(
                groupId: GroupId(state.pathParameters['groupId']!),
                appBuild: ref.read(appBuildProvider),
              ),
            ),
            // Look's pages (#32), side panels on wide screens, and its
            // Special edition theme (#208).
            routes: [
              GoRoute(
                path: 'chat-look',
                pageBuilder: (_, state) => PanelPage(
                  key: state.pageKey,
                  child: ChatLookScreen(
                    groupId: GroupId(state.pathParameters['groupId']!),
                  ),
                ),
              ),
              GoRoute(
                path: 'color-scheme',
                pageBuilder: (_, state) => PanelPage(
                  key: state.pageKey,
                  child: TeamSchemeScreen(
                    groupId: GroupId(state.pathParameters['groupId']!),
                  ),
                ),
              ),
              GoRoute(
                path: 'special-theme',
                pageBuilder: (_, state) => PanelPage(
                  key: state.pageKey,
                  child: SpecialThemeScreen(
                    groupId: GroupId(state.pathParameters['groupId']!),
                  ),
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'media',
            pageBuilder: (_, state) => PanelPage(
              key: state.pageKey,
              child: MediaScreen(
                groupId: GroupId(state.pathParameters['groupId']!),
              ),
            ),
          ),
          // Start a new season (TEAM-16), from Admin settings' owner actions.
          GoRoute(
            path: 'season',
            builder: (_, state) => NewSeasonScreen(
              groupId: GroupId(state.pathParameters['groupId']!),
            ),
          ),
          GoRoute(
            path: 'members/add',
            pageBuilder: (_, state) => PanelPage(
              key: state.pageKey,
              child: AddMembersScreen(
                groupId: GroupId(state.pathParameters['groupId']!),
              ),
            ),
          ),
          GoRoute(
            path: 'reports',
            pageBuilder: (_, state) => PanelPage(
              key: state.pageKey,
              child: ReportsScreen(
                groupId: GroupId(state.pathParameters['groupId']!),
              ),
            ),
          ),
          // Bringing events over from another app (SPEC §6.15).
          GoRoute(
            path: 'import',
            pageBuilder: (_, state) => PanelPage(
              key: state.pageKey,
              child: ImportScreen(
                groupId: GroupId(state.pathParameters['groupId']!),
              ),
            ),
          ),
          // Dues (DUES-1 to DUES-8): what I owe, for everyone, and under it
          // Manage dues, for whoever runs them (#237). Every Dues screen is
          // behind the team's Dues switch (TEAM-17), and every ledger screen
          // behind its own.
          GoRoute(
            path: 'dues',
            pageBuilder: (_, state) => PanelPage(
              key: state.pageKey,
              child: TeamFeatureGate(
                groupId: GroupId(state.pathParameters['groupId']!),
                feature: TeamFeature.dues,
                child: DuesScreen(
                  groupId: GroupId(state.pathParameters['groupId']!),
                ),
              ),
            ),
            routes: [
              // Everyone's dues (DUES-1, DUES-5), from Team settings and
              // Dues.
              GoRoute(
                path: 'manage',
                pageBuilder: (_, state) => PanelPage(
                  key: state.pageKey,
                  child: TeamFeatureGate(
                    groupId: GroupId(state.pathParameters['groupId']!),
                    feature: TeamFeature.dues,
                    child: DuesManageScreen(
                      groupId: GroupId(state.pathParameters['groupId']!),
                    ),
                  ),
                ),
                routes: [
                  GoRoute(
                    path: 'new',
                    pageBuilder: (_, state) => PanelPage(
                      key: state.pageKey,
                      child: TeamFeatureGate(
                        groupId: GroupId(state.pathParameters['groupId']!),
                        feature: TeamFeature.dues,
                        child: NewDueScreen(
                          groupId: GroupId(state.pathParameters['groupId']!),
                        ),
                      ),
                    ),
                  ),
                  // Dues Admins (DUES-6): the owner's, like Treasurers.
                  GoRoute(
                    path: 'admins',
                    pageBuilder: (_, state) => PanelPage(
                      key: state.pageKey,
                      child: TeamFeatureGate(
                        groupId: GroupId(state.pathParameters['groupId']!),
                        feature: TeamFeature.dues,
                        child: DuesAdminsScreen(
                          groupId: GroupId(state.pathParameters['groupId']!),
                        ),
                      ),
                    ),
                  ),
                  // Who owes what (DUES-5): everyone's dues, person by
                  // person.
                  GoRoute(
                    path: 'people',
                    pageBuilder: (_, state) => PanelPage(
                      key: state.pageKey,
                      child: TeamFeatureGate(
                        groupId: GroupId(state.pathParameters['groupId']!),
                        feature: TeamFeature.dues,
                        child: DuesPeopleScreen(
                          groupId: GroupId(state.pathParameters['groupId']!),
                        ),
                      ),
                    ),
                  ),
                  // See as a family (DUES-8): one person's Dues page, to
                  // look at only. Anything but a member or a player goes
                  // back to Manage dues.
                  GoRoute(
                    path: 'as/:type/:id',
                    redirect: (_, state) =>
                        ParticipantType.tryParse(
                              state.pathParameters['type'],
                            ) ==
                            null
                        ? '/g/${state.pathParameters['groupId']}/dues/manage'
                        : null,
                    pageBuilder: (_, state) => PanelPage(
                      key: state.pageKey,
                      child: TeamFeatureGate(
                        groupId: GroupId(state.pathParameters['groupId']!),
                        feature: TeamFeature.dues,
                        child: DuesPreviewScreen(
                          groupId: GroupId(state.pathParameters['groupId']!),
                          type: ParticipantType.tryParse(
                            state.pathParameters['type'],
                          )!,
                          id: state.pathParameters['id']!,
                        ),
                      ),
                    ),
                  ),
                  GoRoute(
                    path: ':dueId',
                    pageBuilder: (_, state) => PanelPage(
                      key: state.pageKey,
                      child: TeamFeatureGate(
                        groupId: GroupId(state.pathParameters['groupId']!),
                        feature: TeamFeature.dues,
                        child: DueDetailScreen(
                          groupId: GroupId(state.pathParameters['groupId']!),
                          dueId: state.pathParameters['dueId']!,
                        ),
                      ),
                    ),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        pageBuilder: (_, state) => PanelPage(
                          key: state.pageKey,
                          child: TeamFeatureGate(
                            groupId: GroupId(state.pathParameters['groupId']!),
                            feature: TeamFeature.dues,
                            child: NewDueScreen(
                              groupId: GroupId(
                                state.pathParameters['groupId']!,
                              ),
                              dueId: state.pathParameters['dueId'],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              // Where a due, New due, Who owes what and Dues Admins were
              // until #237, for a browser tab or a bookmark left on one.
              GoRoute(
                path: ':page',
                redirect: (_, state) => duesToManage(state.uri).toString(),
                routes: [
                  GoRoute(
                    path: 'edit',
                    redirect: (_, state) => duesToManage(state.uri).toString(),
                  ),
                ],
              ),
            ],
          ),
          // The ledger (LEDGER-1 to LEDGER-6, #182): the owner's and the
          // treasurers' only; the screens say so to anyone else.
          GoRoute(
            path: 'ledger',
            pageBuilder: (_, state) => PanelPage(
              key: state.pageKey,
              child: TeamFeatureGate(
                groupId: GroupId(state.pathParameters['groupId']!),
                feature: TeamFeature.ledger,
                child: LedgerScreen(
                  groupId: GroupId(state.pathParameters['groupId']!),
                ),
              ),
            ),
            routes: [
              GoRoute(
                path: 'new',
                pageBuilder: (_, state) => PanelPage(
                  key: state.pageKey,
                  child: TeamFeatureGate(
                    groupId: GroupId(state.pathParameters['groupId']!),
                    feature: TeamFeature.ledger,
                    child: LedgerEntryFormScreen(
                      groupId: GroupId(state.pathParameters['groupId']!),
                    ),
                  ),
                ),
              ),
              GoRoute(
                path: 'treasurers',
                pageBuilder: (_, state) => PanelPage(
                  key: state.pageKey,
                  child: TeamFeatureGate(
                    groupId: GroupId(state.pathParameters['groupId']!),
                    feature: TeamFeature.ledger,
                    child: TreasurersScreen(
                      groupId: GroupId(state.pathParameters['groupId']!),
                    ),
                  ),
                ),
              ),
              GoRoute(
                path: ':entryId',
                pageBuilder: (_, state) => PanelPage(
                  key: state.pageKey,
                  child: TeamFeatureGate(
                    groupId: GroupId(state.pathParameters['groupId']!),
                    feature: TeamFeature.ledger,
                    child: LedgerEntryScreen(
                      groupId: GroupId(state.pathParameters['groupId']!),
                      entryId: state.pathParameters['entryId']!,
                    ),
                  ),
                ),
                routes: [
                  GoRoute(
                    path: 'edit',
                    pageBuilder: (_, state) => PanelPage(
                      key: state.pageKey,
                      child: TeamFeatureGate(
                        groupId: GroupId(state.pathParameters['groupId']!),
                        feature: TeamFeature.ledger,
                        child: LedgerEntryFormScreen(
                          groupId: GroupId(state.pathParameters['groupId']!),
                          entryId: state.pathParameters['entryId'],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          // How I see this team (SET-2). A super admin viewing a team
          // they aren't on has no membership to save it on.
          GoRoute(
            path: 'scheme',
            redirect: (_, state) {
              final id = state.pathParameters['groupId']!;
              return ref.read(viewingAsSuperAdminProvider(GroupId(id)))
                  ? '/g/$id/info'
                  : null;
            },
            pageBuilder: (_, state) => PanelPage(
              key: state.pageKey,
              child: ColorSchemeScreen.team(
                GroupId(state.pathParameters['groupId']!),
              ),
            ),
          ),
          // The bell in the team's header: only this team's notifications
          // (NOTIF-11, owner's request 2026-11-10), in its scheme. Teams'
          // bell opens every team's, at /notifications.
          GoRoute(
            path: 'activity',
            builder: (_, state) => NotificationsScreen(
              groupId: GroupId(state.pathParameters['groupId']!),
            ),
          ),
          GoRoute(
            path: 'notifications',
            pageBuilder: (_, state) => PanelPage(
              key: state.pageKey,
              child: TeamNotificationsScreen(
                groupId: GroupId(state.pathParameters['groupId']!),
              ),
            ),
          ),
          // A calendar link that keeps the schedule in sync (SCHED-11).
          GoRoute(
            path: 'calendar',
            pageBuilder: (_, state) => PanelPage(
              key: state.pageKey,
              child: CalendarLinkScreen(
                groupId: GroupId(state.pathParameters['groupId']!),
              ),
            ),
          ),
          // Leave Team, from Team settings' Just for you (TEAM-8, #159).
          GoRoute(
            path: 'leave',
            pageBuilder: (_, state) => PanelPage(
              key: state.pageKey,
              child: LeaveTeamScreen(
                groupId: GroupId(state.pathParameters['groupId']!),
              ),
            ),
          ),
          GoRoute(
            path: 'who',
            onExit: (_, _) => WhoAreYouScreen.mayLeave(),
            builder: (_, state) => WhoAreYouScreen(
              groupId: GroupId(state.pathParameters['groupId']!),
            ),
          ),
          GoRoute(
            path: 'players/add',
            builder: (_, state) => AddPlayersScreen(
              groupId: GroupId(state.pathParameters['groupId']!),
            ),
          ),
          StatefulShellRoute.indexedStack(
            // The whole shell in the scheme I see the team in (SET-2), so
            // what it opens itself (the switcher, the notification prompt)
            // and its tab bar's badge are in that scheme too.
            builder: (context, state, shell) => TeamSchemeTheme(
              groupId: GroupId(state.pathParameters['groupId']!),
              child: TeamShell(
                groupId: GroupId(state.pathParameters['groupId']!),
                navigationShell: shell,
                // Deeper than the tab, as Saved plays and a play are; a
                // message opened from a notification is the chat itself.
                inTab: switch (state.uri.pathSegments) {
                  [_, _, 'chat', 'm', ...] => false,
                  final s => s.length > 3,
                },
                // A play and its editor, full screen on a phone (#209).
                onPlay: switch (state.uri.pathSegments) {
                  [_, _, 'plays', 'saved'] => false,
                  [_, _, 'plays', _] || [_, _, 'plays', _, 'edit'] => true,
                  _ => false,
                },
              ),
            ),
            branches: [
              for (final tab in teamTabs)
                StatefulShellBranch(
                  routes: _inTeamScheme([
                    GoRoute(
                      path: tab,
                      builder: (_, state) {
                        final id = GroupId(state.pathParameters['groupId']!);
                        return switch (tab) {
                          // Keyed by team: the tab's page is the same for
                          // every team, and a new team needs a fresh chat
                          // state, opened at its own first unread message.
                          'chat' => ChatScreen(
                            key: ValueKey('chat-${id.value}'),
                            groupId: id,
                          ),
                          'schedule' => ScheduleScreen(groupId: id),
                          'documents' => DocumentsScreen(groupId: id),
                          'plays' => PlaysRoute(groupId: id),
                          // The roster, with Invite and Dues (SPEC §5.3).
                          // Keyed by team too, so another team's roster
                          // starts with an empty search.
                          _ => RosterScreen(
                            key: ValueKey('team-${id.value}'),
                            groupId: id,
                          ),
                        };
                      },
                      // New event (`?from=<id>` duplicates, SCHED-3), an
                      // event (SCHED-4; notification taps land here), and
                      // its edit form (`?scope=this|following`, SCHED-6).
                      // They cover the tabs.
                      routes: [
                        // Search in the chat (CHAT-20), covering the tabs.
                        if (tab == 'chat')
                          GoRoute(
                            path: 'search',
                            parentNavigatorKey: rootKey,
                            pageBuilder: (_, state) => PanelPage(
                              key: state.pageKey,
                              child: ChatSearchScreen(
                                groupId: GroupId(
                                  state.pathParameters['groupId']!,
                                ),
                              ),
                            ),
                          ),
                        if (tab == 'schedule') ...[
                          GoRoute(
                            path: 'new',
                            parentNavigatorKey: rootKey,
                            pageBuilder: (_, state) {
                              // ?from= duplicates an event, and ?date= is
                              // the day picked on Calendar (#221).
                              final query = state.uri.queryParameters;
                              final from = query['from'];
                              return PanelPage(
                                key: state.pageKey,
                                child: EventFormRoute(
                                  groupId: GroupId(
                                    state.pathParameters['groupId']!,
                                  ),
                                  fromEventId: from == null
                                      ? null
                                      : EventId(from),
                                  day: tryParseDateKey(query['date']),
                                ),
                              );
                            },
                          ),
                          GoRoute(
                            path: 'e/:eventId',
                            parentNavigatorKey: rootKey,
                            pageBuilder: (_, state) => PanelPage(
                              key: state.pageKey,
                              child: EventDetailsScreen(
                                groupId: GroupId(
                                  state.pathParameters['groupId']!,
                                ),
                                eventId: EventId(
                                  state.pathParameters['eventId']!,
                                ),
                              ),
                            ),
                            routes: [
                              // The event's assignments (SCHED-15).
                              GoRoute(
                                path: 'assignments',
                                parentNavigatorKey: rootKey,
                                pageBuilder: (_, state) => PanelPage(
                                  key: state.pageKey,
                                  child: EventAssignmentsScreen(
                                    groupId: GroupId(
                                      state.pathParameters['groupId']!,
                                    ),
                                    eventId: EventId(
                                      state.pathParameters['eventId']!,
                                    ),
                                  ),
                                ),
                              ),
                              // The coaches' plan (SCHED-17, #216).
                              GoRoute(
                                path: 'plan',
                                parentNavigatorKey: rootKey,
                                // Notes not saved ask first, whichever way
                                // out is taken.
                                onExit: (_, _) => EventPlanScreen.mayLeave(),
                                pageBuilder: (_, state) => PanelPage(
                                  // One page for each event: a link from
                                  // one plan to another opens the other,
                                  // with none of the first's notes in it.
                                  key: ValueKey(
                                    '${state.pageKey.value} '
                                    '${state.pathParameters['eventId']}',
                                  ),
                                  child: EventPlanScreen(
                                    groupId: GroupId(
                                      state.pathParameters['groupId']!,
                                    ),
                                    eventId: EventId(
                                      state.pathParameters['eventId']!,
                                    ),
                                  ),
                                ),
                              ),
                              GoRoute(
                                path: 'edit',
                                parentNavigatorKey: rootKey,
                                pageBuilder: (_, state) => PanelPage(
                                  key: state.pageKey,
                                  child: EventFormRoute(
                                    groupId: GroupId(
                                      state.pathParameters['groupId']!,
                                    ),
                                    eventId: EventId(
                                      state.pathParameters['eventId']!,
                                    ),
                                    scope: switch (state
                                        .uri
                                        .queryParameters['scope']) {
                                      'following' => SeriesScope.following,
                                      'this' => SeriesScope.thisEvent,
                                      _ => null,
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (tab == 'plays') ...[
                          GoRoute(
                            path: 'saved',
                            builder: (_, state) => SavedPlaysScreen(
                              groupId: GroupId(
                                state.pathParameters['groupId']!,
                              ),
                            ),
                          ),
                          GoRoute(
                            path: ':playId',
                            builder: (_, state) => PlayScreen(
                              // Each play starts at its first step, opened
                              // over another one too (from the chat).
                              key: ValueKey(state.pathParameters['playId']),
                              groupId: GroupId(
                                state.pathParameters['groupId']!,
                              ),
                              playId: PlayId(state.pathParameters['playId']!),
                            ),
                            routes: [
                              GoRoute(
                                path: 'edit',
                                builder: (_, state) => EditPlayRoute(
                                  groupId: GroupId(
                                    state.pathParameters['groupId']!,
                                  ),
                                  playId: PlayId(
                                    state.pathParameters['playId']!,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        // A player's card (PLAYER-2), their RSVP history
                        // (PLAYER-11), and their details (PLAYER-12),
                        // covering the tabs.
                        if (tab == 'team')
                          GoRoute(
                            path: 'players/:playerId',
                            parentNavigatorKey: rootKey,
                            pageBuilder: (_, state) => PanelPage(
                              key: state.pageKey,
                              child: PlayerCardScreen(
                                groupId: GroupId(
                                  state.pathParameters['groupId']!,
                                ),
                                playerId: PlayerId(
                                  state.pathParameters['playerId']!,
                                ),
                              ),
                            ),
                            routes: [
                              GoRoute(
                                path: 'history',
                                parentNavigatorKey: rootKey,
                                pageBuilder: (_, state) => PanelPage(
                                  key: state.pageKey,
                                  child: PlayerRsvpHistoryScreen(
                                    groupId: GroupId(
                                      state.pathParameters['groupId']!,
                                    ),
                                    playerId: PlayerId(
                                      state.pathParameters['playerId']!,
                                    ),
                                  ),
                                ),
                              ),
                              GoRoute(
                                path: 'details',
                                parentNavigatorKey: rootKey,
                                pageBuilder: (_, state) => PanelPage(
                                  key: state.pageKey,
                                  child: PlayerDetailsRoute(
                                    groupId: GroupId(
                                      state.pathParameters['groupId']!,
                                    ),
                                    playerId: PlayerId(
                                      state.pathParameters['playerId']!,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        // A document (DOC-4; notification taps land
                        // here), and Photos, every photo from the chat
                        // (DOC-7), covering the tabs.
                        if (tab == 'documents') ...[
                          GoRoute(
                            path: 'd/:docId',
                            parentNavigatorKey: rootKey,
                            builder: (_, state) => DocumentScreen(
                              groupId: GroupId(
                                state.pathParameters['groupId']!,
                              ),
                              docId: DocumentId(state.pathParameters['docId']!),
                            ),
                          ),
                          GoRoute(
                            path: 'photos',
                            parentNavigatorKey: rootKey,
                            pageBuilder: (_, state) => PanelPage(
                              key: state.pageKey,
                              child: TeamPhotosScreen(
                                groupId: GroupId(
                                  state.pathParameters['groupId']!,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    // A message from a notification tap (NOTIF-6) or a
                    // search (CHAT-20, `?at=` its time): the chat, scrolled
                    // to it. A sibling rather than a child, so it doesn't
                    // stack a second chat on the first.
                    if (tab == 'chat')
                      GoRoute(
                        path: 'chat/m/:messageId',
                        // Keyed by team: two teams' jump routes share one
                        // page, and a new team needs a fresh chat state.
                        builder: (_, state) => ChatScreen(
                          key: ValueKey(
                            'chat-${state.pathParameters['groupId']}',
                          ),
                          groupId: GroupId(state.pathParameters['groupId']!),
                          initialMessageId: state.pathParameters['messageId'],
                          initialMessageAt: _messageAt(state),
                        ),
                      ),
                  ]),
                ),
            ],
          ),
        ]),
      ),
    ],
  );

  // Remember the last team and tab on this device (SPEC §5.2), or Teams
  // when that's where I am (Profile counts as Teams).
  router.routerDelegate.addListener(() {
    final path = router.routerDelegate.currentConfiguration.uri.path;
    if (path == '/teams' || path == '/profile') {
      unawaited(
        ref.read(localPrefsRepositoryProvider).setLastTeamRoute('/teams'),
      );
      return;
    }
    final segments = path.split('/');
    // A tab, or a message opened from a notification (/g/<id>/chat/m/<m>),
    // which remembers its team's chat tab.
    if (segments.length >= 4 &&
        segments[1] == 'g' &&
        teamTabs.contains(segments[3]) &&
        (segments.length == 4 || segments[4] == 'm')) {
      final route = segments.take(4).join('/');
      ref
          .read(lastTeamTabsProvider.notifier)
          .remember(GroupId(segments[2]), route);
      unawaited(ref.read(localPrefsRepositoryProvider).setLastTeamRoute(route));
    }
  });
  ref.onDispose(router.dispose);
  return router;
}

/// Where an old roster location goes now (SPEC §5.3): `/g/:groupId/roster`
/// to the Team tab, and a player under it to the same player under the
/// tab, with any query kept. Null for anything else.
Uri? rosterToTeam(Uri uri) => switch (uri.pathSegments) {
  ['g', final id, 'roster', ...final rest] => uri.replace(
    pathSegments: ['g', id, 'team', ...rest],
  ),
  _ => null,
};

/// Where a page under a team's Dues is since #237: the admins' pages moved
/// from `/g/:groupId/dues/…` to `/g/:groupId/dues/manage/…`, with any query
/// kept.
Uri duesToManage(Uri uri) => switch (uri.pathSegments) {
  ['g', final id, 'dues', ...final rest] => uri.replace(
    pathSegments: ['g', id, 'dues', 'manage', ...rest],
  ),
  _ => uri,
};

/// When a message a link opens at was sent (`?at=`, milliseconds), which
/// a search result gives (CHAT-20) so one from long ago opens in a page.
DateTime? _messageAt(GoRouterState state) =>
    switch (int.tryParse(state.uri.queryParameters['at'] ?? '')) {
      final ms? => DateTime.fromMillisecondsSinceEpoch(ms),
      null => null,
    };

/// Loads the admin panel's code the first time it's opened, then shows
/// [page] (ARCH §5.6: deferred-loaded, so regular users never download
/// it). Native builds have it already; loading is instant there.
class _AdminPanel extends StatefulWidget {
  const new(this.page);

  final Widget Function() page;

  /// One download per app run, shared by every admin page.
  static Future<void>? _loading;
  static bool _loaded = false;

  @override
  State<_AdminPanel> createState() => _AdminPanelState();
}

class _AdminPanelState extends State<_AdminPanel> {
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    if (_AdminPanel._loaded) return;
    unawaited(
      (_AdminPanel._loading ??= admin_panel.loadLibrary())
          .then((_) {
            _AdminPanel._loaded = true;
            if (mounted) setState(() {});
          })
          .catchError((Object e) {
            // A failed download can be tried again.
            _AdminPanel._loading = null;
            if (mounted) setState(() => _error = e);
          }),
    );
  }

  // In the built-in scheme as it ships, whatever the theme editor set
  // (#83): a theme that's hard to read can always be put right here.
  @override
  Widget build(BuildContext context) => ShippedSchemeTheme(
    child: Builder(
      builder: (context) {
        if (_AdminPanel._loaded) return widget.page();
        final l10n = AppLocalizations.of(context);
        return Scaffold(
          appBar: CampAppBar(title: Text(l10n.adminPanel)),
          body: _error == null
              ? const Center(child: CircularProgressIndicator())
              : LoadError(
                  onRetry: () {
                    setState(() => _error = null);
                    _load();
                  },
                ),
        );
      },
    ),
  );
}

/// [routes] and every route under them with their screens in the scheme I
/// see the team in (SET-2, TeamSchemeTheme): the team's own pages, like its
/// settings and roster, and its event and document pages over the tabs. The
/// team shell, around the tabs, is wrapped the same way where it's built.
List<RouteBase> _inTeamScheme(List<RouteBase> routes) => [
  for (final route in routes)
    if (route is GoRoute) _inTeamSchemeRoute(route) else route,
];

GoRoute _inTeamSchemeRoute(GoRoute route) {
  Widget tinted(GoRouterState state, Widget child) => TeamSchemeTheme(
    groupId: GroupId(state.pathParameters['groupId']!),
    child: child,
  );
  final builder = route.builder;
  final pageBuilder = route.pageBuilder;
  return GoRoute(
    path: route.path,
    name: route.name,
    parentNavigatorKey: route.parentNavigatorKey,
    redirect: route.redirect,
    metadata: route.metadata,
    onExit: route.onExit,
    caseSensitive: route.caseSensitive,
    builder: builder == null
        ? null
        : (context, state) => tinted(state, builder(context, state)),
    pageBuilder: pageBuilder == null
        ? null
        : (context, state) {
            final page = pageBuilder(context, state);
            return page is PanelPage
                ? PanelPage<Object?>(
                    key: page.key,
                    name: page.name,
                    arguments: page.arguments,
                    child: tinted(state, page.child),
                  )
                : page;
          },
    routes: _inTeamScheme(route.routes),
  );
}
