// The event types played against another team (#183, SCHED-3).

/**
 * Whether an event of [type] is a game or a scrimmage: the two that have an
 * opponent, home or away, and an arrival time, which every other type is
 * kept from (firestore.rules' gameFieldsOk; the app's EventTypeGameFields).
 */
export function hasGameFields(type: unknown): boolean {
  return type === 'game' || type === 'scrimmage';
}
