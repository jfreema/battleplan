import 'package:battleplan/core/bad_records.dart';
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/rsvp.dart';
import 'package:battleplan/features/schedule/domain/rsvp_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// RSVPs in Firestore (ARCH §6.2). Each answer is written straight to
/// `rsvps/{eventId}_{participantId}`, so two guardians answering for one
/// player write the same record (PLAYER-6); a trigger recounts the event.
class FirestoreRsvpRepository implements RsvpRepository {
  new(this._db, {BadRecords? badRecords}) : _bad = badRecords ?? BadRecords();

  /// Leaves out an answer that can't be read, and says so (#40).
  final BadRecords _bad;

  final FirebaseFirestore _db;

  /// Firestore's limit on values in one `in` filter.
  static const _inMax = 30;

  CollectionReference<Map<String, dynamic>> get _rsvps =>
      _db.collection(Collections.rsvps);

  CollectionReference<Map<String, dynamic>> get _notes =>
      _db.collection(Collections.rsvpNotes);

  @override
  Stream<List<Rsvp>> watchMine(
    GroupId groupId,
    List<String> participantIds, {
    DateTime? from,
    DateTime? until,
  }) {
    if (participantIds.isEmpty) return Stream.value(const []);
    // Me and my players: a guardian has a handful, far under the limit.
    var q = _rsvps
        .where('groupId', isEqualTo: groupId.value)
        .where('participantId', whereIn: participantIds.take(_inMax).toList());
    if (from != null) {
      q = q.where(
        'eventStartAt',
        isGreaterThanOrEqualTo: Timestamp.fromDate(from),
      );
    }
    if (until != null) {
      q = q.where('eventStartAt', isLessThan: Timestamp.fromDate(until));
    }
    final ordered = q.orderBy('eventStartAt');
    // The first 100 are live (queries are capped at 100, ARCH §10.2); the
    // rest of the window, such as a guardian's answers for three players
    // on 50 past events, are read a page at a time behind them, so no
    // event in it is missing its answer.
    return ordered
        .limit(Limits.queryLimitMax)
        .snapshots(includeMetadataChanges: true)
        .asyncMap((first) async {
          final all = [for (final d in first.docs) ?_rsvp(d)];
          var last = first.docs.length < Limits.queryLimitMax
              ? null
              : first.docs.last;
          while (last != null) {
            final page = await ordered
                .startAfterDocument(last)
                .limit(Limits.queryLimitMax)
                .get();
            all.addAll([for (final d in page.docs) ?_rsvp(d)]);
            last = page.docs.length < Limits.queryLimitMax
                ? null
                : page.docs.last;
          }
          return all;
        });
  }

  @override
  Stream<List<Rsvp>> watchForEvent(GroupId groupId, EventId eventId) {
    final q = _rsvps
        .where('groupId', isEqualTo: groupId.value)
        .where('eventId', isEqualTo: eventId.value)
        .orderBy(FieldPath.documentId);
    // The first 100 answers are live (queries are capped at 100, ARCH
    // §10.2); a big team's rest are read a page at a time behind them.
    return q
        .limit(Limits.queryLimitMax)
        .snapshots(includeMetadataChanges: true)
        .asyncMap((first) async {
          final all = [for (final d in first.docs) ?_rsvp(d)];
          var last = first.docs.length < Limits.queryLimitMax
              ? null
              : first.docs.last;
          while (last != null) {
            final page = await q
                .startAfterDocument(last)
                .limit(Limits.queryLimitMax)
                .get();
            all.addAll([for (final d in page.docs) ?_rsvp(d)]);
            last = page.docs.length < Limits.queryLimitMax
                ? null
                : page.docs.last;
          }
          return all;
        });
  }

  @override
  Future<void> setRsvp(
    Event event,
    RsvpAnswer answer, {
    required UserId by,
  }) async {
    final p = answer.participant;
    // The local write shows at once (offline too); this completes when the
    // server has it, and throws if the rules refuse it, for example after
    // the deadline.
    try {
      // Merged, so a note saved on the answer before #198 stays where it
      // is until the server moves it to its own record; this writes none.
      await _rsvps.doc(CompositeIds.rsvp(event.id, p.id)).set({
        'eventId': event.id.value,
        'groupId': event.groupId.value,
        'participantType': p.type.value,
        'participantId': p.id,
        'participantName': p.name,
        'eventStartAt': Timestamp.fromDate(event.startAt),
        'status': answer.status.value,
        'guests': 0,
        'respondedBy': by.value,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'permission-denied' => PermissionDenied(e.code),
        'unavailable' => Offline(e.code),
        _ => UnknownFailure(e.code),
      };
    }
  }

  @override
  Future<void> clearRsvp(Event event, Participant participant) async {
    try {
      await _rsvps.doc(CompositeIds.rsvp(event.id, participant.id)).delete();
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'permission-denied' => PermissionDenied(e.code),
        'unavailable' => Offline(e.code),
        _ => UnknownFailure(e.code),
      };
    }
  }

  @override
  Stream<List<RsvpNote>> watchNotesForEvent(
    GroupId groupId,
    EventId eventId, {
    List<String>? participantIds,
  }) {
    if (participantIds != null && participantIds.isEmpty) {
      return Stream.value(const []);
    }
    var q = _notes
        .where('groupId', isEqualTo: groupId.value)
        .where('eventId', isEqualTo: eventId.value);
    // Rules are not filters: someone who isn't an admin or a coach asks
    // for their own people's only.
    if (participantIds != null) {
      q = q.where(
        'participantId',
        whereIn: participantIds.take(_inMax).toList(),
      );
    }
    return _paged(q.orderBy(FieldPath.documentId), _note);
  }

  @override
  Stream<List<RsvpNote>> watchNotes(
    GroupId groupId, {
    List<String>? participantIds,
    DateTime? from,
    DateTime? until,
  }) {
    if (participantIds != null && participantIds.isEmpty) {
      return Stream.value(const []);
    }
    var q = _notes.where('groupId', isEqualTo: groupId.value);
    if (participantIds != null) {
      q = q.where(
        'participantId',
        whereIn: participantIds.take(_inMax).toList(),
      );
    }
    if (from != null) {
      q = q.where(
        'eventStartAt',
        isGreaterThanOrEqualTo: Timestamp.fromDate(from),
      );
    }
    if (until != null) {
      q = q.where('eventStartAt', isLessThan: Timestamp.fromDate(until));
    }
    return _paged(q.orderBy('eventStartAt'), _note);
  }

  @override
  Future<void> setNote(
    Event event,
    Participant participant,
    String note, {
    required UserId by,
  }) async {
    final ref = _notes.doc(CompositeIds.rsvp(event.id, participant.id));
    final text = note.trim();
    try {
      if (text.isEmpty) {
        await ref.delete();
        return;
      }
      await ref.set({
        'eventId': event.id.value,
        'groupId': event.groupId.value,
        'participantType': participant.type.value,
        'participantId': participant.id,
        'note': text,
        'updatedBy': by.value,
        'updatedAt': FieldValue.serverTimestamp(),
        'eventStartAt': Timestamp.fromDate(event.startAt),
      });
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'permission-denied' => PermissionDenied(e.code),
        'unavailable' => Offline(e.code),
        _ => UnknownFailure(e.code),
      };
    }
  }

  /// [query]'s documents as [read] makes them: the first 100 live
  /// (queries are capped at 100, ARCH §10.2), the rest read a page at a
  /// time behind them.
  Stream<List<T>> _paged<T>(
    Query<Map<String, dynamic>> query,
    T? Function(DocumentSnapshot<Map<String, dynamic>>) read,
  ) => query
      .limit(Limits.queryLimitMax)
      .snapshots(includeMetadataChanges: true)
      .asyncMap((first) async {
        final all = [for (final d in first.docs) ?read(d)];
        var last = first.docs.length < Limits.queryLimitMax
            ? null
            : first.docs.last;
        while (last != null) {
          final page = await query
              .startAfterDocument(last)
              .limit(Limits.queryLimitMax)
              .get();
          all.addAll([for (final d in page.docs) ?read(d)]);
          last = page.docs.length < Limits.queryLimitMax
              ? null
              : page.docs.last;
        }
        return all;
      });

  /// [d] as a note, or null, told, when it can't be read.
  RsvpNote? _note(DocumentSnapshot<Map<String, dynamic>> d) => _bad.read(
    'rsvpNote',
    d.id,
    () =>
        rsvpNoteFromFirestore(d.data()!, pending: d.metadata.hasPendingWrites),
  );

  /// [d] as an answer, or null, told, when it can't be read.
  Rsvp? _rsvp(DocumentSnapshot<Map<String, dynamic>> d) => _bad.read(
    'rsvp',
    d.id,
    () => rsvpFromFirestore(d.data()!, pending: d.metadata.hasPendingWrites),
  );
}

/// Reads an `rsvps` document (ARCH §6.2).
Rsvp rsvpFromFirestore(Map<String, dynamic> x, {bool pending = false}) => Rsvp(
  eventId: EventId(x['eventId'] as String? ?? ''),
  groupId: GroupId(x['groupId'] as String? ?? ''),
  participantType:
      ParticipantType.tryParse(x['participantType'] as String?) ??
      ParticipantType.member,
  participantId: x['participantId'] as String? ?? '',
  participantName: x['participantName'] as String? ?? '',
  status: RsvpStatus.tryParse(x['status'] as String?) ?? RsvpStatus.going,
  respondedBy: x['respondedBy'] as String? ?? '',
  eventStartAt: (x['eventStartAt'] as Timestamp?)?.toDate(),
  updatedAt: (x['updatedAt'] as Timestamp?)?.toDate(),
  pending: pending,
);

/// Reads an `rsvpNotes` document (#198, ARCH §6.2).
RsvpNote rsvpNoteFromFirestore(
  Map<String, dynamic> x, {
  bool pending = false,
}) => RsvpNote(
  eventId: EventId(x['eventId'] as String? ?? ''),
  groupId: GroupId(x['groupId'] as String? ?? ''),
  participantType:
      ParticipantType.tryParse(x['participantType'] as String?) ??
      ParticipantType.member,
  participantId: x['participantId'] as String? ?? '',
  note: (x['note'] as String? ?? '').trim(),
  updatedBy: x['updatedBy'] as String? ?? '',
  updatedAt: (x['updatedAt'] as Timestamp?)?.toDate(),
  pending: pending,
);
