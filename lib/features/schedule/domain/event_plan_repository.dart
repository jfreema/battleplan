import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/schedule/domain/event_plan.dart';

/// Owns `eventPlans` (SCHED-17, ARCH §5.2): the coaches' plans, written
/// straight to Firestore. The rules let only a team's coaches and admins,
/// and super admins, read or write them, so nobody else should ask: a read
/// they refuse is an error. The server deletes a plan with its event.
abstract interface class EventPlanRepository {
  /// [eventId]'s plan, live; null while it has none. Waits for the server
  /// when that isn't known offline, so nobody writes over a plan they
  /// haven't seen.
  Stream<EventPlan?> watch(EventId eventId);

  /// The team's plans, the last changed first, up to [recentPlansMax], for
  /// Copy from another practice.
  Future<List<EventPlan>> recent(GroupId groupId);

  /// Saves [plan]'s [parts] as [by], leaving the others as they are, which
  /// another coach may have just changed: so an emptied plan is kept, with
  /// nothing in it, rather than deleted. Tells nobody.
  Future<void> save(
    EventPlan plan, {
    required Set<PlanPart> parts,
    required UserId by,
  });
}

/// How many plans Copy from another practice looks through.
const recentPlansMax = 50;
