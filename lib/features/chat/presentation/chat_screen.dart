import 'dart:async';
import 'dart:math' as math;

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/color_math.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/gumdrop_style.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/photo_picker.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/core/services/time_zones.dart';
import 'package:battleplan/core/widgets/camo.dart';
import 'package:battleplan/core/widgets/empty_state.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/core/widgets/skeleton.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/core/widgets/viewer_zone.dart';
import 'package:battleplan/features/admin/admin.dart';
import 'package:battleplan/features/admin/application/providers.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/chat/application/providers.dart';
import 'package:battleplan/features/chat/domain/mentions.dart';
import 'package:battleplan/features/chat/domain/message.dart';
import 'package:battleplan/features/chat/domain/seen_by.dart';
import 'package:battleplan/features/chat/presentation/chat_search_screen.dart'
    show ChatSearchButton, openChatSearch;
import 'package:battleplan/features/chat/presentation/composer.dart';
import 'package:battleplan/features/chat/presentation/message_tile.dart';
import 'package:battleplan/features/chat/presentation/photo_tray.dart';
import 'package:battleplan/features/chat/presentation/quote_block.dart';
import 'package:battleplan/features/chat/presentation/sprinkles.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/application/team_setup.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/team_setup.dart';
import 'package:battleplan/features/groups/groups.dart';
import 'package:battleplan/features/players/players.dart';
import 'package:battleplan/features/polls/polls.dart';
import 'package:battleplan/features/safety/application/providers.dart';
import 'package:battleplan/features/safety/safety.dart';
import 'package:battleplan/features/schedule/application/next_up.dart';
import 'package:battleplan/features/schedule/schedule.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Messages from one person within this long of each other share a header.
const _groupGap = Duration(minutes: 5);

/// The team chat (CHAT-1, CHAT-2): newest at the bottom, 50 at a time, with
/// older pages loading as you scroll up, date separators, and messages
/// grouped by sender. A direct conversation (CHAT-19) uses it too, without
/// what's a team's: polls, announcements, @mentions, pins, and the chat
/// look.
class ChatScreen extends ConsumerStatefulWidget {
  const new({
    required this.groupId,
    this.initialMessageId,
    this.initialMessageAt,
    super.key,
  });

  final GroupId groupId;

  /// Opens scrolled to this message, briefly highlighted, instead of at the
  /// first unread one (a notification tap, NOTIF-6; a search result,
  /// CHAT-20).
  final String? initialMessageId;

  /// When [initialMessageId] was sent, if known (a search result): one older
  /// than everything loaded opens the chat there, in one page.
  final DateTime? initialMessageAt;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _scroll = ScrollController();

  /// The list's two halves meet here (CHAT-1): older messages grow up from
  /// it, newer ones down, so loading either never moves what's on screen.
  final GlobalKey _centerKey = GlobalKey();
  final GlobalKey _listKey = GlobalKey();

  /// Messages after this time sit below the center: the unread ones when
  /// the chat opened with some, else ones that arrive while it's open.
  DateTime? _split;

  /// The message the next send replies to (CHAT-13).
  Message? _replyTo;

  /// An admin is writing an announcement (CHAT-15).
  bool _announcing = false;

  /// Keys for message rows, so a tapped quote can scroll to its original.
  final Map<String, GlobalKey> _rowKeys = {};

  /// The message just jumped to, briefly highlighted.
  String? _highlighted;
  Timer? _unhighlight;

  GlobalKey _keyFor(String id) => _rowKeys.putIfAbsent(id, GlobalKey.new);

  /// The read marker when the chat opened: messages after it get the
  /// "New messages" divider for as long as the screen is open (CHAT-9).
  DateTime? _openedReadAt;
  bool _openedMarkerTaken = false;

  /// Set once someone types @: the team's names are read then (CHAT-14).
  bool _mentionsWanted = false;

  /// The setup card once it said the team is ready (TEAM-1, #3). Showing
  /// "Hornets is ready" puts the card away for good, so it's saved as
  /// closed at once, and this keeps it on screen until Done or until the
  /// chat is left.
  TeamSetup? _readySetup;

  /// The card's X or Done was pressed: it goes at once, before the save
  /// comes back.
  bool _setupClosed = false;

  /// True once the chat has opened at the first unread message.
  bool _positioned = false;

  /// The chat opened on a page from the offline cache with nothing unread
  /// in it: the server's first page may still bring unread messages, and
  /// then it opens at the first of them after all (CHAT-1).
  bool _openedFromCache = false;

  /// Whether the newest messages are on screen.
  bool _atBottom = true;

  /// Whether the list is scrolled all the way down, so it stays there as
  /// messages arrive.
  bool _stick = true;

  /// Where the list was put to open at the first unread message, until
  /// anything else moves it. Game cards, polls, and photos fill in after
  /// it opens, so it's put there again as they do (CHAT-1): with them in,
  /// all the unread messages may no longer fit, and the bottom it opened
  /// at is no place to stay.
  double? _heldAt;

  /// The bottom of the list. Scroll offsets grow upward from where the two
  /// halves meet, so newer messages are at negative offsets.
  double get _bottom => _scroll.position.minScrollExtent;

  /// The first unread message near the top, or the bottom if all of them
  /// fit on screen.
  double get _firstUnreadOffset {
    final p = _scroll.position;
    return math.max(p.minScrollExtent, -p.viewportDimension * 0.85);
  }

  /// Keeps the list at the first unread message while that holds, as
  /// what's in it changes size.
  void _keepHeld() {
    if (_heldAt == null || !mounted || !_scroll.hasClients) return;
    final at = _firstUnreadOffset;
    if (_scroll.offset == at) return;
    _heldAt = at;
    _scroll.jumpTo(at);
  }

  /// Scrolls to [messageId], loading older pages first if needed (CHAT-13).
  /// A search result comes with its time, [at] (CHAT-20): one older than
  /// everything loaded opens the chat there instead, below the center as a
  /// first unread message is, so a result from last season costs a page,
  /// not a season of pages.
  Future<void> _jumpTo(String messageId, {DateTime? at}) async {
    _heldAt = null;
    final controller = ref.read(chatMessagesProvider(widget.groupId).notifier);
    if (at != null && _olderThanLoaded(messageId, at)) {
      final split = at.subtract(const Duration(milliseconds: 1));
      if (await controller.anchorAt(split)) {
        if (!mounted) return;
        setState(() => _split = split);
        _stick = false;
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted) return;
        if (_scroll.hasClients) _scroll.jumpTo(_firstUnreadOffset);
        await _scrollToRow(messageId, alignment: 0.5, highlight: true);
        return;
      }
      // Couldn't read that page (offline): page toward it from what's here.
      if (!mounted) return;
    }
    final found = await controller.loadUntil(messageId);
    if (!found || !mounted) return;
    await _scrollToRow(messageId, alignment: 0.5, highlight: true);
  }

  /// Whether [messageId], sent at [at], isn't loaded and is older than
  /// every message that is.
  bool _olderThanLoaded(String messageId, DateTime at) {
    final messages = ref.read(chatMessagesProvider(widget.groupId)).messages;
    if (messages.any((m) => m.id == messageId)) return false;
    final oldest = messages
        .where((m) => !m.pending && m.createdAt != null)
        .lastOrNull
        ?.createdAt;
    return oldest == null || at.isBefore(oldest);
  }

  /// Rows are built lazily, so step toward older messages until the row
  /// exists, then bring it to [alignment] of the screen.
  Future<void> _scrollToRow(
    String messageId, {
    required double alignment,
    bool highlight = false,
  }) async {
    // Below the center, step down toward it; above, step up.
    final at = ref
        .read(chatMessagesProvider(widget.groupId))
        .messages
        .where((m) => m.id == messageId)
        .firstOrNull
        ?.createdAt;
    final split = _split;
    final down = at != null && split != null && at.isAfter(split);
    // Motion tokens, still when the system reduces motion (SPEC §7.3).
    final duration = highlight
        ? Motion.of(context, Motion.slow)
        : Duration.zero;
    for (var i = 0; i < 200 && mounted; i++) {
      await WidgetsBinding.instance.endOfFrame;
      if (!_scroll.hasClients) continue;
      final row = _rowKeys[messageId]?.currentContext;
      if (row != null && row.mounted) {
        await Scrollable.ensureVisible(
          row,
          alignment: alignment,
          duration: duration,
          curve: Motion.curve,
        );
        if (!highlight || !mounted) return;
        setState(() => _highlighted = messageId);
        _unhighlight?.cancel();
        _unhighlight = Timer(const Duration(milliseconds: 1500), () {
          if (mounted) setState(() => _highlighted = null);
        });
        return;
      }
      final p = _scroll.position;
      if (down
          ? p.pixels <= p.minScrollExtent
          : p.pixels >= p.maxScrollExtent) {
        return;
      }
      final step = p.viewportDimension * 0.8 * (down ? -1 : 1);
      _scroll.jumpTo(
        (p.pixels + step).clamp(p.minScrollExtent, p.maxScrollExtent),
      );
    }
  }

  /// Photos pasted or dropped on the web page (SPEC §4.2), and whether
  /// files are being dragged over it.
  StreamSubscription<List<PickedPhoto>>? _drops;
  StreamSubscription<bool>? _drags;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    _scroll
      ..addListener(_maybeLoadOlder)
      ..addListener(_trackBottom);
    final drops = ref.read(photoDropsProvider);
    _drops = drops.photos.listen(_onDropped);
    _drags = drops.dragging.listen((on) {
      if (mounted && on != _dragging) setState(() => _dragging = on);
    });
  }

  /// Whether this chat is the one on screen and can take photos: its tab
  /// showing, nothing covering it, and someone who can post.
  bool get _takesDrops {
    if (!mounted || !TickerMode.valuesOf(context).enabled) return false;
    if (!(ModalRoute.isCurrentOf(context) ?? true)) return false;
    if (ref.read(viewingAsSuperAdminProvider(widget.groupId))) return false;
    final group = ref.read(groupProvider(widget.groupId)).value;
    // No composer in a conversation while private messages are off (#206).
    if (group != null &&
        group.isDirect &&
        ref.read(switchedOffProvider(KillSwitch.privateMessages))) {
      return false;
    }
    // Nor for a read-only member (TEAM-18).
    if (ref.read(readOnlyHereProvider(widget.groupId))) return false;
    return group != null && !group.isArchived && !_blockedOther(group);
  }

  /// In a direct conversation, whether I blocked the other person, so I
  /// can't message them (SAFE-2).
  bool _blockedOther(Group group) {
    if (!group.isDirect) return false;
    final other = group.otherThan(ref.read(authUserProvider).value?.uid);
    return other != null && ref.read(blockedIdsProvider).contains(other);
  }

  /// Storage is full (STORE-4): the team's notice, or a conversation's.
  void _showFull() {
    final group = ref.read(groupProvider(widget.groupId)).value;
    if (group?.isDirect ?? false) {
      showAppSnackBar(context, AppLocalizations.of(context).directStorageFull);
    } else {
      showStorageFull(context);
    }
  }

  /// Pasted or dropped photos (CHAT-2) wait in the tray as picked ones do
  /// (CHAT-3, #26), within the upload limit and not into full storage
  /// (STORE-4).
  void _onDropped(List<PickedPhoto> photos) {
    if (!_takesDrops) return;
    unawaited(_addToTray(photos));
  }

  @override
  void didUpdateWidget(ChatScreen old) {
    super.didUpdateWidget(old);
    // Another notification or search result for this chat while it's open.
    final target = widget.initialMessageId;
    if (target != null && target != old.initialMessageId && _positioned) {
      // After this frame: jumping loads older pages, which changes
      // providers, and that can't happen while the tree is building.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_jumpTo(target, at: widget.initialMessageAt));
        }
      });
    }
  }

  void _trackBottom() {
    // Moved by anything but keeping the first unread in place: the person
    // scrolled, sent, or jumped, so the list's place is theirs again.
    final held = _heldAt;
    if (held != null && (_scroll.offset - held).abs() > 0.5) _heldAt = null;
    _stick = _heldAt == null && _scroll.position.pixels <= _bottom + 2;
    final atBottom = _scroll.position.pixels < _bottom + 150;
    if (atBottom != _atBottom) setState(() => _atBottom = atBottom);
    _markRead();
  }

  /// Messages count as read once they're on screen, while this tab is the
  /// one showing and the app is in front (CHAT-9): all of them with the
  /// newest on screen, else up to the newest one showing.
  void _markRead() {
    if (!mounted || !TickerMode.valuesOf(context).enabled) return;
    // A super admin viewing the team has no read marker (ADMIN-3).
    if (ref.read(viewingAsSuperAdminProvider(widget.groupId))) return;
    final life = WidgetsBinding.instance.lifecycleState;
    if (life != null && life != AppLifecycleState.resumed) return;
    final chat = ref.read(chatMessagesProvider(widget.groupId));
    final controller = ref.read(chatMessagesProvider(widget.groupId).notifier);
    if (_atBottom && chat.gapAfter == null) {
      unawaited(controller.markRead().catchError((Object _) {}));
      return;
    }
    final upTo = _newestOnScreen(chat.messages);
    if (upTo == null) return;
    unawaited(controller.markRead(upTo: upTo).catchError((Object _) {}));
  }

  /// When the newest message whose bottom edge is on screen was sent, or
  /// null if none newer than the read marker is.
  DateTime? _newestOnScreen(List<Message> messages) {
    final list = _listKey.currentContext?.findRenderObject();
    if (list is! RenderBox || !list.attached || !list.hasSize) return null;
    final top = list.localToGlobal(Offset.zero).dy;
    final bottom = top + list.size.height;
    final read = ref.read(myMembershipProvider(widget.groupId))?.lastReadAt;
    for (final m in messages) {
      final at = m.createdAt;
      if (m.pending || at == null) continue;
      if (read != null && !at.isAfter(read)) return null;
      final row = _rowKeys[m.id]?.currentContext?.findRenderObject();
      if (row is! RenderBox || !row.attached || !row.hasSize) continue;
      final end = row.localToGlobal(Offset.zero).dy + row.size.height;
      if (end > top && end <= bottom + 1) return at;
    }
    return null;
  }

  /// Opens at the message a notification named (NOTIF-6), or else at the
  /// first unread message (CHAT-1, CHAT-9), or else at the bottom.
  void _open(ChatState chat, String? me) {
    _positioned = true;
    final read = _openedReadAt;
    final unread = _hasUnread(chat, me);
    if (unread) {
      _split = read;
    } else {
      _split =
          chat.messages.where((m) => !m.pending).firstOrNull?.createdAt ??
          DateTime.fromMillisecondsSinceEpoch(0);
      _openedFromCache = !chat.online;
    }
    final target = widget.initialMessageId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (unread) _toFirstUnread(scroll: target == null);
      if (target != null) {
        unawaited(_jumpTo(target, at: widget.initialMessageAt));
      }
    });
  }

  /// Whether [chat] has messages from others after the read marker the
  /// chat opened with.
  bool _hasUnread(ChatState chat, String? me) {
    final read = _openedReadAt;
    return read != null &&
        chat.messages.any(
          (m) =>
              m.authorId != me &&
              !m.pending &&
              !m.isSystem &&
              (m.createdAt?.isAfter(read) ?? false),
        );
  }

  /// The chat opened on the offline cache with nothing unread (bootstrap
  /// keeps a cache, so a reopened chat's first page is the one seen last
  /// time). Once the server's first page is in, open at the first unread
  /// message after all, unless the person has scrolled or a notification
  /// named a message.
  void _reopenFromServer(ChatState chat, String? me) {
    _openedFromCache = false;
    final read = _openedReadAt;
    if (read == null || !_stick || widget.initialMessageId != null) return;
    if (!_hasUnread(chat, me)) return;
    _split = read;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _toFirstUnread();
    });
  }

  /// Unread messages go below the center, the first of them at it. More
  /// than the newest page holds load from the read marker on (openAt).
  /// With [scroll], the first of them is brought on screen.
  void _toFirstUnread({bool scroll = true}) {
    final read = _openedReadAt;
    if (read == null) return;
    final controller = ref.read(chatMessagesProvider(widget.groupId).notifier);
    unawaited(controller.openAt(read).catchError((_) {}));
    if (!scroll || !_scroll.hasClients) return;
    _stick = false;
    final at = _firstUnreadOffset;
    _heldAt = at;
    _scroll.jumpTo(at);
  }

  void _loadOlder() => unawaited(
    ref
        .read(chatMessagesProvider(widget.groupId).notifier)
        .loadOlder()
        .catchError((Object _) {}),
  );

  void _loadNewer() => unawaited(
    ref
        .read(chatMessagesProvider(widget.groupId).notifier)
        .loadNewer()
        .catchError((Object _) {}),
  );

  /// After sending, show the bottom, where the new message is.
  void _scrollToBottomSoon() {
    _heldAt = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) _scroll.jumpTo(_bottom);
    });
  }

  /// Down to the newest messages ("↓ 12 new", "Newest messages").
  void _toBottom() {
    _heldAt = null;
    final moved = Motion.reduced(context)
        ? Future<void>.sync(() => _scroll.jumpTo(_bottom))
        : _scroll.animateTo(
            _bottom,
            duration: Motion.slow,
            curve: Motion.curve,
          );
    unawaited(moved.then((_) => _settleAtBottom()));
  }

  /// Rows lay out as the list moves past them, so the bottom it aimed for
  /// can move further down on the way, far more over a long way (from a
  /// search result, CHAT-20): lands on where it is now.
  Future<void> _settleAtBottom() async {
    for (var i = 0; i < 10 && mounted && _scroll.hasClients; i++) {
      if (_scroll.offset == _bottom) return;
      _scroll.jumpTo(_bottom);
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  @override
  void dispose() {
    unawaited(_drops?.cancel());
    unawaited(_drags?.cancel());
    _unhighlight?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  /// Older messages are toward the max scroll extent (upward).
  void _maybeLoadOlder() {
    final p = _scroll.position;
    if (p.pixels >= p.maxScrollExtent - 600) {
      unawaited(
        ref
            .read(chatMessagesProvider(widget.groupId).notifier)
            .loadOlder()
            .catchError((Object _) {}),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final chat = ref.watch(chatMessagesProvider(widget.groupId));
    final me = ref.watch(authUserProvider).value?.uid;
    // Only the team's fields the chat shows: the team document changes
    // with every message and upload, which mustn't rebuild the chat.
    final group = ref.watch(
      groupProvider(widget.groupId).select((v) {
        final g = v.value;
        final other = (g?.isDirect ?? false) ? g?.otherThan(me) : null;
        return (
          name: g?.name ?? '',
          archived: g?.isArchived ?? false,
          direct: g?.isDirect ?? false,
          otherUid: other,
          otherName: other == null ? '' : g?.people[other]?.name ?? '',
          look: g?.chatTheme,
          // "Team color" as the team's color now, so a new team color
          // repaints the bubbles (#34).
          bubble: g?.bubbleColorToDraw,
          storageFull: g?.storageFull ?? false,
          membersCanCreatePolls: g?.settings.membersCanCreatePolls ?? false,
          nextSeasonId: g?.nextSeasonId,
          // Nobody else on it yet: the empty chat's Invite (#3).
          alone: (g?.memberCount ?? 0) <= 1,
          isGroup: g?.isGroup ?? false,
        );
      }),
    );
    final archived = group.archived;
    // A direct conversation (CHAT-19): the other person, and whether I
    // blocked them, which stops me messaging them (SAFE-2).
    final direct = group.direct;
    final otherUid = group.otherUid;
    final otherName = group.otherName;
    final blockedOther =
        otherUid != null && ref.watch(blockedIdsProvider).contains(otherUid);
    // A super admin viewing the team reads it and moderates, nothing more
    // (ADMIN-3): no composer, replies, or reactions.
    final viewing = ref.watch(viewingAsSuperAdminProvider(widget.groupId));
    // A read-only member (TEAM-18) reads the chat and posts nothing in it.
    final readOnly = ref.watch(readOnlyHereProvider(widget.groupId));
    // Kill switches a super admin turned on (#206): no messages in a
    // direct conversation, and no photos anywhere, for now.
    final privateOff =
        direct && ref.watch(switchedOffProvider(KillSwitch.privateMessages));
    final uploadsOff = ref.watch(switchedOffProvider(KillSwitch.uploads));
    // The team's chat look (CHAT-18): my bubble color and the background.
    // No color chosen means the theme's "you" color (coral), so changing
    // only the background never changes the bubbles;
    // a team with neither has a plain chat.
    final look = group.look;
    // A candy color (Chat look) is drawn in this theme's shade of it.
    final bubbleColor = chatBubbleColor(
      GumdropColors.of(context),
      group.bubble,
    );
    // Full storage stops photos, not text (STORE-4).
    final storageFull = group.storageFull;
    final messages = chat.messages;
    final controller = ref.read(chatMessagesProvider(widget.groupId).notifier);
    final picker = ref.watch(photoPickerProvider);
    // Photos waiting above the box for Send (CHAT-3, #26).
    final tray = ref.watch(photoTrayProvider(widget.groupId));
    // Nobody to @mention in a conversation for two. The team's names are
    // read once someone types @ (CHAT-14), not kept live.
    final candidates = direct || !_mentionsWanted
        ? const <MentionCandidate>[]
        : ref.watch(mentionCandidatesProvider(widget.groupId));
    final byId = {for (final m in messages) m.id: m};
    // Only what the chat shows of my membership: whether I'm on it, an
    // admin, and my read marker.
    final membership = ref.watch(
      myMembershipProvider(widget.groupId).select(
        (m) =>
            m == null ? null : (isAdmin: m.isAdmin, lastReadAt: m.lastReadAt),
      ),
    );
    // Team admins, and super admins on the team (§3): @everyone,
    // announcements, and polls. Nobody is one in a conversation.
    final isAdmin =
        !direct &&
        ((membership?.isAdmin ?? false) ||
            (ref.watch(authUserProvider).value?.isSuperAdmin ?? false));
    // A new team's setup card, for its admins (TEAM-1, #3): at the top of
    // the history, in the empty chat's place while the chat is empty.
    final liveSetup = direct || _setupClosed
        ? null
        : ref.watch(teamSetupProvider(widget.groupId));
    if (liveSetup != null && liveSetup.ready && _readySetup == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _readySetup != null) return;
        setState(() => _readySetup = liveSetup);
        unawaited(closeTeamSetup(ref, widget.groupId));
      });
    }
    final setup = _setupClosed ? null : liveSetup ?? _readySetup;
    Widget? setupCard;
    if (setup != null) {
      setupCard = TeamSetupCardSlot(
        child: TeamSetupCard(
          groupId: widget.groupId,
          setup: setup,
          onClose: () {
            setState(() => _setupClosed = true);
            unawaited(closeTeamSetup(ref, widget.groupId));
          },
        ),
      );
    }
    // The bar at the top, newest pin first (CHAT-15).
    final pinnedIds = ref.watch(pinnedMessageIdsProvider(widget.groupId));
    // Who's seen an announcement or a pinned message (#50): shown to the
    // team's admins and to its author, under the message. The roster's
    // read markers are read once, and only while one of those is loaded.
    bool showsSeen(Message m) =>
        !direct &&
        !viewing &&
        ((membership?.isAdmin ?? false) || m.authorId == me) &&
        showsSeenBy(m, pinned: pinnedIds.contains(m.id));
    final seenRoster = messages.any(showsSeen)
        ? ref.watch(seenRosterProvider(widget.groupId)).value
        : null;
    ({int seen, int total})? seenCount(Message m) {
      if (seenRoster == null || !showsSeen(m)) return null;
      final who = seenBy(m, seenRoster, viewer: me);
      final total = who.seen.length + who.unseen.length;
      // Nobody else on the team yet: nothing to count.
      return total == 0 ? null : (seen: who.seen.length, total: total);
    }

    if (!_openedMarkerTaken &&
        !chat.loading &&
        (membership != null || viewing)) {
      _openedMarkerTaken = true;
      _openedReadAt = membership?.lastReadAt;
      _open(chat, me);
    } else if (_openedFromCache && chat.online) {
      _reopenFromServer(chat, me);
    }
    // The oldest loaded message from someone else after the marker gets
    // the "New messages" divider.
    final firstUnreadId = _openedReadAt == null
        ? null
        : messages
              .where(
                (m) =>
                    m.authorId != me &&
                    !m.pending &&
                    !m.isSystem &&
                    (m.createdAt?.isAfter(_openedReadAt!) ?? false),
              )
              .lastOrNull
              ?.id;
    // "↓ 12 new" while scrolled up with messages after the read marker; with
    // some not loaded yet, the team's unread count says how many.
    final readAt = membership?.lastReadAt;
    final loadedNew = messages
        .where(
          (m) =>
              m.authorId != me &&
              !m.isSystem &&
              (readAt == null || (m.createdAt?.isAfter(readAt) ?? false)),
        )
        .length;
    final unread = chat.gapAfter == null
        ? 0
        : ref.watch(unreadCountProvider(widget.groupId)).value ?? 0;
    final newBelow = _atBottom ? 0 : (unread > loadedNew ? unread : loadedNew);
    // Opened at an older message (a search result, CHAT-20) with nothing
    // new below: the button still goes back down to the newest.
    final newestBelow = !_atBottom && newBelow == 0 && chat.gapAfter != null;
    // Stay at the first unread message while that holds, else at the
    // bottom as messages arrive, if that's where the person is.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      if (_heldAt != null) {
        _keepHeld();
      } else if (_stick && _scroll.offset != _bottom) {
        _scroll.jumpTo(_bottom);
      }
      _markRead();
    });
    final shownIds = byId.keys.toSet();
    // Things still on their way, shown below everything, oldest first:
    // uploading photos, then queued or refused texts. A queued text whose
    // local write is already in the chat shows there instead.
    final pending = <Widget>[
      for (final item in chat.outgoing)
        OutgoingPhotosTile(
          item: item,
          online: chat.online,
          // Retrying into full storage would only fail again (STORE-4), and
          // so would anything from a read-only member (TEAM-18).
          onRetry: readOnly
              ? null
              : storageFull
              ? _showFull
              : () => unawaited(
                  controller.retryPhotos(item.id).catchError((_) {}),
                ),
          onDiscard: () => controller.discardPhotos(item.id),
        ),
      for (final q in chat.queued)
        if (!shownIds.contains(q.id))
          OutgoingTextTile(
            item: q,
            bubbleColor: bubbleColor,
            onRetry: readOnly
                ? null
                : () =>
                      unawaited(controller.retryText(q.id).catchError((_) {})),
            onDiscard: () => controller.discardText(q.id),
          ),
      // Polls waiting their turn, shown by their question (POLL-1).
      for (final p in chat.polls)
        if (!shownIds.contains(p.id))
          OutgoingTextTile(
            item: OutgoingText(
              id: p.id,
              text: '${l10n.pollLabel}: ${p.poll.tidy.question}',
              failed: p.failed,
            ),
            bubbleColor: bubbleColor,
            onRetry: readOnly
                ? null
                : () =>
                      unawaited(controller.retryPoll(p.id).catchError((_) {})),
            onDiscard: () => controller.discardPoll(p.id),
          ),
    ];
    // "Sent" stays under my newest message once the server has it, unless
    // something of mine is still on its way; the others show it with their
    // time (CHAT-4).
    final newestMine = messages.where((m) => m.authorId == me).firstOrNull;
    final sentId = pending.isEmpty && newestMine != null && !newestMine.pending
        ? newestMine.id
        : null;

    // Oldest first, to find each message's neighbors across both halves.
    final chrono = messages.reversed.toList();
    final split = _split;
    bool below(Message m) =>
        split != null && (m.createdAt == null || m.createdAt!.isAfter(split));
    final upper = [
      for (final m in messages)
        if (!below(m)) m,
    ];
    final lower = [
      for (final m in chrono)
        if (below(m)) m,
    ];
    final position = {for (final (i, m) in chrono.indexed) m.id: i};

    Widget row(Message m) {
      final i = position[m.id]!;
      final older = i > 0 ? chrono[i - 1] : null;
      final newer = i + 1 < chrono.length ? chrono[i + 1] : null;
      // Across the gap, the next loaded message isn't the next one.
      final afterGap = older != null && older.id == chat.gapAfter;
      final newDay = older == null
          ? chat.reachedStart
          : !_sameDay(older.createdAt, m.createdAt, ViewerZone.of(context));
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (newDay && m.createdAt != null) _DateSeparator(day: m.createdAt!),
          if (m.id == firstUnreadId) const _NewMessagesDivider(),
          MessageTile(
            key: _keyFor(m.id),
            message: m,
            mine: m.authorId == me,
            startsGroup: newDay || afterGap || !_continues(older, m),
            endsGroup:
                newer == null || m.id == chat.gapAfter || !_continues(m, newer),
            showSent: m.id == sentId,
            bubbleColor: bubbleColor,
            highlighted: m.id == _highlighted,
            pinned: pinnedIds.contains(m.id),
            seenBy: seenCount(m),
            // Until the server writes the quote, show it from the
            // original if it's loaded.
            quoted: m.replyToId == null ? null : byId[m.replyToId],
            onReply: archived || viewing || readOnly
                ? null
                : () => setState(() => _replyTo = m),
            onOpenQuote: m.replyToId == null
                ? null
                : () => unawaited(_jumpTo(m.replyToId!)),
          ),
        ],
      );
    }

    Widget list;
    if (chat.loading) {
      list = const SkeletonList();
    } else if (chat.failed) {
      // The live page stopped (CHAT-1): say so, rather than show a chat
      // that no longer updates.
      list = LoadError(
        message: l10n.chatLoadFailed,
        onRetry: () =>
            ref.read(chatMessagesProvider(widget.groupId).notifier).retry(),
      );
    } else if (messages.isEmpty && pending.isEmpty && setupCard != null) {
      // The card in the empty chat's place, right under the header, so
      // there's one Invite on the screen, not two.
      list = ListView(children: [setupCard]);
    } else if (messages.isEmpty && pending.isEmpty) {
      // An admin with nobody else on the team yet is told so, with the
      // way to change it (#3); everyone else is asked to say hi, but for a
      // read-only member, who can't (TEAM-18).
      final onlyMe =
          !direct &&
          !viewing &&
          !archived &&
          group.alone &&
          (membership?.isAdmin ?? false);
      list = EmptyState(
        icon: direct ? AppIcons.directMessage : AppIcons.chat,
        message: direct
            ? l10n.directEmpty(otherName)
            : onlyMe
            ? (group.isGroup ? l10n.chatOnlyYouGroup : l10n.chatOnlyYou)
            : readOnly
            ? l10n.chatEmptyReadOnly
            : l10n.chatEmpty,
        actionLabel: onlyMe ? l10n.inviteMenu : null,
        onAction: onlyMe
            ? () => unawaited(
                context.push(
                  '/g/${widget.groupId.value}/invite',
                  extra: BackLabel(l10n.tabChat),
                ),
              )
            : null,
      );
    } else {
      final scrollView = CustomScrollView(
        key: _listKey,
        controller: _scroll,
        reverse: true,
        // Gumdrop cards (polls, events) are tall: keeping more of the list
        // laid out keeps its length steady, so a fling lands where it
        // should rather than short of the newest messages.
        scrollCacheExtent: const ScrollCacheExtent.pixels(1000),
        center: _centerKey,
        slivers: [
          // Below the center, top to bottom: newer messages (with the gap
          // still to load, if any), then what's on its way.
          SliverPadding(
            padding: const EdgeInsets.only(bottom: Space.xs),
            sliver: SliverList.list(children: pending),
          ),
          SliverList.builder(
            itemCount: lower.length,
            itemBuilder: (context, index) {
              final m = lower[index];
              if (m.id != chat.gapAfter) return row(m);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  row(m),
                  _GapLoader(key: ValueKey(m.id), onShown: _loadNewer),
                ],
              );
            },
          ),
          // Above the center, bottom to top: older messages, then the paging
          // footer at the very top.
          SliverList.builder(
            key: _centerKey,
            itemCount: upper.length + 1,
            itemBuilder: (context, index) {
              if (index < upper.length) return row(upper[index]);
              // Coming into view loads more, even without a scroll (say
              // right after opening at the first unread message). At the
              // start of the history, a new team's setup card (#3), which
              // scrolls away with the oldest messages as the chat fills.
              return chat.reachedStart
                  ? setupCard ?? const SizedBox(height: Space.lg)
                  : _GapLoader(
                      key: ValueKey('older${upper.length}'),
                      onShown: _loadOlder,
                    );
            },
          ),
        ],
      );
      // Cards and photos filling in change the list's size, not where it's
      // scrolled to: keep the first unread message in place. (This comes
      // after scrolling too, which has let go of it by then.)
      list = NotificationListener<ScrollMetricsNotification>(
        onNotification: (_) {
          _keepHeld();
          return false;
        },
        child: scrollView,
      );
    }

    // On the page's dot grid (#85).
    return PageGround(
      child: Column(
        children: [
          // A team's next event and what's pinned, with the search in one of
          // them (CHAT-21, CHAT-15, CHAT-20). A conversation has none of the
          // three: its search is in its header.
          if (!direct)
            _TopRows(
              groupId: widget.groupId,
              pinnedIds: pinnedIds,
              search: !viewing,
              onOpenPin: (id) => unawaited(_jumpTo(id)),
            ),
          // A team's new member who isn't linked to a player yet: how to
          // answer RSVPs (PLAYER-3). Its own widget, so the chat isn't
          // rebuilt by what it watches; it's nothing for everyone else.
          if (!direct && !viewing && !archived)
            PlayerPickCard(groupId: widget.groupId),
          Expanded(
            child: Stack(
              children: [
                if (look != null) Positioned.fill(child: _Backdrop(look: look)),
                list,
                if (newBelow > 0 || newestBelow)
                  Positioned(
                    right: Space.lg,
                    bottom: Space.sm,
                    child: FloatingActionButton.extended(
                      heroTag: null,
                      onPressed: _toBottom,
                      icon: const Icon(AppIcons.arrowDown),
                      label: Text(
                        newBelow > 0
                            ? l10n.newMessagesBelow(newBelow)
                            : l10n.newestMessagesBelow,
                      ),
                    ),
                  ),
                // Files dragged over the page (web): where they'll go.
                if (_dragging &&
                    !viewing &&
                    !archived &&
                    !blockedOther &&
                    !readOnly)
                  Positioned.fill(
                    child: _DropHint(storageFull: storageFull, direct: direct),
                  ),
              ],
            ),
          ),
          if (viewing)
            Padding(
              padding: const EdgeInsets.all(Space.lg),
              child: Text(
                l10n.chatViewingReadOnly,
                textAlign: TextAlign.center,
              ),
            )
          else if (archived)
            Padding(
              padding: const EdgeInsets.all(Space.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // A conversation closes when the other person deletes
                  // their account (CHAT-19).
                  Text(
                    direct ? l10n.directClosed : l10n.chatArchived,
                    textAlign: TextAlign.center,
                  ),
                  if (group.nextSeasonId case final next?) _NextSeason(next),
                ],
              ),
            )
          else if (readOnly)
            // In the composer's place (TEAM-18), so it's plain why there's
            // no box to type in.
            Padding(
              padding: const EdgeInsets.all(Space.lg),
              child: Text(
                group.isGroup
                    ? l10n.chatReadOnlyMemberGroup
                    : l10n.chatReadOnlyMember,
                key: const Key('chat-read-only'),
                textAlign: TextAlign.center,
              ),
            )
          else if (blockedOther)
            Padding(
              padding: const EdgeInsets.all(Space.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.directBlockedByMe(otherName),
                    textAlign: TextAlign.center,
                  ),
                  TextButton(
                    onPressed: () =>
                        unawaited(unblock(context, ref, UserId(otherUid))),
                    child: Text(l10n.unblock),
                  ),
                ],
              ),
            )
          else if (privateOff)
            Padding(
              padding: const EdgeInsets.all(Space.lg),
              child: Text(
                l10n.privateMessagesOffNotice,
                key: const Key('private-messages-off'),
                textAlign: TextAlign.center,
              ),
            )
          else
            Composer(
              groupId: widget.groupId,
              // "Message Thunder…", or the other person's name.
              teamName: direct ? otherName : group.name,
              replyingTo: _replyTo,
              onCancelReply: () => setState(() => _replyTo = null),
              mentionCandidates: candidates,
              onMentionTyped: direct || _mentionsWanted
                  ? null
                  : () => setState(() => _mentionsWanted = true),
              // @everyone is for admins (CHAT-14).
              canMentionEveryone: isAdmin,
              onAnnounce: isAdmin
                  ? () => setState(() => _announcing = true)
                  : null,
              announcing: _announcing && isAdmin,
              onCancelAnnouncement: () => setState(() => _announcing = false),
              onSend: (text) {
                // Photos waiting: they go, the text as their caption (#26).
                if (tray.isNotEmpty) {
                  _sendTray(text, controller);
                  return;
                }
                // Whom it names, from the names in the text (CHAT-14).
                final named = mentionsIn(
                  text,
                  candidates,
                  canMentionEveryone: isAdmin,
                );
                unawaited(
                  controller.send(
                    text,
                    replyToId: _replyTo?.id,
                    mentions: named.uids,
                    mentionNames: {
                      for (final c in candidates)
                        if (named.uids.contains(c.uid)) c.uid: c.name,
                    },
                    mentionsEveryone: named.everyone,
                    announcement: _announcing && isAdmin,
                  ),
                );
                setState(() {
                  _replyTo = null;
                  _announcing = false;
                });
                _scrollToBottomSoon();
              },
              onPickPhotos: () => unawaited(_pickPhotos(picker)),
              onTakePhoto: picker.canUseCamera
                  ? () => unawaited(_takePhoto(picker))
                  : null,
              // What's waiting to go (#26); the box's text is its caption.
              hasAttachments: tray.isNotEmpty,
              tray: tray.isEmpty
                  ? null
                  : PhotoTrayStrip(
                      photos: tray,
                      onRemove: ref
                          .read(photoTrayProvider(widget.groupId).notifier)
                          .remove,
                      onAddMore: storageFull || uploadsOff
                          ? null
                          : () => unawaited(_pickPhotos(picker)),
                    ),
              // Polls (POLL-1) for admins, and for members if the team allows
              // it (TEAM-5). Full storage doesn't stop them (STORE-4).
              onCreatePoll: !direct && (isAdmin || group.membersCanCreatePolls)
                  ? () => unawaited(_createPoll(controller))
                  : null,
              onAttachBlocked: storageFull
                  ? _showFull
                  : uploadsOff
                  ? () {
                      switchAllows(context, ref, KillSwitch.uploads);
                    }
                  : null,
            ),
        ],
      ),
    );
  }
}

extension on _ChatScreenState {
  /// Storage filled up while the picker was open: say so instead of
  /// uploading into a refusal (STORE-4).
  bool _fullAfterPicking() {
    final full =
        ref.read(groupProvider(widget.groupId)).value?.storageFull ?? false;
    if (full && mounted) _showFull();
    return full;
  }

  /// The photos within the upload limit (ADMIN-7). A bigger one is left
  /// out, with a message saying so.
  List<PickedPhoto> _withinLimit(List<PickedPhoto> photos) {
    final max = ref.read(maxUploadBytesProvider);
    final big = photos.where((p) => p.bytes.length > max).firstOrNull;
    if (big != null && mounted) mayUpload(context, ref, big.bytes.length);
    return [
      for (final p in photos)
        if (p.bytes.length <= max) p,
    ];
  }

  Future<void> _pickPhotos(PhotoPicker picker) {
    final room = ref.read(photoTrayProvider(widget.groupId).notifier).room;
    return _addToTray(picker.pickChatPhotos(limit: math.max(1, room)));
  }

  /// Picked, taken, pasted, or dropped photos wait in the tray above the
  /// box (CHAT-3, #26), uploading meanwhile, until Send: nothing reaches
  /// the team before. Up to 10 in a message; more say so.
  Future<void> _addToTray(FutureOr<List<PickedPhoto>> picked) async {
    // Dropped or pasted while uploads are off (#206): said so, not sent.
    if (!switchAllows(context, ref, KillSwitch.uploads)) return;
    final photos = _withinLimit(await picked);
    if (photos.isEmpty || !mounted || _fullAfterPicking()) return;
    final left = ref.read(photoTrayProvider(widget.groupId).notifier).add([
      for (final p in photos) (bytes: p.bytes, contentType: p.contentType),
    ]);
    if (left > 0 && mounted) {
      showAppSnackBar(context, AppLocalizations.of(context).trayFull);
    }
  }

  /// Sends the tray's photos as one message, [caption] with them (#26).
  void _sendTray(String caption, ChatMessages controller) {
    final prepared = ref
        .read(photoTrayProvider(widget.groupId).notifier)
        .take();
    if (prepared == null) return;
    unawaited(
      controller
          .sendPhotos(prepared.photos, caption: caption, prepared: prepared)
          .catchError((Object _) {}),
    );
    _scrollToBottomSoon();
  }

  Future<void> _createPoll(ChatMessages controller) async {
    // One vote per player is offered only where there are players (#96).
    final poll = await showCreatePoll(
      context,
      players:
          ref.read(groupProvider(widget.groupId)).value?.hasPlayers ?? false,
    );
    if (poll == null || !mounted) return;
    final l10n = AppLocalizations.of(context);
    await controller.sendPoll(poll).catchError((Object _) {
      if (mounted) showAppSnackBar(context, l10n.pollSendFailed);
    });
  }

  Future<void> _takePhoto(PhotoPicker picker) async {
    final p = await picker.takeChatPhoto();
    if (p == null) return;
    await _addToTray([p]);
  }
}

/// Whether [a] and [b] fall on the same day in the viewer's [zone] (SET-7).
bool _sameDay(DateTime? a, DateTime? b, String? zone) {
  if (a == null || b == null) return true;
  final x = wallClockIn(zone, a);
  final y = wallClockIn(zone, b);
  return x.year == y.year && x.month == y.month && x.day == y.day;
}

/// Whether [next] continues [prev]'s group: same sender, within 5 minutes.
bool _continues(Message? prev, Message next) {
  if (prev == null || prev.isSystem || next.isSystem) return false;
  if (prev.authorId != next.authorId) return false;
  final a = prev.createdAt;
  final b = next.createdAt;
  return a == null || b == null || b.difference(a).abs() <= _groupGap;
}

/// "Today", "Yesterday", or "Mon, Oct 6" (CHAT-1).
String dayLabel(AppLocalizations l10n, DateTime day, DateTime now) {
  // UTC dates, so a day that's 23 hours long here still counts as one.
  final d = DateTime.utc(day.year, day.month, day.day);
  final today = DateTime.utc(now.year, now.month, now.day);
  final diff = today.difference(d).inDays;
  if (diff == 0) return l10n.today;
  if (diff == 1) return l10n.yesterday;
  return d.year == today.year
      ? DateFormat.MMMEd(l10n.localeName).format(d)
      : DateFormat.yMMMEd(l10n.localeName).format(d);
}

/// How much of the page color covers a Chat look's sprinkles or photo
/// (CHAT-18), since others' messages sit right on it: the least, in steps
/// of 0.02, that keeps the scheme's text and muted text (names, times) at
/// 4.5:1 (WCAG AA) over the worst that can be under a letter: any sprinkle,
/// or a photo's white or black. A photo is never covered less than 0.78,
/// so it stays a quiet background.
double chatBackdropScrim(GumdropColors c, {required bool photo}) {
  final under = photo
      ? const [Color(0xFFFFFFFF), Color(0xFF000000)]
      : [
          for (final candy in Sprinkles.paletteOf(c))
            Color.alphaBlend(
              candy.withValues(alpha: Sprinkles.opacity),
              c.page,
            ),
        ];
  bool readable(double scrim) {
    for (final u in under) {
      final ground = Color.alphaBlend(c.page.withValues(alpha: scrim), u);
      final muted = Color.alphaBlend(c.textMutedOnPage, ground);
      if (ColorMath.contrast(c.textOnPage, ground) < 4.5 ||
          ColorMath.contrast(muted, ground) < 4.5) {
        return false;
      }
    }
    return true;
  }

  for (var step = photo ? 39 : 0; step < 50; step++) {
    if (readable(step / 50)) return step / 50;
  }
  return 1;
}

/// The team's chat background (CHAT-18): the page color, or the sprinkles
/// or a photo under a page-colored scrim (chatBackdropScrim) so messages
/// stay readable.
class _Backdrop extends ConsumerWidget {
  const new({required this.look});

  final ChatTheme look;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = GumdropColors.of(context);
    switch (look.background) {
      case ChatBackground.plain:
        return const SizedBox.shrink();
      case ChatBackground.pattern:
        return Stack(
          fit: StackFit.expand,
          children: [
            Sprinkles(colors: c),
            ColoredBox(
              color: c.page.withValues(
                alpha: chatBackdropScrim(c, photo: false),
              ),
            ),
          ],
        );
      case ChatBackground.photo:
        final path = look.backgroundPath;
        final url = path == null
            ? null
            : ref.watch(teamPhotoUrlProvider(path)).value;
        if (url == null) return const SizedBox.shrink();
        return Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              url,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
            ColoredBox(
              color: c.page.withValues(
                alpha: chatBackdropScrim(c, photo: true),
              ),
            ),
          ],
        );
    }
  }
}

/// The rows at the top of a team's chat: its next event (CHAT-21), then
/// what's pinned (CHAT-15). The search (CHAT-20) is an icon at the end of the
/// pinned row, or of Next up's when nothing is pinned (#223), and has a row
/// of its own, "Search Thunder", only where there's neither. Its own widget,
/// so an event coming or going doesn't rebuild the chat.
class _TopRows extends ConsumerWidget {
  const new({
    required this.groupId,
    required this.pinnedIds,
    required this.search,
    required this.onOpenPin,
  });

  final GroupId groupId;
  final List<String> pinnedIds;

  /// Whether there's a search: not for a super admin viewing the team.
  final bool search;
  final void Function(String messageId) onOpenPin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pinned = pinnedIds.isNotEmpty;
    final alone = search && !pinned;
    // Whether the team has a next event; null until that's known.
    final next = !alone
        ? null
        : ref.watch(
            nextUpProvider(groupId).select(
              (n) => n.isLoading && !n.hasValue ? null : n.value != null,
            ),
          );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        NextUpStrip(
          groupId: groupId,
          search: alone ? ChatSearchButton(groupId: groupId) : null,
        ),
        if (pinned)
          _PinnedRow(
            groupId: groupId,
            ids: pinnedIds,
            search: search,
            onOpen: onOpenPin,
          )
        else if (alone && next != true)
          _SearchRow(groupId: groupId, quiet: next == null),
      ],
    );
  }
}

/// The search's own row, 48 tall, where the chat has no next event and
/// nothing pinned to put it beside (CHAT-20): "Search Thunder". While it
/// isn't known yet whether there's an event ([quiet]) it's only the icon,
/// where Next up will have it, so its words don't show for a moment and go.
class _SearchRow extends ConsumerWidget {
  const new({required this.groupId, required this.quiet});

  final GroupId groupId;
  final bool quiet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final gutter = Space.gutter(MediaQuery.sizeOf(context).width);
    if (quiet) {
      return _TopRow(
        child: Padding(
          padding: EdgeInsets.only(right: gutter - 12),
          child: Align(
            alignment: Alignment.centerRight,
            heightFactor: 1,
            child: ChatSearchButton(groupId: groupId),
          ),
        ),
      );
    }
    void search() => openChatSearch(context, groupId, direct: false);
    final name =
        ref.watch(groupProvider(groupId).select((g) => g.value?.name)) ?? '';
    return _TopRow(
      child: Semantics(
        button: true,
        label: l10n.searchChat,
        onTap: search,
        excludeSemantics: true,
        child: Tooltip(
          message: l10n.searchChat,
          child: InkWell(
            onTap: search,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: gutter),
                child: Row(
                  children: [
                    Icon(AppIcons.search, size: 20, color: c.textMutedOnPage),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n.chatSearchHint(name),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppFonts.body,
                          fontWeight: AppFonts.reading,
                          fontSize: 16,
                          height: 21 / 16,
                          color: c.textMutedOnPage,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A row under the header, with a hairline along its top.
class _TopRow extends StatelessWidget {
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: GumdropColors.of(context).divider)),
    ),
    child: KnitWords(child: child),
  );
}

/// The pinned row (CHAT-15), 48 tall: the pin, the newest pin's text
/// ("Andy: …"), a chevron that opens it (and moves on to the next, loading
/// older pages if needed), and the search button (CHAT-20).
class _PinnedRow extends ConsumerStatefulWidget {
  const new({
    required this.groupId,
    required this.ids,
    required this.search,
    required this.onOpen,
  });

  final GroupId groupId;
  final List<String> ids;

  /// Whether it has the chat's search (a team's chat, not a conversation).
  final bool search;
  final void Function(String messageId) onOpen;

  @override
  ConsumerState<_PinnedRow> createState() => _PinnedRowState();
}

class _PinnedRowState extends ConsumerState<_PinnedRow> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final gutter = Space.gutter(width);
    final count = widget.ids.length;
    final index = _index % count;
    final id = widget.ids[index];
    final message = ref.watch(pinnedMessageProvider(widget.groupId, id)).value;
    final label = count > 1
        ? l10n.pinnedOf(index + 1, count)
        : l10n.pinnedMessage;
    final author = message?.authorName ?? '';
    final text = message == null
        ? ''
        : quoteText(l10n, message.type, message.text);
    final preview = [author, text].where((p) => p.isNotEmpty).join(': ');
    void open() {
      widget.onOpen(id);
      setState(() => _index = index + 1);
    }

    final body = TextStyle(
      fontFamily: AppFonts.body,
      fontWeight: AppFonts.reading,
      fontSize: 16,
      height: 21 / 16,
      color: c.textOnPage,
    );
    return _TopRow(
      child: Padding(
        padding: EdgeInsets.only(left: gutter, right: gutter - 12),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                label: l10n.pinnedBarLabel(label, preview),
                // Its own tap: leaving out the row's parts leaves out the
                // InkWell's tap too, and a screen reader couldn't open it.
                onTap: open,
                excludeSemantics: true,
                child: InkWell(
                  onTap: open,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Row(
                      children: [
                        // Lemon, as pins are (SPEC §7.2), like a pinned
                        // document's.
                        Icon(
                          AppIcons.pin,
                          size: 20,
                          fill: 1,
                          color: c.lemon.text,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                // The whole name, as the chat shows it
                                // (#181); a long one ends the line in
                                // "…" sooner, and screen readers get it all.
                                if (author.isNotEmpty)
                                  TextSpan(
                                    text: '${author.trim()}: ',
                                    style: const TextStyle(
                                      fontWeight: AppFonts.bold,
                                    ),
                                  ),
                                TextSpan(text: text),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: body,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          AppIcons.chevronRight,
                          size: 20,
                          weight: 700,
                          color: c.textMutedOnPage,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (widget.search) ChatSearchButton(groupId: widget.groupId),
          ],
        ),
      ),
    );
  }
}

/// Where messages are still missing (CHAT-1): below the first unread ones,
/// or above the oldest loaded. A spinner that loads the next 50 as it comes
/// into view.
class _GapLoader extends StatefulWidget {
  const new({required this.onShown, super.key});

  final VoidCallback onShown;

  @override
  State<_GapLoader> createState() => _GapLoaderState();
}

class _GapLoaderState extends State<_GapLoader> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onShown();
    });
  }

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(Space.lg),
    child: Center(child: CircularProgressIndicator()),
  );
}

/// The line above the first unread message (CHAT-9): a coral tag between
/// two rules (§3.14), coral as unread is (SPEC §7.2).
class _NewMessagesDivider extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    return _RuledLabel(
      child: Container(
        // 23 tall (§3.6), taller with large text.
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
        decoration: BoxDecoration(
          color: c.you.face,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          AppLocalizations.of(context).newMessages,
          textAlign: TextAlign.center,
          // The plain face's Black at 12 (Team Shirt, #104; 11 until
          // #132).
          style: GumdropStyle.of(context).label(
            TextStyle(
              fontSize: TypeScale.label,
              height: 1,
              color: c.inkOn(c.you),
            ),
          ),
        ),
      ),
    );
  }
}

/// [child] centered between two 1 px hairlines.
class _RuledLabel extends StatelessWidget {
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    Widget rule() => Expanded(child: Container(height: 1, color: c.divider));
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      // The label leaves room for a bit of each rule, and wraps in large
      // text.
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            rule(),
            const SizedBox(width: 12),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: math.max(0, constraints.maxWidth - 2 * (12 + 16)),
              ),
              child: child,
            ),
            const SizedBox(width: 12),
            rule(),
          ],
        ),
      ),
    );
  }
}

/// "Today", "Yesterday", or a date between two rules, on the page, as the
/// NEW MESSAGES line is drawn.
class _DateSeparator extends StatelessWidget {
  const new({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    final label = dayLabel(
      AppLocalizations.of(context),
      ViewerZone.wallClock(context, day),
      ViewerZone.wallClock(context, DateTime.now()),
    );
    // Small spaced capitals between hairlines (SPEC §7.3), in the plain
    // face (Team Shirt, #104), at 12 on the 16 px line they had (#132; 11
    // before).
    return _RuledLabel(
      child: KnitWords(
        child: Text(
          label.toUpperCase(),
          semanticsLabel: label,
          textAlign: TextAlign.center,
          style: GumdropStyle.caps(
            TextStyle(
              fontSize: TypeScale.label,
              height: 16 / TypeScale.label,
              color: c.textMutedOnPage,
            ),
          ),
        ),
      ),
    );
  }
}

/// "Drop photos to send" over the chat while files are dragged over the
/// page (SPEC §4.2), or why they can't be added.
class _DropHint extends StatelessWidget {
  const new({required this.storageFull, this.direct = false});

  final bool storageFull;

  /// A direct conversation's storage, not a team's (CHAT-19).
  final bool direct;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    return IgnorePointer(
      child: ColoredBox(
        color: c.page.withValues(alpha: 0.9),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(Space.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(AppIcons.photo, size: 48, color: c.textOnPage),
                const SizedBox(height: Space.md),
                Text(
                  !storageFull
                      ? l10n.chatDropPhotos
                      : direct
                      ? l10n.directStorageFull
                      : l10n.storageFullMessage,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(color: c.textOnPage),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// On an archived team, the way to its next season (TEAM-16), when I'm on
/// that team; nothing when I'm not, as I can't read it.
class _NextSeason extends ConsumerWidget {
  const new(this.groupId);

  final GroupId groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final next = ref.watch(settledGroupProvider(groupId)).value;
    if (next == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Space.sm),
      child: FilledButton.tonalIcon(
        onPressed: () => context.go('/g/${groupId.value}/chat'),
        icon: const Icon(AppIcons.newSeason),
        label: Text(AppLocalizations.of(context).newSeasonGoTo(next.name)),
      ),
    );
  }
}
