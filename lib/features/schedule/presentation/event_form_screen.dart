import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/core/services/time_zone_names.dart';
import 'package:battleplan/core/services/time_zones.dart';
import 'package:battleplan/core/widgets/adaptive_sheet.dart';
import 'package:battleplan/core/widgets/camp_app_bar.dart';
import 'package:battleplan/core/widgets/card_dialog.dart';
import 'package:battleplan/core/widgets/confirm_dialog.dart';
import 'package:battleplan/core/widgets/event_time_picker.dart';
import 'package:battleplan/core/widgets/skeleton.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/features/admin/application/providers.dart'
    show switchedOffProvider;
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/groups.dart';
import 'package:battleplan/features/schedule/application/providers.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/event_draft.dart';
import 'package:battleplan/features/schedule/domain/event_repository.dart';
import 'package:battleplan/features/schedule/domain/places.dart';
import 'package:battleplan/features/schedule/domain/recurrence.dart';
import 'package:battleplan/features/schedule/domain/schedule_rules.dart';
import 'package:battleplan/features/schedule/domain/website.dart';
import 'package:battleplan/features/schedule/presentation/event_actions.dart';
import 'package:battleplan/features/schedule/presentation/find_place.dart';
import 'package:battleplan/features/schedule/presentation/google_address.dart';
import 'package:battleplan/features/schedule/presentation/place_field.dart';
import 'package:battleplan/features/schedule/presentation/schedule_format.dart';
import 'package:battleplan/features/schedule/presentation/schedule_widgets.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Waits for what the form starts from (the team, and the event being
/// edited or duplicated), then shows [EventFormScreen].
class EventFormRoute extends ConsumerWidget {
  const new({
    required this.groupId,
    this.eventId,
    this.fromEventId,
    this.day,
    this.scope,
    super.key,
  });

  final GroupId groupId;

  /// Editing this event.
  final EventId? eventId;

  /// Duplicating this event (SCHED-3).
  final EventId? fromEventId;

  /// The day a new event is for, when it was added from that day on
  /// Calendar (#221).
  final DateTime? day;

  /// For a series event: this one, or this and the following (SCHED-6).
  final SeriesScope? scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ReadOnlyPage.showsOn(ref, groupId)) return const ReadOnlyPage();
    final l10n = AppLocalizations.of(context);
    final group = ref.watch(settledGroupProvider(groupId)).value;
    final sourceId = eventId ?? fromEventId;
    // Without its counts: the form doesn't show them (#54).
    final source = sourceId == null
        ? null
        : ref.watch(
            eventProvider(sourceId)
                .select((e) => e.whenData((e) => e?.withoutAnswers())),
          );
    final series = source?.value?.seriesId == null || eventId == null
        ? null
        : ref.watch(eventSeriesProvider(source!.value!.seriesId!));
    final ready =
        group != null &&
        (source == null || source.hasValue) &&
        (series == null || series.hasValue);
    if (!ready) {
      return const Scaffold(appBar: CampAppBar(), body: SkeletonList());
    }
    if (sourceId != null && source!.value == null) {
      return Scaffold(
        appBar: const CampAppBar(),
        body: Center(child: Text(l10n.eventNotFound)),
      );
    }
    return EventFormScreen(
      group: group,
      editing: eventId == null ? null : source!.value,
      duplicateOf: fromEventId == null ? null : source!.value,
      day: day,
      series: series?.value,
      scope: scope,
    );
  }
}

/// New, edit, and Duplicate (SCHED-3, SCHED-6): type, title (left blank,
/// a game is "vs. Opponent" and a Practice, Meeting or Social its type's
/// name), date, times or all day, time zone, place, notes,
/// game fields, RSVPs and deadline, reminders, Notify team, Post to chat,
/// and Repeat with its dates, which a tap skips. An edit shows Notify team
/// once its date, time, or place changes (#179).
///
/// A season goes in quickly (#224): "Save and add another" keeps the form
/// open on the next event, a week on, and the team gets one notification
/// for all of them; the first game copies the last home game; the team's
/// places are a tap away; and what's rarely changed waits under More
/// options.
class EventFormScreen extends ConsumerStatefulWidget {
  const new({
    required this.group,
    this.editing,
    this.duplicateOf,
    this.day,
    this.series,
    this.scope,
    super.key,
  });

  final Group group;
  final Event? editing;
  final Event? duplicateOf;

  /// The day a blank new event starts on; its usual one when null.
  final DateTime? day;
  final EventSeries? series;
  final SeriesScope? scope;

  @override
  ConsumerState<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends ConsumerState<EventFormScreen> {
  late EventDraft _draft;

  /// What the form opened with, or started the next event with (#224), to
  /// tell whether anything has been filled in.
  late EventDraft _initial;
  final _title = TextEditingController();
  final _notes = TextEditingController();
  final _website = TextEditingController();
  final _place = TextEditingController();
  final _address = TextEditingController();
  final _locationNote = TextEditingController();
  final _opponent = TextEditingController();

  // One per field Save can find a problem with: Save scrolls to the first
  // and puts the cursor there (#17, 2026-11-16: only the date did, and a
  // missing title was marked off screen).
  final _titleFocus = FocusNode();
  final _notesFocus = FocusNode();
  final _websiteFocus = FocusNode();
  final _placeFocus = FocusNode();
  final _addressFocus = FocusNode();
  final _locationNoteFocus = FocusNode();
  final _opponentFocus = FocusNode();
  final _dateFocus = FocusNode();
  final _deadlineFocus = FocusNode();
  final _remindersFocus = FocusNode();
  final _repeatFocus = FocusNode();
  bool _saving = false;
  bool _tried = false;

  /// Notify team on an edit (#179): checked, so a new date, time, or place
  /// tells the team as it always has, until the person editing unchecks
  /// it (a late-night fix that shouldn't wake anyone).
  bool _notifyChange = true;

  /// A team event's title, picked from the list (#138); null on a group,
  /// whose titles are typed.
  TitleChoice? _choice;

  /// The events added so far with Save and add another (#224); null before
  /// the first.
  _Added? _added;

  /// Whether More options is open (#224): on an edit, where whoever came to
  /// change one thing shouldn't have to look for it.
  late bool _moreOpen = widget.editing != null;

  /// Whether the location note is with the place rather than under More
  /// options: when one came along with it, since "Field 4" may be wrong for
  /// the next game (#224). Settled when the form fills in a place, so the
  /// box never moves while someone types in it.
  bool _noteShown = false;

  /// Whether the form has put a place in by itself (#224), from the event
  /// before or the last home game, and which (null for none). While it's
  /// as it was put, picking Home or Away changes it ([_pickSide]).
  bool _placed = false;
  EventLocation? _placedAt;

  /// Where the home games being added are.
  EventLocation? _homePlace;

  Event? get _editing => widget.editing;
  bool get _isNew => _editing == null;
  bool get _seriesEdit => _editing?.inSeries ?? false;
  bool get _following => _seriesEdit && widget.scope == SeriesScope.following;

  /// Repeat shows on new events and on "This and following" edits.
  bool get _canRepeat => _isNew || _following;

  @override
  void initState() {
    super.initState();
    final group = widget.group;
    final source = _editing ?? widget.duplicateOf;
    if (source != null) {
      _draft = EventDraft.fromEvent(
        source,
        duplicate: widget.duplicateOf != null,
      );
      final from = _editing?.seriesDate;
      if (_following && widget.series != null && from != null) {
        final old = widget.series!.recurrence;
        // The rule starts again on this event's series date, where the
        // server starts it, and keeps the whole series' count, less the
        // events before (SCHED-6).
        _draft = _draft.copyWith(
          repeat: RepeatRule.fromRecurrence(old),
          seriesFrom: from,
          countBefore: datesBefore(old, from),
        );
      }
    } else {
      // Today at 6 PM in the team's zone, or tomorrow once it's 6 PM
      // there, so it isn't over before it's saved (#17); or the day picked
      // on Calendar, whenever that is (#221), since Save asks about one
      // that's in the past.
      _draft = EventDraft(
        timeZone: group.timeZone,
        date:
            widget.day ??
            upcomingDay(
              group.timeZone,
              ref.read(clockProvider)(),
              startMinutes: defaultStartMinutes,
            ),
        reminderOffsets: group.settings.defaultReminderOffsets,
      );
    }
    _initial = _draft;
    // On a team the title is picked from a list, and only Other's is
    // typed (#138).
    if (group.hasPlayers) _choice = TitleChoice.of(_draft);
    _title.text = _choice == null || _choice == TitleChoice.other
        ? _draft.title
        : '';
    _notes.text = _draft.description;
    _website.text = _draft.website;
    _place.text = _draft.locationName;
    _address.text = _draft.locationAddress;
    _locationNote.text = _draft.locationNote;
    _noteShown = _draft.locationNote.isNotEmpty;
    _opponent.text = _draft.opponent;
    // On a duplicate the date is empty and gets focus (SCHED-3).
    if (widget.duplicateOf != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _dateFocus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    // Closing the form any way at all, its X, Back, a swipe, a link to
    // somewhere else, is being done adding (#224): the team is told now.
    // Best effort: the server tells them itself in a while (createEvent).
    if (_added case final added? when added.more) added.finish();
    for (final c in [
      _title,
      _notes,
      _website,
      _place,
      _address,
      _locationNote,
      _opponent,
    ]) {
      c.dispose();
    }
    for (final f in [
      _titleFocus,
      _notesFocus,
      _websiteFocus,
      _placeFocus,
      _addressFocus,
      _locationNoteFocus,
      _opponentFocus,
      _dateFocus,
      _deadlineFocus,
      _remindersFocus,
      _repeatFocus,
    ]) {
      f.dispose();
    }
    super.dispose();
  }

  /// The draft with what's typed in the text fields.
  EventDraft get _current => _draft.copyWith(
    title:
        _choice?.titleWith(
          _opponent.text,
          _draft.homeAway,
          typed: _title.text,
        ) ??
        _title.text,
    description: _notes.text,
    website: _website.text,
    locationName: _place.text,
    locationAddress: _address.text,
    locationNote: _locationNote.text,
    opponent: _opponent.text,
  );

  void _set(EventDraft Function(EventDraft d) change) =>
      setState(() => _draft = change(_draft));

  /// A type chip was picked. On a team the Title list follows it (a Social
  /// goes to Other), unless the list is on Other, where the title is the
  /// person's own (#138).
  void _pickType(EventType type) => setState(() {
    _draft = _draft.copyWith(type: type);
    final choice = _choice;
    if (choice == null || choice == TitleChoice.other) return;
    if (choice.type != type) _choice = TitleChoice.forType(type);
  });

  /// A title was picked from the list (#138): it sets the type too
  /// (Scrimmage a Scrimmage, #183). Other leaves a Social a Social, which
  /// has no place of its own on the list.
  void _pickTitle(TitleChoice choice) => setState(() {
    _choice = choice;
    if (choice == TitleChoice.other && _draft.type == EventType.social) return;
    _draft = _draft.copyWith(type: choice.type);
  });

  /// [choice] as the Title list writes it: its type's name.
  static String _titleLabel(AppLocalizations l10n, TitleChoice choice) =>
      typeLabel(l10n, choice.type);

  /// Home or Away was picked. A place the form put in by itself (#224) goes
  /// with the side it was for: an away game after a home one isn't at the
  /// home field, and a home game after it is again. One the person typed or
  /// picked stays, and so does any place when neither is picked.
  void _pickSide(HomeAway? side) {
    if (side != null && _placed && _current.location == _placedAt) {
      _putPlace(side == HomeAway.home ? _homePlace : null);
    }
    _set((d) => d.copyWith(homeAway: side));
  }

  /// Puts [place] in the place's boxes for the person, with its pin and
  /// note; null empties them (#224).
  void _putPlace(EventLocation? place) => setState(() {
    _place.text = place?.name ?? '';
    _address.text = place?.address ?? '';
    _locationNote.text = place?.note ?? '';
    _pickedAddress = null;
    _pinnedPlace = null;
    _draft = _draft.copyWith(locationPlaceId: place?.placeId);
    _noteShown = _locationNote.text.isNotEmpty;
    _placed = true;
    _placedAt = place;
  });

  /// "Same as your last home game" (#224): [game]'s times, arrival time and
  /// place, a week after it or on its next weekday to come, unless a day
  /// was picked already, here or on Calendar. Who they play is next.
  void _copyHomeGame(Event game) {
    final dayPicked = widget.day != null || _draft.date != _initial.date;
    final draft = _draft.likeHomeGame(
      game,
      date: dayPicked
          ? _draft.date
          : weekAfter(game, ref.read(clockProvider)()),
    );
    _set((_) => draft);
    _putPlace(draft.location);
    _homePlace = draft.location;
    unawaited(_goTo(_opponentFocus));
  }

  /// Starts the form on the event after [saved], a week later (#224), ready
  /// for a game's opponent.
  void _startNext(EventDraft saved) {
    final next = saved.next();
    setState(() {
      _draft = next;
      // A title typed for one game isn't the next one's.
      if (_choice != null && next.hasGameFields) {
        _choice = TitleChoice.forType(next.type);
      }
      _title.text = _choice == null || _choice == TitleChoice.other
          ? next.title
          : '';
      _opponent.clear();
      _tried = false;
      _moreOpen = false;
      _noteShown = _locationNote.text.isNotEmpty;
      _placed = true;
      _placedAt = next.location;
      if (next.homeAway == HomeAway.home) _homePlace = next.location;
      _initial = _current;
    });
    final l10n = AppLocalizations.of(context);
    // Over the date while the keyboard is up, so not for long.
    showAppSnackBar(context, l10n.eventSavedNext, brief: true);
    _announce(l10n.eventSavedNext);
    unawaited(_goTo(next.hasGameFields ? _opponentFocus : _dateFocus));
  }

  void _setRepeat(RepeatRule Function(RepeatRule r) change) =>
      _set((d) => d.copyWith(repeat: change(d.repeat ?? const RepeatRule())));

  bool get _touched => _current != _initial;

  /// The next game, with nothing in it yet (#224): there's nothing to save
  /// until its opponent, or anything else, is filled in. Without this, a
  /// second tap on Save and add another, or a last one on Save, put a game
  /// against nobody on the schedule.
  bool get _blankNext => _added != null && _draft.hasGameFields && !_touched;

  /// Whether saving [d] over the event it edits would tell the team
  /// (SCHED-6), as the server decides: a new date, start or end time, all
  /// day, or place (its pin and location note too), or on "This and
  /// following" a new repeat rule, which adds or removes dates. Only then
  /// does the edit form show Notify team (#179); a title or notes edit
  /// tells nobody anyway, and nor does any edit of a canceled event.
  bool _announcesChange(EventDraft d) {
    if (_isNew || (_editing?.isCanceled ?? false)) return false;
    final was = _initial;
    return d.startAt != was.startAt ||
        d.endAt != was.endAt ||
        d.allDay != was.allDay ||
        d.location != was.location ||
        (_following && d.savedRecurrence != was.savedRecurrence);
  }

  /// Whether this edit tells the team of its change (#179): always, unless
  /// Notify team is showing and unchecked.
  bool _notifies(EventDraft d) => !_announcesChange(d) || _notifyChange;

  Future<void> _leave() async {
    if (!_touched) {
      Navigator.of(context).pop();
      return;
    }
    if (await _discard() && mounted) Navigator.of(context).pop();
  }

  /// "Discard this event?", when something has been filled in.
  Future<bool> _discard() {
    final l10n = AppLocalizations.of(context);
    return showConfirmDialog(
      context,
      title: l10n.eventDiscardTitle,
      confirmLabel: l10n.eventDiscard,
      cancelLabel: l10n.cancel,
      destructive: true,
    );
  }

  /// Import a schedule instead (#221). An untouched form waits under it for
  /// Back. Import ends on the schedule, not here, so one with something
  /// filled in asks first, as closing it does, and gives way to Import.
  Future<void> _openImport() async {
    final path = '/g/${widget.group.id.value}/import';
    if (!_touched) {
      final from = AppLocalizations.of(context).eventNew;
      unawaited(context.push(path, extra: BackLabel(from)));
      return;
    }
    if (!await _discard() || !mounted) return;
    // The form may have been opened from the chat's setup card, so Back
    // doesn't say where it goes.
    context.pushReplacement(path, extra: const BackLabel(null));
  }

  DateTime _localDay(DateTime d) => DateTime(d.year, d.month, d.day);
  DateTime _utcDay(DateTime d) => DateTime.utc(d.year, d.month, d.day);

  Future<DateTime?> _pickDate(DateTime? initial) async {
    final now = DateTime.now();
    final day = _localDay(initial ?? now);
    // Past events can be added too, such as last season's.
    final first = DateTime(now.year - 1, now.month, now.day);
    final last = DateTime(now.year + 2, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: day,
      // The picker can't open on a day outside its range, and Calendar
      // goes further than this one's (#221), as an old event may have.
      firstDate: day.isBefore(first) ? day : first,
      lastDate: day.isAfter(last) ? day : last,
    );
    return picked == null ? null : _utcDay(picked);
  }

  /// Picks the event's date, opening on the day it has, or on a duplicate
  /// without one a week after the original, where a copy most often goes
  /// (#224), or its next weekday to come once that has gone by.
  Future<void> _pickStartDate() async {
    final source = widget.duplicateOf;
    final now = ref.read(clockProvider)();
    final day = await _pickDate(
      _draft.date ?? (source == null ? null : weekAfter(source, now)),
    );
    if (day != null) _set((d) => d.copyWith(date: day));
  }

  /// The place Google found that the event was just pinned to (#145):
  /// its name and line, shown over the boxes while the form is open, and
  /// never saved (Google's terms). Null for a pin that came with the event
  /// or a past place, which shows as pinned, without Google's words.
  FoundPlace? _pinnedPlace;

  /// The street address a pick put in the Address box (#164), which goes
  /// when another place is picked; null once it's typed over.
  String? _pickedAddress;

  /// Pins the event to [placeId] on Google Maps, or takes the pin off.
  void _pin(String? placeId, FoundPlace? found) => setState(() {
    _pinnedPlace = found;
    _draft = _draft.copyWith(locationPlaceId: placeId);
  });

  /// Find on Google Maps (#164): a search of its own, apart from the
  /// place's name. One of the team's places fills in its name, address and
  /// pin. A place Google found pins the event to it, and:
  ///
  /// * a street address, typed ahead, goes in the Address box (Google's
  ///   terms let that one be kept);
  /// * anything else, a school or a park, leaves the Address box to the
  ///   coach, and names the place with the words typed to find it when it
  ///   has no name yet: theirs, not Google's, and theirs to change.
  Future<void> _find(List<EventLocation> pastPlaces) async {
    final pick = await showFindPlace(context, places: pastPlaces);
    if (pick == null || !mounted) return;
    // The last pick's address doesn't follow a new place.
    if (_pickedAddress != null && _address.text == _pickedAddress) {
      _address.clear();
    }
    _pickedAddress = null;
    switch (pick) {
      case PastPick(:final place):
        _place.text = place.name;
        _address.text = place.address;
        _pin(place.placeId, null);
      case FoundPick(:final place, :final typed):
        if (place.isAddress) {
          _address.text = _fit(place.line, Limits.locationAddressMax);
          _pickedAddress = _address.text;
        } else if (_place.text.trim().isEmpty) {
          _place.text = _fit(typed, Limits.locationNameMax);
        }
        _pin(place.placeId, place);
    }
  }

  /// Street addresses for what's typed in the Address box (#164), near
  /// the device when the app may already see where that is; it's never
  /// asked for here, only in Find on Google Maps.
  Future<List<FoundPlace>> _addresses(String typed) async {
    final near =
        ref.read(searchNearProvider) ??
        await ref.read(searchNearProvider.notifier).find();
    return await ref
        .read(placeSearchRepositoryProvider)
        .search(typed, near: near, addresses: true);
  }

  /// A street address picked under the Address box (#164) pins the event
  /// to it, unless a place found before already has.
  void _addressPicked(String? placeId, FoundPlace? found) {
    if (_draft.locationPlaceId == null) _pin(placeId, found);
  }

  static String _fit(String text, int max) =>
      text.length <= max ? text : text.substring(0, max).trimRight();

  Future<int?> _pickTime(int minutes) async {
    final t = await showEventTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    );
    return t == null ? null : t.hour * 60 + t.minute;
  }

  Future<void> _pickDeadline() async {
    final d = _current;
    final start = d.startAt;
    final day = await _pickDate(
      start == null ? null : addDays(_utcDay(start), -1),
    );
    if (day == null || !mounted) return;
    final minutes = await _pickTime(d.allDay ? 12 * 60 : d.startMinutes);
    if (minutes == null) return;
    _set(
      (d) => d.copyWith(
        rsvpDeadline: ZonedTime.instantOf(d.timeZone, day, minutes),
        deadlineDaysBefore: null,
        deadlineMinutes: null,
      ),
    );
  }

  Future<void> _pickTimeZone() async {
    final l10n = AppLocalizations.of(context);
    final zones = await ref.read(timeZonesProvider).available();
    if (!mounted) return;
    final all = TimeZoneNames.ordered(
      zones,
      keep: [_draft.timeZone, widget.group.timeZone],
    );
    final picked = await showAdaptiveSheet<String>(
      context,
      builder: (_) => _TimeZoneList(zones: all, title: l10n.eventTimeZone),
    );
    if (picked != null) _set((d) => d.copyWith(timeZone: picked));
  }

  /// The field with [problem]: for a place, address, or location note too
  /// long, whichever it is.
  FocusNode _focusFor(DraftProblem problem, EventDraft d) => switch (problem) {
    DraftProblem.title => _titleFocus,
    DraftProblem.notes => _notesFocus,
    DraftProblem.website => _websiteFocus,
    DraftProblem.location =>
      tooLong(d.locationName, Limits.locationNameMax)
          ? _placeFocus
          : tooLong(d.locationAddress, Limits.locationAddressMax)
          ? _addressFocus
          : _locationNoteFocus,
    DraftProblem.opponent => _opponentFocus,
    DraftProblem.date => _dateFocus,
    DraftProblem.deadline => _deadlineFocus,
    DraftProblem.reminders => _remindersFocus,
    DraftProblem.repeat => _repeatFocus,
  };

  /// Scrolls [field] into view, a little below the top, and puts the
  /// cursor (or the focus) there, opening More options when it's in there
  /// (#224).
  Future<void> _goTo(FocusNode field) async {
    if (!_moreOpen && _inMore(field)) setState(() => _moreOpen = true);
    // What was just opened, or filled in, is there on the next frame.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final target = field.context;
    if (target != null && target.mounted) {
      await Scrollable.ensureVisible(
        target,
        alignment: 0.2,
        duration: Motion.of(context, Motion.normal),
        curve: Curves.easeOutCubic,
      );
    }
    if (mounted) field.requestFocus();
  }

  /// Whether [field] is under More options.
  bool _inMore(FocusNode field) =>
      field == _notesFocus ||
      field == _websiteFocus ||
      field == _deadlineFocus ||
      field == _remindersFocus ||
      (field == _locationNoteFocus && !_noteShown);

  /// Says [message] where a screen reader wouldn't hear the snackbar: iOS
  /// and macOS read live regions only now and then (Android and the web
  /// read the snackbar's).
  void _announce(String message) {
    final apple =
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
    if (kIsWeb || !apple) return;
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        message,
        Directionality.of(context),
      ),
    );
  }

  /// "This is in the past. Save anyway?" (#17): true to save, false to
  /// change the date, null when dismissed.
  Future<bool?> _askPast(AppLocalizations l10n) => showCardDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.eventPastTitle),
      content: Text(l10n.eventPastMessage),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.eventPastChange),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.eventPastSave),
        ),
      ],
    ),
  );

  /// Saves the event and closes the form, or with [another] stays on it for
  /// the next one (#224).
  Future<void> _save({bool another = false}) async {
    if (_saving) return;
    final l10n = AppLocalizations.of(context);
    final draft = _current;
    final now = ref.read(clockProvider)();
    setState(() => _tried = true);
    final problem = draft.problemAt(now);
    if (problem != null) {
      // The message stays, and Save goes to the field (#17).
      final message = _problemText(l10n, problem);
      showAppSnackBar(context, message);
      _announce(message);
      unawaited(_goTo(_focusFor(problem, draft)));
      return;
    }
    // A new event that has already started goes straight under Past, with
    // no reminders and no notification (the server sends none, #17): ask
    // first. Past events are allowed, as for last season's; editing one
    // (fixing last week's notes) doesn't ask.
    if (_isNew && draft.startsBefore(now)) {
      final save = await _askPast(l10n);
      if (!mounted || save != true) {
        if (save == false && mounted) {
          await _goTo(_dateFocus);
          if (mounted) await _pickStartDate();
        }
        return;
      }
    }
    final group = widget.group;
    if (_isNew && group.storageFull) {
      showStorageFull(context);
      return;
    }
    final repo = ref.read(eventRepositoryProvider);
    final uid = ref.read(authUserProvider).value?.uid;
    if (uid == null) return;
    setState(() => _saving = true);
    try {
      final editing = _editing;
      if (editing == null) {
        if (draft.repeat == null) {
          final before = _added;
          final id = await repo.createEvent(
            group.id,
            draft,
            createdBy: UserId(uid),
            addedWith: before?.first,
            more: another,
          );
          final added = _Added(
            repo: repo,
            first: before?.first ?? id,
            last: id,
            count: (before?.count ?? 0) + 1,
            type: before == null || before.type == draft.type
                ? draft.type
                : EventType.other,
            more: another,
          );
          if (!mounted) {
            // The form was closed while it saved.
            if (another) added.finish();
            return;
          }
          if (another) {
            _added = added;
            _startNext(draft);
          } else if (before != null) {
            // Back to where the form came from, not to the last of them.
            _added = added;
            Navigator.of(context).pop();
          } else {
            context.pushReplacement(
              '/g/${group.id.value}/schedule/e/${id.value}',
            );
          }
        } else {
          final result = await repo.createSeries(
            group.id,
            draft.recurrence!,
            draft.template,
          );
          if (!mounted) return;
          showAppSnackBar(
            context,
            l10n.seriesCreated(eventCount(l10n, draft.type, result.created)),
          );
          Navigator.of(context).pop();
        }
        return;
      }
      final notify = _notifies(draft);
      if (!editing.inSeries) {
        await repo.updateEvent(editing, draft, by: UserId(uid), notify: notify);
      } else if (!_following) {
        await repo.updateSeries(
          editing.id,
          SeriesScope.thisEvent,
          draft.template,
          date: dateKey(draft.date!),
          notify: notify,
        );
      } else {
        // Say what goes before it goes (SCHED-6).
        final dry = await repo.updateSeries(
          editing.id,
          SeriesScope.following,
          draft.template,
          recurrence: draft.recurrence,
          dryRun: true,
        );
        if (!mounted) return;
        final changes = seriesChangeLine(l10n, draft.type, dry);
        if (changes != null) {
          final ok = await showConfirmDialog(
            context,
            title: l10n.seriesSaveTitle,
            message: changes,
            confirmLabel: l10n.save,
            cancelLabel: l10n.cancel,
            destructive: dry.removed > 0,
          );
          if (!ok || !mounted) return;
        }
        await repo.updateSeries(
          editing.id,
          SeriesScope.following,
          draft.template,
          recurrence: draft.recurrence,
          notify: notify,
        );
      }
      if (mounted) Navigator.of(context).pop();
    } on AppFailure catch (e) {
      if (mounted) showSaveFailure(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _problemText(AppLocalizations l10n, DraftProblem p) => switch (p) {
    DraftProblem.title => l10n.eventProblemTitle,
    DraftProblem.date => l10n.eventProblemDate,
    DraftProblem.deadline => l10n.eventProblemDeadline,
    DraftProblem.repeat => l10n.eventProblemRepeat,
    DraftProblem.website => l10n.eventProblemWebsite,
    DraftProblem.notes ||
    DraftProblem.location ||
    DraftProblem.opponent ||
    DraftProblem.reminders => l10n.eventTooLong,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final d = _current;
    final title = _isNew ? l10n.eventNew : l10n.eventEditTitle;
    // The places the team's events have been at (#139).
    // Desktop has no place search: its form has the two boxes alone; nor
    // does anyone while a super admin has Google Maps turned off (#206).
    final canSearch =
        ref.watch(placeSearchRepositoryProvider).canSearch &&
        !ref.watch(switchedOffProvider(KillSwitch.maps));
    final pastPlaces =
        ref.watch(pastPlacesProvider(widget.group.id)).value ??
        const <EventLocation>[];
    // The last home game to copy, for the first one on a blank form (#224).
    final homeGame =
        _isNew &&
            widget.duplicateOf == null &&
            _added == null &&
            !_placed &&
            d.type == EventType.game &&
            d.homeAway != HomeAway.away &&
            d.location == null
        ? ref.watch(lastHomeGameProvider(widget.group.id)).value
        : null;
    // The time zone waits under More options (#224) unless it isn't the
    // person's own, when 6 PM isn't what they'd think.
    final zone = ref.watch(viewerTimeZoneProvider).value;
    final zoneShown = zone != null && zone != d.timeZone;
    // Repeat makes its own several.
    final canAddAnother = _isNew && d.repeat == null;
    // Under the form, over the keyboard, where a thumb is (#224); at the
    // form's end where the keyboard leaves little room for both.
    final media = MediaQuery.of(context);
    final barFits =
        media.size.height - media.viewInsets.bottom >=
        media.textScaler.scale(300).clamp(300, 480);
    final addAnother = OutlinedButton.icon(
      onPressed: _saving || _blankNext
          ? null
          : () => unawaited(_save(another: true)),
      icon: const Icon(AppIcons.add),
      label: Text(l10n.eventSaveAndAdd, textAlign: TextAlign.center),
    );
    final missingDate = d.date == null;
    // The address Google has for the pin, while none is typed (#165).
    final askGoogle =
        d.locationPlaceId != null &&
            _address.text.trim().isEmpty &&
            !ref.watch(switchedOffProvider(KillSwitch.maps))
        ? ref.watch(placeAddressProvider(d.locationPlaceId!))
        : null;
    final fromGoogle = askGoogle?.value;
    // Import a schedule, on a blank form (#221): someone editing an event or
    // copying one isn't about to type in a season.
    final canImport =
        _isNew &&
        widget.duplicateOf == null &&
        _added == null &&
        canImportSchedule(
          widget.group,
          ref.watch(myMembershipProvider(widget.group.id)),
        );

    return PopScope(
      canPop: !_touched,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          unawaited(_leave());
        } else if (_added case final added?) {
          // However it was closed: "Added 10 games." (#224).
          final message = l10n.seriesCreated(
            eventCount(l10n, added.type, added.count),
          );
          showAppSnackBar(context, message);
          _announce(message);
        }
      },
      child: Scaffold(
        appBar: CampAppBar(
          leading: IconButton(
            tooltip: l10n.cancel,
            icon: const Icon(AppIcons.close),
            onPressed: () => unawaited(_leave()),
          ),
          title: Text(title),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: Space.sm),
              // Nothing in the next game to save: done adding (#224).
              child: _blankNext
                  ? FilledButton(
                      onPressed: () => unawaited(_leave()),
                      child: Text(l10n.done),
                    )
                  : FilledButton(
                      onPressed: _saving ? null : () => unawaited(_save()),
                      child: Text(l10n.save),
                    ),
            ),
          ],
        ),
        // The Scaffold's own bottom bar, so a snackbar sits above it, and
        // lifted over the keyboard, which it isn't by itself.
        bottomNavigationBar: canAddAnother && barFits
            ? Padding(
                padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
                child: _AddAnotherBar(child: addAnother),
              )
            : null,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            // Every field stays built, scrolled away or not, so Save can
            // scroll to any of them (#17): a list lets go of what's far
            // off screen, and a field it let go of can't be found.
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(Space.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_saving) const LinearProgressIndicator(),
                  // Before the first box, where someone with a season to
                  // type in sees it in time (#221).
                  if (canImport) ...[
                    QuietRow(
                      icon: AppIcons.download,
                      label: l10n.scheduleImport,
                      onTap: _saving ? null : () => unawaited(_openImport()),
                      inset: 0,
                    ),
                    const SizedBox(height: Space.sm),
                  ],
                  Wrap(
                    spacing: Space.sm,
                    runSpacing: Space.xs,
                    children: [
                      for (final t in EventType.values)
                        ChoiceChip(
                          avatar: Icon(typeIcon(t), size: 18),
                          label: Text(typeLabel(l10n, t)),
                          selected: d.type == t,
                          onSelected: (_) => _pickType(t),
                        ),
                    ],
                  ),
                  const SizedBox(height: Space.lg),
                  // The first of a season's home games, in a tap (#224).
                  if (homeGame != null) ...[
                    QuietRow(
                      icon: AppIcons.history,
                      label: l10n.eventLikeLastHome,
                      detail: [
                        timeRange(l10n, homeGame, homeGame.timeZone),
                        ?placeLabel(l10n, homeGame.location),
                      ].join(' · '),
                      goes: false,
                      onTap: _saving ? null : () => _copyHomeGame(homeGame),
                      inset: 0,
                    ),
                    const SizedBox(height: Space.md),
                  ],
                  // A game's and a scrimmage's (#183).
                  if (d.hasGameFields) ...[
                    TextField(
                      controller: _opponent,
                      focusNode: _opponentFocus,
                      maxLength: Limits.opponentMax,
                      buildCounter: _nearLimit,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: l10n.eventOpponent,
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: Space.sm),
                    SegmentedButton<HomeAway>(
                      emptySelectionAllowed: true,
                      segments: [
                        ButtonSegment(
                          value: HomeAway.home,
                          label: Text(l10n.eventHome),
                        ),
                        ButtonSegment(
                          value: HomeAway.away,
                          label: Text(l10n.eventAway),
                        ),
                      ],
                      selected: {?d.homeAway},
                      onSelectionChanged: (s) =>
                          _pickSide(s.isEmpty ? null : s.first),
                    ),
                    const SizedBox(height: Space.md),
                  ],
                  if (_choice case final choice?) ...[
                    // On a team the title is picked (#138); what it shows
                    // as, when that isn't the word picked: "vs. Eagles".
                    DropdownButtonFormField<TitleChoice>(
                      key: ValueKey(choice),
                      initialValue: choice,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: l10n.eventTitle,
                        border: const OutlineInputBorder(),
                        helperText:
                            choice == TitleChoice.other ||
                                d.effectiveTitle == _titleLabel(l10n, choice)
                            ? null
                            : l10n.eventTitleShowsAs(d.effectiveTitle),
                      ),
                      items: [
                        for (final c in TitleChoice.values)
                          DropdownMenuItem(
                            value: c,
                            child: Text(_titleLabel(l10n, c)),
                          ),
                      ],
                      onChanged: (c) {
                        if (c == null) return;
                        _pickTitle(c);
                        // Other's box is next, ready to type in.
                        if (c == TitleChoice.other) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted) _titleFocus.requestFocus();
                          });
                        }
                      },
                    ),
                    if (choice == TitleChoice.other)
                      const SizedBox(height: Space.md),
                  ],
                  if (_choice == null || _choice == TitleChoice.other)
                    TextField(
                      controller: _title,
                      focusNode: _titleFocus,
                      maxLength: Limits.eventTitleMax,
                      buildCounter: _nearLimit,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        labelText: _choice == null
                            ? l10n.eventTitle
                            : l10n.eventTitleTyped,
                        border: const OutlineInputBorder(),
                        // What a blank title saves as, shown in the field
                        // so it's seen before Save, and following the type:
                        // "vs. Eagles", "Practice" (SCHED-3, #17). The
                        // label sits above it.
                        hintText: d.autoTitle.isEmpty ? null : d.autoTitle,
                        floatingLabelBehavior: d.autoTitle.isEmpty
                            ? null
                            : FloatingLabelBehavior.always,
                        errorText: _tried && d.effectiveTitle.isEmpty
                            ? l10n.eventProblemTitle
                            : null,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  _section(theme, l10n.eventWhen),
                  Focus(
                    focusNode: _dateFocus,
                    child: Builder(
                      builder: (context) {
                        final focused = Focus.of(context).hasFocus;
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(AppIcons.event),
                          title: Text(
                            missingDate
                                ? l10n.eventPickDate
                                : dayLabel(l10n, d.date!),
                            style: missingDate && (_tried || focused)
                                ? TextStyle(color: scheme.error)
                                : null,
                          ),
                          subtitle: Text(l10n.eventDate),
                          selected: focused,
                          trailing: const Icon(AppIcons.edit),
                          onTap: () => unawaited(_pickStartDate()),
                        );
                      },
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.eventAllDay),
                    value: d.allDay,
                    onChanged: (v) => _set((d) => d.copyWith(allDay: v)),
                  ),
                  // A series event is one day; "This event" can move it but
                  // not stretch it.
                  if (d.allDay && !_repeats(d) && !_seriesEdit)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(AppIcons.event),
                      title: Text(
                        d.endDate == null
                            ? l10n.eventSameDay
                            : dayLabel(l10n, d.endDate!),
                      ),
                      subtitle: Text(l10n.eventLastDay),
                      trailing: const Icon(AppIcons.edit),
                      onTap: () async {
                        final day = await _pickDate(d.lastDay);
                        if (day != null) {
                          _set(
                            (d) =>
                                d.copyWith(endDate: day == d.date ? null : day),
                          );
                        }
                      },
                    ),
                  if (!d.allDay) _times(l10n, d),
                  if (zoneShown) _timeZoneRow(l10n, d),
                  // When to get there, on a game or a scrimmage (#183).
                  if (d.hasGameFields) ...[
                    const SizedBox(height: Space.sm),
                    DropdownButtonFormField<int?>(
                      initialValue: d.arriveMinutesBefore,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: l10n.eventArriveEarly,
                        border: const OutlineInputBorder(),
                      ),
                      items: [
                        DropdownMenuItem(child: Text(l10n.eventArriveNone)),
                        for (final m in const [10, 15, 20, 30, 45, 60, 90, 120])
                          DropdownMenuItem(
                            value: m,
                            child: Text(l10n.eventArrive(m)),
                          ),
                      ],
                      onChanged: (m) =>
                          _set((d) => d.copyWith(arriveMinutesBefore: m)),
                    ),
                  ],
                  if (_canRepeat) _repeatSection(context, d),
                  _section(theme, l10n.eventWhere),
                  // Find on Google Maps, a search of its own (#164), or
                  // the place it found, with another search and a way to
                  // take the pin off. Directions to it are in the Address
                  // box, as they are for any place.
                  if (d.locationPlaceId != null)
                    _PinnedRow(
                      found: _pinnedPlace,
                      onFind: canSearch
                          ? () => unawaited(_find(pastPlaces))
                          : null,
                      onRemove: () => _pin(null, null),
                    )
                  else if (canSearch)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: OutlinedButton.icon(
                        onPressed: () => unawaited(_find(pastPlaces)),
                        icon: const Icon(AppIcons.search),
                        label: Text(l10n.placeFind),
                      ),
                    ),
                  if (d.locationPlaceId != null || canSearch)
                    const SizedBox(height: Space.md),
                  // The places used most, a tap each while there's none
                  // (#224). The rest come up under the box below.
                  if (d.location == null && pastPlaces.isNotEmpty) ...[
                    Wrap(
                      spacing: Space.sm,
                      runSpacing: Space.xs,
                      children: [
                        for (final place in pastPlaces.take(3))
                          ActionChip(
                            avatar: const Icon(AppIcons.history, size: 18),
                            label: Text(
                              place.label,
                              overflow: TextOverflow.ellipsis,
                            ),
                            tooltip: place.address.isEmpty
                                ? null
                                : place.address,
                            onPressed: () => _usePlace(place),
                          ),
                      ],
                    ),
                    const SizedBox(height: Space.sm),
                  ],
                  // The coach's own name for the place (#164). The places
                  // the team's events have been at come up under it, and
                  // picking one fills in its address and pin too (#139).
                  PlaceField(
                    controller: _place,
                    address: _address,
                    focusNode: _placeFocus,
                    label: l10n.eventPlace,
                    hintText: l10n.eventPlaceHint,
                    maxLength: Limits.locationNameMax,
                    places: pastPlaces,
                    buildCounter: _nearLimit,
                    onChanged: () => setState(() {}),
                    onPinned: _pin,
                  ),
                  const SizedBox(height: Space.sm),
                  // The address, which the schedule shows. Street
                  // addresses come up under it as one is typed (#164): a
                  // number and the start of a street. A pinned place with
                  // none typed shows Google's in the empty box (#165),
                  // which is asked for when the event is shown and never
                  // saved, so the box's own text stays the coach's.
                  PlaceField(
                    controller: _address,
                    focusNode: _addressFocus,
                    label: l10n.eventAddress,
                    maxLength: Limits.locationAddressMax,
                    buildCounter: _nearLimit,
                    hintText: fromGoogle?.full,
                    hintShown: fromGoogle != null,
                    helper: fromGoogle == null
                        ? null
                        : _GoogleAddressHelper(
                            text: l10n.eventAddressFromGoogle,
                          ),
                    // Google has none, or can't be asked: the address is
                    // the coach's to type.
                    helperText: askGoogle != null && !askGoogle.isLoading
                        ? l10n.eventAddressNeeded
                        : null,
                    suffixIcon: d.location == null
                        ? null
                        : IconButton(
                            tooltip: l10n.eventOpenInMaps,
                            icon: const Icon(AppIcons.directions),
                            onPressed: () =>
                                unawaited(openDirections(ref, d.location!)),
                          ),
                    search: canSearch ? _addresses : null,
                    searches: startsAnAddress,
                    fill: (place) =>
                        _fit(place.line, Limits.locationAddressMax),
                    onPinned: _addressPicked,
                    onChanged: () => setState(() {}),
                  ),
                  if (_noteShown) ...[
                    const SizedBox(height: Space.sm),
                    _locationNoteBox(l10n, d),
                  ],
                  // Read once, when the event is made (ARCH §6.4).
                  if (_isNew)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(l10n.eventNotifyTeam),
                      subtitle: _added == null || !d.notifyTeam
                          ? null
                          : Text(l10n.eventNotifyOnce),
                      value: d.notifyTeam,
                      onChanged: (v) =>
                          _set((d) => d.copyWith(notifyTeam: v ?? false)),
                    )
                  // An edit's own Notify team (#179), once the date, time,
                  // or place has changed: checked, as a change always told
                  // the team; unchecked, nobody hears.
                  else if (_announcesChange(d))
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(l10n.eventNotifyTeam),
                      value: _notifyChange,
                      onChanged: (v) =>
                          setState(() => _notifyChange = v ?? false),
                    ),
                  const SizedBox(height: Space.sm),
                  _MoreOptions(
                    open: _moreOpen,
                    summary: _moreSummary(l10n, d),
                    onTap: () => setState(() => _moreOpen = !_moreOpen),
                  ),
                  if (_moreOpen) ...[
                    const SizedBox(height: Space.sm),
                    ..._more(context, d, zoneShown: zoneShown),
                  ],
                  if (canAddAnother && !barFits) ...[
                    const SizedBox(height: Space.lg),
                    addAnother,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Starts and Ends, beside each other (#224), or one over the other where
  /// they don't fit: a narrow screen, or large text.
  Widget _times(AppLocalizations l10n, EventDraft d) {
    Widget time({
      required String label,
      required int minutes,
      required IconData? icon,
      required void Function(int m) onPicked,
    }) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: icon == null ? null : Icon(icon),
      title: Text(_clock(minutes)),
      subtitle: Text(label),
      trailing: const Icon(AppIcons.edit),
      onTap: () async {
        final m = await _pickTime(minutes);
        if (m != null) onPicked(m);
      },
    );
    return LayoutBuilder(
      builder: (context, box) {
        final beside =
            box.maxWidth >= MediaQuery.textScalerOf(context).scale(260);
        final starts = time(
          label: l10n.eventStarts,
          minutes: d.startMinutes,
          icon: AppIcons.time,
          // Keep the length when the start moves.
          onPicked: (m) => _set(
            (d) => d.copyWith(
              startMinutes: m,
              endMinutes:
                  (m + (d.endMinutes - d.startMinutes) % (24 * 60)) % (24 * 60),
            ),
          ),
        );
        final ends = time(
          label: d.endMinutes <= d.startMinutes
              ? '${l10n.eventEnds} · ${l10n.eventEndsNextDay}'
              : l10n.eventEnds,
          minutes: d.endMinutes,
          icon: beside ? null : AppIcons.time,
          onPicked: (m) => _set((d) => d.copyWith(endMinutes: m)),
        );
        if (!beside) return Column(children: [starts, ends]);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: starts),
            const SizedBox(width: Space.lg),
            Expanded(child: ends),
          ],
        );
      },
    );
  }

  Widget _timeZoneRow(AppLocalizations l10n, EventDraft d) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: const Icon(AppIcons.timeZone),
    title: Text(TimeZoneNames.label(d.timeZone)),
    subtitle: Text(l10n.eventTimeZone),
    trailing: const Icon(AppIcons.edit),
    onTap: () => unawaited(_pickTimeZone()),
  );

  /// One of the team's places was tapped (#224): its name, address and pin.
  void _usePlace(EventLocation place) {
    _place.text = place.name;
    _address.text = place.address;
    _pickedAddress = null;
    _pin(place.placeId, null);
  }

  /// Where exactly, once there (#163). It goes with a place, so it waits
  /// for one: a note alone isn't a place.
  Widget _locationNoteBox(AppLocalizations l10n, EventDraft d) => TextField(
    controller: _locationNote,
    focusNode: _locationNoteFocus,
    enabled: d.location != null,
    maxLength: Limits.locationNoteMax,
    buildCounter: _nearLimit,
    textCapitalization: TextCapitalization.sentences,
    decoration: InputDecoration(
      labelText: l10n.eventLocationNote,
      hintText: l10n.eventLocationNoteHint,
      helperText: d.location == null ? l10n.eventLocationNoteNeedsPlace : null,
      border: const OutlineInputBorder(),
    ),
    onChanged: (_) => setState(() {}),
  );

  /// What's under More options (#224): what most events leave as it is.
  List<Widget> _more(
    BuildContext context,
    EventDraft d, {
    required bool zoneShown,
  }) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final deadline = d.deadline;
    return [
      if (!zoneShown) ...[
        _timeZoneRow(l10n, d),
        const SizedBox(height: Space.sm),
      ],
      if (!_noteShown) ...[
        _locationNoteBox(l10n, d),
        const SizedBox(height: Space.sm),
      ],
      TextField(
        controller: _notes,
        focusNode: _notesFocus,
        minLines: 2,
        maxLines: 6,
        maxLength: Limits.eventNotesMax,
        buildCounter: _nearLimit,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: l10n.eventNotes,
          border: const OutlineInputBorder(),
        ),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: Space.sm),
      // A web page for the event (#185): the tournament's
      // page, a sign-up form. Typed as people say it,
      // "example.com/cup"; saved as an https link, and only
      // a web address is taken (EventDraft.savedWebsite).
      TextField(
        controller: _website,
        focusNode: _websiteFocus,
        maxLength: Limits.eventWebsiteMax,
        buildCounter: _nearLimit,
        keyboardType: TextInputType.url,
        autocorrect: false,
        enableSuggestions: false,
        decoration: InputDecoration(
          labelText: l10n.eventWebsite,
          hintText: l10n.eventWebsiteHint,
          // Marked once Save has been tried, as the title is.
          errorText: switch (d.savedWebsite) {
            final link? when _tried && !isWebsite(link) =>
              l10n.eventProblemWebsite,
            _ => null,
          },
          border: const OutlineInputBorder(),
        ),
        onChanged: (_) => setState(() {}),
      ),
      _section(theme, l10n.eventRsvpTitle),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        title: Text(l10n.eventTakeRsvps),
        value: d.rsvpEnabled,
        onChanged: (v) => _set((d) => d.copyWith(rsvpEnabled: v ?? false)),
      ),
      // Series events have no deadline (ARCH §6.2).
      if (d.rsvpEnabled && d.repeat == null && !_seriesEdit)
        ListTile(
          focusNode: _deadlineFocus,
          contentPadding: EdgeInsets.zero,
          leading: const Icon(AppIcons.rsvp),
          title: Text(
            deadline == null
                ? (d.deadlineDaysBefore != null
                      ? l10n.eventDeadlineAfterDate
                      : l10n.eventNoDeadline)
                : '${dayLabel(l10n, ZonedTime.wallClock(d.timeZone, deadline))} '
                      '${timeIn(l10n, deadline, d.timeZone)}',
            style:
                _tried &&
                    d.problemAt(ref.read(clockProvider)()) ==
                        DraftProblem.deadline
                ? TextStyle(color: scheme.error)
                : null,
          ),
          subtitle: Text(l10n.eventRsvpDeadline),
          trailing: d.rsvpDeadline == null && d.deadlineDaysBefore == null
              ? const Icon(AppIcons.edit)
              : IconButton(
                  tooltip: l10n.eventClearDeadline,
                  icon: const Icon(AppIcons.close),
                  onPressed: () => _set(
                    (d) => d.copyWith(
                      rsvpDeadline: null,
                      deadlineDaysBefore: null,
                      deadlineMinutes: null,
                    ),
                  ),
                ),
          onTap: () => unawaited(_pickDeadline()),
        ),
      _section(theme, l10n.eventReminders),
      Wrap(
        spacing: Space.sm,
        runSpacing: Space.xs,
        children: [
          // None is a choice of its own (owner's request
          // 2026-11-08), picked while no time is.
          FilterChip(
            focusNode: _remindersFocus,
            label: Text(l10n.reminderNone),
            selected: d.reminderOffsets.isEmpty,
            onSelected: (_) =>
                _set((d) => d.copyWith(reminderOffsets: const [])),
          ),
          for (final m in reminderChoicesFor(allDay: d.allDay))
            FilterChip(
              label: Text(reminderLabel(l10n, m)),
              selected: d.reminderOffsets.contains(m),
              onSelected: (on) => _set(
                (d) => d.copyWith(
                  reminderOffsets: on
                      ? [...d.reminderOffsets, m]
                      : [
                          for (final o in d.reminderOffsets)
                            if (o != m) o,
                        ],
                ),
              ),
            ),
        ],
      ),
      Text(
        d.allDay ? l10n.eventRemindersAllDayHelp : l10n.eventRemindersHelp,
        style: theme.textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      if (_isNew) ...[
        const SizedBox(height: Space.md),
        // Starts unchecked: the event goes in the chat only when asked
        // (owner's request 2026-11-10, EventDraft).
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(l10n.eventPostToChat),
          value: d.postToChat,
          onChanged: (v) => _set((d) => d.copyWith(postToChat: v ?? false)),
        ),
      ],
    ];
  }

  /// What the More options row says while it's closed (#224): whatever in it
  /// isn't as a new event has it, so notes a copy brought along aren't
  /// missed, or else what's there to find.
  String _moreSummary(AppLocalizations l10n, EventDraft d) {
    final usual = widget.group.settings.defaultReminderOffsets.toSet();
    final set = [
      if (!_noteShown && d.location != null) d.locationNote.trim(),
      if (d.description.trim().isNotEmpty) l10n.eventMoreNotes,
      if (d.savedWebsite != null) l10n.eventMoreWebsite,
      if (!d.rsvpEnabled) l10n.eventMoreNoRsvps,
      if (d.rsvpEnabled &&
          d.repeat == null &&
          (d.rsvpDeadline != null || d.deadlineDaysBefore != null))
        l10n.eventMoreDeadline,
      if (!setEquals(d.reminderOffsets.toSet(), usual)) l10n.eventMoreReminders,
      if (_isNew && d.postToChat) l10n.eventMorePosts,
    ].where((t) => t.isNotEmpty);
    return set.isEmpty ? l10n.eventMoreHelp : set.join(' · ');
  }

  static Widget _section(ThemeData theme, String text) => Padding(
    padding: const EdgeInsets.only(top: Space.lg, bottom: Space.xs),
    child: Text(text, style: theme.textTheme.titleSmall),
  );

  /// A field's counter, only once its text is 80% of its limit (#17,
  /// 2026-11-16: "0/100", "0/200" and "0/2000" sat under empty fields on
  /// a long form). Null hides it and the room it takes.
  Widget? _nearLimit(
    BuildContext context, {
    required int currentLength,
    required bool isFocused,
    required int? maxLength,
  }) {
    if (maxLength == null || currentLength < maxLength * 0.8) return null;
    return Text('$currentLength/$maxLength');
  }

  /// Multi-day all-day events don't repeat; a repeating one is one day.
  bool _repeats(EventDraft d) => d.repeat != null;

  String _clock(int minutes) => MaterialLocalizations.of(context)
      .formatTimeOfDay(TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60));

  /// Repeat (SCHED-3): daily every N days, or weekly on days every N
  /// weeks; ends on a date or after N events; the dates it makes, which a
  /// tap skips, under "24 practices · Tue and Thu · Oct 13 – Dec 17".
  Widget _repeatSection(BuildContext context, EventDraft d) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final r = d.repeat;
    final rule = d.savedRecurrence;
    final dates = d.seriesDates;
    final firstDay = MaterialLocalizations.of(context).firstDayOfWeekIndex;
    // ISO weekdays in the locale's order (Sunday first in the US).
    final weekdays = [for (var i = 0; i < 7; i++) (firstDay + i + 6) % 7 + 1];
    final repeatValue = r?.freq;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: Space.md),
        DropdownButtonFormField<RepeatFreq?>(
          key: ValueKey('repeat-${r?.freq}'),
          focusNode: _repeatFocus,
          initialValue: repeatValue,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: l10n.eventRepeat,
            prefixIcon: const Icon(AppIcons.repeat),
            border: const OutlineInputBorder(),
          ),
          items: [
            // "This and following" keeps it a series.
            if (!_following) DropdownMenuItem(child: Text(l10n.repeatNever)),
            DropdownMenuItem(
              value: RepeatFreq.daily,
              child: Text(l10n.repeatDaily),
            ),
            DropdownMenuItem(
              value: RepeatFreq.weekly,
              child: Text(l10n.repeatWeekly),
            ),
          ],
          onChanged: (f) => _set((d) {
            if (f == null) return d.copyWith(repeat: null);
            final date = d.date;
            final current = d.repeat;
            return d.copyWith(
              allDay: d.allDay,
              endDate: null,
              repeat: (current ?? const RepeatRule()).copyWith(
                freq: f,
                byWeekday: (current?.byWeekday.isEmpty ?? true) && date != null
                    ? [date.weekday]
                    : current?.byWeekday ?? const [],
                untilDate:
                    current?.untilDate ??
                    (date == null ? null : dateKey(addDays(date, 8 * 7 - 1))),
              ),
            );
          }),
        ),
        if (r != null) ...[
          const SizedBox(height: Space.sm),
          Row(
            children: [
              Text(l10n.repeatEvery),
              const SizedBox(width: Space.sm),
              DropdownButton<int>(
                value: r.interval,
                items: [
                  for (var n = 1; n <= Limits.seriesIntervalMax; n++)
                    DropdownMenuItem(value: n, child: Text('$n')),
                ],
                onChanged: (n) =>
                    _setRepeat((r) => r.copyWith(interval: n ?? 1)),
              ),
              const SizedBox(width: Space.sm),
              Text(
                r.freq == RepeatFreq.daily
                    ? l10n.repeatDayUnit(r.interval)
                    : l10n.repeatWeekUnit(r.interval),
              ),
            ],
          ),
          if (r.freq == RepeatFreq.weekly)
            Wrap(
              spacing: Space.xs,
              children: [
                for (final w in weekdays)
                  FilterChip(
                    label: Text(weekdayShort(l10n, w)),
                    selected: r.byWeekday.contains(w),
                    onSelected: (on) => _setRepeat(
                      (r) => r.copyWith(
                        byWeekday: on
                            ? [...r.byWeekday, w]
                            : [
                                for (final x in r.byWeekday)
                                  if (x != w) x,
                              ],
                      ),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: Space.sm),
          Row(
            children: [
              Text(l10n.repeatEnds),
              const SizedBox(width: Space.md),
              Expanded(
                child: SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(value: true, label: Text(l10n.repeatEndsOn)),
                    ButtonSegment(
                      value: false,
                      label: Text(l10n.repeatEndsAfter),
                    ),
                  ],
                  selected: {r.endsOnDate},
                  onSelectionChanged: (s) =>
                      _setRepeat((r) => r.copyWith(endsOnDate: s.first)),
                ),
              ),
            ],
          ),
          if (r.endsOnDate)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(AppIcons.event),
              title: Text(
                r.untilDate == null
                    ? l10n.eventPickDate
                    : dayLabel(l10n, parseDateKey(r.untilDate!)),
              ),
              subtitle: Text(l10n.repeatUntil),
              trailing: const Icon(AppIcons.edit),
              onTap: () async {
                final day = await _pickDate(
                  r.untilDate == null ? d.date : parseDateKey(r.untilDate!),
                );
                if (day != null) {
                  _setRepeat((r) => r.copyWith(untilDate: dateKey(day)));
                }
              },
            )
          else
            Row(
              children: [
                IconButton(
                  tooltip: l10n.repeatFewer,
                  icon: const Icon(Icons.remove),
                  onPressed: r.count > 1
                      ? () => _setRepeat((r) => r.copyWith(count: r.count - 1))
                      : null,
                ),
                Text(l10n.repeatCount(r.count)),
                IconButton(
                  tooltip: l10n.repeatMore,
                  icon: const Icon(AppIcons.add),
                  onPressed: r.count < Limits.seriesEventsMax
                      ? () => _setRepeat((r) => r.copyWith(count: r.count + 1))
                      : null,
                ),
              ],
            ),
          if (rule != null && dates != null) ...[
            const SizedBox(height: Space.sm),
            Text(
              seriesSummary(l10n, d.type, rule, dates.dates),
              style: theme.textTheme.titleSmall?.copyWith(
                color: dates.dates.isEmpty ? scheme.error : null,
              ),
            ),
            if (dates.dates.isNotEmpty)
              Text(
                l10n.repeatSkipHelp,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            const SizedBox(height: Space.xs),
            Wrap(
              spacing: Space.xs,
              runSpacing: Space.xs,
              children: [
                for (final key in dates.dates)
                  ActionChip(
                    label: Text(dayLabel(l10n, parseDateKey(key))),
                    tooltip: l10n.repeatSkipDate,
                    onPressed: r.skipDates.length >= Limits.seriesSkipDatesMax
                        ? null
                        : () => _setRepeat(
                            (r) => r.copyWith(skipDates: [...r.skipDates, key]),
                          ),
                  ),
              ],
            ),
            if (dates.skipped.isNotEmpty) ...[
              const SizedBox(height: Space.sm),
              Text(l10n.repeatSkipped, style: theme.textTheme.labelMedium),
              const SizedBox(height: Space.xs),
              Wrap(
                spacing: Space.xs,
                runSpacing: Space.xs,
                children: [
                  for (final key in dates.skipped)
                    ActionChip(
                      label: Text(
                        dayLabel(l10n, parseDateKey(key)),
                        style: const TextStyle(
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                      tooltip: l10n.repeatRestoreDate,
                      onPressed: () => _setRepeat(
                        (r) => r.copyWith(
                          skipDates: [
                            for (final s in r.skipDates)
                              if (s != key) s,
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ],
      ],
    );
  }
}

/// The events added so far with Save and add another (#224).
@immutable
class _Added {
  const new({
    required this.repo,
    required this.first,
    required this.last,
    required this.count,
    required this.type,
    required this.more,
  });

  /// Where they were saved, for [finish] once the form is gone.
  final EventRepository repo;

  /// The first one, whose ID the rest carry.
  final EventId first;
  final EventId last;
  final int count;

  /// The type they all are, or Other once they aren't.
  final EventType type;

  /// Whether the last was saved with another to come, so the team's
  /// notification is waiting.
  final bool more;

  /// No more are coming. Nobody is there to hear that it failed, and the
  /// server tells the team by itself a while later.
  void finish() =>
      unawaited(repo.finishAdding(last).onError<Object>((_, _) {}));
}

/// The bar under the form with Save and add another (#224), as wide as the
/// form, under a line, clear of the home indicator.
class _AddAnotherBar extends StatelessWidget {
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.lg,
            vertical: Space.sm,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640 - 2 * Space.lg),
            child: SizedBox(width: double.infinity, child: child),
          ),
        ),
      ],
    ),
  );
}

/// The row that opens and closes More options (#224), saying what's in it.
class _MoreOptions extends StatelessWidget {
  const new({required this.open, required this.summary, required this.onTap});

  final bool open;

  /// Under the row's name while it's closed.
  final String summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      expanded: open,
      button: true,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(
          AppLocalizations.of(context).eventMoreOptions,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        subtitle: open ? null : Text(summary),
        trailing: Icon(open ? AppIcons.expandLess : AppIcons.expand),
        onTap: onTap,
      ),
    ),
  );
}

/// A searchable list of time zones.
class _TimeZoneList extends StatefulWidget {
  const new({required this.zones, required this.title});

  final List<String> zones;
  final String title;

  @override
  State<_TimeZoneList> createState() => _TimeZoneListState();
}

class _TimeZoneListState extends State<_TimeZoneList> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final shown = [
      for (final z in widget.zones)
        if (TimeZoneNames.matches(z, _query)) z,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.all(Space.lg),
          child: TextField(
            autofocus: true,
            decoration: InputDecoration(
              labelText: widget.title,
              hintText: l10n.eventTimeZoneSearch,
              border: const OutlineInputBorder(),
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final z in shown)
                ListTile(
                  title: Text(TimeZoneNames.label(z)),
                  onTap: () => Navigator.of(context).pop(z),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Under the Address box while it shows Google's address for the pin
/// (#165): whose it is, and how to show a different one.
class _GoogleAddressHelper extends StatelessWidget {
  const new({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style;
    return Text.rich(
      TextSpan(
        children: [
          // A span, not a widget in the line, so it's scaled once (#188).
          GoogleMapsCredit.span(
            onDark: GoogleMapsCredit.darkUnder(style.color),
            size: 12,
          ),
          TextSpan(text: '  ·  $text'),
        ],
      ),
    );
  }
}

/// The Google Maps place the event is pinned to (#145), over the place's
/// boxes (#164): Google's name for it and its line while the form that
/// found it is open (shown, never saved), else just that it's pinned;
/// another search; and a way to take the pin off.
class _PinnedRow extends StatelessWidget {
  const new({
    required this.found,
    required this.onFind,
    required this.onRemove,
  });

  final FoundPlace? found;

  /// Finds a different place; null where there's no search.
  final VoidCallback? onFind;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = GumdropColors.of(context).textMutedOnPage;
    final place = found;
    return Row(
      children: [
        Icon(AppIcons.location, size: 20, color: muted),
        const SizedBox(width: Space.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.placePinned,
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
              if (place != null)
                Text(
                  place.detail.isEmpty
                      ? place.name
                      : '${place.name} · ${place.detail}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
            ],
          ),
        ),
        if (onFind != null)
          IconButton(
            tooltip: l10n.placeFindAgain,
            icon: const Icon(AppIcons.search),
            onPressed: onFind,
          ),
        IconButton(
          tooltip: l10n.placeUnpin,
          icon: const Icon(AppIcons.close),
          onPressed: onRemove,
        ),
      ],
    );
  }
}
