import {createHash} from "crypto";
import {HttpsError} from "firebase-functions/v2/https";
import type {EventDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import type {PublishEventSeriesCallablePayload as Command} from
  "../../../platform/generated/publishEventSeriesCallablePayload";
import type {PublishEventSeriesCallableResponse as Result} from
  "../../../platform/generated/publishEventSeriesCallableResponse";
import {validateEventDocument} from
  "../../../platform/generated/validators/eventDocument";
import {validateEventPaymentTerms} from
  "../../../platform/generated/validators/eventPaymentTerms";
import {validateResolvedEventPreferences} from
  "../../../platform/generated/validators/resolvedEventPreferences";
import {eventPaymentTermsFromPreferences} from
  "../../formats/eventSetupPreferences/resolve";
import {isEventPolicyTerms} from "../configuredEvent";
import {putEventSeatLedgerInTransaction} from "../eventSeatLedgers";
import {stageEventSetupPreferences} from "../eventSetupPreferences";
import {preparePrivateListingTerms} from "./listingTerms";
import {setEventPublication} from "./publication";
import {authorizeSetupManager, ProgressiveSetupDependencies,
  requireRevision} from "./service";

type Outcome = Result["events"][number]["outcome"];
type Fields = Record<string, unknown>;

/** Fields that belong together: a date with the first one set keeps all of
 * its own, and one without it takes the group whole.
 */
const COPIED = [
  ["meetingPoint", "meetingLocation", "sourceVenueId", "startingPointLat",
    "startingPointLng", "locationDetails", "eventCityId", "eventMarketId"],
  ["eventFormat", "distanceKm", "pace"],
  ["capacityLimit", "priceInPaise", "currency", "eventPolicy", "constraints"],
  ["eventPhotos", "photoUrl"],
  ["itinerary", "planVisibleToGuests"],
  ["description"],
  ["listing"],
  ["showGuestList"],
  ["priceHiddenUntilBookingOpens"],
  ["bookingQuestionIds"],
] as const;

/** A series is the event it repeats and up to 8 more. */
const SERIES_SIZE = 9;

const millis = (value: unknown): number | null => {
  const read = (value as {toMillis?: () => number} | undefined)?.toMillis;
  return typeof read === "function" ? read.call(value) : null;
};

/** What a weekly date is missing, as the series' published event has it.
 * Nothing the host set on the date itself is replaced.
 */
export function missingFromSeries(date: Fields, source: Fields,
  timestampFromMillis: (value: number) => unknown): Fields {
  const patch: Fields = {};
  for (const group of COPIED) {
    if (date[group[0]] !== undefined || source[group[0]] === undefined) {
      continue;
    }
    for (const key of group) {
      if (source[key] !== undefined) patch[key] = source[key];
    }
  }
  const from = millis(source.startTime);
  const to = millis(source.endTime);
  const start = millis(date.startTime);
  if (date.endTime === undefined && from !== null && to !== null &&
      start !== null) {
    patch.endTime = timestampFromMillis(start + to - from);
  }
  return patch;
}

/** The published event the rest of a series repeats: its first by place. */
const publishedFirst = (docs: FirebaseFirestore.QueryDocumentSnapshot[]) =>
  docs.filter((doc) => doc.data().publicationState === "published")
    .sort((a, b) => a.data().seriesIndex - b.data().seriesIndex).at(0);

/** Fills one date from the series' published event, and answers the setup
 * revision to publish it at, or why it cannot be published. A date with
 * nothing missing is left as it is, so a retry changes nothing.
 */
async function prepareDate(params: {
  actorUid: string;
  command: Command;
  deps: ProgressiveSetupDependencies;
  eventId: string;
  nowMillis: number;
}): Promise<{revision: number} | {outcome: Outcome}> {
  const {actorUid, command, deps, eventId, nowMillis} = params;
  const {db} = deps;
  const read = (collection: string, id: string) =>
    db.collection(collection).doc(id);
  return db.runTransaction(async (tx) => {
    const eventRef = read("events", eventId);
    const accessRef = read("eventPrivateAccess", eventId);
    const [organizer, deleted, eventSnap, preferences, series] =
      await Promise.all([
        tx.get(read("organizers", command.organizerId)),
        tx.get(read("deletedUsers", actorUid)),
        tx.get(eventRef),
        tx.get(read("eventSetupPreferences", eventId)),
        tx.get(db.collection("events")
          .where("organizerId", "==", command.organizerId)
          .where("seriesId", "==", command.seriesId).limit(SERIES_SIZE)),
      ]);
    authorizeSetupManager(organizer, deleted, actorUid);
    const event = eventSnap.data();
    if (!event || event.organizerId !== command.organizerId ||
        event.seriesId !== command.seriesId || event.status !== "active") {
      return {outcome: "unavailable"};
    }
    if (event.publicationState === "published") {
      return {outcome: "alreadyPublished"};
    }
    if ((millis(event.startTime) ?? 0) <= nowMillis) {
      return {outcome: "past"};
    }
    const revision = requireRevision(event);
    const source = publishedFirst(series.docs);
    if (!source) return {revision};
    const from = source.data();
    // A ticket page elsewhere is for its own date, so it is never copied.
    if (from.externalBooking !== undefined &&
        event.externalBooking === undefined &&
        !isEventPolicyTerms(event as EventDocument)) {
      return {outcome: "needsTicketLink"};
    }
    const patch = missingFromSeries(event, from, deps.timestampFromMillis);
    const [sourcePreferences, sourceAccess] = await Promise.all([
      tx.get(read("eventSetupPreferences", source.id)),
      tx.get(read("eventPrivateAccess", source.id)),
    ]);
    const saved = preferences.exists ? undefined :
      sourcePreferences.data()?.preferences;
    if (Object.keys(patch).length === 0 && saved === undefined) {
      return {revision};
    }
    const next = {...event, ...patch};
    if (!validateEventDocument(next)) return {outcome: "needsDetails"};
    const terms = saved === undefined ? null :
      eventPaymentTermsFromPreferences(saved, 1);
    if (terms && (!validateResolvedEventPreferences(saved) ||
        !validateEventPaymentTerms(terms))) {
      return {outcome: "needsDetails"};
    }
    // The price is the one the series already sells at, so copying it asks
    // for no more than publishing does.
    const ledger = patch.eventPolicy === undefined ? null :
      await preparePrivateListingTerms({db, tx, eventId,
        before: event as EventDocument, after: next as unknown as EventDocument});
    const inviteCode = patch.eventPolicy === undefined ? undefined :
      sourceAccess.data()?.inviteCode;
    // Reads end here.
    if (ledger?.ledger) {
      putEventSeatLedgerInTransaction(tx, db, ledger.ledger);
    }
    if (typeof inviteCode === "string") {
      tx.set(accessRef, {eventId, organizerId: command.organizerId,
        inviteCode, createdAt: deps.serverTimestamp()});
    }
    if (terms) {
      stageEventSetupPreferences(tx, db, {
        organizerId: command.organizerId, eventId, revision: 1,
        preferences: saved, paymentTerms: terms, updatedByUid: actorUid,
        updatedAt: deps.serverTimestamp()});
    }
    tx.update(eventRef, {...patch, setupRevision: revision + 1,
      updatedAt: deps.serverTimestamp()});
    return {revision: revision + 1};
  });
}

/** Why one date was not published. A refusal about the caller is not about
 * the date, so it ends the whole request instead.
 */
function refusal(error: unknown): Outcome {
  if (!(error instanceof HttpsError) ||
      ["permission-denied", "unauthenticated"].includes(error.code)) {
    throw error;
  }
  if ((error.details as {reason?: unknown} | undefined)?.reason ===
      "organizer_schedule_conflict") return "overlaps";
  return ["failed-precondition", "invalid-argument"].includes(error.code) ?
    "needsDetails" : "failed";
}

const requestIdFor = (eventId: string, revision: number) => "series-" +
  createHash("sha256").update(JSON.stringify([eventId, revision]))
    .digest("hex").slice(0, 40);

/** Publishes dates of a weekly series, one after another. Each takes what it
 * lacks from the series' published event and is then an ordinary
 * setEventPublication, so one that cannot be published never holds up the
 * rest, and a retry finds the dates already published.
 */
export async function publishEventSeries(params: {
  actorUid: string;
  command: Command;
  deps: ProgressiveSetupDependencies;
  nowMillis: number;
  onPublished: (eventId: string) => Promise<unknown>;
}): Promise<Result> {
  const {actorUid, command, deps, nowMillis} = params;
  const publish = async (eventId: string): Promise<Outcome> => {
    try {
      const ready = await prepareDate({actorUid, command, deps, eventId,
        nowMillis});
      if ("outcome" in ready) return ready.outcome;
      const result = await setEventPublication({actorUid, deps,
        nowMillis: () => nowMillis,
        command: {organizerId: command.organizerId, eventId,
          requestId: requestIdFor(eventId, ready.revision),
          expectedSetupRevision: ready.revision,
          publicationState: "published"}});
      if (!result.replayed) await params.onPublished(eventId);
      return "published";
    } catch (error) {
      return refusal(error);
    }
  };
  const events: Result["events"] = [];
  for (const eventId of command.eventIds) {
    events.push({eventId, outcome: await publish(eventId)});
  }
  return {seriesId: command.seriesId, events};
}
