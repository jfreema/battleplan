import 'dart:math' as math;

import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/features/chat/application/emoji.dart';
import 'package:battleplan/features/chat/domain/emoji.dart';
import 'package:battleplan/features/chat/presentation/reactions.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// An emoji as the panel and the ":word" list draw it: ❤️ in [heart], as a
/// reaction's is ([reactionSpan]), for the fonts that only have it plain.
TextSpan emojiSpan(String char, {Color? heart}) => TextSpan(
  text: char,
  style: char == '❤️' && heart != null ? TextStyle(color: heart) : null,
);

/// One emoji to tap: the character, and its name for the tooltip and for
/// screen readers.
typedef _Pick = ({String char, String name});

/// A group of the panel: its heading, and which of [EmojiCategory] it is
/// (none for Recent and Team favorites, which the bar doesn't list).
typedef _Group = ({String title, EmojiCategory? category, List<_Pick> emoji});

/// The emoji's size, before the system's text size.
const double _glyph = 28;

/// The smallest cell, a tap target (SPEC §7.6).
const double _cellMin = kMinInteractiveDimension;

/// The panel's side padding, and the grid's: less, so eight emoji fit
/// across a 390-point phone at a tap target each.
const double _pad = Space.sm;
const double _gridPad = 2;

/// Under this height a panel being searched is only its search box and
/// one row; and the least height the whole panel is laid out at, the rest
/// cut off.
const double _wholeMin = 200;
const double _layoutMin = 160;

/// The emoji panel (CHAT-2, #170): a search box, then the emoji in groups,
/// Recent first (😂 👍 👎 🔥, always, then the device's recent ones, two
/// rows at most), then Team favorites
/// (the reactions' emoji, sports balls included), then every emoji under
/// its group's heading, with a bar of the groups to jump to one. A tap
/// calls [onPick] and the panel stays, so a few can go in.
///
/// Typing in the search box lists what's found in place of the groups
/// (EmojiCatalog.search). On a phone ([searchInARow]) the keyboard comes up
/// for it and leaves the panel little of its [height], so while the search
/// box has the cursor and the panel is that short, it's only the box and
/// one row to swipe through, right above the keyboard.
class EmojiPanel extends ConsumerStatefulWidget {
  const new({
    required this.onPick,
    this.height,
    this.onClose,
    this.searchInARow = false,
    this.bottomInset = 0,
    super.key,
  });

  final void Function(String emoji) onPick;

  /// How tall the panel is; null to fill the room it's given (the
  /// pop-up). A phone's panel gets less while its keyboard is on the way
  /// up or down: it's laid out whole and cut off at the bottom, as if the
  /// keyboard were over it.
  final double? height;

  /// Shows a button beside the search box that closes the panel: for a
  /// phone's panel, which no tap outside it closes.
  final VoidCallback? onClose;

  /// A phone or tablet, whose keyboard takes the panel's place while the
  /// search box is typed in.
  final bool searchInARow;

  /// How much of the panel's bottom the screen keeps clear (an iPhone's
  /// home bar): the list runs down under it, and scrolls clear of it at
  /// its end.
  final double bottomInset;

  @override
  ConsumerState<EmojiPanel> createState() => _EmojiPanelState();
}

class _EmojiPanelState extends ConsumerState<EmojiPanel> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();

  /// Keeps the search box, and the keyboard it has, as the panel changes
  /// around it: the whole panel, or one row above the keyboard.
  final GlobalKey _searchKey = GlobalKey();
  final _scroll = ScrollController();

  /// The recent emoji as they were when the panel opened: one picked now
  /// doesn't move the rows under the finger.
  late final List<String> _recents = ref.read(recentEmojisProvider);

  /// Where each group starts in the list, as last laid out, and the one at
  /// the top of the list now, which the bar marks.
  Map<EmojiCategory, double> _starts = const {};
  EmojiCategory? _current;

  @override
  void initState() {
    super.initState();
    _search.addListener(_changed);
    _searchFocus.addListener(_changed);
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  /// Marks the group at the top of the list in the bar.
  void _onScroll() {
    final at = _scroll.offset + 1;
    EmojiCategory? current;
    for (final MapEntry(key: category, value: start) in _starts.entries) {
      if (start <= at) current = category;
    }
    if (current != _current) setState(() => _current = current);
  }

  void _jumpTo(EmojiCategory category) {
    final start = _starts[category];
    if (start == null || !_scroll.hasClients) return;
    final to = math.min(start, _scroll.position.maxScrollExtent);
    final time = Motion.of(context, Motion.normal);
    if (time == Duration.zero) {
      _scroll.jumpTo(to);
    } else {
      _scroll.animateTo(to, duration: time, curve: Motion.curve);
    }
  }

  /// Recent, Team favorites, then the list's groups. Recent is at most two
  /// rows of [columns].
  List<_Group> _groups(
    AppLocalizations l10n,
    EmojiCatalog? catalog,
    int columns,
  ) {
    final favorites = [
      for (final r in reactionOrder)
        (char: reactionEmoji(r), name: reactionName(l10n, r)),
    ];
    final names = {
      if (catalog != null)
        for (final e in catalog.all) e.char: e.name,
    };
    String nameOf(String char) =>
        names[char] ??
        favorites.where((f) => f.char == char).firstOrNull?.name ??
        char;
    return [
      // 😂 👍 👎 🔥 first, so there's always a Recent, then this device's.
      (
        title: l10n.emojiRecent,
        category: null,
        emoji: [
          for (final char in recentRow(_recents).take(2 * columns))
            (char: char, name: nameOf(char)),
        ],
      ),
      (title: l10n.emojiFavorites, category: null, emoji: favorites),
      if (catalog != null)
        for (final MapEntry(key: category, value: list)
            in catalog.groups.entries)
          if (list.isNotEmpty)
            (
              title: _title(l10n, category),
              category: category,
              emoji: [for (final e in list) (char: e.char, name: e.name)],
            ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final loaded = ref.watch(emojiCatalogProvider);
    final catalog = loaded.value;
    final query = _search.text.trim();
    final found = query.isEmpty || catalog == null
        ? null
        : [
            for (final e in catalog.search(query, first: likedEmojis(_recents)))
              (char: e.char, name: e.name),
          ];
    final height = widget.height;
    final inARow =
        widget.searchInARow &&
        _searchFocus.hasFocus &&
        height != null &&
        height < _wholeMin;

    Widget cell(_Pick e) => _EmojiCell(
      emoji: e,
      heart: c.you.face,
      onTap: () => widget.onPick(e.char),
    );

    final searchBox = Padding(
      padding: const EdgeInsets.fromLTRB(_pad, _pad, _pad, 0),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              key: _searchKey,
              controller: _search,
              focusNode: _searchFocus,
              textInputAction: TextInputAction.search,
              // Part of a word finds an emoji ("soc"), and a keyboard
              // would make another word of it ("doc").
              autocorrect: false,
              enableSuggestions: false,
              // Enter adds the first one found, and the cursor stays, for
              // another search.
              onEditingComplete: () {
                final first = found?.firstOrNull;
                if (first != null) widget.onPick(first.char);
              },
              decoration: InputDecoration(
                hintText: l10n.emojiSearchHint,
                isDense: true,
                prefixIcon: const Icon(AppIcons.search),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: l10n.clearSearch,
                        icon: const Icon(AppIcons.close),
                        onPressed: _search.clear,
                      ),
              ),
            ),
          ),
          if (widget.onClose case final close?)
            IconButton(
              tooltip: l10n.emojiClose,
              icon: const Icon(AppIcons.expand),
              onPressed: close,
            ),
        ],
      ),
    );

    final none = Center(
      child: Padding(
        padding: const EdgeInsets.all(Space.md),
        child: Text(
          l10n.emojiNoneFound,
          textAlign: TextAlign.center,
          style: TextStyle(color: c.textMuted),
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final scaler = MediaQuery.textScalerOf(context);
        final width = constraints.maxWidth - 2 * _gridPad;
        // A cell is the emoji at this text size with room around it, at
        // least a tap target; as many columns as fit, sharing the width.
        final size = math.max(_cellMin, scaler.scale(_glyph) + 16);
        final columns = math.max(1, width ~/ size);
        final heading = scaler.scale(13) + 20;
        final groups = _groups(l10n, catalog, columns);

        if (inARow) {
          // Above the keyboard: what's found, or before anything is typed
          // the recent ones and the favorites, in one row to swipe.
          final row =
              found ??
              [
                for (final g in groups)
                  if (g.category == null) ...g.emoji,
              ];
          return ConstrainedBox(
            // No shorter than its place while the keyboard is still on
            // its way up.
            constraints: BoxConstraints(minHeight: height),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                searchBox,
                SizedBox(
                  height: size + _pad,
                  child: row.isEmpty
                      ? none
                      : ListView.builder(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(
                            horizontal: _gridPad,
                          ),
                          itemExtent: size,
                          itemCount: row.length,
                          itemBuilder: (context, i) => cell(row[i]),
                        ),
                ),
              ],
            ),
          );
        }

        final grid = SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisExtent: size,
        );
        final Widget list;
        if (found != null) {
          list = found.isEmpty
              ? none
              : CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        _gridPad,
                        _pad,
                        _gridPad,
                        _pad + widget.bottomInset,
                      ),
                      sliver: SliverGrid.builder(
                        gridDelegate: grid,
                        itemCount: found.length,
                        itemBuilder: (context, i) => cell(found[i]),
                      ),
                    ),
                  ],
                );
        } else {
          // Where each group starts, for the bar: a heading, then its rows.
          var at = 0.0;
          final starts = <EmojiCategory, double>{};
          for (final g in groups) {
            if (g.category case final category?) starts[category] = at;
            at += heading + (g.emoji.length / columns).ceil() * size;
          }
          _starts = starts;
          list = CustomScrollView(
            controller: _scroll,
            slivers: [
              for (final g in groups)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: _gridPad),
                  sliver: SliverMainAxisGroup(
                    slivers: [
                      SliverToBoxAdapter(
                        child: _Heading(g.title, height: heading),
                      ),
                      SliverGrid.builder(
                        gridDelegate: grid,
                        itemCount: g.emoji.length,
                        itemBuilder: (context, i) => cell(g.emoji[i]),
                      ),
                    ],
                  ),
                ),
              if (loaded.isLoading)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(Space.lg),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ),
              SliverPadding(
                padding: EdgeInsets.only(bottom: _pad + widget.bottomInset),
              ),
            ],
          );
        }

        final panel = Column(
          children: [
            searchBox,
            if (found == null && catalog != null)
              _GroupBar(
                current: _current,
                width: constraints.maxWidth,
                onPick: _jumpTo,
              ),
            Expanded(child: list),
          ],
        );
        if (height == null) return panel;
        // Laid out whole, and cut off at the bottom where there's less.
        final whole = math.max(height, _layoutMin);
        return ClipRect(
          child: SizedBox(
            height: height,
            child: OverflowBox(
              alignment: Alignment.topCenter,
              minHeight: whole,
              maxHeight: whole,
              child: panel,
            ),
          ),
        );
      },
    );
  }
}

/// The emoji a search puts first among equal matches (#170): the
/// device's [recents], then Team favorites, the reactions' emoji.
List<String> likedEmojis(List<String> recents) => [
  ...recents,
  for (final r in reactionOrder) reactionEmoji(r),
];

String _title(AppLocalizations l10n, EmojiCategory category) =>
    switch (category) {
      EmojiCategory.smileys => l10n.emojiSmileys,
      EmojiCategory.animals => l10n.emojiAnimals,
      EmojiCategory.food => l10n.emojiFood,
      EmojiCategory.activities => l10n.emojiActivities,
      EmojiCategory.travel => l10n.emojiTravel,
      EmojiCategory.objects => l10n.emojiObjects,
      EmojiCategory.symbols => l10n.emojiSymbols,
      EmojiCategory.flags => l10n.emojiFlags,
    };

IconData _icon(EmojiCategory category) => switch (category) {
  EmojiCategory.smileys => AppIcons.emoji,
  EmojiCategory.animals => AppIcons.emojiAnimals,
  EmojiCategory.food => AppIcons.emojiFood,
  EmojiCategory.activities => AppIcons.emojiActivities,
  EmojiCategory.travel => AppIcons.emojiTravel,
  EmojiCategory.objects => AppIcons.emojiObjects,
  EmojiCategory.symbols => AppIcons.emojiSymbols,
  EmojiCategory.flags => AppIcons.emojiFlags,
};

/// A group's heading in the list.
class _Heading extends StatelessWidget {
  const new(this.title, {required this.height});

  final String title;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    return SizedBox(
      height: height,
      child: Align(
        alignment: AlignmentDirectional.bottomStart,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Space.sm, 0, Space.sm, Space.xs),
          child: Semantics(
            header: true,
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppFonts.body,
                fontWeight: AppFonts.bold,
                fontSize: 13,
                height: 1.2,
                color: c.textMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The eight groups as icons, to jump to one: each a tap target, sharing
/// the width where there's room and scrolling sideways where there isn't
/// (a narrow phone). The one at the top of the list is marked.
class _GroupBar extends StatelessWidget {
  const new({required this.current, required this.width, required this.onPick});

  final EmojiCategory? current;
  final double width;
  final void Function(EmojiCategory) onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    const all = EmojiCategory.values;
    final each = math.max(_cellMin, width / all.length);
    return SizedBox(
      height: _cellMin,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final category in all)
            SizedBox(
              width: each,
              child: Tooltip(
                message: _title(l10n, category),
                excludeFromSemantics: true,
                child: Semantics(
                  button: true,
                  selected: category == current,
                  child: InkWell(
                    onTap: () => onPick(category),
                    child: Center(
                      // A pill behind the one showing.
                      child: Container(
                        width: 40,
                        height: 32,
                        decoration: BoxDecoration(
                          color: category == current ? c.well : null,
                          borderRadius: BorderRadius.circular(Corners.pill),
                        ),
                        child: Icon(
                          _icon(category),
                          size: 22,
                          color: category == current
                              ? c.textPrimary
                              : c.textMuted,
                          semanticLabel: _title(l10n, category),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One emoji to tap, named for a pointer resting on it and for screen
/// readers.
class _EmojiCell extends StatelessWidget {
  const new({required this.emoji, required this.heart, required this.onTap});

  final _Pick emoji;
  final Color heart;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: emoji.name,
    // The emoji's own label already names it for screen readers.
    excludeFromSemantics: true,
    child: InkWell(
      borderRadius: BorderRadius.circular(Corners.chip),
      onTap: onTap,
      child: Center(
        child: Text.rich(
          emojiSpan(emoji.char, heart: heart),
          style: const TextStyle(fontSize: _glyph, height: 1.2),
          semanticsLabel: emoji.name,
        ),
      ),
    ),
  );
}
