import 'dart:async';

import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/widgets/card_dialog.dart';
import 'package:battleplan/features/schedule/application/providers.dart';
import 'package:battleplan/features/schedule/domain/device_location.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/places.dart';
import 'package:battleplan/features/schedule/presentation/place_field.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What Find on Google Maps came back with.
sealed class PlacePick {
  const new();
}

/// One of the team's own places: its name, its address and its pin.
class PastPick extends PlacePick {
  const new(this.place);

  final EventLocation place;
}

/// A place Google found, and the words typed to find it.
class FoundPick extends PlacePick {
  const new(this.place, this.typed);

  final FoundPlace place;
  final String typed;
}

/// Opens Find on Google Maps over the event form (SCHED-3, #164), with the
/// team's [places] to offer, and gives what was picked; null when it's
/// closed with nothing picked.
Future<PlacePick?> showFindPlace(
  BuildContext context, {
  required List<EventLocation> places,
}) => showCardDialog<PlacePick>(
  context: context,
  builder: (_) => FindPlace(places: places),
);

/// Find on Google Maps (SCHED-3, #164; owner's report 2026-12-05: "searching
/// for 'Central Middle School' would not show the one nearest to me", and
/// "I would like to be able to name the location independently of what
/// google finds"). A search of its own, apart from the place's name:
///
/// * **Find places near me** asks to use the device's location, once, and
///   only on that tap; from then on what's near comes first, with how far
///   each place is. Without it Google goes by the connection, which can
///   be states away.
/// * The team's own places come up first, all of them before anything is
///   typed, so a place used before is one tap, with its name and address.
/// * Google's places come a moment after the typing stops, with "Google
///   Maps" under them. Picking one pins the event to it. Google's terms
///   let the app keep that pin and a street address typed ahead, but not a
///   school's or a park's name or address (D94), so the form words those
///   itself.
class FindPlace extends ConsumerStatefulWidget {
  const new({required this.places, super.key});

  /// The team's places, the most used first ([placesOf]).
  final List<EventLocation> places;

  @override
  ConsumerState<FindPlace> createState() => _FindPlaceState();
}

class _FindPlaceState extends ConsumerState<FindPlace> {
  final _query = TextEditingController();

  /// What the box said when a search was last set off.
  String _text = '';
  Timer? _wait;

  /// The latest search; an older one's answer is dropped.
  int _asked = 0;
  bool _searching = false;

  /// The words the places in [_found] were found for; null before any
  /// answer.
  String? _answered;
  List<FoundPlace> _found = const [];
  AppFailure? _failure;

  LocationAccess? _access;
  bool _locating = false;

  /// Find places near me was tapped and came back with nothing.
  bool _nearFailed = false;

  @override
  void initState() {
    super.initState();
    _query.addListener(_typed);
    unawaited(_start());
  }

  @override
  void dispose() {
    _wait?.cancel();
    _query.dispose();
    super.dispose();
  }

  /// Finds where the device is when that's already allowed, so the first
  /// search is near it.
  Future<void> _start() async {
    final access = await ref.read(deviceLocationProvider).access();
    if (!mounted) return;
    setState(() => _access = access);
    if (access != LocationAccess.allowed) return;
    final before = ref.read(searchNearProvider);
    final near = await ref.read(searchNearProvider.notifier).find();
    if (!mounted || near == before) return;
    // What was asked before it was known is asked again, near here.
    _again();
  }

  Future<void> _askNear() async {
    setState(() => _locating = true);
    final near = await ref.read(searchNearProvider.notifier).ask();
    if (!mounted) return;
    setState(() {
      _locating = false;
      _nearFailed = near == null;
      if (near != null) _access = LocationAccess.allowed;
    });
    if (near != null) _again();
  }

  String get _words => _query.text.trim();

  bool get _worthAsking => _words.length >= PlaceField.minLetters;

  void _again() {
    _wait?.cancel();
    if (_worthAsking) unawaited(_ask(_words));
  }

  void _typed() {
    final text = _query.text;
    if (text == _text) return;
    _text = text;
    _wait?.cancel();
    _asked++;
    setState(() {
      _searching = false;
      _failure = null;
      // Found places stay while they still fit what's typed, so the list
      // doesn't blink with each letter.
      final typed = _words.toLowerCase();
      _found = [
        for (final place in _found)
          if (typed.isNotEmpty && place.name.toLowerCase().contains(typed))
            place,
      ];
      if (!_worthAsking) _answered = null;
    });
    if (_worthAsking) {
      _wait = Timer(PlaceField.pause, () => unawaited(_ask(_words)));
    }
  }

  Future<void> _ask(String words) async {
    if (!mounted) return;
    final asked = ++_asked;
    setState(() {
      _searching = true;
      _failure = null;
    });
    List<FoundPlace> found;
    AppFailure? failure;
    try {
      found = await ref
          .read(placeSearchRepositoryProvider)
          .search(words, near: ref.read(searchNearProvider));
    } on AppFailure catch (e) {
      found = const [];
      failure = e;
    } on Object catch (e) {
      found = const [];
      failure = UnknownFailure('$e');
    }
    if (!mounted || asked != _asked) return;
    setState(() {
      _searching = false;
      _found = found;
      _failure = failure;
      _answered = words;
    });
  }

  /// The team's place pinned to [placeId], if it has one: picking it again
  /// from Google's list brings its name and address along.
  EventLocation? _pastWith(String placeId) {
    for (final p in widget.places) {
      if (p.placeId == placeId) return p;
    }
    return null;
  }

  void _pick(PlacePick pick) => Navigator.of(context).pop(pick);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = GumdropColors.of(context).textMuted;
    final small = theme.textTheme.bodySmall?.copyWith(color: muted);
    final near = ref.watch(searchNearProvider);
    final typed = _words;
    final past = matchingPlaces(
      widget.places,
      typed,
      max: typed.isEmpty ? 6 : 3,
    );
    final shown = {for (final p in past) ?p.placeId};
    final found = [
      for (final p in _found)
        if (!shown.contains(p.placeId)) p,
    ];

    Widget line(String text, {IconData? icon}) => Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.lg,
        vertical: Space.sm,
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: muted),
            const SizedBox(width: Space.sm),
          ],
          Expanded(child: Text(text, style: small)),
        ],
      ),
    );

    return AlertDialog(
      title: Text(l10n.placeFind),
      // Room for the list on a phone, right to the dialog's edges.
      insetPadding: const EdgeInsets.symmetric(
        horizontal: Space.lg,
        vertical: Space.xl,
      ),
      contentPadding: const EdgeInsets.only(top: Space.md),
      content: SizedBox(
        width: 440,
        height: 480,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.lg),
              child: TextField(
                controller: _query,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(AppIcons.search),
                  hintText: l10n.placeFindHint,
                  border: const OutlineInputBorder(),
                ),
                onSubmitted: (_) => _again(),
              ),
            ),
            const SizedBox(height: Space.sm),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  if (near != null)
                    line(l10n.placeNearOn, icon: AppIcons.nearMe)
                  else if (_nearFailed)
                    line(l10n.placeNearOff)
                  else if (_access == LocationAccess.canAsk)
                    ListTile(
                      leading: const Icon(AppIcons.nearMe),
                      title: Text(l10n.placeNearMe),
                      subtitle: Text(l10n.placeNearMeLine),
                      trailing: _locating
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : null,
                      onTap: _locating ? null : () => unawaited(_askNear()),
                    ),
                  if (typed.isEmpty && past.isEmpty) line(l10n.placeFindHelp),
                  if (past.isNotEmpty) ...[
                    line(l10n.placeUsedBefore),
                    for (final p in past)
                      PlaceTile(
                        icon: AppIcons.history,
                        name: p.name,
                        address: p.address,
                        onTap: () => _pick(PastPick(p)),
                      ),
                  ],
                  for (final p in found)
                    PlaceTile(
                      icon: AppIcons.location,
                      name: p.name,
                      address: p.detail,
                      meters: p.meters,
                      onTap: () => _pick(switch (_pastWith(p.placeId)) {
                        final mine? => PastPick(mine),
                        null => FoundPick(p, typed),
                      }),
                    ),
                  if (_searching)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Space.lg,
                        vertical: Space.md,
                      ),
                      child: Row(
                        children: [
                          const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(width: Space.md),
                          Text(l10n.placeSearching, style: small),
                        ],
                      ),
                    )
                  else if (_failure case final failure?)
                    line(
                      failure is RateLimited
                          ? l10n.placeSearchCap
                          : l10n.placeSearchFailed,
                    )
                  else if (_answered == typed && _found.isEmpty && past.isEmpty)
                    line(l10n.placeNoneFound),
                ],
              ),
            ),
            // Google's credit stays in sight under its places, however
            // far the list scrolls or the keyboard pushes it.
            if (found.isNotEmpty)
              PlaceCredit(on: theme.dialogTheme.backgroundColor),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
      ],
    );
  }
}
