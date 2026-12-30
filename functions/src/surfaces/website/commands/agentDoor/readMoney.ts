import {monthOf, monthsBetween} from "../../../../domain/payments/money/billComputation";
import {readMembershipSales} from "../../../../domain/payments/money/membershipSales";
import {canReadSales, eventSalesTotals, readOrganizerEventPayments,
  readOrganizerMonthSales, SALES_OWNER_ONLY, type SalesTotal} from
  "../../../../domain/payments/money/organizerSalesReport";
import {BRAND} from "../../../../platform/generated/brand";
import {agentEvent, only, text, type AgentReadContext, type AgentReadHandler,
  type Data} from "./readKit";
import {AgentDoorRefusal} from "./refusal";
import {readRecordIfAny} from
  "../../../../platform/records/checkedReads";
import {validateOrganizerDocument} from
  "../../../../platform/generated/validators/organizerDocument";

// The organizer's sales (README.md, Reads), for its owner alone, as on the
// Host app's Sales screen.

const MONTH = /^20[0-9]{2}-(0[1-9]|1[0-2])$/u;
const MAX_MONTHS = 12;
const MAX_EVENTS = 50;

const NOTE = "These are sales, not bank payouts. A refund counts in the " +
  "month of its sale. Fees are what the payment provider has reported so " +
  `far. ${BRAND.name}'s commission isn't taken off, and payments ` +
  "confirmed by hand aren't included.";

async function requireOwner(context: AgentReadContext): Promise<void> {
  const organizer = readRecordIfAny((await context.db.collection("organizers")
    .doc(context.organizerId).get()),
  validateOrganizerDocument);
  if (!canReadSales(organizer, context.memberUid)) {
    throw new AgentDoorRefusal(SALES_OWNER_ONLY);
  }
}

function months(input: Data, now: Date): {fromMonth: string; toMonth: string} {
  const {fromMonth, toMonth} = input;
  if (fromMonth === undefined && toMonth === undefined) {
    const month = monthOf(now.getTime());
    return {fromMonth: month, toMonth: month};
  }
  if (typeof fromMonth !== "string" || typeof toMonth !== "string" ||
      !MONTH.test(fromMonth) || !MONTH.test(toMonth)) {
    throw new AgentDoorRefusal(
      "Send fromMonth and toMonth together, such as 2026-01.");
  }
  const span = monthsBetween(fromMonth, toMonth);
  if (span < 0) {
    throw new AgentDoorRefusal("fromMonth can't be after toMonth.");
  }
  if (span >= MAX_MONTHS) {
    throw new AgentDoorRefusal(`Ask for at most ${MAX_MONTHS} months.`);
  }
  return {fromMonth, toMonth};
}

const totalRow = (total: SalesTotal): Data => {
  const money = (amountMinor: number) =>
    ({amountMinor, currency: total.currency});
  return {currency: total.currency, salesCount: total.salesCount,
    gross: money(total.grossMinor), refunded: money(total.refundedMinor),
    fees: money(total.feesMinor), net: money(total.netMinor)};
};

export const getMoneySummary: AgentReadHandler = async (context, input) => {
  only(input, ["eventId", "fromMonth", "toMonth"]);
  await requireOwner(context);
  const {db, organizerId} = context;
  if (input.eventId !== undefined) {
    if (input.fromMonth !== undefined || input.toMonth !== undefined) {
      throw new AgentDoorRefusal("Send eventId or the months, not both.");
    }
    const {eventId, event} = await agentEvent(context, input);
    const {totals, inApp} = eventSalesTotals(
      await readOrganizerEventPayments(db, {organizerId, eventId}));
    return {
      period: null,
      event: {eventId, name: text(event.name)},
      totals: totals.map(totalRow),
      inAppBookings: {totals: inApp.totals.map((total) => ({
        currency: total.currency, salesCount: total.salesCount,
        gross: {amountMinor: total.grossMinor, currency: total.currency},
        refunded: {amountMinor: total.refundedMinor,
          currency: total.currency}})), unclearCount: inApp.unclearCount},
      memberships: null,
      byEvent: null,
      note: `${NOTE} Bookings paid in the ${BRAND.name} app are apart, in ` +
        "inAppBookings, with no fees because those aren't recorded." +
        (inApp.unclearCount > 0 ? " unclearCount is how many of them are " +
          "left out because the refunded amount isn't known." : ""),
    };
  }
  const period = months(input, context.now);
  const [{totals, byEvent}, memberships] = await Promise.all([
    readOrganizerMonthSales(db, {organizerId, ...period}),
    readMembershipSales(db, {organizerId, ...period}),
  ]);
  return {
    period, event: null,
    totals: totals.map(totalRow),
    inAppBookings: null,
    memberships: memberships.map((total) => ({
      currency: total.currency, paymentsCount: total.chargeCount,
      paid: {amountMinor: total.paidMinor, currency: total.currency},
      received: {amountMinor: total.receivedMinor,
        currency: total.currency}})),
    byEvent: byEvent.slice(0, MAX_EVENTS).map((sales) => ({
      eventId: sales.eventId, name: sales.name,
      totals: sales.totals.map(totalRow)})),
    note: `${NOTE} Memberships are apart, in memberships. Bookings paid in ` +
      `the ${BRAND.name} app aren't included; ` +
      "ask for one event to see them." + (byEvent.length > MAX_EVENTS ?
      ` byEvent lists the ${MAX_EVENTS} with the most sales, of ${
        byEvent.length}. The totals cover all of them.` : ""),
  };
};
