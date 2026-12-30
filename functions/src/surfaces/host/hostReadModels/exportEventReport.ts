import * as admin from "firebase-admin";
import {type CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {type EventGuest, type EventGuestStatus, readEventGuestReport} from
  "../../../domain/live/eventGuestReport";
import {currencyMinorUnitExponent} from "../../../platform/locations/marketConfig";
import {canReadSales, eventSalesTotals, readOrganizerEventPayments,
  SALES_OWNER_ONLY} from "../../../domain/payments/money/organizerSalesReport";
import {callableWithLimits, type CallableSpec, runCallable} from
  "../../../platform/callables/callable";
import {organizerManager, type OrganizerManagerActor} from
  "../../../platform/callables/policies";
import {csvField} from "../../../platform/records/csv";
import {BRAND} from "../../../platform/generated/brand";
import type {ExportEventReportCallablePayload as Payload} from
  "../../../platform/generated/exportEventReportCallablePayload";
import type {ExportEventReportCallableResponse as Result} from
  "../../../platform/generated/exportEventReportCallableResponse";
import type {HostSaleViewDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {validateExportEventReportCallablePayload} from
  "../../../platform/generated/validators/exportEventReportInput";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {isProgramEvent} from "../../../platform/records/programEvents";
import {readRecordParts} from
  "../../../platform/records/checkedReads";
import {validateEventBookingDocument} from
  "../../../platform/generated/validators/eventBookingDocument";

// One event's guest list or its payments, as the CSV the Host app shares.
// The files print the same reports connected agents read, so a no-show is
// only a recorded one and a sale is what was paid.

/** The most in-app bookings and guest names one file joins. */
const JOIN_CAP = 2000;

type Row = Array<string | number | null>;
interface Report {rows: Row[]; rowCount: number}

export interface ExportEventReportDeps {
  db: () => FirebaseFirestore.Firestore;
  now: () => number;
  checkRateLimit: typeof checkRateLimit;
}

const defaultDeps: ExportEventReportDeps = {
  db: () => admin.firestore(), now: Date.now, checkRateLimit};

/** Times on the event's own clock, and the name of that clock. */
interface Clock {zone: string; format: (millis: number | null) => string}

/** An event saved before events kept a time zone reads in UTC. */
function eventClock(stored: unknown): Clock {
  const options = {year: "numeric", month: "2-digit", day: "2-digit",
    hour: "2-digit", minute: "2-digit", hourCycle: "h23"} as const;
  let zone = typeof stored === "string" ? stored : "UTC";
  let formatter: Intl.DateTimeFormat;
  try {
    formatter = new Intl.DateTimeFormat("en-US", {...options,
      timeZone: zone});
  } catch {
    zone = "UTC";
    formatter = new Intl.DateTimeFormat("en-US", {...options,
      timeZone: zone});
  }
  return {zone, format: (millis) => {
    if (millis === null) return "";
    const part = Object.fromEntries(formatter.formatToParts(millis)
      .map(({type, value}) => [type, value]));
    return `${part.year}-${part.month}-${part.day} ` +
      `${part.hour}:${part.minute}`;
  }};
}

const GUEST_STATUSES: Record<EventGuestStatus, string> = {
  checked_in: "Checked in",
  unresolved: "Not checked in",
  no_show: "No-show",
  waitlisted: "Waitlisted",
  invited: "Invited",
  cancelled: "Cancelled",
};
const STATUS_ORDER = Object.keys(GUEST_STATUSES) as EventGuestStatus[];

const GUEST_SOURCES: Record<EventGuest["source"], string> = {
  catchBooking: `Booked in ${BRAND.name}`,
  webOtp: "Booked on the website",
  hostImport: "Imported list",
  hostManual: "Added by hand",
  providerSync: "Ticketing app",
};

const JOIN_REQUESTS = {pending: "Waiting", approved: "Approved",
  declined: "Declined"} as const;

/** Checked-in guests in the order they came, then the rest by name. */
function compareGuests(left: EventGuest, right: EventGuest): number {
  return STATUS_ORDER.indexOf(left.status) -
      STATUS_ORDER.indexOf(right.status) ||
    (left.checkedInAtMillis ?? 0) - (right.checkedInAtMillis ?? 0) ||
    left.name.localeCompare(right.name, "en") ||
    (left.attendeeId < right.attendeeId ? -1 : 1);
}

function capped<T>(rows: T[], refusal: string): T[] {
  if (rows.length > JOIN_CAP) {
    throw new HttpsError("resource-exhausted", refusal);
  }
  return rows;
}

const GUESTS_TOO_MANY = "This event's guest list is too long for one file. " +
  "It works for up to 1,000 guests.";

async function guestRows(db: FirebaseFirestore.Firestore, input: {
  actorUid: string; organizerId: string; eventId: string; nowMillis: number;
}, clock: Clock): Promise<Report> {
  const [{guests}, bookingRows] = await Promise.all([
    readEventGuestReport(db, input).catch((error: unknown) => {
      throw error instanceof HttpsError &&
        error.code === "resource-exhausted" ?
        new HttpsError("resource-exhausted", GUESTS_TOO_MANY) : error;
    }),
    // What only an in-app booking knows about its guest-list row.
    db.collection("eventBookings").where("eventId", "==", input.eventId)
      .limit(JOIN_CAP + 1).select("attendeeId", "hostApprovalStatus",
        "waitlistOfferStatus", "waitlistOfferExpiresAt", "inviteSource")
      .get(),
  ]);
  const bookings = new Map(readRecordParts(
    capped(bookingRows.docs, GUESTS_TOO_MANY), validateEventBookingDocument)
    .map(({data}) => [data.attendeeId, data]));
  const {zone, format} = clock;
  const rows: Row[] = [["Guest", "Status", "Places", "Arriving with",
    "Ticket", "Added from", "Invite source", "Join request",
    "Waitlist offer", `Offer ends (${zone})`, `Booked (${zone})`,
    `Joined waitlist (${zone})`, `Checked in (${zone})`,
    `Cancelled (${zone})`]];
  for (const guest of [...guests].sort(compareGuests)) {
    const booking = bookings.get(guest.attendeeId);
    const offer = booking?.waitlistOfferStatus ?? null;
    rows.push([guest.name, GUEST_STATUSES[guest.status], guest.partySize,
      guest.guestNames.join("; "), guest.ticketType,
      GUEST_SOURCES[guest.source], booking?.inviteSource ?? null,
      booking?.hostApprovalStatus ?
        JOIN_REQUESTS[booking.hostApprovalStatus] : null,
      offer && offer[0].toUpperCase() + offer.slice(1),
      format(offer ? booking?.waitlistOfferExpiresAt?.toMillis() ?? null :
        null),
      format(guest.registeredAtMillis), format(guest.waitlistedAtMillis),
      format(guest.checkedInAtMillis), format(guest.cancelledAtMillis)]);
  }
  return {rows, rowCount: guests.length};
}

/** An amount as a plain number in the currency's own decimal places. */
function amount(minor: number, currency: string): string {
  const exponent = currencyMinorUnitExponent(currency) ?? 2;
  return (minor / 10 ** exponent).toFixed(exponent);
}

const PURCHASES: Record<HostSaleViewDocument["purpose"], string> = {
  publicEvent: "Website ticket", offer: "Offer", form: "Form fee"};
const SALE_STATUSES: Record<HostSaleViewDocument["status"], string> = {
  paid: "Paid", partRefunded: "Partly refunded", refunded: "Refunded"};

/** The names on the guest list of the people who booked in the app. */
async function bookedNames(db: FirebaseFirestore.Firestore, eventId: string):
  Promise<Map<string, string>> {
  const guests = await db.collection("eventAttendees")
    .where("eventId", "==", eventId).limit(JOIN_CAP + 1)
    .select("linkedUid", "displayName").get();
  return new Map(capped(guests.docs, "This event's guest list is too long " +
    "to name everyone who paid.").map((doc) => doc.data())
    .filter((guest) => typeof guest.linkedUid === "string")
    .map((guest) => [guest.linkedUid, String(guest.displayName)]));
}

async function saleRows(db: FirebaseFirestore.Firestore, input: {
  organizerId: string; eventId: string}, clock: Clock): Promise<Report> {
  const payments = await readOrganizerEventPayments(db, input);
  const names = payments.bookings.length ?
    await bookedNames(db, input.eventId) : new Map<string, string>();
  const inAppPurchase = `Booking in the ${BRAND.name} app`;
  const listed = [
    ...payments.sales.map((sale) => ({at: sale.capturedAtMillis,
      row: [sale.guestName, PURCHASES[sale.purpose], sale.placeCount,
        clock.format(sale.capturedAtMillis), SALE_STATUSES[sale.status],
        sale.currency, amount(sale.amountMinor, sale.currency),
        amount(sale.refundedMinor, sale.currency),
        amount(sale.providerFeeMinor, sale.currency),
        amount(sale.amountMinor - sale.refundedMinor - sale.providerFeeMinor,
          sale.currency),
        sale.providerPaymentId] as Row})),
    ...payments.bookings.map(({payment, sale}) => {
      const at = (payment.completedAt ?? payment.createdAt).toMillis();
      const status = !sale ? "Refunded, amount not known" :
        sale.refundedMinor === 0 ? SALE_STATUSES.paid :
          sale.refundedMinor < sale.grossMinor ? SALE_STATUSES.partRefunded :
            SALE_STATUSES.refunded;
      return {at, row: [names.get(payment.userId) ?? null, inAppPurchase, 1,
        clock.format(at), status,
        ...(sale ? [sale.currency, amount(sale.grossMinor, sale.currency),
          amount(sale.refundedMinor, sale.currency)] : [null, null, null]),
        // These bookings' fees aren't recorded, so no net either.
        null, null, payment.providerPaymentId ?? null] as Row};
    }),
  ].sort((left, right) => left.at - right.at);
  const {totals, inApp} = eventSalesTotals(payments);
  const count = (n: number) => `${n} ${n === 1 ? "payment" : "payments"}`;
  const total = (label: string, payments: number, money: Row): Row =>
    [label, count(payments), null, null, null, ...money, null];
  return {rowCount: listed.length, rows: [
    ["Guest", "Bought", "Places", `Paid (${clock.zone})`, "Status",
      "Currency", "Amount", "Refunded", "Payment fees", "Net",
      "Payment reference"],
    ...listed.map(({row}) => row),
    ...totals.map((sum) => total("Total", sum.salesCount, [sum.currency,
      amount(sum.grossMinor, sum.currency),
      amount(sum.refundedMinor, sum.currency),
      amount(sum.feesMinor, sum.currency),
      amount(sum.netMinor, sum.currency)])),
    ...inApp.totals.map((sum) => total(
      `Total booked in the ${BRAND.name} app`, sum.salesCount,
      [sum.currency, amount(sum.grossMinor, sum.currency),
        amount(sum.refundedMinor, sum.currency), null, null])),
    ...(inApp.unclearCount ? [total("Not in any total: refund not known",
      inApp.unclearCount, [null, null, null, null, null])] : []),
  ]};
}

function fileName(name: unknown, startsAt: string, report: string): string {
  const slug = String(name ?? "").toLowerCase()
    .replace(/[^\p{L}\p{M}\p{N}]+/gu, "-").replace(/^-+|-+$/gu, "")
    .slice(0, 80);
  return [slug || "event", startsAt.slice(0, 10), report].filter(Boolean)
    .join("-") + ".csv";
}

const spec = (deps: ExportEventReportDeps):
  CallableSpec<Payload, OrganizerManagerActor, Result> => ({
  name: "exportEventReport",
  policy: organizerManager<Payload>((data) => data.organizerId,
    // Sales has its own words for a refusal, below.
    (data) => data.report === "sales" ? "member" : "guests", deps.db),
  input: validateExportEventReportCallablePayload,
  handle: async ({data, actor}) => {
    const db = deps.db();
    const {organizerId, eventId, report} = data;
    if (report === "sales" && !canReadSales(actor.organizer, actor.uid)) {
      throw new HttpsError("permission-denied", SALES_OWNER_ONLY);
    }
    await deps.checkRateLimit(db, actor.uid, "exportEventReport",
      {maxRequests: 30, windowMs: 60 * 60 * 1000});
    const event = (await db.collection("events").doc(eventId).get()).data();
    if (!event || isProgramEvent(event) ||
        event.organizerId !== organizerId) {
      throw new HttpsError("not-found", "Event not found.");
    }
    const clock = eventClock(event.eventTimezone);
    const {rows, rowCount} = await (report === "guests" ?
      guestRows(db, {actorUid: actor.uid, organizerId, eventId,
        nowMillis: deps.now()}, clock) :
      saleRows(db, {organizerId, eventId}, clock)).catch((error: unknown) => {
      // The reason tells the app this apart from the rate limit, where
      // trying again later helps.
      throw error instanceof HttpsError &&
        error.code === "resource-exhausted" ?
        new HttpsError(error.code, error.message,
          {reason: "event-report-too-large"}) : error;
    });
    // The mark at the start makes Excel read names in every script.
    return {rowCount, csv: "\ufeff" + rows.map((row) => row
      .map((value) => csvField(value === null ? "" : String(value)))
      .join(",")).join("\r\n") + "\r\n",
    fileName: fileName(event.name, event.startTime ?
      clock.format(event.startTime.toMillis()) : "", report)};
  },
});

export const exportEventReport = callableWithLimits(
  {timeoutSeconds: 120, maxInstances: 10}, spec(defaultDeps));

/**
 * The callable as deployed, for tests.
 * @internal Its tests call the deployed path here.
 */
export const exportEventReportHandler = (request: CallableRequest<unknown>,
  deps: ExportEventReportDeps) => runCallable(spec(deps), request);
