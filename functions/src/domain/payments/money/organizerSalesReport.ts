import {FieldPath} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import {bookingPayments} from "../bookingPayments";
import {assertLegacyRefundAuthority} from "../legacyRefunds/intent";
import type {HostSaleViewDocument, OrganizerDocument, PaymentDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {organizerCan} from "../../../platform/access/organizerPermissions";

// An organizer's sales added up, one total per currency. The source is
// hostSaleViews, which the Host Sales screen reads: one row for each website
// ticket, offer or form fee paid into the organizer's own account. The caller
// checks that the reader may see sales (canReadSales). Agents and the
// Host app's payments CSV (surfaces/host/hostReadModels/exportEventReport.ts) read it.

/** The projection surfaces/host/hostReadModels/saleViewStore.ts writes. */
const SALE_VIEWS = "hostSaleViews";
const PAGE_SIZE = 500;
/** The most sales one report adds up. Past it the report refuses. */
export const SALES_REPORT_CAP = 5000;

/** What anyone else is told. */
export const SALES_OWNER_ONLY =
  "Ask the organizer's owner to let you see sales.";

/**
 * Whether this person may see the organizer's sales: the check
 * firestore.rules makes for hostSaleViews.
 * @param {OrganizerDocument | undefined} organizer The organizer.
 * @param {string} uid The person.
 * @return {boolean} True for the owner and hosts given "sales".
 */
export const canReadSales = (organizer: OrganizerDocument | undefined,
  uid: string): boolean =>
  organizer !== undefined && organizerCan(organizer, uid, "sales");

type Raw = Record<string, unknown>;
interface Limits {cap: number; pageSize: number}
const defaultLimits: Limits = {cap: SALES_REPORT_CAP, pageSize: PAGE_SIZE};

/** Sales in one currency, in minor units. */
export interface SalesTotal {
  currency: string;
  salesCount: number;
  /** What guests paid. */
  grossMinor: number;
  /** What went back to them, whenever it did. */
  refundedMinor: number;
  /** The payment provider's fees with their tax, as reported so far. */
  feesMinor: number;
  /** grossMinor less refundedMinor and feesMinor. */
  netMinor: number;
}

/** One event's sales. A null eventId holds the form fees. */
export interface EventSales {
  eventId: string | null;
  name: string | null;
  totals: SalesTotal[];
}

/** In-app booking payments. Their provider fees aren't recorded. */
export interface InAppSales {
  totals: Array<Pick<SalesTotal, "currency" | "salesCount" | "grossMinor" |
    "refundedMinor">>;
  /** Payments left out because their refunded amount isn't known. */
  unclearCount: number;
}

/** Adds sales up without ever mixing two currencies. */
class Totals {
  private readonly byCurrency = new Map<string, SalesTotal>();
  salesCount = 0;

  add(currency: string, gross: number, refunded: number, fees: number): void {
    const row = this.byCurrency.get(currency) ?? {currency, salesCount: 0,
      grossMinor: 0, refundedMinor: 0, feesMinor: 0, netMinor: 0};
    row.salesCount += 1;
    row.grossMinor += gross;
    row.refundedMinor += refunded;
    row.feesMinor += fees;
    row.netMinor += gross - refunded - fees;
    this.byCurrency.set(currency, row);
    this.salesCount += 1;
  }

  list(): SalesTotal[] {
    return [...this.byCurrency.values()].sort((left, right) =>
      left.currency < right.currency ? -1 : 1);
  }
}

/** Every document of an ordered query, or a refusal past the cap. */
async function readAll(query: FirebaseFirestore.Query, refusal: string,
  {cap, pageSize}: Limits): Promise<Raw[]> {
  const rows: Raw[] = [];
  let last: FirebaseFirestore.QueryDocumentSnapshot | null = null;
  for (;;) {
    // One past the cap is enough to know it was passed.
    const size = Math.min(pageSize, cap + 1 - rows.length);
    const docs: FirebaseFirestore.QueryDocumentSnapshot[] = (await (last ?
      query.startAfter(last) : query).limit(size).get()).docs;
    rows.push(...docs.map((doc) => doc.data()));
    if (rows.length > cap) throw new HttpsError("resource-exhausted", refusal);
    if (docs.length < size) return rows;
    last = docs[docs.length - 1];
  }
}

const tooMany = (what: string, limits: Limits, hint = ""): string =>
  `${what} more than ${limits.cap.toLocaleString("en-US")} sales, too many ` +
  `to add up here.${hint}`;

function addSale(totals: Totals, sale: HostSaleViewDocument): void {
  totals.add(sale.currency, sale.amountMinor, sale.refundedMinor,
    sale.providerFeeMinor);
}

/**
 * Sales captured from one India-time month through another, in all and by
 * event. A refund counts in the month of its sale, as on the Sales screen.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {object} input The organizer and the months, YYYY-MM.
 * @param {Limits} limits The cap and page size.
 * @return {Promise<object>} The totals, and each event's, most sales first.
 */
export async function readOrganizerMonthSales(
  db: FirebaseFirestore.Firestore,
  input: {organizerId: string; fromMonth: string; toMonth: string},
  limits: Limits = defaultLimits):
  Promise<{totals: SalesTotal[]; byEvent: EventSales[]}> {
  const sales = await monthSales(db, input, limits);
  const all = new Totals();
  const events = new Map<string | null, {name: string | null;
    capturedAtMillis: number; totals: Totals}>();
  for (const sale of sales) {
    addSale(all, sale);
    const entry = events.get(sale.eventId) ??
      {name: null, capturedAtMillis: -1, totals: new Totals()};
    // An event is called what its latest sale called it.
    if (sale.eventId !== null && sale.itemName !== null &&
        sale.capturedAtMillis > entry.capturedAtMillis) {
      entry.name = sale.itemName;
      entry.capturedAtMillis = sale.capturedAtMillis;
    }
    addSale(entry.totals, sale);
    events.set(sale.eventId, entry);
  }
  return {totals: all.list(), byEvent: [...events.entries()]
    .sort(([leftId, left], [rightId, right]) =>
      right.totals.salesCount - left.totals.salesCount ||
      (String(leftId) < String(rightId) ? -1 : 1))
    .map(([eventId, {name, totals}]) =>
      ({eventId, name, totals: totals.list()}))};
}

/** Every sale captured in those months, oldest month first. */
async function monthSales(db: FirebaseFirestore.Firestore,
  {organizerId, fromMonth, toMonth}:
    {organizerId: string; fromMonth: string; toMonth: string},
  limits: Limits): Promise<HostSaleViewDocument[]> {
  /* firestore-index: hostSaleViews (
    organizerId:ASCENDING, month:ASCENDING, capturedAtMillis:DESCENDING) */
  return await readAll(db.collection(SALE_VIEWS)
    .where("organizerId", "==", organizerId)
    .where("month", ">=", fromMonth).where("month", "<=", toMonth)
    .orderBy("month").orderBy("capturedAtMillis", "desc")
    .orderBy(FieldPath.documentId(), "desc"),
  fromMonth === toMonth ? tooMany("That month has", limits) :
    tooMany("Those months have", limits, " Ask for fewer months."), limits,
  ) as unknown as HostSaleViewDocument[];
}

/**
 * One month's sales for the Host Sales screen, one total per currency with
 * its tickets.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {object} input The organizer and the month, YYYY-MM.
 * @param {Limits} limits The cap and page size.
 * @return {Promise<Array>} The totals, by currency code.
 */
export async function readMonthSalesByCurrency(
  db: FirebaseFirestore.Firestore,
  {organizerId, month}: {organizerId: string; month: string},
  limits: Limits = defaultLimits):
  Promise<Array<SalesTotal & {placeCount: number}>> {
  const sales = await monthSales(db,
    {organizerId, fromMonth: month, toMonth: month}, limits);
  const totals = new Totals();
  const places = new Map<string, number>();
  for (const sale of sales) {
    addSale(totals, sale);
    places.set(sale.currency,
      (places.get(sale.currency) ?? 0) + sale.placeCount);
  }
  return totals.list().map((total) =>
    ({...total, placeCount: places.get(total.currency)!}));
}

/** One in-app booking payment that became a booking. */
export interface InAppBooking {
  payment: PaymentDocument;
  /** Null when its refunded amount isn't known, so no total holds it. */
  sale: {currency: string; grossMinor: number; refundedMinor: number} | null;
}

/**
 * The payments behind one event's sales, with its in-app booking payments
 * kept apart: those go through another checkout and never reach the Sales
 * screen. They name their event but not their organizer, so only an event's
 * can be read. The caller checks the event is the organizer's.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {object} input The organizer and its event.
 * @param {Limits} limits The cap and page size, for each of the two reads.
 * @return {Promise<object>} The sales and the in-app bookings.
 */
export async function readOrganizerEventPayments(
  db: FirebaseFirestore.Firestore,
  input: {organizerId: string; eventId: string},
  limits: Limits = defaultLimits):
  Promise<{sales: HostSaleViewDocument[]; bookings: InAppBooking[]}> {
  const {organizerId, eventId} = input;
  const refusal = tooMany("That event has", limits);
  // Equality filters in document order: single-field indexes serve both.
  const [sales, payments] = await Promise.all([
    readAll(db.collection(SALE_VIEWS)
      .where("organizerId", "==", organizerId)
      .where("eventId", "==", eventId)
      .orderBy(FieldPath.documentId()), refusal, limits),
    readAll(bookingPayments(db).where("eventId", "==", eventId)
      .orderBy(FieldPath.documentId()), refusal, limits),
  ]);
  const bookings = (payments as unknown as PaymentDocument[])
    // As contact spend counts them: a payment that never became a booking is
    // no sale. A fully refunded booking stays one here, as on Sales.
    .filter((payment) => !payment.signUpFailed &&
      ["completed", "refunded"].includes(payment.status))
    .map((payment) => {
      const grossMinor = payment.amountMinor ?? payment.amount;
      const refunded = refundedMinor(payment);
      const currency = String(payment.currency).trim().toUpperCase();
      const known = refunded !== null && Number.isSafeInteger(grossMinor) &&
        grossMinor >= 0 && /^[A-Z]{3}$/u.test(currency);
      return {payment, sale: known ?
        {currency, grossMinor, refundedMinor: refunded} : null};
    });
  return {sales: sales as unknown as HostSaleViewDocument[], bookings};
}

/**
 * Those payments added up.
 * @param {object} payments What readOrganizerEventPayments returned.
 * @return {object} The sales' totals, and the in-app bookings' apart.
 */
export function eventSalesTotals({sales, bookings}: {
  sales: HostSaleViewDocument[]; bookings: InAppBooking[];
}): {totals: SalesTotal[]; inApp: InAppSales} {
  const totals = new Totals();
  for (const sale of sales) addSale(totals, sale);
  const inApp = new Totals();
  let unclearCount = 0;
  for (const {sale} of bookings) {
    if (sale) {
      inApp.add(sale.currency, sale.grossMinor, sale.refundedMinor, 0);
    } else {
      unclearCount += 1;
    }
  }
  return {totals: totals.list(), inApp: {unclearCount,
    totals: inApp.list().map(({currency, salesCount, grossMinor,
      refundedMinor}) => ({currency, salesCount, grossMinor,
      refundedMinor}))}};
}

/** What a booking payment's provider confirmed as refunded, if known. */
function refundedMinor(payment: PaymentDocument): number | null {
  const refund = payment.cancellationRefund;
  // An old refund without a record may have been partial or full.
  if (!refund) return payment.status === "refunded" ? null : 0;
  try {
    assertLegacyRefundAuthority(payment, refund);
    return refund.confirmedAmountMinor;
  } catch {
    return null;
  }
}
