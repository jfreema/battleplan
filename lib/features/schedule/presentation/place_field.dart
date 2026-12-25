import 'dart:async';
import 'dart:math' as math;

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/places.dart';
import 'package:battleplan/features/schedule/presentation/google_address.dart';
import 'package:battleplan/features/schedule/presentation/schedule_format.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// One of the event form's place boxes (SCHED-3), with a list that comes up
/// under it. It's used twice:
///
/// * the **Place name** box, the coach's own words for the place, offers
///   the places the team's events have been at ([places], #139): all of
///   them when the box is empty, and the ones matching what's typed, at
///   once. Picking one fills in the place and its [address], and its pin;
/// * the **Address** box offers street addresses Google finds for what's
///   typed ([search], #164), a moment after the typing stops, with "Google
///   Maps" under them. Picking one puts it in the box ([fill]): Google's
///   terms let an app keep a street address someone typed ahead, though
///   not a school's or a park's name or address, which is why finding a
///   place has a page of its own (find_place.dart) that keeps only a pin.
class PlaceField extends StatefulWidget {
  const new({
    required this.controller,
    required this.focusNode,
    required this.label,
    required this.maxLength,
    required this.onChanged,
    this.address,
    this.places = const [],
    this.search,
    this.searches,
    this.fill,
    this.onPinned,
    this.hintText,
    this.hintShown = false,
    this.helperText,
    this.helper,
    this.suffixIcon,
    this.textCapitalization = TextCapitalization.words,
    this.buildCounter,
    super.key,
  });

  final TextEditingController controller;
  final FocusNode focusNode;

  /// The box's label: "Place name", "Address".
  final String label;
  final int maxLength;

  /// The Address box under the Place name box, which a picked place of
  /// the team's fills in; null for the Address box itself.
  final TextEditingController? address;

  /// The team's places, the most used first ([placesOf]).
  final List<EventLocation> places;

  /// The box changed, typed or picked.
  final VoidCallback onChanged;

  /// Finds places for what's typed; null where there's no search. It may
  /// fail: then nothing is found.
  final Future<List<FoundPlace>> Function(String typed)? search;

  /// Whether what's typed is worth a search; any three letters when null.
  final bool Function(String typed)? searches;

  /// What a found place puts in the box when it's picked; null leaves the
  /// box as typed.
  final String Function(FoundPlace place)? fill;

  /// A place was picked, and the event is pinned to that place ID on
  /// Google Maps, or to nothing (a past place without a pin). The found
  /// place is Google's, to show while the form is open; null for one of
  /// the team's own.
  final void Function(String? placeId, FoundPlace? found)? onPinned;

  final String? hintText;

  /// Shows [hintText] in the empty box whether or not it's focused, on up
  /// to two lines, with the label over it: Google's address for a pinned
  /// place (#165), which is shown there but isn't the box's own text.
  final bool hintShown;
  final String? helperText;

  /// Under the box in place of [helperText].
  final Widget? helper;
  final Widget? suffixIcon;
  final TextCapitalization textCapitalization;
  final InputCounterWidgetBuilder? buildCounter;

  /// How long the typing must stop before a search goes out, so a place's
  /// name costs a search or two, not one a letter.
  static const pause = Duration(milliseconds: 600);

  /// The fewest letters worth a search.
  static const int minLetters = Limits.placeSearchMinLetters;

  /// Whose the found places are, under them, as Google's terms ask: its
  /// name, never translated or wrapped.
  static const String credit = GoogleMapsCredit.words;

  @override
  State<PlaceField> createState() => _PlaceFieldState();
}

class _PlaceFieldState extends State<PlaceField> {
  final _list = OverlayPortalController();

  /// What the box said when the lists were last worked out.
  late String _text = widget.controller.text;

  /// The text a pick put in the box: it isn't searched for again.
  String? _picked;

  Timer? _wait;

  /// The latest search; an older one's answer is dropped.
  int _asked = 0;
  bool _searching = false;
  List<FoundPlace> _found = const [];

  /// The row the arrow keys are on, counting the team's places and then
  /// the found ones; null until one is pressed.
  int? _row;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_typed);
    widget.focusNode.addListener(_show);
  }

  @override
  void didUpdateWidget(PlaceField old) {
    super.didUpdateWidget(old);
    if (!identical(old.controller, widget.controller)) {
      old.controller.removeListener(_typed);
      widget.controller.addListener(_typed);
    }
    if (!identical(old.focusNode, widget.focusNode)) {
      old.focusNode.removeListener(_show);
      widget.focusNode.addListener(_show);
    }
    // The team's places arrive a moment after the form opens.
    if (!identical(old.places, widget.places)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _show();
      });
    }
  }

  @override
  void dispose() {
    _wait?.cancel();
    widget.controller.removeListener(_typed);
    widget.focusNode.removeListener(_show);
    super.dispose();
  }

  /// The team's places for what's typed: none when the only match is the
  /// place already in the two boxes.
  List<EventLocation> get _past {
    final typed = widget.controller.text;
    final found = matchingPlaces(widget.places, typed);
    if (found.length == 1 &&
        found.single.name == typed.trim() &&
        found.single.address == (widget.address?.text.trim() ?? '')) {
      return const [];
    }
    return found;
  }

  bool get _open =>
      widget.focusNode.hasFocus &&
      (_past.isNotEmpty || _found.isNotEmpty || _searching);

  /// Opens the list while the box is in use and there's something to
  /// offer, and closes it otherwise.
  void _show() {
    if (!mounted) return;
    if (_open) {
      _list.show();
    } else if (_list.isShowing) {
      _list.hide();
    }
    setState(() {});
  }

  void _typed() {
    final text = widget.controller.text;
    // The cursor moving isn't typing.
    if (text == _text) return;
    _text = text;
    _row = null;
    _wait?.cancel();
    _asked++;
    _searching = false;
    // Found places stay while they still fit what's typed, so the list
    // doesn't blink with each letter.
    final typed = text.trim().toLowerCase();
    _found = [
      for (final place in _found)
        if (typed.isNotEmpty && place.name.toLowerCase().contains(typed)) place,
    ];
    // Only typing asks: a place the form filled in by itself, with the box
    // not in use, has nothing to find, and each search costs one (#224).
    if (widget.search != null &&
        widget.focusNode.hasFocus &&
        text != _picked &&
        text.trim().length >= PlaceField.minLetters &&
        (widget.searches?.call(text.trim()) ?? true)) {
      _wait = Timer(PlaceField.pause, () => unawaited(_ask(text)));
    }
    _show();
  }

  Future<void> _ask(String text) async {
    final search = widget.search;
    if (search == null || !mounted) return;
    final asked = ++_asked;
    _searching = true;
    _show();
    List<FoundPlace> found;
    try {
      found = await search(text.trim());
    } on Object {
      // No connection, the day's searches used up, the service down: the
      // box is still there to type in.
      found = const [];
    }
    if (!mounted || asked != _asked) return;
    _searching = false;
    // Not a place the team has pinned before over again.
    final pinned = {for (final p in widget.places) ?p.placeId};
    _found = [
      for (final place in found)
        if (!pinned.contains(place.placeId)) place,
    ];
    _show();
  }

  /// Closes the list after a pick, and, for one of the team's own places,
  /// puts its [name] and [address] in the two boxes. The text left in the
  /// box isn't searched for again.
  void _done({String? name, String? address}) {
    _wait?.cancel();
    _asked++;
    _searching = false;
    _found = const [];
    _row = null;
    if (name != null) {
      _text = name;
      widget.controller.value = TextEditingValue(
        text: name,
        selection: TextSelection.collapsed(offset: name.length),
      );
    }
    if (address != null) widget.address?.text = address;
    _picked = widget.controller.text;
    if (_list.isShowing) _list.hide();
    setState(() {});
    widget.onChanged();
  }

  void _pick(int row) {
    final past = _past;
    if (row < past.length) {
      final place = past[row];
      _done(name: place.name, address: place.address);
      widget.onPinned?.call(place.placeId, null);
    } else if (row - past.length < _found.length) {
      final place = _found[row - past.length];
      _done(name: widget.fill?.call(place));
      widget.onPinned?.call(place.placeId, place);
    }
  }

  /// Moves the arrow keys' row by [by], stopping at either end.
  void _move(int by) {
    final rows = _past.length + _found.length;
    if (rows == 0) return;
    setState(() {
      _row = switch (_row) {
        null => by > 0 ? 0 : rows - 1,
        final row => (row + by).clamp(0, rows - 1),
      };
    });
  }

  /// The list, under the box or over it, wherever the keyboard leaves more
  /// room, as wide as the box.
  Widget _buildList(BuildContext context, OverlayChildLayoutInfo info) {
    if (info.childPaintTransform.determinant() == 0) {
      return const SizedBox.shrink();
    }
    final box = info.childSize;
    final media = MediaQuery.of(context);
    final screen = media.padding.deflateRect(
      media.viewInsets.deflateRect(Offset.zero & info.overlaySize),
    );
    final inBox = MatrixUtils.transformRect(
      info.childPaintTransform.clone()..invert(),
      screen,
    );
    final above = -inBox.top;
    final below = inBox.bottom - box.height;
    final up = above > below;
    final room = math.max(up ? above : below, kMinInteractiveDimension);
    return Transform(
      transform: info.childPaintTransform.clone()
        ..translateByDouble(0, up ? inBox.top : inBox.bottom - room, 0, 1),
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: box.width,
          height: room,
          child: Align(
            alignment: up ? Alignment.bottomLeft : Alignment.topLeft,
            // A tap in the list isn't a tap away from the box.
            child: TextFieldTapRegion(
              child: ExcludeFocus(
                child: _Places(
                  past: _past,
                  found: _found,
                  searching: _searching,
                  row: _row,
                  onPick: _pick,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return OverlayPortal.overlayChildLayoutBuilder(
      controller: _list,
      overlayChildBuilder: _buildList,
      child: TextFieldTapRegion(
        // The arrow keys walk the list while it's open, and Escape closes
        // it; otherwise they're the box's own.
        child: CallbackShortcuts(
          bindings: {
            if (_list.isShowing) ...{
              const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                  _move(1),
              const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                  _move(-1),
              const SingleActivator(LogicalKeyboardKey.escape): () {
                _list.hide();
                setState(() => _row = null);
              },
            },
          },
          child: TextField(
            controller: widget.controller,
            focusNode: widget.focusNode,
            maxLength: widget.maxLength,
            buildCounter: widget.buildCounter,
            textCapitalization: widget.textCapitalization,
            decoration: InputDecoration(
              labelText: widget.label,
              hintText: widget.hintText,
              hintMaxLines: widget.hintShown ? 2 : null,
              floatingLabelBehavior: widget.hintShown
                  ? FloatingLabelBehavior.always
                  : null,
              helper: widget.helper,
              helperText: widget.helper == null ? widget.helperText : null,
              helperMaxLines: 3,
              suffixIcon: widget.suffixIcon,
              border: const OutlineInputBorder(),
            ),
            onChanged: (_) => widget.onChanged(),
            // Enter takes the row the arrow keys are on.
            onSubmitted: (_) {
              final row = _row;
              if (row != null && _list.isShowing) _pick(row);
            },
          ),
        ),
      ),
    );
  }
}

/// The places offered by the box: the team's own, then the found ones,
/// each one's name over its address.
class _Places extends StatelessWidget {
  const new({
    required this.past,
    required this.found,
    required this.searching,
    required this.row,
    required this.onPick,
  });

  final List<EventLocation> past;
  final List<FoundPlace> found;
  final bool searching;
  final int? row;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final menu = theme.popupMenuTheme;
    final muted = GumdropColors.of(context).textMuted;
    final small = theme.textTheme.bodySmall?.copyWith(color: muted);

    Widget place(int i, IconData icon, String name, String address) =>
        PlaceTile(
          icon: icon,
          name: name,
          address: address,
          // A quiet tint for the arrow keys' row; on a phone nothing is
          // "on" a row until it's tapped.
          tileColor: i == row ? theme.hoverColor : null,
          onTap: () => onPick(i),
        );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: menu.color,
        shape: menu.shape,
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 320),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: ListView(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  children: [
                    for (final (i, p) in past.indexed)
                      place(i, AppIcons.history, p.name, p.address),
                    for (final (i, p) in found.indexed)
                      PlaceTile(
                        icon: AppIcons.location,
                        name: p.name,
                        address: p.detail,
                        meters: p.meters,
                        tileColor: past.length + i == row
                            ? theme.hoverColor
                            : null,
                        onTap: () => onPick(past.length + i),
                      ),
                    if (searching)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            const SizedBox(width: 12),
                            Text(l10n.placeSearching, style: small),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              // Google's credit stays in sight under its places, however
              // long the list is.
              if (found.isNotEmpty) PlaceCredit(on: menu.color),
            ],
          ),
        ),
      ),
    );
  }
}

/// A place in a list: its name over its address, or its address alone,
/// and how far it is when that's known.
class PlaceTile extends StatelessWidget {
  const new({
    required this.icon,
    required this.name,
    required this.address,
    required this.onTap,
    this.meters,
    this.tileColor,
    super.key,
  });

  final IconData icon;
  final String name;
  final String address;
  final int? meters;
  final Color? tileColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final named = name.isNotEmpty;
    final miles = usesMiles(
      WidgetsBinding.instance.platformDispatcher.locale.countryCode,
    );
    return ListTile(
      dense: true,
      tileColor: tileColor,
      leading: Icon(icon),
      title: Text(
        named ? name : address,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: named && address.isNotEmpty
          ? Text(address, maxLines: 1, overflow: TextOverflow.ellipsis)
          : null,
      trailing: switch (meters) {
        null => null,
        final m => Text(
          distanceLabel(l10n, m, miles: miles),
          semanticsLabel: distanceLabel(l10n, m, miles: miles, spoken: true),
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: GumdropColors.of(context).textMuted),
        ),
      },
      onTap: onTap,
    );
  }
}

/// Whose the found places are, with them (Google's terms: its name, never
/// translated or wrapped, in Roboto or the app's own sans, normal weight,
/// 12 to 16, white, near-black or gray, readable on its background).
class PlaceCredit extends StatelessWidget {
  const new({this.on, super.key});

  /// The color it's drawn on; the theme's surface when null.
  final Color? on;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      child: Align(
        alignment: Alignment.centerRight,
        child: GoogleMapsCredit(
          onDark:
              ThemeData.estimateBrightnessForColor(
                on ?? theme.colorScheme.surface,
              ) ==
              Brightness.dark,
        ),
      ),
    );
  }
}
