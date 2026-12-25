import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/schedule/application/providers.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/event_plan.dart';
import 'package:battleplan/features/schedule/presentation/event_plan_format.dart';
import 'package:battleplan/features/schedule/presentation/schedule_format.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

// The sheets of an event's plan (SCHED-17, #216): an activity, a player's
// spot in the lineup, who to add to it, and which plan to copy.

/// An activity as the editor leaves it; null to remove it.
typedef ActivityEdit = ({PlanActivity? activity});

/// A player's spot as the editor leaves it; null to take them out.
typedef SpotEdit = ({LineupSpot? spot});

/// A sheet's margins, over the keyboard, scrolling when it's short of room.
class _Sheet extends StatelessWidget {
  const new({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        Space.xl,
        Space.sm,
        Space.xl,
        Space.xl + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: Space.lg),
          ...children,
        ],
      ),
    ),
  );
}

/// The quiet red Remove at the bottom of a sheet.
class _Remove extends StatelessWidget {
  const new({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Space.sm),
    child: TextButton(
      style: TextButton.styleFrom(
        foregroundColor: GumdropColors.of(context).cherry.text,
      ),
      onPressed: onPressed,
      child: Text(label),
    ),
  );
}

/// The minutes offered with a tap; any other up to
/// [Limits.planActivityMinutesMax] can be typed.
const _minuteChoices = [5, 10, 15, 20, 30];

/// Adds an activity to a practice's plan, or changes or removes one: its
/// name, how many minutes it takes, and a note.
class ActivityEditor extends StatefulWidget {
  const new({this.editing, super.key});

  /// The one being changed, or null for a new one.
  final PlanActivity? editing;

  @override
  State<ActivityEditor> createState() => _ActivityEditorState();
}

class _ActivityEditorState extends State<ActivityEditor> {
  late final _name = TextEditingController(text: widget.editing?.name);
  late final _note = TextEditingController(text: widget.editing?.note);
  late final _minutes = TextEditingController(
    text: switch (widget.editing) {
      null => '10',
      final a when a.minutes > 0 => '${a.minutes}',
      _ => '',
    },
  );

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    _minutes.dispose();
    super.dispose();
  }

  int get _typed => int.tryParse(_minutes.text) ?? 0;
  bool get _tooLong => _typed > Limits.planActivityMinutesMax;

  bool get _valid => _name.text.trim().isNotEmpty && !_tooLong;

  void _save() {
    final note = planText(_note.text, Limits.planActivityNoteMax);
    Navigator.of(context).pop<ActivityEdit>((
      activity: PlanActivity(
        id: widget.editing?.id ?? newRequestId(),
        name: planText(_name.text, Limits.planActivityNameMax),
        minutes: _typed,
        note: note.isEmpty ? null : note,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final adding = widget.editing == null;
    return _Sheet(
      title: adding ? l10n.planActivityAdd : l10n.planActivityEdit,
      children: [
        TextField(
          key: const Key('activity-name'),
          controller: _name,
          autofocus: adding,
          maxLength: Limits.planActivityNameMax,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: l10n.planActivityName,
            hintText: l10n.planActivityNameHint,
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: Space.sm),
        TextField(
          key: const Key('activity-minutes'),
          controller: _minutes,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(3),
          ],
          decoration: InputDecoration(
            labelText: l10n.planActivityMinutes,
            errorText: _tooLong
                ? l10n.planActivityMinutesMax(Limits.planActivityMinutesMax)
                : null,
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: Space.sm),
        Wrap(
          spacing: Space.sm,
          runSpacing: Space.sm,
          children: [
            for (final m in _minuteChoices)
              ChoiceChip(
                label: Text(l10n.planMinutesShort(m)),
                selected: _typed == m,
                onSelected: (_) => setState(() => _minutes.text = '$m'),
              ),
          ],
        ),
        const SizedBox(height: Space.lg),
        TextField(
          key: const Key('activity-note'),
          controller: _note,
          minLines: 1,
          maxLines: 4,
          maxLength: Limits.planActivityNoteMax,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: l10n.planActivityNote,
            hintText: l10n.planActivityNoteHint,
          ),
        ),
        const SizedBox(height: Space.lg),
        FilledButton(
          onPressed: _valid ? _save : null,
          child: Text(adding ? l10n.planActivityAdd : l10n.save),
        ),
        if (!adding)
          _Remove(
            label: l10n.planActivityRemove,
            onPressed: () =>
                Navigator.of(context).pop<ActivityEdit>((activity: null)),
          ),
      ],
    );
  }
}

/// A player's spot in the lineup: their position, picked from the sport's
/// or typed, whether they start on the bench ([hasBench]), or out of it.
class SpotEditor extends StatefulWidget {
  const new({
    required this.spot,
    required this.name,
    required this.positions,
    required this.hasBench,
    super.key,
  });

  final LineupSpot spot;
  final String name;
  final List<String> positions;
  final bool hasBench;

  @override
  State<SpotEditor> createState() => _SpotEditorState();
}

class _SpotEditorState extends State<SpotEditor> {
  late final _position = TextEditingController(text: widget.spot.position);
  late bool _bench = widget.spot.bench;

  @override
  void dispose() {
    _position.dispose();
    super.dispose();
  }

  void _save() {
    final position = planText(_position.text, Limits.planPositionMax);
    Navigator.of(context).pop<SpotEdit>((
      spot: widget.spot.copyWith(
        position: position.isEmpty ? null : position,
        bench: widget.hasBench && _bench,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final picked = _position.text.trim();
    return _Sheet(
      title: widget.name,
      children: [
        if (widget.positions.isNotEmpty) ...[
          Text(
            l10n.planPosition,
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: Space.sm),
          Wrap(
            spacing: Space.sm,
            runSpacing: Space.sm,
            children: [
              for (final p in widget.positions)
                ChoiceChip(
                  label: Text(p),
                  selected: picked == p,
                  // A second tap takes it off again.
                  onSelected: (on) =>
                      setState(() => _position.text = on ? p : ''),
                ),
            ],
          ),
          const SizedBox(height: Space.lg),
        ],
        TextField(
          key: const Key('spot-position'),
          controller: _position,
          maxLength: Limits.planPositionMax,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: widget.positions.isEmpty
                ? l10n.planPosition
                : l10n.planPositionOther,
          ),
          onChanged: (_) => setState(() {}),
        ),
        if (widget.hasBench)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.planOnTheBench),
            value: _bench,
            onChanged: (on) => setState(() => _bench = on),
          ),
        const SizedBox(height: Space.lg),
        FilledButton(onPressed: _save, child: Text(l10n.save)),
        _Remove(
          label: l10n.planLineupRemove,
          onPressed: () => Navigator.of(context).pop<SpotEdit>((spot: null)),
        ),
      ],
    );
  }
}

/// Picks players for the lineup, in the order they're tapped, each with
/// what they answered beside them ([markOf]).
class PlayersPicker extends StatefulWidget {
  const new({
    required this.title,
    required this.players,
    required this.rosterIsEmpty,
    required this.room,
    required this.markOf,
    super.key,
  });

  final String title;

  /// Who isn't in the lineup yet.
  final List<Player> players;

  /// Nobody's on the roster at all, rather than everyone being in.
  final bool rosterIsEmpty;

  /// How many more the lineup takes (Limits.planLineupMax).
  final int room;
  final PlayerMark? Function(Player player) markOf;

  @override
  State<PlayersPicker> createState() => _PlayersPickerState();
}

class _PlayersPickerState extends State<PlayersPicker> {
  final List<PlayerId> _picked = [];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context).card;
    if (widget.players.isEmpty) {
      return _Sheet(
        title: widget.title,
        children: [
          Text(
            widget.rosterIsEmpty ? l10n.planPlayersNone : l10n.planPlayersAll,
          ),
        ],
      );
    }
    final full = _picked.length >= widget.room;
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.xl, Space.sm, Space.xl, 4),
            child: Text(
              widget.title,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          if (full)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.xl),
              child: Text(l10n.planLineupFull(Limits.planLineupMax)),
            ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final p in widget.players)
                  CheckboxListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: Space.xl,
                    ),
                    title: Text(p.eventLabel),
                    subtitle: switch (widget.markOf(p)) {
                      final mark? => Text(
                        mark.label,
                        style: markStyle(c, mark),
                      ),
                      null => null,
                    },
                    value: _picked.contains(p.id),
                    onChanged: full && !_picked.contains(p.id)
                        ? null
                        : (on) => setState(
                            () => on ?? false
                                ? _picked.add(p.id)
                                : _picked.remove(p.id),
                          ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.xl,
              Space.md,
              Space.xl,
              Space.xl,
            ),
            child: FilledButton(
              onPressed: _picked.isEmpty
                  ? null
                  : () => Navigator.of(context).pop(_picked),
              child: Text(l10n.planPlayersAddCount(_picked.length)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Copy from another practice, or game: the team's others with a plan, the
/// latest first, each with its date and what's in it.
class CopyPlanPicker extends ConsumerWidget {
  const new({
    required this.event,
    required this.kind,
    required this.zone,
    super.key,
  });

  /// The event the copy is for.
  final Event event;
  final PlanKind kind;
  final String zone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final practice = kind == PlanKind.practice;
    final provider = plansToCopyProvider(event.groupId, event.id, kind);
    final plans = ref.watch(provider);
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: Space.lg),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.xl,
              Space.sm,
              Space.xl,
              Space.sm,
            ),
            child: Text(
              practice ? l10n.planCopyPractice : l10n.planCopyGame,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          ...plans.when(
            loading: () => const [
              Padding(
                padding: EdgeInsets.all(Space.xl),
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
            error: (_, _) => [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.xl),
                child: LoadError(
                  inline: true,
                  onRetry: () => ref.invalidate(provider),
                ),
              ),
            ],
            data: (list) => [
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.xl),
                  child: Text(
                    practice
                        ? l10n.planCopyNonePractice
                        : l10n.planCopyNoneGame,
                  ),
                ),
              for (final p in list)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: Space.xl,
                  ),
                  leading: const Icon(AppIcons.eventPlan),
                  title: Text(p.event.title),
                  subtitle: Text(
                    '${dayLabel(l10n, dayOf(p.event, zone))} · '
                    '${planSummary(l10n, p.plan, p.event, kind)}',
                  ),
                  onTap: () => Navigator.of(context).pop(p),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
