import 'dart:async';

import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/widgets/adaptive_sheet.dart';
import 'package:battleplan/core/widgets/avatar.dart';
import 'package:battleplan/core/widgets/camo.dart';
import 'package:battleplan/core/widgets/empty_state.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/core/widgets/skeleton.dart';
import 'package:battleplan/core/widgets/system_bar.dart';
import 'package:battleplan/core/widgets/viewer_zone.dart';
import 'package:battleplan/features/chat/application/direct_chats.dart';
import 'package:battleplan/features/chat/application/providers.dart';
import 'package:battleplan/features/chat/domain/direct_chat.dart';
import 'package:battleplan/features/chat/presentation/direct_actions.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/groups.dart';
import 'package:battleplan/features/notifications/notifications.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Messages (CHAT-19, #155): my direct conversations, newest
/// first, each with the other person's photo and name, the newest message,
/// when, and how many I haven't read. New message starts one with anyone
/// on my teams.
///
/// A tab of the top, between Teams and Profile ([inTab]), with the top's
/// bar as they have; from a team's header, a page over the team, back to
/// it by name.
class MessagesScreen extends ConsumerWidget {
  const new({this.inTab = false, super.key});

  /// The top's tab, rather than a page opened over a team.
  final bool inTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final chats = ref.watch(myDirectChatsProvider);
    final newMessage = FloatingActionButton.extended(
      heroTag: null,
      onPressed: () async {
        final id = await showNewMessage(context);
        if (id != null && context.mounted) {
          unawaited(context.push('/messages/${id.value}'));
        }
      },
      icon: const Icon(AppIcons.newMessage),
      label: Text(l10n.newMessage),
    );
    final body = _Column(
      child: switch (chats) {
        AsyncValue(value: final list?) when list.isEmpty => EmptyState(
          icon: AppIcons.directMessage,
          message: l10n.messagesEmpty,
        ),
        AsyncValue(value: final list?) => ListView.builder(
          // Plain rows on the page between hairlines (SPEC §7.3), with room
          // under the last for New message.
          padding: EdgeInsets.fromLTRB(
            Space.page,
            inTab ? 10 : 0,
            Space.page,
            96,
          ).aboveSystemBar(context),
          itemCount: list.length,
          itemBuilder: (_, i) => PageListRow(
            index: i,
            child: _ChatRow(chat: list[i]),
          ),
        ),
        AsyncError() => LoadError(
          message: l10n.messagesLoadError,
          // The conversations come from my memberships' stream: read it
          // again.
          onRetry: () => ref.invalidate(myDirectMembershipsProvider),
        ),
        _ => const SkeletonList(),
      },
    );
    if (inTab) {
      // Teams' and Profile's frame: the page's name in the top's bar, over
      // the rows' 560 px column on a wide screen (#29), and no back.
      return Scaffold(
        floatingActionButton: newMessage,
        body: SafeArea(
          top: false,
          bottom: false,
          child: Column(
            children: [
              TopLevelBar(title: l10n.messagesTitle, maxWidth: 560),
              Expanded(child: PageGround(plain: true, child: body)),
            ],
          ),
        ),
      );
    }
    // The app's frame (#14, 2026-11-16; it had a plain bar), back to the
    // team whose header opened it.
    return GumdropScaffold(
      // In the 560 px column that Settings and Teams keep to on a wide
      // screen, the title and back row over it, rather than rows stretched
      // across the window with the time at its far right (#29).
      maxWidth: 560,
      title: l10n.messagesTitle,
      backLabel: backLabelFrom(context, l10n.tabTeams),
      floatingActionButton: newMessage,
      body: body,
    );
  }
}

/// [child] in the page's 560 px column, centered, on a wide screen (#29).
class _Column extends StatelessWidget {
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: child,
    ),
  );
}

/// One conversation in Messages: photo, name, the newest message ("You:"
/// before mine), when, and the unread count, gray when muted (NOTIF-3).
class _ChatRow extends ConsumerWidget {
  const new({required this.chat});

  final DirectChat chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final other = chat.other;
    final name = other?.name ?? '';
    final photoPath = other?.photoPath;
    final photoUrl = photoPath == null
        ? null
        : ref.watch(teamPhotoUrlProvider(photoPath)).value;
    final text = chat.group.lastMessageText ?? '';
    final preview = chat.lastIsMine ? l10n.directYou(text) : text;
    final unread = chat.hasUnread
        ? ref.watch(unreadCountProvider(chat.group.id)).value ?? 0
        : 0;
    final muted = chat.membership.isMutedAt(DateTime.now());
    final at = chat.lastActivity;
    final c = GumdropColors.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Avatar(
        name: name,
        colorKey: chat.otherUid,
        color: other?.avatarColor,
        imageUrl: photoUrl,
        size: 48,
      ),
      title: Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontWeight: unread > 0 ? AppFonts.bold : AppFonts.reading,
        ),
      ),
      subtitle: Text(preview, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (at != null)
            Text(
              relativeTime(
                l10n,
                at,
                DateTime.now(),
                zone: ViewerZone.of(context),
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 14,
                color: c.textMutedOnPage,
              ),
            ),
          const SizedBox(height: Space.xs),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (muted)
                Icon(AppIcons.muted, size: 16, color: scheme.onSurfaceVariant),
              if (unread > 0)
                Badge(
                  label: Text(unreadLabel(unread)),
                  backgroundColor: muted ? scheme.outline : null,
                ),
            ],
          ),
        ],
      ),
      onTap: () => unawaited(context.push('/messages/${chat.group.id.value}')),
    );
  }
}

/// New message (CHAT-19): the people on my teams, searchable by name, each
/// with the teams we share. Picking one finds our conversation, making it
/// the first time; the sheet closes with its ID for the caller to open.
Future<GroupId?> showNewMessage(BuildContext context) =>
    showAdaptiveSheet<GroupId>(context, builder: (_) => const _NewMessage());

class _NewMessage extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_NewMessage> createState() => _NewMessageState();
}

class _NewMessageState extends ConsumerState<_NewMessage> {
  final _search = TextEditingController();
  String _query = '';

  /// The person whose conversation is opening, for a spinner on their row.
  String? _opening;

  /// Why the last one couldn't open.
  String? _error;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _open(MessageablePerson person) async {
    setState(() {
      _opening = person.uid.value;
      _error = null;
    });
    final found = await findDirectChat(
      ref,
      AppLocalizations.of(context),
      person.uid,
    );
    if (!mounted) return;
    if (found.id case final id?) {
      Navigator.of(context).pop(id);
      return;
    }
    // Said here: a snack bar would sit under the sheet.
    setState(() {
      _opening = null;
      _error = found.error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final people = ref.watch(messageablePeopleProvider);
    final q = _query.trim().toLowerCase();
    final shown = [
      for (final p in people)
        if (q.isEmpty || p.name.toLowerCase().contains(q)) p,
    ];
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.lg,
                Space.lg,
                Space.lg,
                Space.sm,
              ),
              child: Text(
                l10n.newMessage,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.lg),
              child: TextField(
                controller: _search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(AppIcons.search),
                  hintText: l10n.newMessageSearch,
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            if (_error case final error?)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.lg,
                  Space.sm,
                  Space.lg,
                  0,
                ),
                child: Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            Expanded(
              child: shown.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(Space.xl),
                        child: Text(
                          people.isEmpty
                              ? l10n.newMessageNobody
                              : l10n.newMessageNoMatch,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: shown.length,
                      itemBuilder: (_, i) {
                        final p = shown[i];
                        return _PersonRow(
                          person: p,
                          opening: _opening == p.uid.value,
                          onTap: _opening == null
                              ? () => unawaited(_open(p))
                              : null,
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PersonRow extends ConsumerWidget {
  const new({required this.person, required this.opening, this.onTap});

  final MessageablePerson person;
  final bool opening;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = person.photoPath;
    final url = path == null
        ? null
        : ref.watch(teamPhotoUrlProvider(path)).value;
    return ListTile(
      leading: Avatar(
        name: person.name,
        colorKey: person.uid.value,
        color: person.avatarColor,
        imageUrl: url,
      ),
      title: Text(person.name),
      subtitle: Text(
        person.teams.join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: opening
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : null,
      onTap: onTap,
    );
  }
}
