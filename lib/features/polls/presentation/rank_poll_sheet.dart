import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/widgets/adaptive_sheet.dart';
import 'package:battleplan/features/polls/domain/poll.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the ranking sheet of a ranked poll (#178) and returns the ranking
/// to vote, 1st place first; an empty list to take the vote back; or null
/// when it's closed without either.
Future<List<String>?> showRankPoll(
  BuildContext context, {
  required Poll poll,
  required List<String> initial,
  required bool voted,
  String? votingFor,
}) => showAdaptiveSheet<List<String>>(
  context,
  builder: (_) => RankPollSheet(
    poll: poll,
    initial: initial,
    voted: voted,
    votingFor: votingFor,
  ),
);

/// Every option of a ranked poll in a list to drag into order (#178): each
/// with its place and the points that place gets (1st as many as there
/// are options, last 1), a handle to drag it by (or a long press anywhere
/// on it), and screen readers' move up and down. Submit ranking votes;
/// once there's a vote, it's Save ranking, and Take back vote removes it.
/// A ranking always holds every option, so there's no partial vote.
class RankPollSheet extends StatefulWidget {
  const new({
    required this.poll,
    required this.initial,
    required this.voted,
    this.votingFor,
    super.key,
  });

  final Poll poll;

  /// The order it starts in: my ranking, or the poll's order.
  final List<String> initial;

  /// I (or my players) already have a vote, so it can be changed or taken
  /// back.
  final bool voted;

  /// Who it's for on a one-vote-per-player poll (#96): "Voting for Luke
  /// and Alex".
  final String? votingFor;

  @override
  State<RankPollSheet> createState() => _RankPollSheetState();
}

class _RankPollSheetState extends State<RankPollSheet> {
  late final List<String> _order = startingRanking(widget.poll, widget.initial);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final scheme = theme.colorScheme;
    final count = widget.poll.options.length;
    final textOf = {for (final o in widget.poll.options) o.id: o.text};
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          Space.xl,
          Space.sm,
          Space.xl,
          Space.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.poll.question, style: text.titleLarge),
            if (widget.votingFor case final who?) ...[
              const SizedBox(height: Space.xs),
              Text(who, style: text.bodyMedium),
            ],
            const SizedBox(height: Space.xs),
            Text(
              l10n.pollRankHint(count),
              style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: Space.sm),
            Flexible(
              child: ReorderableListView.builder(
                shrinkWrap: true,
                buildDefaultDragHandles: false,
                itemCount: _order.length,
                onReorderItem: (from, to) =>
                    setState(() => _order.insert(to, _order.removeAt(from))),
                itemBuilder: (context, i) {
                  final id = _order[i];
                  final place = i + 1;
                  // A long press anywhere on it drags it too, as phones
                  // expect; the handle drags at once.
                  return ReorderableDelayedDragStartListener(
                    key: ValueKey(id),
                    index: i,
                    child: Material(
                      type: MaterialType.transparency,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: ExcludeSemantics(
                          child: CircleAvatar(
                            radius: 16,
                            backgroundColor: scheme.primaryContainer,
                            foregroundColor: scheme.onPrimaryContainer,
                            child: Text(
                              '$place',
                              style: text.labelLarge?.copyWith(
                                color: scheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                        ),
                        title: Text(
                          textOf[id] ?? '',
                          semanticsLabel: l10n.pollRankPlace(
                            place,
                            textOf[id] ?? '',
                          ),
                        ),
                        subtitle: Text(
                          l10n.pollOptionPoints(placePoints(place, count)),
                        ),
                        trailing: ReorderableDragStartListener(
                          index: i,
                          child: const Padding(
                            padding: EdgeInsets.all(Space.sm),
                            child: Icon(Icons.drag_indicator),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: Space.lg),
            FilledButton(
              onPressed: () => Navigator.of(context).pop([..._order]),
              child: Text(
                widget.voted ? l10n.pollRankSave : l10n.pollRankSubmit,
              ),
            ),
            if (widget.voted) ...[
              const SizedBox(height: Space.sm),
              TextButton(
                onPressed: () => Navigator.of(context).pop(const <String>[]),
                child: Text(l10n.pollTakeBackAction),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
