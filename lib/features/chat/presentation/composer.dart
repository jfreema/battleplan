import 'dart:async';
import 'dart:math' as math;

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/candy.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/gumdrop_style.dart';
import 'package:battleplan/core/design/team_theme.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/haptics.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/widgets/avatar.dart';
import 'package:battleplan/core/widgets/candy_box.dart';
import 'package:battleplan/core/widgets/tab_bar_cover.dart';
import 'package:battleplan/features/chat/application/composer_text.dart';
import 'package:battleplan/features/chat/application/emoji.dart';
import 'package:battleplan/features/chat/domain/emoji.dart';
import 'package:battleplan/features/chat/domain/mentions.dart';
import 'package:battleplan/features/chat/domain/message.dart';
import 'package:battleplan/features/chat/presentation/emoji_panel.dart';
import 'package:battleplan/features/chat/presentation/quote_block.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The message box (CHAT-2): several lines up to 4,000 characters, a counter
/// near the limit, and Send. On a keyboard, Enter sends and Shift+Enter adds
/// a line. Typing @ suggests team members (CHAT-14): tap one, or pick with
/// the arrow keys and Enter or Tab; Escape closes the list. Admins can
/// write an announcement from the + menu (CHAT-15).
///
/// The smiley beside Send opens the emoji panel (#170, [EmojiPanel]). On a
/// phone or tablet it takes the keyboard's place under the box, and a tap
/// on the box, or on the button (a keyboard meanwhile), brings the
/// keyboard back. On a computer it's a pop-up above the box, which a click
/// outside it or Escape closes, and typing a colon and a word (":fire")
/// suggests emoji in the list an @ suggests people in. A picked emoji goes
/// in at the cursor and the panel stays open.
class Composer extends ConsumerStatefulWidget {
  const new({
    required this.onSend,
    this.groupId,
    this.onPickPhotos,
    this.onTakePhoto,
    this.onCreatePoll,
    this.onAttachBlocked,
    this.replyingTo,
    this.onCancelReply,
    this.teamName = '',
    this.mentionCandidates = const [],
    this.onMentionTyped,
    this.canMentionEveryone = false,
    this.onAnnounce,
    this.announcing = false,
    this.onCancelAnnouncement,
    this.tray,
    this.hasAttachments = false,
    super.key,
  });

  /// The team whose chat it is, for text another screen puts in the box
  /// (`ComposerText`); null for a box nothing else fills.
  final GroupId? groupId;

  /// The photos waiting to go, above the box (CHAT-3, #26).
  final Widget? tray;

  /// Photos are waiting: Send works with no text, the text being their
  /// caption, and the hint says so.
  final bool hasAttachments;

  /// Names the team in the hint, "Message Thunder U14…" (SPEC §5.4).
  final String teamName;

  /// The message being replied to, shown above the box with ✕ (CHAT-13).
  final Message? replyingTo;
  final VoidCallback? onCancelReply;

  final void Function(String text) onSend;

  /// The + menu (CHAT-2): Photo library, Camera on phones, and Poll for
  /// people allowed to make polls (POLL-1).
  final VoidCallback? onPickPhotos;
  final VoidCallback? onTakePhoto;
  final VoidCallback? onCreatePoll;

  /// When set, attaching photos is off (the team's storage is full,
  /// STORE-4): the photo items call this to say why. Polls and text still
  /// work, so + opens the menu when there's a poll to make, and otherwise
  /// says why straight away.
  final VoidCallback? onAttachBlocked;

  /// Who typing @ suggests (CHAT-14), and whether @everyone is among them
  /// (admins).
  final List<MentionCandidate> mentionCandidates;
  final bool canMentionEveryone;

  /// Called when the text first has an @, so the screen can read who
  /// [mentionCandidates] are; the suggestions show once they arrive.
  final VoidCallback? onMentionTyped;

  /// Admins: the + menu's Announcement (CHAT-15). While [announcing], a
  /// banner says the next message notifies everyone, with ✕
  /// ([onCancelAnnouncement]).
  final VoidCallback? onAnnounce;
  final bool announcing;
  final VoidCallback? onCancelAnnouncement;

  @override
  ConsumerState<Composer> createState() => _ComposerState();
}

/// The pop-up's size on a computer: eight emoji across, and no taller
/// than the room above the box.
const double _popupWidth = 8 * kMinInteractiveDimension + 2 * Space.sm;
const double _popupHeight = 420;

/// The panel's height in the keyboard's place before a keyboard has been
/// seen (the search box, the groups and over three rows), and the least
/// it is once one has (the search box, the groups and over a row). The
/// least is under what a phone's keyboard leaves above a tab bar that
/// stays (229 on an iPhone 18 Pro), or the box would jump up as the panel
/// took the keyboard's place.
const double _panelHeight = 280;
const double _panelMin = 200;

/// The line along the panel's top, as thick as the tab bar's.
const double _panelLine = 3;

/// How long the panel waits under the box for the keyboard to come back
/// before it goes anyway (a tablet with a real keyboard).
const _handoverTime = Duration(milliseconds: 700);

class _ComposerState extends ConsumerState<Composer>
    with WidgetsBindingObserver {
  final _text = TextEditingController();
  late final _focus = FocusNode(onKeyEvent: _onKey);

  /// A phone or tablet, whose keyboard is on the screen: the emoji panel
  /// takes its place. Otherwise a computer: a pop-up, and ":word".
  static bool get _touch => switch (defaultTargetPlatform) {
    TargetPlatform.android ||
    TargetPlatform.iOS ||
    TargetPlatform.fuchsia => true,
    TargetPlatform.linux ||
    TargetPlatform.macOS ||
    TargetPlatform.windows => false,
  };

  /// The members matching the @ being typed, and the one Enter would pick.
  List<MentionCandidate> _suggestions = const [];
  int _selected = 0;

  /// Where the @ being typed starts.
  int _mentionStart = 0;

  /// Closed with Escape until the @ word changes.
  String? _dismissed;

  /// The emoji matching the ":word" being typed (#170), and where its
  /// colon is. Never while people are suggested.
  List<EmojiEntry> _emojiFound = const [];
  int _emojiStart = 0;

  /// The emoji panel is open (#170): under the box on a phone, in
  /// [_popup] on a computer.
  bool _emojiOpen = false;
  final _popup = OverlayPortalController();

  /// Where the cursor last was, for an emoji picked while the box hasn't
  /// got it (the panel's search box has).
  TextSelection _lastSelection = const TextSelection.collapsed(offset: -1);

  /// The keyboard's height when it was last up for the box (none seen: 0),
  /// and the tallest it has been since it was last down.
  double _keyboard = 0;
  double _rise = 0;

  /// With the keyboard down and the panel closed: the room under the
  /// composer (a team's tab bar, which the keyboard covers), and the
  /// screen's bottom inset inside the composer.
  double _tabBar = 0;
  double _inset = 0;

  /// The team's tab bar under the page, which the panel takes the place
  /// of as the keyboard does: the shell leaves it out while the panel is
  /// under the box. Null where there's none to cover (a direct
  /// conversation, a wide window's rail).
  TabBarCoverState? _cover;

  /// The panel is giving its place back to the keyboard: it stays under
  /// the box, cut off where the keyboard has reached, until the keyboard
  /// is up ([_handoverTime] at most), so the box doesn't drop and rise.
  bool _handover = false;
  Timer? _handoverEnd;

  @override
  void initState() {
    super.initState();
    _text.addListener(_suggest);
    WidgetsBinding.instance
      ..addObserver(this)
      ..addPostFrameCallback((_) {
        if (!mounted) return;
        _measureRest();
        // Text put in the box before the chat was open.
        if (widget.groupId case final team?) {
          _takeText(ref.read(composerTextProvider(team)));
        }
      });
  }

  /// The text last put in the box by another screen ([_takeText]).
  TextToSend? _taken;

  /// Puts [put] in the box for the person to check and send (Share
  /// lineup, SCHED-17), under anything they'd typed already. A game's
  /// lineup shared again takes the place of the one still waiting there.
  void _takeText(TextToSend? put) {
    final team = widget.groupId;
    if (put == null || team == null || !mounted) return;
    final text = put.text;
    final typed = _text.text.trimRight();
    final last = _taken;
    final all = typed.isEmpty
        ? text
        : last != null && last.about == put.about && typed.contains(last.text)
        ? typed.replaceFirst(last.text, text)
        : '$typed\n\n$text';
    _taken = put;
    _text.value = TextEditingValue(
      text: all,
      selection: TextSelection.collapsed(offset: all.length),
    );
    setState(() {});
    ref.read(composerTextProvider(team).notifier).taken();
  }

  /// The keyboard came, went, or is on its way: how much of the panel
  /// shows follows it.
  @override
  void didChangeMetrics() {
    final now = _keyboardNow();
    _rise = now <= 0 ? 0 : math.max(_rise, now);
    if (_emojiOpen || _handover) {
      if (_handover && now >= _keyboard - 0.5) {
        _endHandover();
      } else {
        setState(() {});
      }
    } else if (now > 0) {
      _keyboard = _rise;
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _measureRest();
      });
    }
  }

  /// How much of the screen's bottom the keyboard covers right now.
  double _keyboardNow() {
    final view = View.of(context);
    return view.viewInsets.bottom / view.devicePixelRatio;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _cover = TabBarCover.maybeOf(context);
  }

  /// The tab bar is away for the panel: under the composer is the
  /// screen's edge, and inside it the screen's whole bottom inset, as in
  /// a direct conversation.
  bool get _covering => _cover?.covered ?? false;

  double get _tabBarNow => _covering ? 0 : _tabBar;

  double get _insetNow {
    if (!_covering) return _inset;
    final view = View.of(context);
    return view.viewPadding.bottom / view.devicePixelRatio;
  }

  /// The tab bar goes while the panel is under the box, and comes back
  /// once it isn't.
  void _coverTabBar() => _cover?.covered = _touch && (_emojiOpen || _handover);

  @override
  void didUpdateWidget(Composer old) {
    super.didUpdateWidget(old);
    // The names arrived after the @ was typed: suggest them now.
    if (old.mentionCandidates != widget.mentionCandidates) _suggest();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _handoverEnd?.cancel();
    // The tab bar comes back, once the page is done changing.
    if (_cover case final cover? when cover.covered) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        cover.covered = false;
      });
    }
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Looks for an @ being typed at the cursor and lists who it could be;
  /// failing that, on a computer, for a ":word" and the emoji it could be
  /// (#170).
  void _suggest() {
    if (_text.text.contains('@')) widget.onMentionTyped?.call();
    final sel = _text.selection;
    if (sel.isValid) _lastSelection = sel;
    final cursor = sel.isValid && sel.isCollapsed ? sel.baseOffset : null;
    final q = cursor == null ? null : mentionQueryAt(_text.text, cursor);
    final key = q == null ? null : '${q.start}:${q.query}';
    final found = q == null || key == _dismissed
        ? const <MentionCandidate>[]
        : mentionSuggestions(
            q.query,
            widget.mentionCandidates,
            everyone: widget.canMentionEveryone,
          );
    final word = cursor == null || found.isNotEmpty || _touch
        ? null
        : emojiQueryAt(_text.text, cursor);
    var emoji = const <EmojiEntry>[];
    if (word != null && _emojiKey(word) != _dismissed) {
      final catalog = ref.read(emojiCatalogProvider).value;
      if (catalog != null) {
        emoji = catalog.search(
          word.query,
          max: emojiSuggestionsMax,
          first: likedEmojis(ref.read(recentEmojisProvider)),
        );
      } else {
        // The list is made on first use: suggest once it's here.
        unawaited(
          ref.read(emojiCatalogProvider.future).then((_) {
            if (mounted) _suggest();
          }, onError: (_) {}),
        );
      }
    }
    if (found.isEmpty &&
        _suggestions.isEmpty &&
        emoji.isEmpty &&
        _emojiFound.isEmpty) {
      return;
    }
    setState(() {
      _suggestions = found;
      _emojiFound = emoji;
      _selected = 0;
      if (q != null) _mentionStart = q.start;
      if (word != null) _emojiStart = word.start;
    });
  }

  /// A ":word" as [_dismissed] remembers it: never the same as an @'s,
  /// which starts with a number.
  String _emojiKey(({int start, String query}) word) =>
      ':${word.start}:${word.query}';

  /// Puts "@Name " in place of the @ being typed.
  void _pick(MentionCandidate c) {
    final cursor = _text.selection.baseOffset;
    final insert = mentionText(c);
    final text = _text.text.replaceRange(_mentionStart, cursor, insert);
    // A longer name starting the same way ("Mary Ann Lee" after "Mary
    // Ann") isn't offered again until something more is typed.
    _dismissed = '$_mentionStart:${insert.substring(1)}';
    _text.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: _mentionStart + insert.length),
    );
    Haptics.selection();
    setState(() => _suggestions = const []);
    _focus.requestFocus();
  }

  /// Puts [e] and a space in place of the ":word" being typed (#170).
  void _pickEmoji(EmojiEntry e) {
    final next = insertEmoji(
      _text.text,
      '${e.char} ',
      start: _emojiStart,
      end: _text.selection.baseOffset,
    );
    _text.value = TextEditingValue(
      text: next.text,
      selection: TextSelection.collapsed(offset: next.cursor),
    );
    ref.read(recentEmojisProvider.notifier).used(e.char);
    Haptics.selection();
    setState(() => _emojiFound = const []);
    _focus.requestFocus();
  }

  /// Puts [emoji], picked in the panel, where the cursor is, or last was
  /// (#170). The panel stays open.
  void _insertEmoji(String emoji) {
    final sel = _text.selection.isValid ? _text.selection : _lastSelection;
    final next = insertEmoji(_text.text, emoji, start: sel.start, end: sel.end);
    _text.value = TextEditingValue(
      text: next.text,
      selection: TextSelection.collapsed(offset: next.cursor),
    );
    ref.read(recentEmojisProvider.notifier).used(emoji);
    Haptics.selection();
    // Send lights up: nothing was typed, so the box didn't say so.
    setState(() {});
  }

  /// What's under the composer with the keyboard down and the panel
  /// closed: a team's tab bar, or none; and the screen's bottom inset the
  /// composer itself keeps clear.
  void _measureRest() {
    final view = View.of(context);
    final box = context.findRenderObject();
    if (_emojiOpen ||
        _handover ||
        view.viewInsets.bottom > 0 ||
        box is! RenderBox ||
        !box.hasSize) {
      return;
    }
    final bottom = box.localToGlobal(Offset(0, box.size.height)).dy;
    _tabBar = math.max(
      0,
      view.physicalSize.height / view.devicePixelRatio - bottom,
    );
    _inset = MediaQuery.paddingOf(context).bottom;
  }

  void _openEmoji() {
    Haptics.selection();
    if (_touch) {
      // As tall as the keyboard it takes the place of, where one is up.
      final keyboard = _keyboardNow();
      if (keyboard > 0) {
        _keyboard = math.max(_rise, keyboard);
      } else {
        _measureRest();
      }
      _handoverEnd?.cancel();
      _handover = false;
      _text.clearComposing();
    } else {
      _popup.show();
    }
    setState(() => _emojiOpen = true);
    _coverTabBar();
    // The cursor shows where an emoji will go. Once the box is read-only
    // (a phone), so taking the cursor brings no keyboard.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _emojiOpen) _focus.requestFocus();
    });
  }

  /// Closes the panel. With [typing] the box takes the cursor, and on a
  /// phone the keyboard comes back; without, a phone's box lets go of it.
  void _closeEmoji({bool typing = true}) {
    if (!_emojiOpen) return;
    _popup.hide();
    // Where a keyboard is on its way back to the height it had, the
    // panel stays under it meanwhile.
    final handover =
        typing && _touch && _keyboard > 0 && _keyboardNow() < _keyboard - 0.5;
    setState(() {
      _emojiOpen = false;
      _handover = handover;
    });
    _coverTabBar();
    _handoverEnd?.cancel();
    if (handover) _handoverEnd = Timer(_handoverTime, _endHandover);
    if (typing) {
      _focus.requestFocus();
    } else if (_touch) {
      // Nothing keeps the cursor: not the box, and not the panel's search
      // box, whose cursor would go back to the box as the panel went,
      // keeping the keyboard up.
      _focus.unfocus();
      FocusManager.instance.primaryFocus?.unfocus();
    }
  }

  /// The keyboard is up, or isn't coming: the panel goes.
  void _endHandover() {
    _handoverEnd?.cancel();
    _handoverEnd = null;
    if (_handover && mounted) {
      setState(() => _handover = false);
      _coverTabBar();
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final enter =
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter;
    // While suggestions show (people, or emoji), the arrows, Enter, and
    // Tab pick one, and Escape closes the list (CHAT-14, #170).
    final listed = _suggestions.isNotEmpty
        ? _suggestions.length
        : _emojiFound.length;
    if (listed > 0) {
      if (key == LogicalKeyboardKey.arrowDown ||
          key == LogicalKeyboardKey.arrowUp) {
        final step = key == LogicalKeyboardKey.arrowDown ? 1 : -1;
        setState(() => _selected = (_selected + step) % listed);
        return KeyEventResult.handled;
      }
      if ((enter || key == LogicalKeyboardKey.tab) &&
          event is KeyDownEvent &&
          !HardwareKeyboard.instance.isShiftPressed) {
        if (_suggestions.isNotEmpty) {
          _pick(_suggestions[_selected]);
        } else {
          _pickEmoji(_emojiFound[_selected]);
        }
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.escape) {
        final at = _text.selection.baseOffset;
        final String? closed;
        if (_suggestions.isNotEmpty) {
          final q = mentionQueryAt(_text.text, at);
          closed = q == null ? null : '${q.start}:${q.query}';
        } else {
          final word = emojiQueryAt(_text.text, at);
          closed = word == null ? null : _emojiKey(word);
        }
        setState(() {
          _dismissed = closed;
          _suggestions = const [];
          _emojiFound = const [];
        });
        return KeyEventResult.handled;
      }
    }
    // Escape closes the emoji pop-up (#170).
    if (key == LogicalKeyboardKey.escape && _emojiOpen && !_touch) {
      _closeEmoji();
      return KeyEventResult.handled;
    }
    // Enter while an input method is still composing a word picks the
    // word, not sends.
    if (event is KeyDownEvent &&
        enter &&
        !HardwareKeyboard.instance.isShiftPressed &&
        !_text.value.composing.isValid) {
      _send();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _send() {
    final text = _text.text.trim();
    // Waiting photos go with no caption too.
    if ((text.isEmpty && !widget.hasAttachments) ||
        text.length > Limits.messageTextMax) {
      return;
    }
    Haptics.light();
    widget.onSend(text);
    _text.clear();
    // The pop-up is over the newest messages: it closes. A phone's panel
    // is under the box and stays, as its keyboard would.
    if (_emojiOpen && !_touch) _popup.hide();
    setState(() {
      _suggestions = const [];
      _emojiFound = const [];
      _dismissed = null;
      if (!_touch) _emojiOpen = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (widget.groupId case final team?) {
      ref.listen(composerTextProvider(team), (_, text) => _takeText(text));
    }
    final length = _text.text.length;
    final canSend =
        (_text.text.trim().isNotEmpty || widget.hasAttachments) &&
        length <= Limits.messageTextMax;
    final replying = widget.replyingTo;
    final hint = widget.hasAttachments
        ? l10n.photoCaptionHint
        : widget.announcing
        ? l10n.announcementHint
        : widget.teamName.trim().isEmpty
        ? l10n.messageHint
        : l10n.messageTeamHint(widget.teamName.trim());
    // Photos only where there are no polls (a direct conversation, CHAT-19).
    final addTooltip = widget.onCreatePoll == null
        ? l10n.addPhotosToMessage
        : l10n.addToMessage;
    final c = GumdropColors.of(context);
    // The box is a panel, so lettered as panels are (Candy Pop's navy on
    // white, #86).
    final panel = c.card;
    // Boot Camp Mix's composer (#85): one rounded panel (corner 27) in a
    // 2 px ink outline on a hard 3/3 shadow, the + at its left and Send at
    // its right, a 36 px red round button in a 2 px ink outline with a
    // white arrow, its arrow faded with nothing to send.
    // The + sits inside the field, at its left edge: 24 px in 48 × 48.
    final addStyle = IconButton.styleFrom(
      fixedSize: const Size(48, 46),
      minimumSize: const Size(48, 46),
      padding: EdgeInsets.zero,
      iconSize: 24,
      foregroundColor: panel.textOnPage,
    );
    final red = c.cherry.face;
    final sendStyle =
        IconButton.styleFrom(
          fixedSize: const Size(48, 46),
          minimumSize: const Size(48, 46),
          padding: EdgeInsets.zero,
          iconSize: 20,
        ).copyWith(
          // The round face is drawn by the icon's own box; the button is only
          // its 48 px tap area.
          backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
          overlayColor: WidgetStatePropertyAll(c.ink.withValues(alpha: 0.08)),
        );
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(27),
      borderSide: BorderSide(color: c.ink, width: InkLine.width),
    );
    final plus =
        (widget.onAttachBlocked != null &&
            widget.onCreatePoll == null &&
            widget.onAnnounce == null)
        ? IconButton(
            tooltip: addTooltip,
            style: addStyle,
            onPressed: widget.onAttachBlocked,
            icon: Icon(AppIcons.add, weight: 700, color: c.textMuted),
          )
        : widget.onPickPhotos != null
        ? PopupMenuButton<VoidCallback>(
            tooltip: addTooltip,
            style: addStyle,
            icon: const Icon(AppIcons.add, weight: 700),
            onSelected: (action) => action(),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: widget.onAttachBlocked ?? widget.onPickPhotos,
                child: ListTile(
                  leading: const Icon(AppIcons.photo),
                  title: Text(l10n.photoLibrary),
                ),
              ),
              if (widget.onTakePhoto case final take?)
                PopupMenuItem(
                  value: widget.onAttachBlocked ?? take,
                  child: ListTile(
                    leading: const Icon(AppIcons.camera),
                    title: Text(l10n.camera),
                  ),
                ),
              if (widget.onCreatePoll case final poll?)
                PopupMenuItem(
                  value: poll,
                  child: ListTile(
                    leading: const Icon(AppIcons.poll),
                    title: Text(l10n.createPoll),
                  ),
                ),
              // Admins (CHAT-15). Full storage doesn't stop it.
              if (widget.onAnnounce case final announce?)
                PopupMenuItem(
                  value: () {
                    announce();
                    _focus.requestFocus();
                  },
                  child: ListTile(
                    leading: const Icon(AppIcons.announcement),
                    title: Text(l10n.announceAction),
                  ),
                ),
            ],
          )
        : null;
    final send = IconButton(
      tooltip: l10n.send,
      style: sendStyle,
      onPressed: canSend ? _send : null,
      // A glossy red ball on a 4 px lip (#98), up a little so the ball and
      // its lip sit in the box's middle.
      icon: Transform.translate(
        offset: const Offset(0, -2),
        child: CandyBox(
          color: red,
          lip: c.cherry.lip,
          radius: 18,
          shine: const Rect.fromLTWH(6, 5, 9, 5),
          shineColor: Candy.ballShineOn(red),
          ball: true,
          width: 36,
          height: 36,
          alignment: Alignment.center,
          child: Icon(
            AppIcons.arrowUp,
            weight: 700,
            size: 20,
            color: canSend ? Colors.white : Colors.white.withValues(alpha: 0.5),
          ),
        ),
      ),
    );
    // The emoji panel in the keyboard's place (#170): the box is
    // read-only meanwhile, so it keeps the cursor and no keyboard comes.
    final inPlace = _emojiOpen && _touch;
    // The panel is under the box: open, or on its way out.
    final under = inPlace || _handover;
    // The smiley beside Send: a keyboard while the panel is in the
    // keyboard's place.
    final smiley = IconButton(
      tooltip: inPlace ? l10n.emojiShowKeyboard : l10n.emojiButton,
      style: addStyle,
      onPressed: _emojiOpen ? _closeEmoji : _openEmoji,
      icon: Icon(inPlace ? AppIcons.keyboard : AppIcons.emoji),
    );
    final box = SafeArea(
      top: false,
      // The panel under the box reaches the screen's edge in its place.
      bottom: !under,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 17, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: DecoratedBox(
                // The hard shadow under the panel (Sugar Rush's 6 px lip,
                // #98).
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(27),
                  boxShadow: GumdropStyle.of(context)
                      .panelShadows(shadow: c.pageShadow, ink: c.ink, depth: 6),
                ),
                child: Builder(
                  builder: (context) => TextField(
                    controller: _text,
                    focusNode: _focus,
                    minLines: 1,
                    maxLines: 6,
                    textCapitalization: TextCapitalization.sentences,
                    keyboardType: TextInputType.multiline,
                    readOnly: inPlace,
                    showCursor: true,
                    // A tap on the box brings the keyboard back.
                    onTap: inPlace ? _closeEmoji : null,
                    // What's typed looks as it will once sent, but in
                    // the box's weight (ChatText).
                    style: ChatText.of(Theme.of(context).textTheme.bodyLarge)
                        .copyWith(color: panel.textOnPage),
                    cursorColor: panel.textOnPage,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: hint,
                      // One line, ending "…", however long the team's name.
                      hintMaxLines: 1,
                      hintStyle: TextStyle(
                        fontFamily: AppFonts.body,
                        fontWeight: AppFonts.reading,
                        fontSize: 18,
                        color: panel.textMutedOnPage,
                      ),
                      prefixIcon: plus,
                      prefixIconConstraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 46,
                      ),
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [smiley, send],
                      ),
                      suffixIconConstraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 46,
                      ),
                      isDense: true,
                      filled: true,
                      fillColor: panel.inputFill,
                      // 54 px tall (Fresh Coat, #209; 48, the smallest tap
                      // target, before).
                      contentPadding: EdgeInsets.fromLTRB(
                        plus == null ? 16 : 0,
                        15,
                        0,
                        15,
                      ),
                      border: inputBorder,
                      enabledBorder: inputBorder,
                      // Focused, the outline thickens a little.
                      focusedBorder: inputBorder.copyWith(
                        borderSide: BorderSide(color: c.ink, width: 3),
                      ),
                      // The counter appears only near the limit, on the
                      // page under the box.
                      counterStyle: TextStyle(
                        fontFamily: AppFonts.body,
                        fontWeight: AppFonts.reading,
                        fontSize: 14,
                        color: c.textMutedOnPage,
                      ),
                      counterText: length > Limits.messageTextMax - 500
                          ? '$length / ${Limits.messageTextMax}'
                          : null,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final column = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_suggestions.isNotEmpty)
          _MentionList(
            suggestions: _suggestions,
            selected: _selected,
            onPick: _pick,
          ),
        if (_emojiFound.isNotEmpty)
          _EmojiList(
            found: _emojiFound,
            selected: _selected,
            onPick: _pickEmoji,
          ),
        if (widget.announcing)
          _AnnouncementBanner(onCancel: widget.onCancelAnnouncement),
        if (replying != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.lg, 6, Space.sm, 0),
            child: Row(
              children: [
                Expanded(
                  child: QuoteBlock(
                    authorName: replying.authorName,
                    text: quoteText(l10n, replying.type, replying.text),
                  ),
                ),
                IconButton(
                  tooltip: l10n.cancelReply,
                  icon: Icon(AppIcons.close, color: c.textOnPage),
                  onPressed: widget.onCancelReply,
                ),
              ],
            ),
          ),
        if (widget.tray case final tray?)
          Padding(padding: const EdgeInsets.only(top: 6), child: tray),
        box,
        if (under)
          // In the keyboard's place: a card's colors from edge to edge,
          // under a line like the tab bar's. Nothing in it answers while
          // it's on its way out.
          IgnorePointer(
            ignoring: !inPlace,
            child: ExcludeSemantics(
              excluding: !inPlace,
              child: GumdropSurface(
                child: Builder(
                  builder: (context) {
                    final showing = _panelShowing(context);
                    // The list runs on under the screen's bottom inset
                    // (a home bar), and scrolls clear of it.
                    final inset = MediaQuery.paddingOf(context).bottom;
                    return Material(
                      color: GumdropColors.of(context).surface,
                      shape: Border(
                        top: BorderSide(
                          color: c.tabBarLine,
                          width: InkLine.width,
                        ),
                      ),
                      child: SafeArea(
                        top: false,
                        bottom: false,
                        child: Padding(
                          padding: EdgeInsets.only(
                            top: math.min(_panelLine, showing),
                          ),
                          child: Semantics(
                            container: true,
                            label: l10n.emojiButton,
                            // A tap in the panel never takes the cursor
                            // from its search box, as a tap outside a
                            // text box does on the web.
                            child: TextFieldTapRegion(
                              child: EmojiPanel(
                                height:
                                    math.max(0, showing - _panelLine) + inset,
                                bottomInset: inset,
                                searchInARow: true,
                                onPick: _insertEmoji,
                                onClose: () => _closeEmoji(typing: false),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
      ],
    );
    // Android's Back closes the panel in the keyboard's place first, as
    // it closes a keyboard: asked before the team's own Back, which goes
    // to Teams (a new callback takes its turn first). The PopScope tells
    // Android the app has something for Back to do, where Android asks
    // (only Android: elsewhere it would turn off the swipe back).
    return BackButtonListener(
      onBackButtonPressed: inPlace ? _backClosesEmoji : _backGoesOn,
      child: PopScope<Object?>(
        canPop: !(inPlace && defaultTargetPlatform == TargetPlatform.android),
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _closeEmoji(typing: false);
        },
        // The emoji pop-up (#170) is drawn over the page, above all of
        // this: the box and what's over it (a list of suggestions, a
        // reply).
        child: OverlayPortal.overlayChildLayoutBuilder(
          controller: _popup,
          overlayChildBuilder: _emojiPopup,
          child: column,
        ),
      ),
    );
  }

  Future<bool> _backClosesEmoji() {
    _closeEmoji(typing: false);
    return SynchronousFuture(true);
  }

  Future<bool> _backGoesOn() => SynchronousFuture(false);

  /// The panel's whole height in the keyboard's place: the keyboard's,
  /// less what the keyboard covered and the panel doesn't (the screen's
  /// bottom inset under it, and a tab bar that stays), so the box stays
  /// where it was; at least [_panelMin], [_panelHeight] before a keyboard
  /// has been seen, and never over half the screen.
  double _panelFull(BuildContext context) {
    final wanted = _keyboard > 0
        ? math.max(_panelMin, _keyboard - _tabBarNow - _insetNow)
        : _panelHeight;
    return math.min(
      wanted,
      math.max(_panelMin, MediaQuery.sizeOf(context).height / 2),
    );
  }

  /// How much of the panel shows right now: all of it with the keyboard
  /// down, and less by what the keyboard covers of its place while the
  /// keyboard is going (the panel just opened) or coming (the panel's
  /// search box is typed in, or the panel is on its way out), so the box
  /// above stays where it is.
  double _panelShowing(BuildContext context) {
    final full = _panelFull(context);
    final covered =
        math.max(_keyboardNow(), _tabBarNow) +
        MediaQuery.paddingOf(context).bottom -
        _tabBarNow -
        _insetNow;
    return (full - covered).clamp(0, full);
  }

  /// The pop-up on a computer (#170): a card above the box and whatever
  /// is over it, its right edge on the box's, no taller than the room
  /// above. A click outside it and the box closes it, and Escape does.
  /// [info] is where all of the composer is on the page.
  Widget _emojiPopup(BuildContext context, OverlayChildLayoutInfo info) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final box = MatrixUtils.transformRect(
      info.childPaintTransform,
      Offset.zero & info.childSize,
    );
    final overlay = info.overlaySize;
    const gap = Space.sm;
    final width = math.min(_popupWidth, overlay.width - 2 * gap);
    final height = math.min(
      _popupHeight,
      math.max<double>(160, box.top - 2 * gap),
    );
    // On the box's right edge (17 in from the composer's, as the box is
    // padded), and never off the page's left.
    final right = math.min(
      math.max(overlay.width - box.right + 17, gap),
      math.max(gap, overlay.width - width - gap),
    );
    return Positioned(
      right: right,
      bottom: overlay.height - box.top + gap,
      width: width,
      height: height,
      child: TextFieldTapRegion(
        onTapOutside: (_) => _closeEmoji(typing: false),
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): _closeEmoji,
          },
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Corners.tile),
              boxShadow: GumdropStyle.of(context)
                  .panelShadows(shadow: c.pageShadow, ink: c.ink, depth: 6),
            ),
            child: GumdropSurface(
              child: Material(
                color: c.surface,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  side: c.surfaceBorderWidth == 0
                      ? BorderSide.none
                      : BorderSide(
                          color: c.surfaceBorder,
                          width: c.surfaceBorderWidth,
                        ),
                  borderRadius: BorderRadius.circular(Corners.tile),
                ),
                child: Semantics(
                  container: true,
                  label: l10n.emojiButton,
                  child: EmojiPanel(onPick: _insertEmoji),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The members matching the @ being typed (CHAT-14), above the box.
class _MentionList extends StatelessWidget {
  const new({
    required this.suggestions,
    required this.selected,
    required this.onPick,
  });

  final List<MentionCandidate> suggestions;
  final int selected;
  final void Function(MentionCandidate) onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    return Semantics(
      container: true,
      label: l10n.mentionSuggestions,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.lg, Space.xs, Space.lg, 0),
        // Its own Material, so the rows' highlight and ink show: a card,
        // in the card's colors.
        child: GumdropSurface(
          child: Material(
            color: c.surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              side: c.surfaceBorderWidth == 0
                  ? BorderSide.none
                  : BorderSide(
                      color: c.surfaceBorder,
                      width: c.surfaceBorderWidth,
                    ),
              borderRadius: BorderRadius.circular(Corners.tile),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (i, c) in suggestions.indexed)
                  _SuggestionTile(
                    selected: i == selected,
                    leading: c.uid.isEmpty
                        ? const Icon(AppIcons.group)
                        : Avatar(name: c.name, colorKey: c.uid, size: 28),
                    title: c.uid.isEmpty ? l10n.mentionEveryoneName : c.name,
                    subtitle: c.uid.isEmpty ? l10n.mentionEveryoneHelp : null,
                    onTap: () => onPick(c),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The emoji matching the ":word" being typed (#170), above the box, as
/// [_MentionList] lists people.
class _EmojiList extends StatelessWidget {
  const new({
    required this.found,
    required this.selected,
    required this.onPick,
  });

  final List<EmojiEntry> found;
  final int selected;
  final void Function(EmojiEntry) onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    return Semantics(
      container: true,
      label: l10n.emojiSuggestions,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.lg, Space.xs, Space.lg, 0),
        child: GumdropSurface(
          child: Material(
            color: c.surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              side: c.surfaceBorderWidth == 0
                  ? BorderSide.none
                  : BorderSide(
                      color: c.surfaceBorder,
                      width: c.surfaceBorderWidth,
                    ),
              borderRadius: BorderRadius.circular(Corners.tile),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (i, e) in found.indexed)
                  _SuggestionTile(
                    selected: i == selected,
                    // The name beside it says what it is.
                    leading: ExcludeSemantics(
                      child: Text.rich(
                        emojiSpan(e.char, heart: c.you.face),
                        style: const TextStyle(fontSize: 22),
                      ),
                    ),
                    title: e.name,
                    onTap: () => onPick(e),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A row of either list: the one Enter would pick has a recessed fill
/// behind it, so it stands out in every color scheme.
class _SuggestionTile extends StatelessWidget {
  const new({
    required this.selected,
    required this.leading,
    required this.title,
    required this.onTap,
    this.subtitle,
  });

  final bool selected;
  final Widget leading;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // The card's own colors: this is built inside the card.
    final c = GumdropColors.of(context);
    return ListTile(
      dense: true,
      selected: selected,
      selectedTileColor: c.well,
      // The card's text, which reads on its recessed fill in every scheme
      // (the theme's color for a selected row doesn't on a light one).
      selectedColor: c.textPrimary,
      leading: leading,
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      onTap: onTap,
    );
  }
}

/// "Announcement: notifies everyone…" above the box while an admin writes
/// one (CHAT-15), with ✕ to send a plain message instead.
class _AnnouncementBanner extends StatelessWidget {
  const new({this.onCancel});

  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    // A lemon note, as announcements are lemon in the chat.
    return Container(
      margin: const EdgeInsets.fromLTRB(Space.lg, 6, Space.lg, 0),
      padding: const EdgeInsets.only(left: Space.md),
      decoration: BoxDecoration(
        color: c.lemon.face,
        borderRadius: BorderRadius.circular(Corners.tile),
      ),
      child: Row(
        children: [
          Icon(AppIcons.announcement, color: c.ink),
          const SizedBox(width: Space.sm),
          Expanded(
            child: Text(
              l10n.announcementBanner,
              style: TextStyle(
                fontFamily: AppFonts.body,
                fontWeight: AppFonts.reading,
                fontSize: 16,
                color: c.ink,
              ),
            ),
          ),
          IconButton(
            tooltip: l10n.cancelAnnouncement,
            icon: Icon(AppIcons.close, color: c.ink),
            onPressed: onCancel,
          ),
        ],
      ),
    );
  }
}
