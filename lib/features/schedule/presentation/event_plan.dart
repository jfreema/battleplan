import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_buttons.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/widgets/adaptive_sheet.dart';
import 'package:battleplan/core/widgets/card_dialog.dart';
import 'package:battleplan/core/widgets/confirm_dialog.dart';
import 'package:battleplan/core/widgets/empty_state.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/core/widgets/skeleton.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/chat/application/composer_text.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/groups.dart';
import 'package:battleplan/features/players/application/providers.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/schedule/application/providers.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/event_plan.dart';
import 'package:battleplan/features/schedule/domain/rsvp.dart';
import 'package:battleplan/features/schedule/domain/schedule_rules.dart';
import 'package:battleplan/features/schedule/presentation/event_actions.dart';
import 'package:battleplan/features/schedule/presentation/event_plan_format.dart';
import 'package:battleplan/features/schedule/presentation/event_plan_sheets.dart';
import 'package:battleplan/features/schedule/presentation/schedule_format.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The coaches' plan among an event's detail rows (SCHED-17, #216):
/// **Practice plan** on a practice, **Game plan** on a game or a scrimmage,
/// with what's in it and "Only coaches and admins see this." Shown only
/// where [canSeePlan] says, and nobody else's app asks for the plan.
class EventPlanRow extends ConsumerWidget {
  const new({required this.event, super.key});

  final Event event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final kind = PlanKind.of(event.type);
    if (kind == null) return const SizedBox.shrink();
    final plan = ref.watch(eventPlanProvider(event.id));
    return PageRow(
      icon: AppIcons.eventPlan,
      title: planTitle(l10n, kind),
      subtitle: [
        // Not "Add…" over a plan that hasn't come in, or couldn't.
        if (plan.hasValue) planSummary(l10n, plan.value, event, kind),
        l10n.planOnlyCoaches,
      ].join('\n'),
      subtitleMaxLines: null,
      onTap: () => unawaited(
        context.push(
          '/g/${event.groupId.value}/schedule/e/${event.id.value}/plan',
        ),
      ),
    );
  }
}

/// An event's plan (SCHED-17, #216), for its team's coaches and admins,
/// and super admins: a practice's activities, each at its time, or a
/// game's lineup; and notes. Every change but the notes saves as it's
/// made, and tells nobody.
class EventPlanScreen extends ConsumerWidget {
  const new({required this.groupId, required this.eventId, super.key});

  final GroupId groupId;
  final EventId eventId;

  /// Whether the page may go (the route's `onExit`), for the ways out that
  /// Back's own question doesn't see: a browser's Back, or a `go` from a
  /// notification. Yes unless there are notes that aren't saved; then it
  /// asks, and Save saves them first.
  static Future<bool> mayLeave() async {
    final page = _PlanPageState._open;
    if (page == null || !page.mounted || page._leaving || !page._dirty) {
      return true;
    }
    final ok = await page._confirmLeave();
    if (ok) page._leaving = true;
    return ok;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // Without its counts: the plan doesn't show them (#54).
    final async = ref.watch(
      eventProvider(eventId)
          .select((e) => e.whenData((e) => e?.withoutAnswers())),
    );
    final event = async.value;
    final group = ref.watch(settledGroupProvider(groupId)).value;
    final zone = ref.watch(viewerTimeZoneProvider).value;
    final me = ref.watch(myMembershipProvider(groupId));
    final user = ref.watch(authUserProvider).value;
    final superAdmin = user?.isSuperAdmin ?? false;
    final kind = event == null ? null : PlanKind.of(event.type);
    final title = planTitle(l10n, kind ?? PlanKind.practice);

    Widget page(Widget body) =>
        GumdropScaffold(maxWidth: 720, title: title, body: body);

    if (event == null || group == null || zone == null || user == null) {
      return page(
        async.isLoading || group == null || zone == null || user == null
            ? const SkeletonList()
            : async.hasError
            ? LoadError(onRetry: () => ref.invalidate(eventProvider(eventId)))
            : EmptyState(icon: AppIcons.event, message: l10n.eventNotFound),
      );
    }
    if (kind == null) {
      return page(EmptyState(icon: AppIcons.eventPlan, message: l10n.planNone));
    }
    if (!canSeePlan(event, group, me, superAdmin: superAdmin)) {
      // My memberships may still be on their way, from a link.
      return page(
        me == null && ref.watch(myMembershipsProvider).isLoading
            ? const SkeletonList()
            : EmptyState(
                icon: AppIcons.eventPlan,
                message: l10n.planNotAllowed,
              ),
      );
    }
    return _PlanPage(
      event: event,
      group: group,
      kind: kind,
      zone: zone,
      by: UserId(user.uid),
      canEdit: canEditPlan(event, group, me, superAdmin: superAdmin),
      // The chat takes messages from the team's members only (ADMIN-3), and
      // none from a read-only one (TEAM-18).
      canShare: me != null && !me.isReadOnly && !group.isArchived,
    );
  }
}

/// The plan itself, for someone who sees it.
class _PlanPage extends ConsumerStatefulWidget {
  const new({
    required this.event,
    required this.group,
    required this.kind,
    required this.zone,
    required this.by,
    required this.canEdit,
    required this.canShare,
  });

  final Event event;
  final Group group;
  final PlanKind kind;

  /// The viewer's time zone, for the activities' times (SCHED-9).
  final String zone;
  final UserId by;
  final bool canEdit;
  final bool canShare;

  @override
  ConsumerState<_PlanPage> createState() => _PlanPageState();
}

class _PlanPageState extends ConsumerState<_PlanPage> {
  /// The plan as I just left it, until the live one catches up, so a
  /// dragged row stays where it was dropped.
  EventPlan? _mine;

  final _notes = TextEditingController();

  /// The page on screen, for [EventPlanScreen.mayLeave].
  static _PlanPageState? _open;

  /// The notes as they're saved.
  String _savedNotes = '';

  /// What another coach saved in the notes while I was typing in them, so
  /// saving mine over theirs asks first; null when nobody has.
  String? _theirNotes;

  /// Leaving for good: the page no longer asks about the notes.
  bool _leaving = false;

  EventPlan get _empty =>
      EventPlan(groupId: widget.event.groupId, eventId: widget.event.id);

  /// The plan as it stands now, which every change starts from, so one made
  /// while a sheet was open isn't undone.
  EventPlan get _plan =>
      _mine ?? ref.read(eventPlanProvider(widget.event.id)).value ?? _empty;

  /// Typing in the notes that isn't saved.
  bool get _dirty => _notes.text.trim() != _savedNotes.trim();

  @override
  void initState() {
    super.initState();
    _open = this;
    _notes.addListener(() => setState(() {}));
    ref.listenManual(eventPlanProvider(widget.event.id), (_, next) {
      if (!next.hasValue || next.isLoading) return;
      _follow(next.value);
      if (_mine != null) setState(() => _mine = null);
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    if (_open == this) _open = null;
    _notes.dispose();
    super.dispose();
  }

  /// Fills the notes in when they change, unless I've typed over them.
  void _follow(EventPlan? plan) {
    final notes = plan?.notes ?? '';
    if (notes == _savedNotes) return;
    final typed = _dirty;
    _savedNotes = notes;
    if (!typed) {
      _setNotes(notes);
    } else if (plan?.updatedBy != widget.by.value) {
      _theirNotes = notes;
    }
  }

  /// Puts [text] in the notes box, with the cursor at its end.
  void _setNotes(String text) => _notes.value = TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: text.length),
  );

  /// Counts the notes as saved with [text] while [save] runs, and puts back
  /// what I'd typed, unsaved, when it can't be: by then the box may have
  /// gone back to the old notes, as the database takes back what it refuses.
  Future<bool> _withNotes(String text, Future<bool> Function() save) async {
    final typed = _notes.text;
    final before = _savedNotes;
    _savedNotes = text;
    _theirNotes = null;
    if (typed.trim() != text) _setNotes(text);
    final saved = await save();
    if (!saved && mounted) {
      setState(() => _savedNotes = before);
      // Unless I've typed more since.
      if (_notes.text == before || _notes.text == text) _setNotes(typed);
    }
    return saved;
  }

  /// Changes the plan's [parts] and saves them. It shows at once, and goes
  /// back if it can't be saved.
  Future<bool> _change(
    Set<PlanPart> parts,
    EventPlan Function(EventPlan plan) change,
  ) async {
    final next = change(_plan);
    setState(() => _mine = next);
    try {
      await ref
          .read(eventPlanRepositoryProvider)
          .save(next, parts: parts, by: widget.by);
      return true;
    } on AppFailure catch (e) {
      if (mounted) {
        setState(() => _mine = null);
        showSaveFailure(context, e);
      }
      return false;
    }
  }

  // --- Activities

  Future<void> _editActivity([PlanActivity? editing]) async {
    final draft = await showAdaptiveSheet<ActivityEdit>(
      context,
      builder: (_) => ActivityEditor(editing: editing),
    );
    if (draft == null || !mounted) return;
    await _change({PlanPart.activities}, (plan) {
      final id = editing?.id;
      final to = draft.activity;
      return plan.copyWith(
        activities: id == null
            ? [...plan.activities, ?to]
            : [
                // By its ID, wherever another coach has moved it since.
                for (final a in plan.activities)
                  if (a.id != id) a else ?to,
              ],
      );
    });
  }

  // --- The lineup

  Future<void> _addPlayers(
    List<Player> roster,
    Map<String, Rsvp>? answers, {
    bool bench = false,
  }) async {
    final l10n = AppLocalizations.of(context);
    final taken = {for (final s in _plan.lineup) s.playerId};
    final picked = await showAdaptiveSheet<List<PlayerId>>(
      context,
      builder: (_) => PlayersPicker(
        title: bench
            ? l10n.planBenchAdd
            : hasBattingOrder(widget.group.sport)
            ? l10n.planPlayersAdd
            : l10n.planStartersAdd,
        players: [
          for (final p in roster)
            if (!taken.contains(p.id)) p,
        ],
        rosterIsEmpty: roster.isEmpty,
        room: Limits.planLineupMax - _plan.lineup.length,
        // None until the answers are in, as on the lineup.
        markOf: (p) => answers == null ? null : _markOf(l10n, p.id, answers),
      ),
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    await _change({PlanPart.lineup}, (plan) {
      final already = {for (final s in plan.lineup) s.playerId};
      final added = [
        for (final id in picked)
          if (!already.contains(id)) LineupSpot(playerId: id, bench: bench),
      ];
      return plan.copyWith(
        lineup: [...plan.lineup, ...added].take(Limits.planLineupMax).toList(),
      );
    });
  }

  Future<void> _editSpot(LineupSpot spot, String name) async {
    final batting = hasBattingOrder(widget.group.sport);
    final edit = await showAdaptiveSheet<SpotEdit>(
      context,
      builder: (_) => SpotEditor(
        spot: spot,
        name: name,
        positions: positionsOf(widget.group.sport),
        hasBench: !batting,
      ),
    );
    if (edit == null || !mounted) return;
    await _change(
      {PlanPart.lineup},
      (plan) => plan.copyWith(
        lineup: [
          for (final s in plan.lineup)
            if (s.playerId != spot.playerId) s else ?edit.spot,
        ],
      ),
    );
  }

  /// Moves the player at [from] in [shown] (the batting order, the
  /// starters, or the bench) to [to], the rest of the lineup as it was.
  Future<void> _moveSpot(List<LineupSpot> shown, int from, int to) =>
      _change({PlanPart.lineup}, (plan) {
        final moved = movedItem(shown, from, to);
        final ids = {for (final s in moved) s.playerId};
        return plan.copyWith(
          lineup: [
            ...moved,
            for (final s in plan.lineup)
              if (!ids.contains(s.playerId)) s,
          ],
        );
      });

  /// Can't go, Maybe, or Hasn't answered, for a player in the lineup or
  /// one who could be; null for one who's going, and on an event that
  /// doesn't ask.
  PlayerMark? _markOf(
    AppLocalizations l10n,
    PlayerId id,
    Map<String, Rsvp> answers,
  ) {
    if (!widget.event.rsvpEnabled) return null;
    return switch (answers[id.value]?.status) {
      null => (label: l10n.planNoAnswer, cannotGo: false),
      RsvpStatus.going => null,
      RsvpStatus.maybe => (label: l10n.rsvpMaybe, cannotGo: false),
      RsvpStatus.notGoing => (label: l10n.rsvpNotGoing, cannotGo: true),
    };
  }

  /// Puts the lineup in the team's chat box for the coach to check and
  /// send (SCHED-17): the names and positions alone, never the notes or
  /// who can't come.
  Future<void> _shareLineup(Map<PlayerId, Player> players) async {
    if (_dirty && !await _confirmLeave()) return;
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    ref
        .read(composerTextProvider(widget.event.groupId).notifier)
        .put(
          lineupMessage(
            l10n,
            widget.event,
            _plan,
            players,
            date: _dateOf(l10n, widget.event),
            batting: hasBattingOrder(widget.group.sport),
          ),
          about: widget.event.id.value,
        );
    setState(() => _leaving = true);
    context.go('/g/${widget.event.groupId.value}/chat');
  }

  // --- Copying

  /// "Oct 17", the event's own day (SCHED-9).
  String _dateOf(AppLocalizations l10n, Event e) =>
      shortDate(l10n, dayOf(e, widget.zone));

  Future<void> _copy(Set<PlayerId> onTeam) async {
    final l10n = AppLocalizations.of(context);
    final kind = widget.kind;
    final from = await showAdaptiveSheet<PlanToCopy>(
      context,
      builder: (_) =>
          CopyPlanPicker(event: widget.event, kind: kind, zone: widget.zone),
    );
    if (from == null || !mounted) return;
    final title = from.event.title;
    final date = _dateOf(l10n, from.event);
    if (_dirty || _plan.hasAny(kind)) {
      final ok = await showConfirmDialog(
        context,
        title: l10n.planReplaceTitle,
        message: kind == PlanKind.practice
            ? l10n.planReplacePractice(title, date)
            : l10n.planReplaceGame(title, date),
        confirmLabel: l10n.planReplace,
        cancelLabel: l10n.cancel,
      );
      if (!ok || !mounted) return;
    }
    // What I'd typed is replaced too.
    final part = kind == PlanKind.practice
        ? PlanPart.activities
        : PlanPart.lineup;
    final saved = await _withNotes(
      from.plan.notes,
      () => _change({
        part,
        PlanPart.notes,
      }, (plan) => plan.withCopyOf(from.plan, kind, onTeam: onTeam)),
    );
    if (saved && mounted) {
      showAppSnackBar(context, l10n.planCopied(title, date));
    }
  }

  // --- The notes

  /// Saves the notes, asking first when they'd replace another coach's.
  Future<bool> _saveNotes() async {
    final l10n = AppLocalizations.of(context);
    if (_theirNotes case final theirs? when theirs.isNotEmpty) {
      final ok = await showConfirmDialog(
        context,
        title: l10n.planNotesChangedTitle,
        message: l10n.planNotesChanged(theirs),
        confirmLabel: l10n.planReplace,
        cancelLabel: l10n.cancel,
      );
      if (!ok || !mounted) return false;
    }
    final text = planText(_notes.text, Limits.planNotesMax);
    final saved = _withNotes(
      text,
      () => _change({PlanPart.notes}, (plan) => plan.copyWith(notes: text)),
    );
    // With no connection the phone keeps the change and sends it later, so
    // nothing waits for that: not Save notes' word, nor leaving.
    final ok = await saved.timeout(
      const Duration(seconds: 3),
      onTimeout: () => true,
    );
    if (ok && mounted) showAppSnackBar(context, l10n.planNotesSaved);
    return ok;
  }

  /// "Save your changes?" over notes that aren't saved: Discard leaves
  /// them, Save saves them first, and closing it stays. True to go.
  Future<bool> _confirmLeave() async {
    final l10n = AppLocalizations.of(context);
    final choice = await showCardDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.leaveUnsavedTitle),
        content: Text(l10n.planNotesUnsaved),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: GumdropColors.of(context).cherry.text,
            ),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.eventDiscard),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.save),
          ),
        ],
      ),
    );
    return switch (choice) {
      null => false,
      false => true,
      true => await _saveNotes(),
    };
  }

  Future<void> _leave() async {
    if (!await _confirmLeave() || !mounted) return;
    setState(() => _leaving = true);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final event = widget.event;
    final kind = widget.kind;
    final async = ref.watch(eventPlanProvider(event.id));
    final fromEvent = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    final c = GumdropColors.of(context);
    final text = Theme.of(context).textTheme;

    final Widget body;
    if (!async.hasValue && _mine == null) {
      body = async.hasError
          ? LoadError(
              onRetry: () => ref.invalidate(eventPlanProvider(event.id)),
            )
          : const SkeletonList();
    } else {
      final plan = _mine ?? async.value ?? _empty;
      body = CustomScrollView(
        slivers: [
          _section(
            top: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // From a link, with no event under it, the event's name is
                // on the page instead of beside the back arrow.
                if (!fromEvent) ...[
                  Text(
                    event.title,
                    style: text.titleMedium?.copyWith(color: c.textOnPage),
                  ),
                  const SizedBox(height: Space.xs),
                ],
                Text(
                  l10n.planOnlyCoaches,
                  style: text.bodyMedium?.copyWith(color: c.textMutedOnPage),
                ),
              ],
            ),
          ),
          ...switch (kind) {
            PlanKind.practice => _activities(context, plan),
            PlanKind.game => _lineup(context, plan),
          },
          _section(
            top: Space.xl,
            // Above the phone's own bar (#239).
            bottom: Space.xxl + MediaQuery.paddingOf(context).bottom,
            child: _notesBox(context),
          ),
        ],
      );
    }
    return PopScope(
      canPop: _leaving || !_dirty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) unawaited(_leave());
      },
      child: GumdropScaffold(
        maxWidth: 720,
        title: planTitle(l10n, kind),
        backLabel: backLabelFrom(context, event.title),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: body,
          ),
        ),
      ),
    );
  }

  /// A part of the page, in its 20 px margins (SPEC §7.3).
  static Widget _section({
    required Widget child,
    double top = 0,
    double bottom = 0,
  }) => SliverPadding(
    padding: EdgeInsets.fromLTRB(Space.page, top, Space.page, bottom),
    sliver: SliverToBoxAdapter(child: child),
  );

  // --- What a practice's plan shows

  List<Widget> _activities(BuildContext context, EventPlan plan) {
    final l10n = AppLocalizations.of(context);
    final event = widget.event;
    final list = plan.activities;
    final length = minutesOf(event);
    final over = length == null ? 0 : plan.minutes - length;
    final full = list.length >= Limits.planActivitiesMax;
    final times = event.allDay ? null : activityTimes(event.startAt, list);
    final muted = _muted(context);
    return [
      _section(
        top: Space.lg,
        bottom: Space.sm,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionLabel(l10n.planActivities),
            if (list.isEmpty)
              Text(l10n.planActivitiesEmpty, style: muted)
            else
              Text.rich(
                TextSpan(
                  text: planMinutesLine(l10n, plan, event),
                  children: [
                    if (over > 0)
                      TextSpan(
                        text: ' · ${l10n.planMinutesOver(over)}',
                        style: TextStyle(
                          color: GumdropColors.of(context).cherry.text,
                          fontWeight: AppFonts.bold,
                        ),
                      ),
                  ],
                ),
                style: muted,
              ),
          ],
        ),
      ),
      _DragList(
        count: list.length,
        canDrag: widget.canEdit,
        onMove: (from, to) => unawaited(
          _change(
            {PlanPart.activities},
            (plan) =>
                plan.copyWith(activities: movedItem(plan.activities, from, to)),
          ),
        ),
        idOf: (i) => list[i].id,
        itemBuilder: (context, i, handle) => _ActivityTile(
          activity: list[i],
          time: times == null ? null : timeIn(l10n, times[i], widget.zone),
          onTap: widget.canEdit
              ? () => unawaited(_editActivity(list[i]))
              : null,
          handle: handle,
        ),
      ),
      if (widget.canEdit)
        _section(
          top: Space.sm,
          child: _Buttons(
            full: full
                ? l10n.planActivitiesFull(Limits.planActivitiesMax)
                : null,
            children: [
              FilledButton.icon(
                onPressed: full ? null : () => unawaited(_editActivity()),
                icon: const Icon(AppIcons.add),
                label: Text(l10n.planActivityAdd),
              ),
              _copyButton(context, l10n.planCopyPractice, const {}),
            ],
          ),
        ),
    ];
  }

  // --- What a game's plan shows

  List<Widget> _lineup(BuildContext context, EventPlan plan) {
    final l10n = AppLocalizations.of(context);
    final event = widget.event;
    final batting = hasBattingOrder(widget.group.sport);
    final rosterAsync = ref.watch(playersProvider(event.groupId));
    final roster = rosterAsync.value ?? const <Player>[];
    final players = {for (final p in roster) p.id: p};
    final answers = {
      for (final r
          in (event.rsvpEnabled
                  ? ref.watch(eventRsvpsProvider(event.groupId, event.id)).value
                  : null) ??
              const <Rsvp>[])
        r.participantId: r,
    };
    // No marks until the answers are in: nobody "hasn't answered" before.
    final marked =
        event.rsvpEnabled &&
        ref.watch(eventRsvpsProvider(event.groupId, event.id)).hasValue;
    final muted = _muted(context);

    Widget list(List<LineupSpot> shown, {required bool numbered}) => _DragList(
      count: shown.length,
      canDrag: widget.canEdit,
      onMove: (from, to) => unawaited(_moveSpot(shown, from, to)),
      idOf: (i) => shown[i].playerId.value,
      itemBuilder: (context, i, handle) {
        final spot = shown[i];
        final player = players[spot.playerId];
        final name = player?.eventLabel ?? l10n.planPlayerGone;
        return _SpotTile(
          number: numbered ? i + 1 : null,
          // Blank rather than "No longer on the team" until the roster's in.
          name: player == null && !rosterAsync.hasValue ? '…' : name,
          position: spot.position,
          mark: marked && player != null
              ? _markOf(l10n, spot.playerId, answers)
              : null,
          onTap: widget.canEdit ? () => unawaited(_editSpot(spot, name)) : null,
          handle: handle,
        );
      },
    );

    Widget add(String label, {bool bench = false}) => FilledButton.icon(
      onPressed:
          !rosterAsync.hasValue || plan.lineup.length >= Limits.planLineupMax
          ? null
          : () => unawaited(
              _addPlayers(roster, marked ? answers : null, bench: bench),
            ),
      icon: const Icon(AppIcons.add),
      label: Text(label),
    );

    Widget heading(String label, {String? under}) => _section(
      top: Space.lg,
      bottom: Space.sm,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionLabel(label),
          if (under != null) Text(under, style: muted),
        ],
      ),
    );

    final full = plan.lineup.length >= Limits.planLineupMax
        ? l10n.planLineupFull(Limits.planLineupMax)
        : null;
    // The names and the buttons need the roster: say so when it won't load.
    final noRoster = [
      if (rosterAsync.hasError && !rosterAsync.hasValue)
        _section(
          top: Space.md,
          child: LoadError(
            inline: true,
            onRetry: () => ref.invalidate(playersProvider(event.groupId)),
          ),
        ),
    ];

    final shareable =
        widget.canShare &&
        plan.lineup.any((s) => players.containsKey(s.playerId));
    // Share lineup, with what it does right under it, then Copy.
    final last = [
      if (shareable)
        _section(
          top: Space.md,
          child: _Buttons(
            under: l10n.planShareLineupHelp,
            children: [
              FilledButton.icon(
                style: GumdropButtons.of(context)
                    .accent(GumdropColors.of(context).blueRaspberry),
                onPressed: () => unawaited(_shareLineup(players)),
                icon: const Icon(AppIcons.send),
                label: Text(l10n.planShareLineup),
              ),
            ],
          ),
        ),
      if (widget.canEdit && rosterAsync.hasValue)
        _section(
          top: Space.md,
          child: _Buttons(
            children: [
              _copyButton(context, l10n.planCopyGame, players.keys.toSet()),
            ],
          ),
        ),
    ];

    // Baseball and softball: one batting order (whoever was on a bench
    // before the team changed sports bats too).
    if (batting) {
      return [
        heading(
          l10n.planBattingOrder,
          under: plan.lineup.isEmpty ? l10n.planBattingOrderEmpty : null,
        ),
        list(plan.lineup, numbered: true),
        if (widget.canEdit)
          _section(
            top: Space.sm,
            child: _Buttons(full: full, children: [add(l10n.planPlayersAdd)]),
          ),
        ...noRoster,
        ...last,
      ];
    }
    final starters = plan.starters;
    final bench = plan.bench;
    return [
      heading(
        l10n.planStarters,
        under: plan.lineup.isEmpty
            ? l10n.planLineupEmpty
            : starters.isEmpty
            ? l10n.planNobodyStarts
            : null,
      ),
      list(starters, numbered: false),
      if (widget.canEdit)
        _section(
          top: Space.sm,
          child: _Buttons(full: full, children: [add(l10n.planStartersAdd)]),
        ),
      if (widget.canEdit || bench.isNotEmpty) ...[
        heading(
          l10n.planBench,
          under: bench.isEmpty ? l10n.planNobodyStarts : null,
        ),
        list(bench, numbered: false),
        if (widget.canEdit)
          _section(
            top: Space.sm,
            child: _Buttons(children: [add(l10n.planBenchAdd, bench: true)]),
          ),
      ],
      ...noRoster,
      ...last,
    ];
  }

  TextStyle? _muted(BuildContext context) =>
      Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: GumdropColors.of(context).textMutedOnPage);

  Widget _copyButton(
    BuildContext context,
    String label,
    Set<PlayerId> onTeam,
  ) => OutlinedButton.icon(
    onPressed: () => unawaited(_copy(onTeam)),
    icon: const Icon(AppIcons.copy),
    label: Text(label),
  );

  // --- The notes

  Widget _notesBox(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = _muted(context);
    if (!widget.canEdit) {
      if (_savedNotes.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionLabel(l10n.planNotes),
          const SizedBox(height: Space.sm),
          SelectionArea(
            child: SettingsPanel(
              child: Text(_savedNotes, style: gumdropFieldText(context)),
            ),
          ),
        ],
      );
    }
    final long = _notes.text.trim().length > Limits.planNotesMax;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LabeledField(
          label: l10n.planNotes,
          child: TextField(
            key: const Key('plan-notes'),
            controller: _notes,
            minLines: 3,
            maxLines: null,
            maxLength: Limits.planNotesMax,
            textCapitalization: TextCapitalization.sentences,
            style: gumdropFieldText(context),
            decoration: gumdropField(
              hint: widget.kind == PlanKind.practice
                  ? l10n.planNotesHintPractice
                  : l10n.planNotesHintGame,
            ),
          ),
        ),
        if (_dirty) ...[
          const SizedBox(height: Space.sm),
          _Buttons(
            children: [
              FilledButton(
                onPressed: long ? null : () => unawaited(_saveNotes()),
                child: Text(l10n.planNotesSave),
              ),
              Text(l10n.planNotesUnsaved, style: style),
            ],
          ),
        ],
      ],
    );
  }
}

/// Buttons side by side, wrapping where there's no room, with a line under
/// them: what a button does, or why one is off ([full]).
class _Buttons extends StatelessWidget {
  const new({required this.children, this.under, this.full});

  final List<Widget> children;
  final String? under;
  final String? full;

  @override
  Widget build(BuildContext context) {
    final line = full ?? under;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: Space.md,
          runSpacing: Space.md,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: children,
        ),
        if (line != null) ...[
          const SizedBox(height: Space.sm),
          Text(
            line,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: GumdropColors.of(context).textMutedOnPage),
          ),
        ],
      ],
    );
  }
}

/// Rows dragged into order by their handle, or by a long press anywhere on
/// one, as a ranked poll's are (#178); screen readers get Move up and Move
/// down. The page scrolls as a row is dragged past its edge.
class _DragList extends StatelessWidget {
  const new({
    required this.count,
    required this.canDrag,
    required this.onMove,
    required this.idOf,
    required this.itemBuilder,
  });

  final int count;
  final bool canDrag;
  final void Function(int from, int to) onMove;
  final String Function(int index) idOf;

  /// Builds a row around its handle, null when it can't be dragged.
  final Widget Function(BuildContext context, int index, Widget? handle)
  itemBuilder;

  @override
  Widget build(BuildContext context) {
    Widget item(BuildContext context, int i, Widget? handle) => Padding(
      key: ValueKey(idOf(i)),
      padding: const EdgeInsets.fromLTRB(Space.page, 0, Space.page, Space.sm),
      child: itemBuilder(context, i, handle),
    );
    if (!canDrag) {
      return SliverList.builder(
        itemCount: count,
        itemBuilder: (context, i) => item(context, i, null),
      );
    }
    return SliverReorderableList(
      itemCount: count,
      onReorderItem: onMove,
      proxyDecorator: (child, _, _) =>
          Material(type: MaterialType.transparency, child: child),
      itemBuilder: (context, i) => ReorderableDelayedDragStartListener(
        key: ValueKey(idOf(i)),
        index: i,
        child: item(
          context,
          i,
          ReorderableDragStartListener(
            index: i,
            child: const Padding(
              padding: EdgeInsets.all(Space.md),
              child: Icon(Icons.drag_indicator),
            ),
          ),
        ),
      ),
    );
  }
}

/// An activity: when it starts, what it is, how long, and its note.
class _ActivityTile extends StatelessWidget {
  const new({
    required this.activity,
    required this.time,
    required this.onTap,
    required this.handle,
  });

  final PlanActivity activity;

  /// "6:10 PM"; null on an all-day practice.
  final String? time;
  final VoidCallback? onTap;
  final Widget? handle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context).card;
    final a = activity;
    final note = a.note;
    // Large text has no room for the time beside the name.
    final under = MediaQuery.textScalerOf(context).scale(1) > 1.5;
    final minutes = a.minutes > 0 ? l10n.planMinutesShort(a.minutes) : null;
    return SettingsPanel(
      padding: const EdgeInsets.fromLTRB(10, 0, 0, 0),
      child: PageRow(
        leading: time == null || under
            ? null
            : ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 66),
                child: Text(
                  time!,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: AppFonts.bold,
                    color: c.textPrimary,
                  ),
                ),
              ),
        title: a.name,
        subtitle: [
          ?[if (under) ?time, ?minutes].join(' · ').nullIfEmpty,
          ?note,
        ].join('\n'),
        subtitleMaxLines: null,
        semanticsLabel: [
          ?time,
          a.name,
          if (a.minutes > 0) l10n.planMinutes(a.minutes),
          ?note,
        ].join(', '),
        onTap: onTap,
        chevron: false,
        trailing: handle,
        trailingActions: true,
        semanticsApart: handle == null,
      ),
    );
  }
}

/// A player in the lineup: their place in the batting order, their name
/// and position, and Can't go, Maybe, or Hasn't answered.
class _SpotTile extends StatelessWidget {
  const new({
    required this.number,
    required this.name,
    required this.position,
    required this.mark,
    required this.onTap,
    required this.handle,
  });

  final int? number;
  final String name;
  final String? position;
  final PlayerMark? mark;
  final VoidCallback? onTap;
  final Widget? handle;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context).card;
    final said = mark;
    final line = [?position, ?said?.label].join(' · ');
    return SettingsPanel(
      padding: const EdgeInsets.fromLTRB(10, 0, 0, 0),
      child: PageRow(
        leading: number == null
            ? null
            : ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 26),
                child: Text(
                  '$number',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    fontWeight: AppFonts.heavy,
                    color: c.textPrimary,
                  ),
                ),
              ),
        title: name,
        subtitle: line,
        subtitleSpan: said == null
            ? null
            : TextSpan(
                children: [
                  if (position != null) TextSpan(text: '$position · '),
                  TextSpan(text: said.label, style: markStyle(c, said)),
                ],
              ),
        subtitleMaxLines: null,
        semanticsLabel: [
          if (number != null) '$number',
          name,
          ?position,
          ?said?.label,
        ].join(', '),
        onTap: onTap,
        chevron: false,
        trailing: handle,
        trailingActions: true,
        semanticsApart: handle == null,
      ),
    );
  }
}

extension on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}
