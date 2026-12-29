import {FieldPath, Timestamp} from "firebase-admin/firestore";
import {eventPublicationReadiness} from
  "../../../../domain/events/progressiveSetup/publicationReadiness";
import {getOrganizerBillingStatusHandler} from
  "../../../../domain/payments/money/organizerBillingStatus";
import {listOrganizerBillsHandler} from "../../../../domain/payments/money/organizerOwnBills";
import {HOME_CURRENCY} from "../../../../platform/locations/marketConfig";
import {BRAND} from "../../../../platform/generated/brand";
import type {EventDocument, OrganizerDocument} from
  "../../../../platform/generated/firestoreAdminTypes";
import {checkRateLimit} from "../../../../platform/callables/rateLimit";
import {eventReviewUrl} from "../eventReviewLink";
import {getAttendance} from "./readAttendance";
import {exportFormResponses, listFormResponses, listForms} from
  "./readForms";
import {agentEvent, count, iso, memberRequest, only, pageLimit, text,
  type AgentReadContext, type AgentReadHandler, type Data} from "./readKit";
import {getMoneySummary} from "./readMoney";
import {exportPeople, getPerson, searchPeople} from "./readPeople";
import {getTypedAnswers} from "./readTypedAnswers";
import {AgentDoorRefusal} from "./refusal";

// What a connected agent may look up (contracts/commands/catalog.json
// "reads"). A read changes nothing, so it has no preview or receipt. Each one
// returns only what the connected team member sees in the Host app: the event
// lists use the app's own queries (packages/catch_events, EventRepository),
// and the fields are named one by one, so a new field on an event reaches no
// agent until someone adds it here. Counts by gender, pair or cohort never
// appear (#2493).

const WHEN = ["upcoming", "past", "cancelled", "drafts"] as const;
type When = typeof WHEN[number];
const DEFAULT_LIMIT = 20;
const MAX_LIMIT = 50;
const MAX_BILLS = 12;

interface Cursor {
  when: When;
  seconds: number;
  nanoseconds: number;
  id: string;
}

function encodeCursor(cursor: Cursor): string {
  return Buffer.from(JSON.stringify(cursor)).toString("base64url");
}

function decodeCursor(value: unknown, when: When): Cursor | null {
  if (value === undefined) return null;
  try {
    const cursor = JSON.parse(Buffer.from(String(value), "base64url")
      .toString("utf8")) as Cursor;
    if (cursor.when === when && Number.isInteger(cursor.seconds) &&
        Number.isInteger(cursor.nanoseconds) &&
        typeof cursor.id === "string" && /^[^/]{1,180}$/u.test(cursor.id)) {
      return cursor;
    }
  } catch {
    // Refused below, like any other cursor this read didn't make.
  }
  throw new AgentDoorRefusal(
    "Send nextCursor from the previous page, with the same when.");
}

function stateOf(data: Data, now: Date): string {
  if (data.publicationState !== "published") return "draft";
  if (data.status === "cancelled") return "cancelled";
  const at = Timestamp.fromDate(now);
  if (data.endTime instanceof Timestamp &&
      data.endTime.toMillis() <= at.toMillis()) return "past";
  return data.startTime instanceof Timestamp &&
    data.startTime.toMillis() <= at.toMillis() ? "live" : "upcoming";
}

function summary(id: string, data: Data, now: Date): Data {
  const place = data.meetingLocation as Data | undefined;
  return {
    eventId: id,
    name: text(data.name),
    state: stateOf(data, now),
    startsAt: iso(data.startTime),
    endsAt: iso(data.endTime),
    timezone: text(data.eventTimezone),
    place: text(place?.name) ?? text(data.meetingPoint),
    capacity: Number.isInteger(data.capacityLimit) ? data.capacityLimit : null,
    booked: count(data.bookedCount),
    waitlisted: count(data.waitlistedCount),
    checkedIn: count(data.checkedInCount),
  };
}

/** The list a page comes from, ordered as the Host app orders it. */
function listQuery(context: AgentReadContext, when: When):
  {query: FirebaseFirestore.Query; orderedBy: string} {
  const events = context.db.collection("events")
    .where("organizerId", "==", context.organizerId);
  const now = Timestamp.fromDate(context.now);
  const id = FieldPath.documentId();
  switch (when) {
  case "upcoming":
    /* firestore-index: events (
      organizerId:ASCENDING, publicationState:ASCENDING, status:ASCENDING,
      endTime:ASCENDING, __name__:ASCENDING) */
    return {orderedBy: "endTime", query: events
      .where("publicationState", "==", "published")
      .where("status", "==", "active").where("endTime", ">", now)
      .orderBy("endTime").orderBy(id)};
  case "past":
    /* firestore-index: events (
      organizerId:ASCENDING, publicationState:ASCENDING, status:ASCENDING,
      endTime:DESCENDING, __name__:DESCENDING) */
    return {orderedBy: "endTime", query: events
      .where("publicationState", "==", "published")
      .where("status", "==", "active").where("endTime", "<=", now)
      .orderBy("endTime", "desc").orderBy(id, "desc")};
  case "cancelled":
    /* firestore-index: events (
      organizerId:ASCENDING, publicationState:ASCENDING, status:ASCENDING,
      startTime:DESCENDING, __name__:DESCENDING) */
    return {orderedBy: "startTime", query: events
      .where("publicationState", "==", "published")
      .where("status", "==", "cancelled")
      .orderBy("startTime", "desc").orderBy(id, "desc")};
  case "drafts":
    /* firestore-index: events (
      organizerId:ASCENDING, publicationState:ASCENDING,
      startTime:ASCENDING) */
    return {orderedBy: "startTime", query: events
      .where("publicationState", "==", "private")
      .orderBy("startTime").orderBy(id)};
  }
}

async function listEvents(context: AgentReadContext, input: Data):
  Promise<Data> {
  only(input, ["when", "limit", "cursor"]);
  const when = (input.when ?? "upcoming") as When;
  if (!WHEN.includes(when)) {
    throw new AgentDoorRefusal(`when is one of: ${WHEN.join(", ")}.`);
  }
  const limit = pageLimit(input, DEFAULT_LIMIT, MAX_LIMIT);
  const cursor = decodeCursor(input.cursor, when);
  const {query, orderedBy} = listQuery(context, when);
  const from = cursor ? query.startAfter(
    new Timestamp(cursor.seconds, cursor.nanoseconds), cursor.id) : query;
  // One more than asked for says whether another page follows.
  const docs = (await from.limit(limit + 1).get()).docs;
  const page = docs.slice(0, limit);
  const last = page.at(-1);
  const at = last?.data()[orderedBy] as Timestamp | undefined;
  return {
    // Demo events stay out of the app's lists too.
    events: page.filter((doc) => doc.data().synthetic !== true)
      .map((doc) => summary(doc.id, doc.data(), context.now)),
    nextCursor: docs.length > page.length && last && at ? encodeCursor({when,
      seconds: at.seconds, nanoseconds: at.nanoseconds, id: last.id}) : null,
  };
}

async function getEvent(context: AgentReadContext, input: Data):
  Promise<Data> {
  only(input, ["eventId"]);
  const {eventId, event: data} = await agentEvent(context, input);
  const place = data.meetingLocation as Data | undefined;
  const currency = text(data.currency);
  const draft = data.publicationState === "private" &&
    data.status === "active" ? await draftNeeds(context, data) : null;
  return {event: {
    ...summary(eventId, data, context.now),
    description: text(data.description),
    address: text(place?.address),
    arrivalNotes: text(place?.notes) ?? text(data.locationDetails),
    price: Number.isInteger(data.priceInPaise) && currency ?
      {amountMinor: data.priceInPaise, currency} : null,
    listing: data.listing === "listed" || data.listing === "link" ?
      data.listing : null,
    cancellationReason: text(data.cancellationReason),
    missingToPublish: draft,
    reviewUrl: draft ? eventReviewUrl(eventId) : null,
  }};
}

/** What publishing a draft still needs, by the check publishing makes. */
async function draftNeeds(context: AgentReadContext, event: Data):
  Promise<string[]> {
  const organizer = (await context.db.collection("organizers")
    .doc(context.organizerId).get()).data();
  return eventPublicationReadiness({event: event as unknown as EventDocument,
    organizer: organizer as OrganizerDocument,
    nowMillis: context.now.getTime(),
    timestampFromMillis: (millis) => Timestamp.fromMillis(millis)}).missing;
}

/**
 * The billing page's own two reads, called as the member: both refuse anyone
 * but the organizer's owner. A bill's payment link stays on that page.
 */
async function getBilling(context: AgentReadContext, input: Data):
  Promise<Data> {
  only(input, []);
  const {db, organizerId} = context;
  const request = memberRequest(context, {organizerId});
  const deps = {db: () => db, now: () => context.now.getTime(),
    checkRateLimit};
  const {trial, plan} = await getOrganizerBillingStatusHandler(request, deps);
  const {bills} = await listOrganizerBillsHandler(request, deps);
  const at = (millis: number | null) =>
    millis === null ? null : new Date(millis).toISOString();
  const money = (amountMinor: number) =>
    ({amountMinor, currency: HOME_CURRENCY});
  return {
    plan: {kind: plan.plan, status: plan.status,
      startsAt: at(plan.startsAtMillis), endsAt: at(plan.endsAtMillis)},
    trial: {state: trial.state, startsAt: at(trial.startsAtMillis),
      endsAt: at(trial.endsAtMillis), daysLeft: trial.daysLeft},
    bills: bills.slice(0, MAX_BILLS).map((bill) => ({
      periodStart: at(bill.periodStartMillis),
      periodEnd: at(bill.periodEndMillis), status: bill.status,
      total: money(bill.totalMinor),
      messageCharges: bill.messages ? money(bill.messages.amountMinor) : null,
      ticketSales: money(bill.sales.grossMinor),
      invoiceNumber: bill.invoiceNumber, dueAt: at(bill.dueAtMillis),
      paidAt: at(bill.paidAtMillis)})),
    billingUrl: `${BRAND.web.origin}/host/billing/?organizerId=${
      encodeURIComponent(organizerId)}`,
  };
}

/** The handler behind each catalog read, by readId. */
export const AGENT_READ_HANDLERS: Readonly<Record<string, AgentReadHandler>> =
  {"events.list": listEvents, "events.get": getEvent,
    "billing.get": getBilling, "attendance.get": getAttendance,
    "people.search": searchPeople, "people.get": getPerson,
    "people.export": exportPeople, "forms.list": listForms,
    "forms.responses": listFormResponses, "forms.export": exportFormResponses,
    "groups.answers": getTypedAnswers,
    "money.summary": getMoneySummary};
