/* firestore-index: programWhatsappMessages (
  threadId:ASCENDING,
  createdAtMillis:DESCENDING
) */
/* firestore-index: programStays (
  programId:ASCENDING,
  guestId:ASCENDING
) */
// Flights waiting for a guest's yes, kept on the household's own thread, and
// the write that follows it. Nothing reaches the travel list before the yes.

import {requireProgramMutable} from
  "../../../../platform/access/programAuthority";
import type {OrganizerProgramDocument, ProgramGuestDocument,
  ProgramHouseholdDocument} from
  "../../../../platform/generated/firestoreAdminTypes";
import {loadGuestJourneys} from "../../programRsvp/householdRsvp";
import {buildRsvpTravelLegDoc, findGuestJourney, rsvpTravelLegId} from
  "../../programRsvp/rsvpTravelBlocks";
import {PROGRAM_WHATSAPP_MESSAGES, PROGRAM_WHATSAPP_THREADS} from
  "../../programWhatsapp/ids";
import {readThread, requireValidThread, type ProgramThread} from
  "../../programWhatsapp/threads";
import {reconcileTravelLegState} from "../../transport/travelLegState";
import {requireMutableTravelLeg} from "../../transport/travelPartyPolicy";
import type {TicketFlight} from "./ticketPlan";

type TicketAsk = NonNullable<ProgramThread["ticketAsks"]>[number];

const MAX_ASKS = 5;
/** After a week an unanswered question is forgotten. */
const ASK_TTL_MILLIS = 7 * 24 * 60 * 60 * 1000;
/** For a guest with no hotel yet; the planner fills it in. */
export const UNKNOWN_DESTINATION = "Hotel to be confirmed";

interface ThreadKey {
  programId: string;
  threadId: string;
}

async function changeAsks(db: FirebaseFirestore.Firestore, key: ThreadKey,
  nowMillis: number, change: (asks: TicketAsk[]) => TicketAsk[]):
  Promise<void> {
  const ref = db.collection(PROGRAM_WHATSAPP_THREADS).doc(key.threadId);
  await db.runTransaction(async (tx) => {
    const thread = readThread(await tx.get(ref), key.programId);
    if (!thread) throw new Error("Programme WhatsApp thread not found");
    tx.set(ref, withAsks(thread, change(liveAsks(thread, nowMillis)),
      nowMillis));
  });
}

const liveAsks = (thread: ProgramThread, nowMillis: number) =>
  (thread.ticketAsks ?? []).filter((ask) =>
    ask.askedAtMillis > nowMillis - ASK_TTL_MILLIS);

function withAsks(thread: ProgramThread, asks: TicketAsk[],
  nowMillis: number): ProgramThread {
  return requireValidThread({...thread, ticketAsks: asks,
    updatedAtMillis: nowMillis, revision: thread.revision + 1});
}

export const addAsk = (db: FirebaseFirestore.Firestore, key: ThreadKey,
  runId: string, flights: TicketFlight[], nowMillis: number) =>
  changeAsks(db, key, nowMillis, (asks) => [...asks,
    {runId, askedAtMillis: nowMillis, flights}].slice(-MAX_ASKS));

export const dropAsks = (db: FirebaseFirestore.Firestore, key: ThreadKey,
  runIds: readonly string[], nowMillis: number) =>
  changeAsks(db, key, nowMillis, (asks) =>
    asks.filter((ask) => !runIds.includes(ask.runId)));

/**
 * The questions a yes or no answers: those that were the last thing the
 * guest was sent before replying. Two tickets in a row are answered by one
 * yes; a yes to anything asked since then is not about a ticket.
 */
export async function answeredAsks(db: FirebaseFirestore.Firestore,
  key: ThreadKey, repliedAtMillis: number, nowMillis: number):
  Promise<string[]> {
  const thread = readThread(await db.collection(PROGRAM_WHATSAPP_THREADS)
    .doc(key.threadId).get(), key.programId);
  const asked = new Set(thread ?
    liveAsks(thread, nowMillis).map((ask) => ask.runId) : []);
  if (!asked.size) return [];
  const recent = await db.collection(PROGRAM_WHATSAPP_MESSAGES)
    .where("threadId", "==", key.threadId)
    .orderBy("createdAtMillis", "desc").limit(20).get();
  const out: string[] = [];
  for (const doc of recent.docs) {
    const row = doc.data();
    if (row.direction !== "outbound" ||
        row.createdAtMillis > repliedAtMillis) continue;
    if (typeof row.runId !== "string" || !asked.has(row.runId)) break;
    out.push(row.runId);
  }
  return out;
}

/**
 * Saves the confirmed flights and forgets the questions, in one write. The
 * journeys are saved exactly as the household's reply page saves them, so
 * they show there, and update a journey the guest already has.
 */
export async function saveAsks(db: FirebaseFirestore.Firestore,
  key: ThreadKey & {householdId: string}, runIds: readonly string[],
  now: FirebaseFirestore.Timestamp): Promise<number> {
  const threadRef = db.collection(PROGRAM_WHATSAPP_THREADS).doc(key.threadId);
  return db.runTransaction(async (tx) => {
    const [threadSnap, programSnap, householdSnap] = await Promise.all([
      tx.get(threadRef),
      tx.get(db.collection("organizerPrograms").doc(key.programId)),
      tx.get(db.collection("programHouseholds").doc(key.householdId))]);
    const thread = readThread(threadSnap, key.programId);
    const program = programSnap.data() as OrganizerProgramDocument | undefined;
    const household = householdSnap.data() as
      ProgramHouseholdDocument | undefined;
    if (!thread || thread.householdId !== key.householdId || !program ||
        !household || household.programId !== key.programId) {
      throw new Error("The household is no longer on this programme.");
    }
    requireProgramMutable(program);
    const asks = liveAsks(thread, now.toMillis());
    // The newest question wins when two tickets cover the same journey.
    const flights = new Map(asks.filter((ask) => runIds.includes(ask.runId))
      .flatMap((ask) => ask.flights)
      .map((flight) => [`${flight.guestId}:${flight.kind}`, flight] as const));
    if (!flights.size) return 0;
    const guestIds = [...new Set([...flights.values()]
      .map((flight) => flight.guestId))];
    const [guests, stays, journeys] = await Promise.all([
      Promise.all(guestIds.map((id) =>
        tx.get(db.collection("programGuests").doc(id)))),
      Promise.all(guestIds.map((id) => tx.get(db.collection("programStays")
        .where("programId", "==", key.programId)
        .where("guestId", "==", id).limit(10)))),
      loadGuestJourneys(db, {programId: key.programId,
        organizerId: program.organizerId, guestIds}, tx),
    ]);
    if (guests.some((snap) => {
      const guest = snap.data() as ProgramGuestDocument | undefined;
      return guest?.programId !== key.programId ||
        guest.householdId !== key.householdId;
    })) throw new Error("A guest on this ticket left the household.");
    const hotels = new Map(guestIds.map((id, index) => [id,
      stays[index].docs.map((doc) => doc.data()).find((stay) =>
        stay.organizerId === program.organizerId &&
        stay.status !== "cancelled")?.hotelId as string | undefined]));
    for (const flight of flights.values()) {
      const block = {guestId: flight.guestId, kind: flight.kind,
        flightNumber: flight.flightNumber, originIata: flight.originIata,
        destinationIata: flight.destinationIata,
        scheduledArrivalAtMillis: flight.scheduledAtMillis};
      const found = findGuestJourney(block, journeys);
      if (found) requireMutableTravelLeg(found.doc);
      const known = found && (found.doc.destinationHotelId ||
        found.doc.destinationLabel) ? {
          destinationHotelId: found.doc.destinationHotelId,
          destinationLabel: found.doc.destinationLabel} : null;
      const hotelId = hotels.get(flight.guestId) ?? null;
      const leg = buildRsvpTravelLegDoc({...block, ...(known ??
        {destinationHotelId: hotelId,
          destinationLabel: hotelId ? null : UNKNOWN_DESTINATION}),
      passengers: found?.doc.passengers, luggageUnits: found?.doc.luggageUnits},
      {programId: key.programId, organizerId: program.organizerId,
        householdId: key.householdId, now}, found?.doc);
      tx.set(db.collection("programTravelLegs").doc(found?.id ??
        rsvpTravelLegId(key.householdId, flight.guestId, flight.kind)),
      reconcileTravelLegState(found?.doc, leg, now.toDate()));
    }
    tx.set(threadRef, withAsks(thread, asks.filter((ask) =>
      !runIds.includes(ask.runId)), now.toMillis()));
    return flights.size;
  });
}
