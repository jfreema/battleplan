import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/team_theme.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/widgets/gumdrop_icon_button.dart';
import 'package:battleplan/features/admin/admin.dart';
import 'package:battleplan/features/chat/application/direct_chats.dart';
import 'package:battleplan/features/chat/application/providers.dart';
import 'package:battleplan/features/groups/presentation/shell_parts.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The top of the app (SPEC §5.1): Teams at `/teams`, Private Messages at
/// `/messages` (#155) and Profile at `/profile`, with a bottom bar on
/// phones or a left rail at 840 px and up, the way a team's tabs are. A
/// team's back arrow comes back here. A super admin's rail has the Admin
/// panel at its foot (SPEC §5.5).
///
/// Each tab is its own page, not a stateful shell: a shell's global key
/// would be in the tree twice when a page comes back while its last copy
/// is still leaving (signing in again from an emailed link does that).
class HomeShell extends ConsumerWidget {
  const new({required this.tab, required this.child, super.key});

  /// 0 for Teams, 1 for Private Messages, 2 for Profile.
  final int tab;
  final Widget child;

  static const paths = ['/teams', '/messages', '/profile'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final superAdmin = watchSuperAdmin(ref);
    // Private Messages counts the conversations with unread messages, as
    // its envelope in the header did (CHAT-19), at the icon's top right as
    // a team's Chat tab counts.
    final unread = ref.watch(directUnreadCountProvider);
    OpenFieldTab entry(IconData icon, String label, {int count = 0}) {
      Widget counted(Widget icon) => count > 0
          ? unreadBadge(
              context,
              label: unreadLabel(count),
              offset: const Offset(4, -4),
              child: icon,
            )
          : icon;
      return (
        icon: counted(Icon(icon)),
        selectedIcon: counted(Icon(icon, fill: 1)),
        label: label,
        short: null,
        badge: count > 0 ? l10n.messagesTabUnread(count) : null,
      );
    }

    final tabs = <OpenFieldTab>[
      entry(AppIcons.teams, l10n.tabTeams),
      entry(AppIcons.directMessage, l10n.messagesTitle, count: unread),
      entry(AppIcons.person, l10n.tabProfile),
    ];
    void select(int i) => context.go(paths[i]);
    // Back on Private Messages or Profile goes to Teams, the first tab, as
    // Android's bottom bars do (#18); on Teams it leaves the app.
    Widget back(Widget shell) =>
        tab == 0 ? shell : ShellBack(to: paths[0], child: shell);
    // No app bar here, so the status bar's icons are set for the scheme
    // here.
    if (MediaQuery.sizeOf(context).width >= Breakpoints.wide) {
      return SchemeStatusBar(
        child: back(
          Scaffold(
            body: Row(
              children: [
                OpenFieldRail(
                  tabs: tabs,
                  selectedIndex: tab,
                  onSelect: select,
                  links: [
                    if (superAdmin)
                      (
                        icon: AppIcons.admin,
                        label: l10n.adminPanel,
                        onTap: () => openAdminPanel(context),
                      ),
                  ],
                ),
                Expanded(child: child),
              ],
            ),
          ),
        ),
      );
    }
    return SchemeStatusBar(
      child: back(
        Scaffold(
          body: child,
          bottomNavigationBar: OpenFieldTabBar(
            tabs: tabs,
            selectedIndex: tab,
            onSelect: select,
          ),
        ),
      ),
    );
  }
}
