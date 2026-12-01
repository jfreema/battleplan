import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/places.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The event form's Place box (SCHED-3). The places the team's events have
/// been at ([places], #139) come up under it: all of them when it's empty,
/// and the ones matching what's typed. Picking one fills in the place and
/// its address.
class PlaceField extends StatelessWidget {
  const new({
    required this.controller,
    required this.address,
    required this.focusNode,
    required this.places,
    required this.onChanged,
    this.buildCounter,
    super.key,
  });

  final TextEditingController controller;

  /// The Address box under it, which a picked place fills in.
  final TextEditingController address;
  final FocusNode focusNode;

  /// The team's places, the most used first ([placesOf]).
  final List<EventLocation> places;

  /// The place or the address changed, typed or picked.
  final VoidCallback onChanged;
  final InputCounterWidgetBuilder? buildCounter;

  /// What to offer for what's typed: nothing when the only match is the
  /// place already in the two boxes.
  List<EventLocation> _matching(String typed) {
    final found = matchingPlaces(places, typed);
    if (found.length == 1 &&
        found.single.name == typed.trim() &&
        found.single.address == address.text.trim()) {
      return const [];
    }
    return found;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return RawAutocomplete<EventLocation>(
      textEditingController: controller,
      focusNode: focusNode,
      // Above the box when the keyboard leaves more room there.
      optionsViewOpenDirection: OptionsViewOpenDirection.mostSpace,
      displayStringForOption: (place) => place.name,
      optionsBuilder: (value) => _matching(value.text),
      onSelected: (place) {
        address.text = place.address;
        onChanged();
      },
      fieldViewBuilder: (context, controller, focusNode, onSubmitted) =>
          TextField(
            controller: controller,
            focusNode: focusNode,
            maxLength: Limits.locationNameMax,
            buildCounter: buildCounter,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: l10n.eventPlace,
              border: const OutlineInputBorder(),
            ),
            onChanged: (_) => onChanged(),
            onSubmitted: (_) => onSubmitted(),
          ),
      optionsViewBuilder: (context, onSelected, options) =>
          _Places(places: options.toList(), onSelected: onSelected),
    );
  }
}

/// The places offered under the box: each one's name over its address.
class _Places extends StatelessWidget {
  const new({required this.places, required this.onSelected});

  final List<EventLocation> places;
  final AutocompleteOnSelected<EventLocation> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final menu = theme.popupMenuTheme;
    // The one the arrow keys are on.
    final highlighted = AutocompleteHighlightedOption.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: menu.color,
        shape: menu.shape,
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 264),
          child: ListView.builder(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            itemCount: places.length,
            itemBuilder: (context, i) {
              final place = places[i];
              final named = place.name.isNotEmpty;
              return ListTile(
                dense: true,
                // A quiet tint, not the accent: on a phone nothing is
                // "on" it until it's tapped.
                tileColor: i == highlighted ? theme.hoverColor : null,
                leading: const Icon(AppIcons.history),
                title: Text(
                  named ? place.name : place.address,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: named && place.address.isNotEmpty
                    ? Text(
                        place.address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      )
                    : null,
                onTap: () => onSelected(place),
              );
            },
          ),
        ),
      ),
    );
  }
}
