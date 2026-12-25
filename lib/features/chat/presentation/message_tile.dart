import 'dart:async';
import 'dart:math' as math;

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/candy.dart';
import 'package:battleplan/core/design/color_math.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/gumdrop_shape.dart';
import 'package:battleplan/core/design/gumdrop_style.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/haptics.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/core/widgets/adaptive_sheet.dart';
import 'package:battleplan/core/widgets/camo.dart';
import 'package:battleplan/core/widgets/camp_balloon.dart';
import 'package:battleplan/core/widgets/card_dialog.dart';
import 'package:battleplan/core/widgets/confirm_dialog.dart';
import 'package:battleplan/core/widgets/dog_tag.dart';
import 'package:battleplan/core/widgets/linkified_text.dart';
import 'package:battleplan/core/widgets/plays_icon.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/core/widgets/viewer_zone.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/chat/application/providers.dart';
import 'package:battleplan/features/chat/domain/mentions.dart';
import 'package:battleplan/features/chat/domain/message.dart';
import 'package:battleplan/features/chat/presentation/direct_actions.dart';
import 'package:battleplan/features/chat/presentation/photo_grid.dart';
import 'package:battleplan/features/chat/presentation/photo_viewer.dart';
import 'package:battleplan/features/chat/presentation/quote_block.dart';
import 'package:battleplan/features/chat/presentation/reactions.dart';
import 'package:battleplan/features/chat/presentation/seen_by_sheet.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/polls/polls.dart';
import 'package:battleplan/features/safety/application/providers.dart';
import 'package:battleplan/features/safety/safety.dart';
import 'package:battleplan/features/schedule/schedule.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// One row of the chat: a system line, or a bubble with the sender's name
/// and photo at the start of their group (CHAT-1). Tapping a bubble shows
/// its time; on the web, hovering does.
class MessageTile extends ConsumerStatefulWidget {
  const new({
    required this.message,
    required this.mine,
    required this.startsGroup,
    required this.endsGroup,
    this.showSent = false,
    this.highlighted = false,
    this.pinned = false,
    this.seenBy,
    this.bubbleColor,
    this.quoted,
    this.onReply,
    this.onOpenQuote,
    super.key,
  });

  final Message message;
  final bool mine;
  final bool startsGroup;
  final bool endsGroup;

  /// Shows "Sent" under it: my newest message, once the server has it.
  /// Every other message of mine says so with its time (tap or hover).
  final bool showSent;

  /// Briefly tinted after jumping to it from a quote.
  final bool highlighted;

  /// On the bar at the top of the chat (CHAT-15): says "Pinned", and the
  /// menu offers Unpin to admins.
  final bool pinned;

  /// How many of the team have seen it (#50), for "Seen by 14 of 18"
  /// under an announcement or a pinned message: only for the team's admins
  /// and its author, and null for everyone else and every other message.
  final ({int seen, int total})? seenBy;

  /// My bubbles' color from the team's chat look (CHAT-18); null uses the
  /// brand color.
  final Color? bubbleColor;

  /// The original of a reply, when loaded, for the quote until the server
  /// has written `replyPreview`.
  final Message? quoted;

  /// Starts a reply (menu, or swipe right on phones). Null where replying
  /// isn't allowed.
  final VoidCallback? onReply;

  /// Jumps to the quoted original (CHAT-13).
  final VoidCallback? onOpenQuote;

  @override
  ConsumerState<MessageTile> createState() => _MessageTileState();
}

class _MessageTileState extends ConsumerState<MessageTile> {
  bool _showTime = false;

  /// The pointer is somewhere on the message's row (#19): the hover
  /// button and the time show, and the row is faintly tinted.
  bool _hovering = false;

  /// The message's menu is open: its row keeps the tint, so it's clear
  /// whose menu it is, and a long-press shows it registered (#19).
  bool _menuOpen = false;

  /// Focused from the keyboard (SPEC §7.6), and so ringed.
  bool _focused = false;

  /// A blocked person's message the viewer chose to see.
  bool _revealed = false;

  /// A hidden message (#190) an admin chose to see whole.
  bool _showHidden = false;

  @override
  void didUpdateWidget(MessageTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Hidden again after Show and Unhide: back to its line.
    if (oldWidget.message.hidden != widget.message.hidden) _showHidden = false;
  }

  /// How far the bubble is dragged right toward a reply (phones).
  double _swipe = 0;
  static const _swipeToReply = 64.0;

  Future<void> _react(Reaction r) => ref
      .read(chatMessagesProvider(widget.message.groupId).notifier)
      .react(widget.message, r);

  /// Who hasn't seen it, with Remind them (#50). The chat's count is read
  /// again once the sheet closes, to catch up with whoever read meanwhile.
  Future<void> _showSeenBy() async {
    final groupId = widget.message.groupId;
    await showAdaptiveSheet<void>(
      context,
      builder: (_) => SeenBySheet(message: widget.message),
    );
    if (mounted) ref.invalidate(seenRosterProvider(groupId));
  }

  /// Who reacted, grouped by reaction (CHAT-6).
  Future<void> _showWho() => showAdaptiveSheet<void>(
    context,
    builder: (_) => ReactionsSheet(message: widget.message),
  );

  /// On the web, a small button beside a hovered bubble opens the menu.
  Widget _hoverButton() => IconButton(
    tooltip: AppLocalizations.of(context).messageMenu,
    visualDensity: VisualDensity.compact,
    icon: const Icon(AppIcons.addReaction, size: 20),
    onPressed: () => unawaited(_openMenu()),
  );

  /// Edits my message's text in a dialog (CHAT-15).
  Future<void> _edit() async {
    final l10n = AppLocalizations.of(context);
    final m = widget.message;
    final text = TextEditingController(text: m.text);
    final save = await showCardDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.editMessage),
        content: TextField(
          controller: text,
          autofocus: true,
          minLines: 1,
          maxLines: 8,
          maxLength: Limits.messageTextMax,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(l10n.save),
          ),
        ],
      ),
    );
    final updated = text.text.trim();
    if (save != true || !mounted || updated == m.text.trim()) return;
    if (updated.isEmpty && m.attachments.isEmpty) return;
    try {
      await ref.read(chatMessagesProvider(m.groupId).notifier).edit(m, updated);
    } on AppFailure {
      if (mounted) showAppSnackBar(context, l10n.editFailed);
    }
  }

  /// Pins or unpins it on the bar at the top of the chat (CHAT-15).
  Future<void> _setPinned({required bool pinned}) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(chatMessagesProvider(widget.message.groupId).notifier)
          .setPinned(widget.message, pinned: pinned);
      if (mounted) {
        showAppSnackBar(context, pinned ? l10n.pinnedDone : l10n.unpinnedDone);
      }
    } on AppFailure catch (e) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        e is InvalidInput && e.message == 'too-many-pins'
            ? l10n.pinLimitReached(Limits.pinnedMessagesMax)
            : l10n.pinFailed,
      );
    }
  }

  /// Hides it from members, or shows it to everyone again (#190).
  Future<void> _setHidden({required bool hidden}) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(chatMessagesProvider(widget.message.groupId).notifier)
          .setHidden(widget.message, hidden: hidden);
      if (mounted) {
        showAppSnackBar(context, hidden ? l10n.hiddenDone : l10n.unhiddenDone);
      }
    } on AppFailure {
      if (mounted) showAppSnackBar(context, l10n.hideFailed);
    }
  }

  /// Asks first, then deletes for everyone (CHAT-8).
  Future<void> _confirmDelete() async {
    final l10n = AppLocalizations.of(context);
    final ok = await showConfirmDialog(
      context,
      title: l10n.deleteMessageTitle,
      // Deleting a poll's message deletes the poll (POLL-5).
      message: widget.message.type == MessageType.poll
          ? l10n.deletePollBody
          : l10n.deleteMessageBody,
      confirmLabel: l10n.deleteMessageAction,
      cancelLabel: l10n.cancel,
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref
          .read(chatMessagesProvider(widget.message.groupId).notifier)
          .delete(widget.message);
    } on AppFailure {
      if (mounted) showAppSnackBar(context, l10n.errorDeleteMessage);
    }
  }

  /// Whether the menu would have nothing in it: a read-only member's own
  /// message (TEAM-18), which they can't change or delete, with no text to
  /// copy and no reactions to look at, such as a photo.
  bool _nothingToDo({required bool readOnly}) =>
      readOnly &&
      widget.mine &&
      widget.message.text.trim().isEmpty &&
      widget.message.reactions.isEmpty &&
      !(ref.read(authUserProvider).value?.isSuperAdmin ?? false);

  /// React, Reply, Copy text, Delete (and Report with task 66). A super
  /// admin viewing the team gets Copy text and Delete only (ADMIN-3). A
  /// read-only member (TEAM-18) gets what changes nothing: who reacted,
  /// Copy text, Report, and Block.
  Future<void> _openMenu() async {
    final m = widget.message;
    final l10n = AppLocalizations.of(context);
    final user = ref.read(authUserProvider).value;
    final me = user?.uid;
    final viewing = ref.read(viewingAsSuperAdminProvider(m.groupId));
    final readOnly = ref.read(readOnlyHereProvider(m.groupId));
    if (_nothingToDo(readOnly: readOnly)) return;
    final superAdmin = user?.isSuperAdmin ?? false;
    // A direct conversation (CHAT-19) has no admins: each person deletes
    // their own, and super admins act on reports from the admin panel.
    final direct = ref.read(groupProvider(m.groupId)).value?.isDirect ?? false;
    final canModerate =
        !direct &&
        (superAdmin ||
            (ref.read(myMembershipProvider(m.groupId))?.isAdmin ?? false));
    // An archived team is read-only (TEAM-9): deleteMessage refuses
    // everyone there but a super admin.
    final archived =
        ref.read(groupProvider(m.groupId)).value?.isArchived ?? false;
    final canDelete =
        ((widget.mine && !readOnly) || canModerate) &&
        (!archived || superAdmin);
    setState(() => _menuOpen = true);
    await showAdaptiveSheet<void>(
      context,
      builder: (sheet) => SafeArea(
        // Scrolls when large text or a short screen can't fit it all.
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: Space.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!viewing && !readOnly) ...[
                ReactionPicker(
                  mine: me == null ? null : m.reactions[me],
                  onPick: (r) {
                    Navigator.of(sheet).pop();
                    Haptics.light();
                    fireAndForget(_react(r));
                  },
                ),
                const Divider(height: Space.xl),
              ],
              // Also on a chip's long-press or right-click (CHAT-6).
              if (m.reactions.isNotEmpty)
                ListTile(
                  leading: const Icon(AppIcons.roster),
                  title: Text(l10n.whoReacted),
                  onTap: () {
                    Navigator.of(sheet).pop();
                    unawaited(_showWho());
                  },
                ),
              if (widget.onReply case final reply?)
                ListTile(
                  leading: const Icon(AppIcons.reply),
                  title: Text(l10n.reply),
                  onTap: () {
                    Navigator.of(sheet).pop();
                    reply();
                  },
                ),
              // Edit my own text or photo caption (CHAT-15).
              if (widget.mine &&
                  !readOnly &&
                  !m.pending &&
                  (m.type == MessageType.text || m.type == MessageType.image))
                ListTile(
                  leading: const Icon(AppIcons.edit),
                  title: Text(l10n.editMessage),
                  onTap: () {
                    Navigator.of(sheet).pop();
                    unawaited(_edit());
                  },
                ),
              if (m.text.trim().isNotEmpty)
                ListTile(
                  leading: const Icon(AppIcons.copy),
                  title: Text(l10n.copyText),
                  onTap: () {
                    Navigator.of(sheet).pop();
                    unawaited(Clipboard.setData(ClipboardData(text: m.text)));
                    showAppSnackBar(context, l10n.textCopied);
                  },
                ),
              // Admins pin to the bar at the top (CHAT-15); not on an
              // archived team, which is read-only. A hidden message isn't
              // pinned (#190): members would see it on the bar.
              if (canModerate &&
                  !archived &&
                  !m.pending &&
                  (!m.hidden || widget.pinned))
                ListTile(
                  leading: Icon(widget.pinned ? AppIcons.unpin : AppIcons.pin),
                  title: Text(
                    widget.pinned ? l10n.unpinMessage : l10n.pinMessage,
                  ),
                  onTap: () {
                    Navigator.of(sheet).pop();
                    unawaited(_setPinned(pinned: !widget.pinned));
                  },
                ),
              // Admins hide a message from members, or show it again
              // (#190); not on an archived team, which is read-only.
              if (canModerate && !archived && !m.pending)
                ListTile(
                  leading: Icon(
                    m.hidden ? AppIcons.visibility : AppIcons.visibilityOff,
                  ),
                  title: Text(m.hidden ? l10n.unhideMessage : l10n.hideMessage),
                  onTap: () {
                    Navigator.of(sheet).pop();
                    unawaited(_setHidden(hidden: !m.hidden));
                  },
                ),
              // Other people's messages: report them or block their author
              // (SAFE-1, SAFE-2).
              if (!widget.mine && !viewing) ...[
                ListTile(
                  leading: const Icon(AppIcons.report),
                  title: Text(l10n.reportMessage),
                  onTap: () {
                    Navigator.of(sheet).pop();
                    unawaited(
                      showReportSheet(
                        context,
                        ref,
                        groupId: m.groupId,
                        targetType: ReportTargetType.message,
                        targetId: m.id,
                        direct: direct,
                      ),
                    );
                  },
                ),
                // An imported author has no account to block.
                if (m.importedFrom == null &&
                    !ref.read(blockedIdsProvider).contains(m.authorId))
                  ListTile(
                    leading: const Icon(AppIcons.block),
                    title: Text(l10n.blockPerson(m.authorName)),
                    onTap: () {
                      Navigator.of(sheet).pop();
                      unawaited(
                        confirmBlock(
                          context,
                          ref,
                          uid: UserId(m.authorId),
                          name: m.authorName,
                        ),
                      );
                    },
                  ),
              ],
              // Your own messages; admins and super admins can delete any.
              if (canDelete)
                ListTile(
                  leading: Icon(
                    AppIcons.delete,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: Text(l10n.deleteMessage),
                  onTap: () {
                    Navigator.of(sheet).pop();
                    unawaited(_confirmDelete());
                  },
                ),
            ],
          ),
        ),
      ),
    );
    if (mounted) setState(() => _menuOpen = false);
  }

  /// Opens the author's page (TEAM-15), when they're someone on the team,
  /// or in the conversation, now: not for system lines, imported messages,
  /// or a deleted account. From a team's chat it names the team, which the
  /// page then lists (they've been seen there). Who's on the team is read
  /// on the tap, not watched, so the chat needn't keep the roster live.
  VoidCallback? _authorTap(Message m) {
    if (m.isSystem || m.importedFrom != null) return null;
    return () async {
      // Kept while it's read, as nothing may be watching the names yet.
      final keep = ref.listenManual(teamNamesProvider(m.groupId), (_, _) {});
      try {
        final names = await ref.read(teamNamesProvider(m.groupId).future);
        // The phone's copy of the roster may be from before they joined
        // (#54): then the server's.
        if (!names.containsKey(m.authorId) &&
            !(await ref.read(memberRepositoryProvider).fetchRoster(m.groupId))
                .any((x) => x.uid.value == m.authorId)) {
          return;
        }
      } finally {
        keep.close();
      }
      if (!mounted) return;
      final direct =
          ref.read(groupProvider(m.groupId)).value?.isDirect ?? false;
      openPersonPage(
        context,
        UserId(m.authorId),
        teamId: direct ? null : m.groupId,
        // Back to the team's Chat; a conversation's name is the person's.
        from: direct ? null : AppLocalizations.of(context).tabChat,
      );
    };
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.message;
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final web = ref.watch(browserInfoProvider).isWeb;
    // A direct conversation (CHAT-19) is laid out as iMessage lays out one:
    // no photo or name beside the other person's messages.
    final direct = ref.watch(
      groupProvider(m.groupId).select((g) => g.value?.isDirect ?? false),
    );
    final c = GumdropColors.of(context);
    if (m.isSystem) {
      // CHAT-10: small centered lines like "Sam joined", on the page.
      return Padding(
        padding: const EdgeInsets.symmetric(
          vertical: Space.sm,
          horizontal: Space.xl,
        ),
        child: Text(
          m.text,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(color: c.textMutedOnPage),
        ),
      );
    }

    final mine = widget.mine;
    // Messages from someone I blocked are collapsed until I tap Show
    // (CHAT-12).
    if (!mine &&
        !_revealed &&
        ref.watch(blockedIdsProvider).contains(m.authorId)) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.lg,
          vertical: Space.xs,
        ),
        child: Row(
          children: [
            Flexible(
              child: Text(
                l10n.blockedMessage,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: c.textMutedOnPage,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _revealed = true),
              child: Text(l10n.show),
            ),
          ],
        ),
      );
    }
    // A hidden message (#190) reaches only its admins' chats: a slim line
    // until Show, as a blocked person's message is, so past reminders
    // don't fill an admin's chat either. Its menu has Unhide.
    if (m.hidden && !_showHidden) return _hiddenLine(m, theme, c, l10n);
    final deleted = m.deletedAt != null;
    // An admin's announcement (CHAT-15) looks the same from everyone: a
    // mustard balloon.
    final announcement = m.announcement && !deleted;
    final custom = mine && !announcement ? widget.bubbleColor : null;
    // Every message is a speech balloon (Boot Camp Mix, #85, SPEC §7.4):
    // others' in the panel color, mine in my own color (the scheme's
    // balloon color: its trim's, or its own) or the chat look's, with ink
    // text, or white on a dark team color. An announcement is a mustard
    // one. A deleted message is an empty outline.
    final panel = c.card;
    final background = deleted
        ? null
        : announcement
        ? c.roles.palette.mustard
        : mine
        ? custom ?? c.you.face
        : panel.surface;
    final foreground = announcement
        ? c.ink
        : mine
        ? (custom == null ? c.inkOn(c.you) : bubbleTextOn(c, custom))
        : panel.textOnPage;
    final muted = mine || announcement ? foreground : panel.textMutedOnPage;
    final time = m.createdAt == null
        ? null
        : MaterialLocalizations.of(context).formatTimeOfDay(
            TimeOfDay.fromDateTime(ViewerZone.wallClock(context, m.createdAt!)),
          );
    // @mentions (CHAT-14) in bold, and the ones naming me (or everyone)
    // stand out, by the names the message was sent with; an older message
    // without them reads the team's names once. In my bubble a mention is
    // a white pill, as the design has it.
    final names = m.mentions.isEmpty
        ? const <String, String>{}
        : m.mentionNames.isNotEmpty
        ? m.mentionNames
        : ref.watch(memberNamesProvider(m.groupId));
    final highlights = <TextHighlight>[
      for (final r in mentionRanges(
        m.text,
        names: {for (final uid in m.mentions) uid: ?names[uid]},
        everyone: m.mentionsEveryone,
        me: ref.watch(authUserProvider).value?.uid,
      ))
        (
          start: r.start,
          end: r.end,
          style: mine
              ? TextStyle(
                  fontWeight: AppFonts.bold,
                  color: c.ink,
                  backgroundColor: GumdropColors.mentionBg,
                )
              : r.isMe
              ? TextStyle(
                  fontWeight: AppFonts.bold,
                  color: c.ink,
                  backgroundColor: c.roles.palette.mustard,
                )
              : const TextStyle(fontWeight: AppFonts.bold),
        ),
    ];
    // "edited" and "Pinned" (CHAT-15) beside the time. Where an imported
    // message came from (IMPORT-9) goes with the name, once per run.
    final marks = [
      if (m.editedAt != null && !deleted) l10n.edited,
      if (widget.pinned && !deleted) l10n.pinnedBadge,
      // Only admins see a hidden message (#190).
      if (m.hidden) l10n.hiddenBadge,
    ].join(' · ');
    final headerMarks = [
      if (m.importedFrom case final from?) l10n.importedMark(_appName(from)),
      if (marks.isNotEmpty) marks,
    ].join(' · ');

    final hasText = m.text.trim().isNotEmpty;
    // A reply's quote (CHAT-13): the server's copy, or the loaded original
    // until the server has written it.
    final preview = m.replyPreview;
    final original = widget.quoted;
    // A quote of a hidden message (#190): its admins see it, members are
    // told it's hidden, with nothing to jump to.
    final quoteHidden =
        m.replyToId != null &&
        (preview?.hidden ?? false) &&
        !ref.watch(seesHiddenMessagesProvider(m.groupId));
    final quote = m.replyToId == null || deleted
        ? null
        : Padding(
            padding: const EdgeInsets.only(bottom: Space.xs),
            child: QuoteBlock(
              authorName: preview?.authorName ?? original?.authorName ?? '',
              text: preview != null
                  ? quoteText(l10n, preview.type, preview.text)
                  : original == null
                  ? ''
                  : quoteText(l10n, original.type, original.text),
              deleted:
                  (preview?.deleted ?? false) || original?.deletedAt != null,
              hidden: quoteHidden,
              onTap: quoteHidden ? null : widget.onOpenQuote,
              // In my bubble or an announcement it takes the bubble's
              // colors; others' sit on the page.
              bubble: background,
              bubbleText: background == null ? null : foreground,
            ),
          );
    // A poll shows as its card (POLL-2, CHAT-11); its text is the question,
    // which the card shows itself, with who asked and when.
    final isPoll = m.type == MessageType.poll && !deleted;
    // An event card (CHAT-11, SCHED-3), posted by the server.
    final isEvent =
        m.type == MessageType.event && m.eventId != null && !deleted;
    final card = isPoll || isEvent;

    // The time on a group's first message, and "edited" or "Pinned" on any
    // message that is (CHAT-1): above others' balloons with their name
    // (#85), inside mine and in a direct conversation.
    final meta = [
      if (widget.startsGroup) ?time,
      if (widget.startsGroup) headerMarks else marks,
    ].where((p) => p.isNotEmpty).join(' · ');
    final named = widget.startsGroup && !mine && !direct;
    // Others' names, with the time, sit above their balloon or card, as the
    // design's speech balloons have them (#85).
    final nameAbove = named && !isPoll;
    final metaStyle = ChatText.face(theme.textTheme.bodySmall).copyWith(
      fontSize: 16,
      height: 21 / 16,
      fontWeight: AppFonts.reading,
      color: muted,
      letterSpacing: 0,
    );
    final innerHeader = card || nameAbove || meta.isEmpty
        ? null
        : Padding(
            padding: EdgeInsets.only(bottom: mine ? Space.xs : 1),
            child: Text(
              meta,
              textWidthBasis: TextWidthBasis.longestLine,
              style: metaStyle,
            ),
          );

    // Photos sit inside the balloon, above the caption (CHAT-3). A play
    // posted from Plays opens the play instead, to play its steps
    // (BOARD-5).
    final playId = m.playId;
    final bubbled = !deleted;
    final photos = deleted || m.attachments.isEmpty
        ? null
        : PhotoGrid(
            count: m.attachments.length,
            single: m.attachments.first.aspectRatio,
            onPage: !bubbled,
            tile: (i) {
              void open() => playId != null
                  ? context.go('/g/${m.groupId.value}/plays/$playId')
                  : unawaited(PhotoViewer.open(context, m.attachments, i));
              final photo = StoredPhoto(
                attachment: m.attachments[i],
                decodeWidth: PhotoGrid.maxWidth,
              );
              // "Photo from Alex", or "Open the play Relay": a button of
              // its own.
              return Semantics(
                container: true,
                button: true,
                label: playId == null
                    ? l10n.photoFrom(m.authorName)
                    : m.text.trim().isEmpty
                    ? l10n.playOpen
                    : l10n.playOpenNamed(m.text.trim()),
                excludeSemantics: true,
                onTap: open,
                child: GestureDetector(
                  onTap: open,
                  child: playId == null
                      ? photo
                      : Stack(
                          fit: StackFit.expand,
                          children: [
                            photo,
                            const PositionedDirectional(
                              start: Space.sm,
                              bottom: Space.sm,
                              child: _OpenPlayBadge(),
                            ),
                          ],
                        ),
                ),
              );
            },
          );
    // Around photos the bubble is a thin frame, and what's above and below
    // them is inset to line up with a text bubble's.
    final photoInset = bubbled ? Space.xs + 2.0 : 0.0;
    final side = bubbled ? 16.0 : 0.0;
    Widget inset(Widget child) => photos == null || !bubbled
        ? child
        : Padding(
            padding: EdgeInsets.symmetric(horizontal: side - photoInset),
            child: child,
          );
    final body = <Widget>[
      if (innerHeader != null) inset(innerHeader),
      if (deleted)
        Text(
          switch (m.deletedReason) {
            'admin' => l10n.messageRemovedByAdmin,
            // Its last photo was deleted in Media (STORE-5).
            'media' => l10n.photoRemovedByAdmin,
            _ => l10n.messageDeleted,
          },
          style: ChatText.of(theme.textTheme.bodyLarge).copyWith(
            fontStyle: FontStyle.italic,
            fontSize: 16,
            color: c.textMutedOnPage,
          ),
        )
      else ...[
        if (announcement)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.xs),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(AppIcons.announcement, size: 18, color: foreground),
                const SizedBox(width: Space.xs),
                // A small label in the plain face's capitals (#104), at
                // 12 on the line it had (#132; 11 before). It shrinks to
                // fit rather than run off the balloon: at 12 it was 6 px
                // too wide for a 320-point phone at 1.5 times the text.
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      l10n.chatAnnouncementLabel.toUpperCase(),
                      semanticsLabel: l10n.chatAnnouncementLabel,
                      style: GumdropStyle.caps(
                        TextStyle(
                          fontSize: TypeScale.label,
                          height: 13.2 / TypeScale.label,
                          color: foreground,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (photos != null)
          Padding(
            // On the page, 6 under the head line (whose own padding is 1).
            padding: EdgeInsets.only(
              top: innerHeader == null
                  ? 0
                  : bubbled
                  ? Space.xs
                  : 5,
              bottom: hasText || quote != null ? Space.xs + 2 : 0,
            ),
            child: bubbled
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: photos,
                  )
                : photos,
          ),
        if (quote != null) inset(quote),
        if (hasText)
          inset(
            LinkifiedText(
              m.text,
              phones: !web,
              // The bubble hugs its longest line, as iMessage's do.
              textWidthBasis: TextWidthBasis.longestLine,
              style: ChatText.of(
                theme.textTheme.bodyLarge?.copyWith(color: foreground),
                mine: mine,
              ),
              linkColor: foreground,
              highlights: highlights,
              onOpen: (uri) =>
                  unawaited(ref.read(linkOpenerProvider).open(uri)),
            ),
          ),
      ],
    ];
    // Each message is its own balloon, fitted to its text and no wider
    // than the design's (bubbleMaxWidth), corner 19, in a 2 px ink outline
    // with a pointed tail: from the left near the top on the first of
    // someone's run, toward their tag, and from the right near the bottom
    // on the last of mine (#85). A one-line balloon is still 48 tall, a
    // full tap target (SPEC §7.6), with its text centered.
    final besideAvatar = !mine && !direct;
    final tail = deleted || announcement
        ? BalloonTail.none
        : mine
        ? (widget.endsGroup ? BalloonTail.right : BalloonTail.none)
        : (widget.startsGroup ? BalloonTail.left : BalloonTail.none);
    final radius = BorderRadius.circular(19);
    final padding = photos != null && bubbled
        ? EdgeInsets.fromLTRB(
            photoInset,
            innerHeader == null ? photoInset : 7,
            photoInset,
            hasText ? 11 : photoInset,
          )
        // Inside the 2 px outline.
        : const EdgeInsets.fromLTRB(16, 10, 16, 11);
    final content = ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: bubbleMaxWidth(context, besideAvatar: besideAvatar),
        // Each bubble is a 48 px target for its menu (SPEC §7.6).
        minHeight: kMinInteractiveDimension,
      ),
      child: Padding(
        padding: padding,
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          widthFactor: 1,
          heightFactor: 1,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: body,
          ),
        ),
      ),
    );
    final textBubble = DecoratedBox(
      decoration: ShapeDecoration(
        color: background,
        shape: BalloonBorder(
          tail: tail,
          // My own balloon's candy highlight (#98).
          highlight: mine && background != null
              ? Candy.highlightOn(background)
              : null,
          side: BorderSide(
            color: deleted ? c.divider : c.ink,
            width: InkLine.width,
          ),
        ),
      ),
      child: content,
    );
    final bubble = card
        ? isPoll
              ? PollCard(
                  pollId: PollId(m.pollId ?? m.id),
                  groupId: m.groupId,
                  mine: mine,
                  bubbleColor: mine ? widget.bubbleColor : null,
                  asked: mine
                      ? l10n.pollYouAsked
                      // The whole name, as the chat shows it (#181).
                      : l10n.pollPersonAsked(m.authorName.trim()),
                  time: [
                    ?time,
                    if (headerMarks.isNotEmpty) headerMarks,
                  ].join(' · '),
                )
              : Column(
                  crossAxisAlignment: mine
                      ? CrossAxisAlignment.end
                      : CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    EventCard(
                      eventId: EventId(m.eventId!),
                      groupId: m.groupId,
                      seriesId: m.seriesId,
                      text: m.text,
                      reminder: m.reminder,
                      canceledCount: m.canceledCount,
                    ),
                  ],
                )
        : textBubble;

    final openAuthor = mine ? null : _authorTap(m);
    final pageMeta = theme.textTheme.bodySmall?.copyWith(
      color: c.textMutedOnPage,
      fontWeight: AppFonts.bold,
    );
    // Others' balloons and event cards have the name and time above them,
    // on the page: the name in the plain face's Black (#104), the time
    // beside it in small muted type (#85). A poll card says who asked
    // inside it.
    final header = !isEvent && !nameAbove
        ? null
        : nameAbove
        ? Padding(
            padding: const EdgeInsetsDirectional.only(start: 3, bottom: 3),
            child: Text.rich(
              TextSpan(
                children: [
                  ..._nameSpans(m, c.textOnPage, c.textMutedOnPage),
                  if (meta.isNotEmpty) TextSpan(text: '\u2002$meta'),
                ],
              ),
              style: metaStyle.copyWith(
                fontSize: 16,
                height: 21 / 16,
                color: c.textMutedOnPage,
              ),
            ),
          )
        : widget.startsGroup && time != null
        ? Padding(
            padding: const EdgeInsets.only(right: 2, bottom: Space.xs),
            child: Text(
              headerMarks.isNotEmpty ? '$time · $headerMarks' : time,
              style: pageMeta,
            ),
          )
        : marks.isNotEmpty
        ? Padding(
            padding: EdgeInsets.only(
              left: mine ? 0 : 2,
              right: mine ? 2 : 0,
              bottom: 2,
            ),
            child: Text(marks, style: pageMeta),
          )
        : null;

    // Not while viewing as a super admin (ADMIN-3), nor a read-only member
    // (TEAM-18).
    final readOnly = ref.watch(readOnlyHereProvider(m.groupId));
    final canReact =
        !readOnly && !ref.watch(viewingAsSuperAdminProvider(m.groupId));
    final nothingToDo = _nothingToDo(readOnly: readOnly);
    final column = Column(
      crossAxisAlignment: mine
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        if (header != null) KnitWords(child: header),
        GestureDetector(
          onTap: () => setState(() => _showTime = !_showTime),
          // Swipe right to reply (CHAT-13, phones).
          onHorizontalDragUpdate: widget.onReply == null || web
              ? null
              : (d) =>
                    setState(() => _swipe = (_swipe + d.delta.dx).clamp(0, 96)),
          onHorizontalDragEnd: widget.onReply == null || web
              ? null
              : (_) {
                  if (_swipe >= _swipeToReply) {
                    Haptics.selection();
                    widget.onReply!();
                  }
                  setState(() => _swipe = 0);
                },
          // Long-press and right-click open the menu from anywhere on
          // the row (#19), below. Double-tap loves it (CHAT-6).
          // Not on polls: waiting for a second tap would hold up voting.
          onDoubleTap: deleted || web || isPoll || isEvent || !canReact
              ? null
              : () {
                  Haptics.light();
                  fireAndForget(_react(Reaction.love));
                },
          // Full keyboard navigation (SPEC §7.6): Tab reaches each
          // message, and Enter, Space, the menu key, or Shift+F10 opens
          // its menu, as long-press and right-click do.
          child: FocusableActionDetector(
            enabled: !deleted,
            onShowFocusHighlight: (on) => setState(() => _focused = on),
            shortcuts: const {
              SingleActivator(LogicalKeyboardKey.contextMenu): ActivateIntent(),
              SingleActivator(LogicalKeyboardKey.f10, shift: true):
                  ActivateIntent(),
            },
            actions: {
              ActivateIntent: CallbackAction<ActivateIntent>(
                onInvoke: (_) => unawaited(_openMenu()),
              ),
            },
            child: Transform.translate(
              offset: Offset(_swipe, 0),
              child: Row(
                // Fitted to the bubble or card, so mine sit on the right
                // at any width; a poll card is as wide as it may be, up
                // to its own cap.
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (mine && _hovering && !deleted && !nothingToDo)
                    _hoverButton(),
                  Flexible(
                    // The visible focus ring (SPEC §7.6): around the
                    // balloon or card.
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        bubble,
                        if (_focused)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: c.textOnPage,
                                    width: 2,
                                  ),
                                  borderRadius: card
                                      ? BorderRadius.zero
                                      : radius,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (!mine && _hovering && !deleted) _hoverButton(),
                ],
              ),
            ),
          ),
        ),
        if (m.reactions.isNotEmpty && !deleted)
          ReactionChips(
            message: m,
            me: ref.watch(authUserProvider).value?.uid,
            alignEnd: mine,
            onShowWho: () => unawaited(_showWho()),
            // As the picker.
            onReact: !canReact
                ? null
                : (r) {
                    Haptics.light();
                    fireAndForget(_react(r));
                  },
          ),
        // Who's seen an announcement or a pinned message (#50), for its
        // team's admins and its author.
        if (widget.seenBy case final by? when !deleted)
          SeenByLine(
            seen: by.seen,
            total: by.total,
            alignEnd: mine,
            onTap: () => unawaited(_showSeenBy()),
          ),
        // Delivery state (CHAT-4): sending until the server has it, then
        // "Sent" with a mint check under my newest message, and with the
        // time on the others.
        if (m.pending || widget.showSent)
          Padding(
            padding: const EdgeInsets.only(top: 5, right: 2),
            child: ReadReceipt(
              label: m.pending ? l10n.messageSending : l10n.messageSent,
              sent: !m.pending,
            ),
          )
        else if ((_showTime || _hovering) &&
            time != null &&
            (mine || !widget.startsGroup))
          Padding(
            padding: EdgeInsets.only(
              top: 4,
              left: mine ? 0 : 2,
              right: mine ? 2 : 0,
            ),
            child: KnitWords(
              child: Text(
                !mine
                    ? time
                    : widget.startsGroup
                    ? l10n.messageSent
                    : '$time · ${l10n.messageSent}',
                style: pageMeta?.copyWith(fontSize: 16),
              ),
            ),
          ),
      ],
    );

    // Others' messages get their dog tag beside the first balloon of a
    // group, in a slot as wide as a tap target, since it opens their page.
    // A poll card takes the whole width and names who asked.
    final avatarSlot = SizedBox(
      width: kMinInteractiveDimension,
      // Their dog tag, a little below the top of the balloon or card under
      // the name line (24 tall), as the design hangs it (#85).
      child: widget.startsGroup
          ? Padding(
              padding: EdgeInsets.only(top: nameAbove ? 24 : 2),
              child: _AuthorAvatar(message: m, onTap: openAuthor),
            )
          : null,
    );

    final row = Padding(
      // 20 from the screen's edges, 12 between messages, a little less
      // within one person's run. Others' messages on the left, mine on the
      // right.
      padding: EdgeInsets.fromLTRB(
        besideAvatar ? 14 : 20,
        widget.startsGroup ? 6 : 3,
        // Room for my balloon's tail.
        mine ? 24 : 20,
        widget.endsGroup ? 6 : 3,
      ),
      child: Row(
        mainAxisAlignment: mine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (besideAvatar) ...[
            avatarSlot,
            // Room for the balloon's tail, clear of the tag.
            const SizedBox(width: _tailRoom),
          ],
          Flexible(child: column),
        ],
      ),
    );
    // The message menu (CHAT-7) opens from anywhere on the row, its full
    // width and the padding between messages, not only the words (#19,
    // 2026-11-16: others' messages have no bubble, so a press beside "On my
    // way!" did nothing): long-press on phones, right-click with a mouse,
    // and on hover the button beside the message, with the row faintly
    // tinted so it's clear whose it is. Tap (the time), double-tap,
    // swipe to reply, the keyboard and a screen reader's action stay on
    // the message; the photo, reaction chips, links and cards keep their
    // own presses, which win where they are.
    final tint = _hovering || _menuOpen
        ? c.textOnPage.withValues(alpha: 0.05)
        : Colors.transparent;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onLongPress: deleted
            ? null
            : () {
                Haptics.medium();
                unawaited(_openMenu());
              },
        onSecondaryTap: deleted ? null : () => unawaited(_openMenu()),
        child: AnimatedContainer(
          duration: Motion.of(context, Motion.slow),
          curve: Motion.curve,
          color: widget.highlighted
              ? c.you.face.withValues(alpha: 0.28)
              : Colors.transparent,
          child: AnimatedContainer(
            duration: Motion.of(context, Motion.fast),
            color: tint,
            child: row,
          ),
        ),
      ),
    );
  }

  /// An admin's line for a hidden message (#190): what it is, and Show to
  /// see it whole. Long-press or right-click opens its menu, with Unhide.
  Widget _hiddenLine(
    Message m,
    ThemeData theme,
    GumdropColors c,
    AppLocalizations l10n,
  ) {
    final first = m.text.trim().split('\n').first.trim();
    final name = m.authorName.trim();
    final label = m.reminder && first.isNotEmpty
        ? l10n.hiddenReminder(first)
        : l10n.hiddenMessageFrom(name.isEmpty ? deletedUserName : name);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: () {
        Haptics.medium();
        unawaited(_openMenu());
      },
      onSecondaryTap: () => unawaited(_openMenu()),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.lg,
          vertical: Space.xs,
        ),
        child: Row(
          children: [
            ExcludeSemantics(
              child: Icon(
                AppIcons.visibilityOff,
                size: 18,
                color: c.textMutedOnPage,
              ),
            ),
            const SizedBox(width: Space.sm),
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: c.textMutedOnPage,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _showHidden = true),
              child: Text(l10n.show),
            ),
          ],
        ),
      ),
    );
  }

  /// The sender's whole name in the plain face's Black (Team Shirt, #104),
  /// and their players beside it in small muted type ("Claire Dunn" then
  /// "· Luke #7"), as the design has it (#85). The whole name, not "Claire
  /// D." (#181).
  List<InlineSpan> _nameSpans(Message m, Color name, Color muted) {
    final full = nameWithPlayersOf(m.authorName, m.authorPlayerSummary);
    final short = m.authorName.trim();
    final split =
        full != m.authorName && full.startsWith(short) && full != short;
    final nameStyle = TextStyle(
      fontFamily: AppFonts.label,
      fontWeight: AppFonts.heavy,
      fontSize: 16,
      height: 21 / 16,
      letterSpacing: 0,
      color: name,
    );
    final rest = TextStyle(
      fontFamily: AppFonts.body,
      fontWeight: AppFonts.reading,
      fontSize: 16,
      height: 21 / 16,
      color: muted,
    );
    return [
      TextSpan(text: split ? short : full, style: nameStyle),
      if (split)
        TextSpan(text: ' ${full.substring(short.length).trim()}', style: rest),
    ];
  }
}

/// The gap between someone's dog tag and their balloon, where its tail
/// points (#85).
const double _tailRoom = 10;

/// The text color on a bubble of [color]: ink, or white on a dark team
/// color, whichever reads better (CHAT-18).
Color bubbleTextOn(GumdropColors c, Color color) =>
    ColorMath.contrast(c.ink, color) >= ColorMath.contrast(Colors.white, color)
    ? c.ink
    : Colors.white;

/// The widest a message bubble grows (CHAT-1): others' nearly fill the
/// column beside their photo, as the design has them, still leaving the
/// other side a little free, and mine (or others' in a direct conversation,
/// which have no photo) about three quarters of the room, so they sit to
/// the right; no wider than a comfortable line on big screens.
/// [besideAvatar] leaves the photo's slot out of the room.
double bubbleMaxWidth(BuildContext context, {bool besideAvatar = false}) {
  final room =
      MediaQuery.sizeOf(context).width -
      2 * Space.lg -
      (besideAvatar ? kMinInteractiveDimension + _tailRoom - Space.xs : 0);
  return math.max(
    kMinInteractiveDimension,
    math.min(520, room * (besideAvatar ? 0.92 : 0.75)),
  );
}

/// "Sent" under my newest message (CHAT-4): small heavy type on the page
/// with a mint check disc (§3.14), or "Sending…" without it.
class ReadReceipt extends StatelessWidget {
  const new({
    required this.label,
    this.sent = true,
    this.failed = false,
    super.key,
  });

  final String label;
  final bool sent;

  /// Not sent: a cherry disc with an X in place of the check.
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (sent || failed) ...[
          Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: failed ? c.cherry.face : c.mint.face,
              shape: BoxShape.circle,
            ),
            child: Icon(
              failed ? AppIcons.close : AppIcons.check,
              size: 12,
              weight: 800,
              color: failed ? c.inkOn(c.cherry) : c.ink,
            ),
          ),
          const SizedBox(width: 5),
        ],
        KnitWords(
          child: Text(
            label,
            style: TextStyle(
              fontFamily: AppFonts.body,
              fontWeight: AppFonts.reading,
              fontSize: 14,
              color: c.textMutedOnPage,
            ),
          ),
        ),
      ],
    );
  }
}

/// The author's dog tag beside their messages (#85): their initials, or
/// their photo, on a tag in their color; tapping it opens their page
/// (TEAM-15) when [onTap] is given. The tag sits in from the left of a tap
/// target 48 wide and as tall as the tag on its lip (SPEC §7.6).
class _AuthorAvatar extends ConsumerWidget {
  const new({required this.message, this.onTap});

  final Message message;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = message.authorPhotoPath;
    final url = path == null
        ? null
        : ref.watch(teamPhotoUrlProvider(path)).value;
    final avatar = Padding(
      padding: const EdgeInsetsDirectional.only(start: 6, top: 1),
      child: DogTag(
        name: message.authorName,
        colorKey: message.authorId,
        // As it was when they sent it (SET-8).
        color: message.authorAvatarColor,
        imageUrl: url,
      ),
    );
    final tap = onTap;
    if (tap == null) return Align(alignment: Alignment.topLeft, child: avatar);
    // Its own node, so a screen reader finds it apart from the message.
    return Semantics(
      container: true,
      button: true,
      label: AppLocalizations.of(context).openProfile(message.authorName),
      // Its own tap, which leaving out the photo's parts would leave out.
      onTap: tap,
      excludeSemantics: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: tap,
          child: SizedBox(
            width: kMinInteractiveDimension,
            // The tag, its lip, and a little under it.
            height: DogTag.height + 8,
            child: Align(alignment: Alignment.topLeft, child: avatar),
          ),
        ),
      ),
    );
  }
}

/// The Open play sticker on the picture of a play posted from Plays
/// (BOARD-5): a little gumdrop in the sticker color, as the picture opens
/// the play.
class _OpenPlayBadge extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    final style = GumdropStyle.of(context);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: c.sticker.face,
        // A candy drop on its lip (#98).
        shape: GumdropShape(
          lip: 4,
          lipColor: c.sticker.lip,
          lipEdge: c.ink,
          highlight: Candy.highlightHeight,
          highlightColor: Candy.highlightOn(c.sticker.face),
          shine: const Rect.fromLTWH(5, 2.5, 9, 3),
          shineColor: Candy.tagShine,
          radius: BorderRadius.circular(10),
          side: style.accentSide(c.ink),
        ),
      ),
      child: Padding(
        // The label rides on the face, above the lip.
        padding: const EdgeInsets.fromLTRB(9, 4, 9, 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PlaysIcon(size: 16, color: c.inkOn(c.sticker)),
            const SizedBox(width: 5),
            Text(
              AppLocalizations.of(context).playOpen,
              style: style.label(
                TextStyle(fontSize: 14, height: 1.2, color: c.inkOn(c.sticker)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A photo message still uploading (CHAT-3, CHAT-4): the photos with a
/// progress bar, or Retry and Delete if the upload failed.
class OutgoingPhotosTile extends StatelessWidget {
  const new({
    required this.item,
    required this.onRetry,
    required this.onDiscard,
    this.online = true,
    super.key,
  });

  final OutgoingPhotos item;

  /// False while the chat is offline: the photos wait for the connection.
  final bool online;

  /// Null when trying again could only fail: no Retry then (TEAM-18).
  final VoidCallback? onRetry;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final waiting = !item.failed && (item.waiting || !online);
    // Progress shows in the bubble itself (CHAT-3): a ring over the photos.
    final grid = PhotoGrid(
      count: item.photos.length,
      tile: (i) => LocalPhoto(bytes: item.photos[i].bytes),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.lg, Space.sm, Space.lg, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (item.failed)
            Opacity(opacity: 0.5, child: grid)
          else
            Stack(
              alignment: Alignment.center,
              children: [
                Opacity(opacity: 0.7, child: grid),
                Container(
                  padding: const EdgeInsets.all(Space.sm),
                  decoration: BoxDecoration(
                    color: c.ink.withValues(alpha: 0.6),
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox.square(
                    dimension: 36,
                    child: waiting
                        ? const Icon(AppIcons.cloudOff, color: Colors.white)
                        : CircularProgressIndicator(
                            value: item.progress == 0 ? null : item.progress,
                            color: Colors.white,
                            strokeWidth: 3,
                            semanticsLabel: l10n.photosUploading,
                          ),
                  ),
                ),
              ],
            ),
          if (item.caption.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                item.caption,
                style: ChatText.of(
                  Theme.of(context).textTheme.bodyLarge,
                  mine: true,
                ).copyWith(color: c.textOnPage),
              ),
            ),
          const SizedBox(height: Space.xs),
          if (item.failed || item.waiting)
            Wrap(
              spacing: Space.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                // Offline they wait for the connection and go by themselves;
                // Retry tries now, Delete gives up.
                ReadReceipt(
                  label: item.failed ? l10n.photosFailed : l10n.photosWaiting,
                  sent: false,
                  failed: item.failed,
                ),
                if (onRetry != null)
                  TextButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(AppIcons.retry),
                    label: Text(l10n.retry),
                  ),
                TextButton(onPressed: onDiscard, child: Text(l10n.delete)),
              ],
            )
          else
            Padding(
              padding: const EdgeInsets.only(right: 2),
              child: ReadReceipt(
                label: waiting ? l10n.photosWaiting : l10n.messageSending,
                sent: false,
              ),
            ),
        ],
      ),
    );
  }
}

/// A text message not on the server yet (CHAT-4): "Sending…" while it waits
/// its turn (offline, until the connection returns), or "Not sent" with
/// Retry and Delete if the server refused it.
class OutgoingTextTile extends StatelessWidget {
  const new({
    required this.item,
    required this.onRetry,
    required this.onDiscard,
    this.bubbleColor,
    super.key,
  });

  final OutgoingText item;

  /// My bubbles' color from the team's chat look (CHAT-18), as on the
  /// messages already sent; null uses the brand color.
  final Color? bubbleColor;

  /// Null when trying again could only fail: no Retry then (TEAM-18).
  final VoidCallback? onRetry;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final c = GumdropColors.of(context);
    final custom = bubbleColor;
    final background = custom ?? c.you.face;
    final foreground = custom == null
        ? c.inkOn(c.you)
        : bubbleTextOn(c, custom);
    return Padding(
      // As a sent balloon of mine (MessageTile), with room for its tail.
      padding: const EdgeInsets.fromLTRB(Space.lg, 2, 24, Space.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Opacity(
            opacity: item.failed ? 0.6 : 0.8,
            // As a sent balloon of mine (MessageTile): fitted to its text.
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: background,
                shape: BalloonBorder(
                  tail: BalloonTail.right,
                  highlight: Candy.highlightOn(background),
                  side: BorderSide(color: c.ink, width: InkLine.width),
                ),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: bubbleMaxWidth(context),
                  minHeight: kMinInteractiveDimension,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 11),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Text(
                      item.text,
                      textWidthBasis: TextWidthBasis.longestLine,
                      style: ChatText.of(
                        theme.textTheme.bodyLarge?.copyWith(color: foreground),
                        mine: true,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (item.failed)
            Wrap(
              spacing: Space.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ReadReceipt(
                  label: l10n.messageNotSent,
                  sent: false,
                  failed: true,
                ),
                if (onRetry != null)
                  TextButton(onPressed: onRetry, child: Text(l10n.retry)),
                TextButton(onPressed: onDiscard, child: Text(l10n.delete)),
              ],
            )
          else
            Padding(
              padding: const EdgeInsets.only(top: 5, right: 2),
              child: ReadReceipt(label: l10n.messageSending, sent: false),
            ),
        ],
      ),
    );
  }
}

/// The app an imported message came from, by name (IMPORT-9).
String _appName(String source) => switch (source) {
  'groupme' => 'GroupMe',
  _ => source,
};
