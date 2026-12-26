/**
 * Program events: a wedding's Sangeet or an offsite's dinner, kept in
 * `events` with `publicationState: "program"` (contracts/firestore/
 * events.schema.json).
 *
 * The program owns their guests, staff, invitations and door. So the ordinary
 * event paths (search, public pages, booking, tickets, broadcasts, the event
 * list, organizer totals) treat them as absent, and only code under
 * `programs/` reads and writes them. This module is the one place that says
 * which events those are.
 */
export function isProgramEvent(event: unknown): boolean {
  return event !== null && typeof event === "object" &&
    (event as {publicationState?: unknown}).publicationState === "program";
}

/** The rows of an events query that are not program events. */
export function withoutProgramEvents<
  T extends {data(): FirebaseFirestore.DocumentData | undefined}
>(docs: readonly T[]): T[] {
  return docs.filter((doc) => !isProgramEvent(doc.data()));
}
