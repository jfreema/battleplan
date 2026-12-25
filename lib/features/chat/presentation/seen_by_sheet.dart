import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/widgets/avatar.dart';
import 'package:battleplan/core/widgets/button_spinner.dart';
import 'package:battleplan/core/widgets/focus_ring_ink.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/core/widgets/viewer_zone.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/chat/application/providers.dart';
import 'package:battleplan/features/chat/domain/message.dart';
import 'package:battleplan/features/chat/domain/seen_by.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/groups/groups.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// "Seen by 14 of 18" under an announcement or a pinned message (#50), for
/// the team's admins and its author: an eye and the count in small heavy
/// type on the page, in a 48 tall tap area that opens [SeenBySheet].
/// Ordinary messages have no read receipts.
class SeenByLine extends StatelessWidget {
  const new({
    required this.seen,
    required this.total,
    required this.onTap,
    this.alignEnd = false,
    super.key,
  });

  /// How many have read past the message, of [total]: everyone on the team
  /// but its author.
  final int seen;
  final int total;
  final VoidCallback onTap;

  /// Under my own message, the line sits on the right.
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    final l10n = AppLocalizations.of(context);
    final label = l10n.seenByLine(seen, total);
    return Align(
      alignment: alignEnd
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Semantics(
        container: true,
        button: true,
        label: label,
        hint: l10n.seenByLineHint,
        excludeSemantics: true,
        onTap: onTap,
        child: FocusRingInk(
          onTap: onTap,
          radius: BorderRadius.circular(14),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(AppIcons.visibility, size: 18, color: c.textMutedOnPage),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppFonts.body,
                        fontWeight: AppFonts.bold,
                        fontSize: 15,
                        color: c.textOnPage,
                      ),
                    ),
                  ),
                  Icon(
                    AppIcons.chevronRight,
                    size: 18,
                    color: c.textMutedOnPage,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Who hasn't seen an announcement or a pinned message (#50), opened from
/// its [SeenByLine]: the count, the people who haven't seen it by name
/// ("Not joined yet" under someone added by email who hasn't signed in),
/// and Remind them, which sends them one notification, once per message.
/// The roster is live while the sheet is open, as it is for who reacted,
/// so people leave the list as they read. A message's author who isn't an
/// admin, on a team whose admins keep the list of people to themselves
/// (TEAM-3), gets how many and no names. An archived team is read-only:
/// no reminder there.
class SeenBySheet extends ConsumerStatefulWidget {
  const new({required this.message, super.key});

  final Message message;

  @override
  ConsumerState<SeenBySheet> createState() => _SeenBySheetState();
}

class _SeenBySheetState extends ConsumerState<SeenBySheet> {
  bool _busy = false;

  /// How many people my reminder went to, once sent.
  int? _sentTo;

  /// The one reminder turned out to be used already, by someone else.
  bool _used = false;

  /// What went wrong, or that nobody was left to remind.
  String? _note;
  bool _failed = false;

  Future<void> _remind() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      final n = await ref
          .read(messageRepositoryProvider)
          .remindUnseen(widget.message.id);
      if (!mounted) return;
      setState(() {
        _busy = false;
        if (n > 0) {
          _sentTo = n;
        } else {
          _note = l10n.seenByRemindNobody;
          _failed = false;
        }
      });
    } on AppFailure catch (e) {
      if (!mounted) return;
      final used = e is InvalidInput && e.message == 'already-reminded';
      setState(() {
        _busy = false;
        _used = used;
        _note = used ? l10n.seenByRemindAlready : l10n.seenByRemindFailed;
        _failed = !used;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final c = GumdropColors.of(context);
    final groupId = widget.message.groupId;
    // The message as the chat has it now: its reminder's time arrives
    // there once one is sent, by me or by someone else.
    final message =
        ref.watch(
          chatMessagesProvider(groupId).select(
            (s) =>
                s.messages.where((m) => m.id == widget.message.id).firstOrNull,
          ),
        ) ??
        widget.message;
    final roster = ref.watch(rosterProvider(groupId));
    final group = ref.watch(groupProvider(groupId)).value;
    final isAdmin = ref.watch(myMembershipProvider(groupId))?.isAdmin ?? false;
    final seePeople = isAdmin || (group?.settings.membersCanSeePeople ?? true);
    final archived = group?.isArchived ?? false;
    // A read-only author sees who's seen it, and reminds nobody (TEAM-18).
    final readOnly = ref.watch(readOnlyHereProvider(groupId));
    final muted = theme.textTheme.bodyMedium?.copyWith(color: c.textMuted);

    final Widget body;
    if (roster.value case final people?) {
      final who = seenBy(
        message,
        people,
        viewer: ref.watch(authUserProvider).value?.uid,
      );
      final unseen = who.unseen;
      final remindedAt = message.seenReminderAt;
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          CardHeading(
            l10n.seenByLine(who.seen.length, who.seen.length + unseen.length),
          ),
          const SizedBox(height: Space.md),
          if (unseen.isEmpty)
            Text(l10n.seenByEveryone, style: theme.textTheme.bodyLarge)
          else if (seePeople) ...[
            SectionLabel(l10n.seenByUnseenLabel),
            const SizedBox(height: Space.xs),
            for (final m in unseen) _Person(member: m),
          ] else ...[
            Text(
              l10n.seenByUnseenCount(unseen.length),
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: Space.xs),
            Text(l10n.rosterPeopleHidden, style: muted),
          ],
          if (_sentTo case final n?) ...[
            const SizedBox(height: Space.lg),
            _Sent(l10n.seenByRemindDone(n)),
          ] else if (remindedAt != null) ...[
            const SizedBox(height: Space.lg),
            _Sent(l10n.seenByReminded(_when(context, l10n, remindedAt))),
          ] else if (unseen.isNotEmpty && !archived && !readOnly && !_used) ...[
            const SizedBox(height: Space.lg),
            Text(l10n.seenByRemindHelp, style: muted),
            const SizedBox(height: Space.md),
            FilledButton(
              onPressed: _busy ? null : _remind,
              child: _busy ? const ButtonSpinner() : Text(l10n.seenByRemind),
            ),
          ],
          if (_note case final note?) ...[
            const SizedBox(height: Space.md),
            Text(
              note,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: _failed ? theme.colorScheme.error : c.textMuted,
              ),
            ),
          ],
        ],
      );
    } else if (roster.hasError) {
      body = LoadError(onRetry: () => ref.invalidate(rosterProvider(groupId)));
    } else {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: Space.xl),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          Space.xl,
          Space.md,
          Space.xl,
          Space.xl,
        ),
        child: body,
      ),
    );
  }

  /// "Dec 19, 6:02 PM", in the viewer's time zone (SET-7).
  static String _when(BuildContext context, AppLocalizations l10n, DateTime t) {
    final local = ViewerZone.wallClock(context, t);
    final day = DateFormat.MMMd(l10n.localeName).format(local);
    return '$day, ${DateFormat.jm(l10n.localeName).format(local)}';
  }
}

/// One person who hasn't seen it: their icon and name, and "Not joined
/// yet" for someone added by email who hasn't signed in (AUTH-6), whom a
/// reminder can't reach on a phone.
class _Person extends StatelessWidget {
  const new({required this.member});

  final Membership member;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = GumdropColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Avatar(
            name: member.displayName,
            colorKey: member.uid.value,
            color: member.avatarColor,
            size: 32,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.displayName,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: c.textPrimary,
                  ),
                ),
                if (member.pending)
                  Text(
                    AppLocalizations.of(context).notJoinedYet,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: c.textMuted,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// That the one reminder was sent: a mint check disc and the words, where
/// Remind them was.
class _Sent extends StatelessWidget {
  const new(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    return Row(
      children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(color: c.mint.face, shape: BoxShape.circle),
          child: Icon(AppIcons.check, size: 14, weight: 800, color: c.ink),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(fontWeight: AppFonts.bold, color: c.textPrimary),
          ),
        ),
      ],
    );
  }
}
