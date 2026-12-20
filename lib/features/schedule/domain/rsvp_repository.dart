import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/rsvp.dart';

/// Owns `rsvps` (ARCH §5.2). Answers are written straight to
/// `rsvps/{eventId}_{participantId}`; the rules check them and a trigger
/// counts them.
abstract interface class RsvpRepository {
  /// My answers on a team's events starting in [from, until), for me and
  /// my players ([participantIds]), live (ARCH §6.2 "My RSVPs"): all of
  /// them, so callers keep the window to the events they show.
  Stream<List<Rsvp>> watchMine(
    GroupId groupId,
    List<String> participantIds, {
    DateTime? from,
    DateTime? until,
  });

  /// Everyone's answers on an event, live (SCHED-4 attendee lists).
  Stream<List<Rsvp>> watchForEvent(GroupId groupId, EventId eventId);

  /// Writes an answer (SCHED-5). It shows at once, offline too, and goes
  /// out when the connection allows; throws if the rules refuse it.
  Future<void> setRsvp(Event event, RsvpAnswer answer, {required UserId by});

  /// Clears [participant]'s answer (SCHED-5), back to "No reply": no
  /// answer is no document. Whoever may give the answer may clear it; it
  /// throws if the rules refuse, as [setRsvp] does. Its note stays (#198).
  Future<void> clearRsvp(Event event, Participant participant);

  /// The notes on an event's answers I may read, live (#198): every one
  /// when [participantIds] is null, which only the team's admins and
  /// coaches (and super admins) may ask for, or else those of
  /// [participantIds] (me and my players).
  Stream<List<RsvpNote>> watchNotesForEvent(
    GroupId groupId,
    EventId eventId, {
    List<String>? participantIds,
  });

  /// The notes on a team's events starting in [from, until), live, for the
  /// schedule's cards (#198): all of them when [participantIds] is null
  /// (admins and coaches), or else those of [participantIds].
  Stream<List<RsvpNote>> watchNotes(
    GroupId groupId, {
    List<String>? participantIds,
    DateTime? from,
    DateTime? until,
  });

  /// Writes [participant]'s note on [event] (#198), trimmed; an empty one
  /// removes it. Whoever may give the answer may write it, under the same
  /// deadline; throws if the rules refuse.
  Future<void> setNote(
    Event event,
    Participant participant,
    String note, {
    required UserId by,
  });
}
