import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/chat/domain/message.dart' show PageCursor;
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/event_draft.dart';
import 'package:battleplan/features/schedule/domain/recurrence.dart';

/// A page of events and where the next one starts (ARCH §5.3).
typedef EventPage = ({List<Event> events, PageCursor? next});

/// Owns `events` and `eventSeries` (ARCH §5.2). One-off events are written
/// directly under the rules; series change only through the
/// `saveEventSeries` callable (ARCH §6.4).
abstract interface class EventRepository {
  /// The team's events starting at or after [from], soonest first: the
  /// first [limit] live (Upcoming, SCHED-1).
  Stream<EventPage> watchUpcoming(GroupId groupId, DateTime from, {int limit});

  /// The team's events starting before [before], newest first, live (Past).
  Stream<EventPage> watchPast(GroupId groupId, DateTime before, {int limit});

  /// The next page after [cursor], one-shot, in the same order as the page
  /// it came from.
  Future<EventPage> loadMore(
    GroupId groupId,
    PageCursor cursor, {
    required bool past,
    int limit,
  });

  /// Events starting in [from, until), soonest first (Calendar month).
  Stream<List<Event>> watchRange(
    GroupId groupId,
    DateTime from,
    DateTime until,
  );

  /// Every event starting in [from, until), soonest first, read once in
  /// pages of 100: a player's RSVP history over a season (PLAYER-11).
  Future<List<Event>> eventsBetween(
    GroupId groupId,
    DateTime from,
    DateTime until,
  );

  /// One event, live; null once it's deleted.
  Stream<Event?> watchEvent(EventId id);

  /// The series' first event starting at or after [from], live; null when
  /// none is left. A series' chat card falls back to it once its own
  /// event is gone (CHAT-11).
  Stream<Event?> watchNextInSeries(
    GroupId groupId,
    String seriesId,
    DateTime from,
  );

  /// A series, live, for its "Repeats weekly…" line (SCHED-4).
  Stream<EventSeries?> watchSeries(String seriesId);

  /// Writes a new one-off event (SCHED-3), taking RSVPs per player and
  /// from members for themselves (PLAYER-6). Returns its ID.
  ///
  /// Events added one after another (#224) are told of in one
  /// notification: [more] says another is coming, so this one's waits, and
  /// [addedWith] is the first of them, on every one after it. It goes out
  /// with the first saved without [more], at [finishAdding], or 10 minutes
  /// after the last one if neither comes.
  Future<EventId> createEvent(
    GroupId groupId,
    EventDraft draft, {
    required UserId createdBy,
    EventId? addedWith,
    bool more = false,
  });

  /// No more events are coming after [last], the last one saved with
  /// `more` (#224): the team is told of them now. Nothing changes if it
  /// was told already.
  Future<void> finishAdding(EventId last);

  /// Saves the form over a one-off event (SCHED-6). With [notify] false
  /// (Notify team unchecked, #179), a new date, time, or place tells
  /// nobody; otherwise it tells everyone but [by], who made it (#222).
  Future<void> updateEvent(
    Event event,
    EventDraft draft, {
    required UserId by,
    bool notify,
  });

  /// Cancels a one-off event (SCHED-7): it stays, struck through.
  /// [options] say whether the team is told, whether the chat gets its
  /// card, and the note (#171).
  Future<void> cancelEvent(
    Event event,
    UserId by, {
    CancelOptions options = const CancelOptions(),
  });

  /// Deletes a one-off event; the server removes its RSVPs.
  Future<void> deleteEvent(Event event);

  /// Posts the event in the team's chat again as a reminder, with its
  /// RSVPs, and reminds [audience] (SCHED-8): everyone but Not going, or
  /// only whoever hasn't RSVP'd, told that they haven't, which needs the
  /// event still taking answers (an invalid-input failure once they're
  /// closed). Team admins and the event's creator, once an hour per event
  /// (a rate-limit failure sooner).
  Future<void> repostToChat(
    EventId eventId, {
    ReminderAudience audience = ReminderAudience.everyone,
  });

  /// "Email people who haven't RSVP'd" (SCHED-14): emails everyone linked
  /// to a player with no answer, with a link for each answer. Team admins
  /// and the event's creator, once an hour per event (a rate-limit failure
  /// sooner). With [dryRun], only counts who would get one.
  Future<RsvpEmailCount> emailRsvpReminder(
    EventId eventId, {
    bool dryRun = false,
  });

  /// Creates a repeating series and its events (SCHED-3).
  Future<SeriesResult> createSeries(
    GroupId groupId,
    Recurrence recurrence,
    EventTemplate template, {
    bool dryRun,
  });

  /// Edits a series event: this one ([date] moves it), or this and the
  /// following ones with a new [recurrence] (SCHED-6). With [notify] false
  /// (Notify team unchecked, #179), the team isn't told of new dates,
  /// times, or places.
  Future<SeriesResult> updateSeries(
    EventId eventId,
    SeriesScope scope,
    EventTemplate template, {
    Recurrence? recurrence,
    String? date,
    bool notify,
    bool dryRun,
  });

  /// Cancels a series event, or it and the following ones (SCHED-7), as
  /// [options] say (#171): the team hears once, and the chat gets one
  /// card for all of them.
  Future<SeriesResult> cancelSeries(
    EventId eventId,
    SeriesScope scope, {
    CancelOptions options = const CancelOptions(),
    bool dryRun,
  });

  /// Deletes a series event, or it and the following ones, with their
  /// RSVPs (SCHED-7).
  Future<SeriesResult> deleteSeries(
    EventId eventId,
    SeriesScope scope, {
    bool dryRun,
  });
}

/// What "Email people who haven't RSVP'd" did, or would do (SCHED-14):
/// how many `people` it emails about how many `players`; players with no
/// answer and nobody to email (`unreachable`); emails that didn't go
/// through (`failed`); people left for another day by today's email
/// limits (`skipped`).
typedef RsvpEmailCount = ({
  int people,
  int players,
  int unreachable,
  int failed,
  int skipped,
});

/// Who "Post a reminder in chat" notifies (SCHED-8, #161): only whoever
/// hasn't RSVP'd, or everyone but Can't go.
enum ReminderAudience {
  unanswered('unanswered'),
  everyone('everyone');

  new(this.value);

  /// The string the `repostEvent` callable takes.
  final String value;
}
