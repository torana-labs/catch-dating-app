import {seatIdentityAliasId, seatIdentityValueHash} from
  "../../events/seatIdentityAuthority";
import type {EventAttendeeDocument} from
  "../../shared/generated/firestoreAdminTypes";

/**
 * Bookings-owned writes to a guest's seat aliases for the contexts that
 * change who a seat belongs to: an audience contact merge and its reversal,
 * and a paid offer that becomes a booking.
 */
type Db = FirebaseFirestore.Firestore;
type Tx = FirebaseFirestore.Transaction;

export interface SeatAliasIdentity {
  canonicalKey: string;
  identityRevision: number;
  migrationRevision: number;
  state: "ready";
}

export interface SeatAliasMove {
  eventId: string;
  aliasId: string;
  kind: string;
  valueHash: string;
  before: SeatAliasIdentity | null;
  after: SeatAliasIdentity;
}

const aliasRef = (db: Db, aliasId: string) =>
  db.collection("eventSeatIdentityAliases").doc(aliasId);

/** Points each moved alias at the surviving contact's seat identity. */
export function stageMergedSeatAliases(tx: Tx, db: Db, organizerId: string,
  moves: readonly SeatAliasMove[]): void {
  for (const move of moves) {
    const ref = aliasRef(db, move.aliasId);
    if (move.before === null) {
      tx.create(ref, {eventId: move.eventId, organizerId,
        kind: move.kind, valueHash: move.valueHash, ...move.after});
    } else {
      tx.update(ref, {canonicalKey: move.after.canonicalKey,
        identityRevision: move.after.identityRevision});
    }
  }
}

/** Restores the aliases exactly as they were before the merge. */
export function stageRestoredSeatAliases(tx: Tx, db: Db,
  moves: readonly SeatAliasMove[]): void {
  for (const move of moves) {
    const ref = aliasRef(db, move.aliasId);
    if (move.before === null) {
      tx.delete(ref);
    } else {
      tx.update(ref, {canonicalKey: move.before.canonicalKey,
        identityRevision: move.before.identityRevision});
    }
  }
}

/**
 * Reads that a paid offer's guest and seat aliases are both unused. The
 * returned step stages the booking with its aliases; null means a booking
 * already exists.
 */
export async function prepareOfferAttendee(tx: Tx, db: Db, params: {
  eventId: string; organizerId: string; attendeeId: string;
  externalKey: string;
}): Promise<((attendee: EventAttendeeDocument,
  identity: Omit<SeatAliasIdentity, "state">) => void) | null> {
  const {eventId, organizerId, attendeeId} = params;
  const attendeeRef = db.collection("eventAttendees").doc(attendeeId);
  const aliases = [
    {kind: "attendee" as const, value: attendeeId},
    {kind: "external" as const, value: params.externalKey},
  ].map((alias) => ({...alias, ref: aliasRef(db,
    seatIdentityAliasId(eventId, alias.kind, alias.value))}));
  const occupied = await Promise.all([tx.get(attendeeRef),
    ...aliases.map((alias) => tx.get(alias.ref))]);
  if (occupied.some((snap) => snap.exists)) return null;
  return (attendee, identity) => {
    tx.create(attendeeRef, attendee);
    for (const alias of aliases) {
      tx.create(alias.ref, {eventId, organizerId, kind: alias.kind,
        valueHash: seatIdentityValueHash(alias.kind, alias.value),
        canonicalKey: identity.canonicalKey,
        identityRevision: identity.identityRevision,
        migrationRevision: identity.migrationRevision, state: "ready"});
    }
  };
}
