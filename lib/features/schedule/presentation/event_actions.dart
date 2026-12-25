import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/calendar.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/core/widgets/card_dialog.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/groups/groups.dart';
import 'package:battleplan/features/schedule/application/providers.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/recurrence.dart';
import 'package:battleplan/features/schedule/domain/website.dart';
import 'package:battleplan/features/schedule/presentation/schedule_format.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The event actions that need a question first: series scope (SCHED-6,
/// SCHED-7), cancel, and delete; plus Add to calendar, Share, and
/// Directions (SCHED-4, SCHED-10).

/// "This event" or "This and following events"; null if dismissed.
Future<SeriesScope?> askSeriesScope(BuildContext context, String title) {
  final l10n = AppLocalizations.of(context);
  return showCardDialog<SeriesScope>(
    context: context,
    builder: (context) => SimpleDialog(
      title: Text(title),
      children: [
        SimpleDialogOption(
          onPressed: () => Navigator.of(context).pop(SeriesScope.thisEvent),
          child: Text(l10n.seriesThisEvent),
        ),
        SimpleDialogOption(
          onPressed: () => Navigator.of(context).pop(SeriesScope.following),
          child: Text(l10n.seriesFollowing),
        ),
      ],
    ),
  );
}

/// "Removes 4 practices; 9 people had answered." (SCHED-6), or null when
/// nothing would be removed. For a coach it goes on to say how many have a
/// plan (SCHED-17): "2 of them have plans, which are deleted too."
String? removalLine(AppLocalizations l10n, EventType type, SeriesResult dry) {
  if (dry.removed == 0) return null;
  return [
    l10n.seriesRemoves(
      eventCount(l10n, type, dry.removed),
      l10n.peopleHadAnswered(dry.removedRsvps),
    ),
    if (dry.removedPlans > 0)
      if (dry.removed == 1)
        l10n.planDeletedToo
      else
        l10n.planSeriesDeletedToo(dry.removedPlans),
  ].join(' ');
}

/// What a "This and following" save does to the series, before it does
/// it (SCHED-6): "Adds 2 practices." and "Removes 4 practices; 9 people
/// had answered.", or null when it adds and removes nothing.
String? seriesChangeLine(
  AppLocalizations l10n,
  EventType type,
  SeriesResult dry,
) {
  final parts = [
    if (dry.created > 0) l10n.seriesAdds(eventCount(l10n, type, dry.created)),
    ?removalLine(l10n, type, dry),
  ];
  return parts.isEmpty ? null : parts.join(' ');
}

/// The message for a failed action.
String failureText(AppLocalizations l10n, AppFailure e) => switch (e) {
  StorageFull() => l10n.storageFullMessage,
  PermissionDenied() => l10n.eventNotAllowed,
  _ => l10n.eventActionFailed,
};

/// Cancels [event] after asking, for a series this one or the rest
/// (SCHED-7), and how ([askCancel], #171). Returns true if it was
/// canceled.
Future<bool> cancelEventFlow(
  BuildContext context,
  WidgetRef ref,
  Event event,
) async {
  final l10n = AppLocalizations.of(context);
  SeriesScope? scope;
  if (event.inSeries) {
    scope = await askSeriesScope(context, l10n.seriesCancelTitle);
    if (scope == null || !context.mounted) return false;
  }
  final how = await askCancel(context, event, scope: scope);
  if (how == null || !context.mounted) return false;
  try {
    await _cancel(ref, event, scope, how);
    return true;
  } on AppFailure catch (e) {
    if (context.mounted) showAppSnackBar(context, failureText(l10n, e));
    return false;
  }
}

/// Cancels [event], or with a [scope] its series' event or the rest, as
/// [how] says.
Future<void> _cancel(
  WidgetRef ref,
  Event event,
  SeriesScope? scope,
  CancelOptions how,
) async {
  final repo = ref.read(eventRepositoryProvider);
  if (scope == null) {
    final uid = ref.read(authUserProvider).value!.uid;
    await repo.cancelEvent(event, UserId(uid), options: how);
  } else {
    await repo.cancelSeries(event.id, scope, options: how);
  }
}

/// Asks whether to cancel [event], and how (SCHED-7, #171): a note saying
/// why, Notify team (checked, as a cancel always told the team), and Post
/// to chat, checked for an event within a week
/// ([Event.cancelPostsByDefault]). With both unchecked nobody is told.
/// Null when they keep the event.
Future<CancelOptions?> askCancel(
  BuildContext context,
  Event event, {
  SeriesScope? scope,
}) {
  final l10n = AppLocalizations.of(context);
  return showCardDialog<CancelOptions>(
    context: context,
    builder: (context) => _CancelDialog(
      title: scope == SeriesScope.following
          ? l10n.eventCancelFollowingTitle
          : l10n.eventCancelTitle,
      postToChat: event.cancelPostsByDefault(DateTime.now()),
    ),
  );
}

/// The Cancel event question (#171): what canceling does, a note, and the
/// two checkboxes, as the new event form has them.
class _CancelDialog extends StatefulWidget {
  const new({required this.title, required this.postToChat});

  final String title;

  /// Whether Post to chat starts checked.
  final bool postToChat;

  @override
  State<_CancelDialog> createState() => _CancelDialogState();
}

class _CancelDialogState extends State<_CancelDialog> {
  final _note = TextEditingController();
  var _notify = true;
  late bool _post = widget.postToChat;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(widget.title),
      // The note's keyboard, or large text, leaves less room than it needs.
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.eventCancelBody),
          const SizedBox(height: Space.md),
          TextField(
            controller: _note,
            maxLength: Limits.eventCancelNoteMax,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: l10n.eventCancelNote,
              hintText: l10n.eventCancelNoteHint,
            ),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(l10n.eventNotifyTeam),
            value: _notify,
            onChanged: (v) => setState(() => _notify = v ?? false),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(l10n.eventPostToChat),
            value: _post,
            onChanged: (v) => setState(() => _post = v ?? false),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.eventKeep),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          ),
          onPressed: () => Navigator.of(context).pop(
            CancelOptions(
              notify: _notify,
              postToChat: _post,
              note: cleanCancelNote(_note.text),
            ),
          ),
          child: Text(l10n.eventCancel),
        ),
      ],
    );
  }
}

/// What the delete confirmation's buttons do.
enum _DeleteChoice { delete, cancelInstead }

/// Deletes [event] after asking (SCHED-7): within 7 days it suggests
/// canceling instead, which asks how as Cancel event does ([askCancel],
/// #171); for a series it asks the scope and says what goes with it.
/// Returns true if it was deleted.
Future<bool> deleteEventFlow(
  BuildContext context,
  WidgetRef ref,
  Event event,
) async {
  final l10n = AppLocalizations.of(context);
  final repo = ref.read(eventRepositoryProvider);
  SeriesScope? scope;
  String? removes;
  if (event.inSeries) {
    scope = await askSeriesScope(context, l10n.seriesDeleteTitle);
    if (scope == null || !context.mounted) return false;
    try {
      final dry = await repo.deleteSeries(event.id, scope, dryRun: true);
      removes = removalLine(l10n, event.type, dry);
    } on AppFailure catch (e) {
      if (context.mounted) showAppSnackBar(context, failureText(l10n, e));
      return false;
    }
    if (!context.mounted) return false;
  }
  // A one-off event's plan goes with it (SCHED-17). Its page has read the
  // plan already, and only for someone who sees it.
  final plan = eventPlanProvider(event.id);
  if (scope == null &&
      ref.exists(plan) &&
      !(ref.read(plan).value?.isEmpty ?? true)) {
    removes = l10n.planDeletedToo;
  }
  final now = DateTime.now();
  final soon =
      !event.isCanceled &&
      event.startAt.isAfter(now) &&
      event.startAt.difference(now) <= const Duration(days: 7);
  final choice = await showCardDialog<_DeleteChoice>(
    context: context,
    builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      return AlertDialog(
        title: Text(
          scope == SeriesScope.following
              ? l10n.eventDeleteFollowingTitle
              : l10n.eventDeleteTitle,
        ),
        content: Text(
          [
            ?removes,
            if (soon) l10n.eventDeleteSoonBody else l10n.eventDeleteBody,
          ].join('\n\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.eventKeep),
          ),
          if (soon)
            TextButton(
              onPressed: () =>
                  Navigator.of(context).pop(_DeleteChoice.cancelInstead),
              child: Text(l10n.eventCancelInstead),
            ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
            ),
            onPressed: () => Navigator.of(context).pop(_DeleteChoice.delete),
            child: Text(l10n.eventDelete),
          ),
        ],
      );
    },
  );
  if (choice == null || !context.mounted) return false;
  try {
    if (choice == _DeleteChoice.cancelInstead) {
      final how = await askCancel(context, event, scope: scope);
      if (how != null) await _cancel(ref, event, scope, how);
      return false;
    }
    if (scope == null) {
      await repo.deleteEvent(event);
    } else {
      await repo.deleteSeries(event.id, scope);
    }
    return true;
  } on AppFailure catch (e) {
    if (context.mounted) showAppSnackBar(context, failureText(l10n, e));
    return false;
  }
}

/// Adds [event] to the person's calendar (SCHED-10).
Future<void> addToCalendar(
  BuildContext context,
  WidgetRef ref,
  Event event,
) async {
  final l10n = AppLocalizations.of(context);
  final entry = CalendarEntry(
    id: event.id.value,
    title: event.isCanceled
        ? '${l10n.eventCanceled}: ${event.title}'
        : event.title,
    // Where exactly, once there (#163), first: the place's name and
    // address are its location, which calendars find on a map.
    description: [
      if (event.location?.note case final note? when note.isNotEmpty)
        l10n.eventLocationNoteLine(note),
      if (event.description.isNotEmpty) event.description,
      // The event's own link (#185); the entry's URL is the way back to
      // the event in the app.
      if (event.website case final link?) l10n.eventWebsiteLine(link),
    ].join('\n\n'),
    // Its name and address, or "Pinned on Google Maps" for a pin alone
    // (#149).
    location: switch (event.location) {
      final l? when l.mapsQuery.isNotEmpty => l.mapsQuery,
      final l => placeLabel(l10n, l) ?? '',
    },
    start: event.startAt,
    end: event.endAt,
    timeZone: event.timeZone,
    allDay: event.allDay,
    startDate: event.startDate == null ? null : parseDateKey(event.startDate!),
    endDate: event.endDate == null
        ? null
        : addDays(parseDateKey(event.endDate!), 1),
    url: ref.read(eventLinkProvider(event.groupId, event.id)),
  );
  final ok = await ref.read(calendarAdderProvider).add(entry);
  if (!ok && context.mounted) {
    showAppSnackBar(context, l10n.eventCalendarFailed);
  }
}

/// Shares a link to [event] (SCHED-4), or copies it where sharing isn't
/// available.
Future<void> shareEvent(
  BuildContext context,
  WidgetRef ref,
  Event event,
) async {
  final l10n = AppLocalizations.of(context);
  final link = ref.read(eventLinkProvider(event.groupId, event.id));
  final shared = await ref
      .read(sharerProvider)
      .shareLink(link, subject: event.title);
  if (shared) return;
  await Clipboard.setData(ClipboardData(text: link.toString()));
  if (context.mounted) showAppSnackBar(context, l10n.linkCopied);
}

/// Opens an event's website (#185) in the device's own browser, a new tab
/// on the web. Only a web address is ever opened ([websiteOf]), and it
/// says so when the device couldn't open it.
Future<void> openWebsite(
  BuildContext context,
  WidgetRef ref,
  String link,
) async {
  final l10n = AppLocalizations.of(context);
  final uri = switch (websiteOf(link)) {
    final site? => Uri.tryParse(site),
    null => null,
  };
  final opened = uri != null && await ref.read(linkOpenerProvider).open(uri);
  if (!opened && context.mounted) {
    showAppSnackBar(context, l10n.eventWebsiteFailed);
  }
}

/// Opens Maps with directions to the event's place (SCHED-4): the exact
/// place it's pinned to on Google Maps when it is (#145), else a search
/// for its name and address.
Future<void> openDirections(WidgetRef ref, EventLocation location) =>
    ref.read(linkOpenerProvider).open(directionsUri(location));

/// Google Maps for [location]. With a pin, Maps opens that place, and the
/// words only stand in should it not know the ID.
Uri directionsUri(EventLocation location) =>
    Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': location.mapsQuery.isEmpty ? 'Event' : location.mapsQuery,
      'query_place_id': ?location.placeId,
    });

/// Shows the storage-full message when [e] is that failure (STORE-4).
void showSaveFailure(BuildContext context, AppFailure e) {
  if (e is StorageFull) {
    showStorageFull(context);
  } else {
    showAppSnackBar(context, failureText(AppLocalizations.of(context), e));
  }
}
