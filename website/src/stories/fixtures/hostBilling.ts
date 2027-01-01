import type {Bill, PlanView} from "../../features/hostBilling/model/hostBillingModel";
import type {HostBillingController} from "../../features/hostBilling/controllers/useHostBillingController";
import type {MessageChargesController} from "../../features/hostBilling/controllers/useMessageCharges";
import type {MessageCharges} from "../../features/hostBilling/model/messageChargesModel";

// One organizer's synthetic bills and message charges, for the Host Billing
// stories and the app picture that shows them. Prices follow the owner's
// 30 Oct terms.
const noop = () => undefined;
export const now = Date.parse("2026-12-20T12:00:00+05:30");
export const day = 24 * 60 * 60 * 1000;
export const trialEnd = Date.parse("2026-11-09T12:00:00+05:30");

export const ticketing: PlanView = {
  plan: {plan: "ticketing", status: "none", startsAtMillis: null, endsAtMillis: null},
  revision: 0, paymentUrl: null, amountDueMinor: null,
  prices: {toolsOnlyFeeMinor: 500_000, commissionRateBasisPoints: 500, commissionCapMinor: 1_000_000, cycleDays: 30,
    gstRegistered: false, gstRateBasisPoints: 1800, taxTreatment: "exclusive"},
};

const bills: Bill[] = [
  {billId: "lantern_c2026-11-09", month: "2026-12", periodKind: "cycle", periodStartMillis: trialEnd,
    periodEndMillis: trialEnd + 30 * day, toolsOnly: false, status: "sent", salesMinor: 14_000_000,
    commissionMinor: 700_000, capped: false, gstMinor: 0, totalMinor: 700_000, invoiceNumber: "2026-27/031",
    dueAtMillis: trialEnd + 45 * day, paymentUrl: "https://rzp.io/i/fixture", paidAtMillis: null},
  {billId: "lantern_2026-10", month: "2026-10", periodKind: "calendarMonth", periodStartMillis: null,
    periodEndMillis: null, toolsOnly: false, status: "free", salesMinor: 3_200_000, commissionMinor: 0, capped: false,
    gstMinor: 0, totalMinor: 0, invoiceNumber: null, dueAtMillis: null, paymentUrl: null, paidAtMillis: null},
];

const messageDays = Array.from({length: 11}, (_, index) => ({index, at: trialEnd + (30 + index) * day}));
export const charges: MessageCharges = {organizerId: "lantern", period: "current", fromMillis: trialEnd + 30 * day,
  toMillis: now, billing: "next", currency: "INR", count: 242, freeCount: 30, unpricedCount: 0, amountMinor: 5_430,
  byKind: [
    {category: "marketing", count: 40, chargedCount: 40, rateMicros: 863_100, amountMinor: 3_452},
    {category: "utility", count: 172, chargedCount: 172, rateMicros: 115_000, amountMinor: 1_978},
    {category: "service", count: 30, chargedCount: 0, rateMicros: null, amountMinor: 0}],
  byEvent: [
    {eventId: "rooftop", name: "Rooftop supper", count: 141, amountMinor: 3_912},
    {eventId: "sunday", name: "Sunday long run", count: 79, amountMinor: 1_518},
    {eventId: null, name: null, count: 22, amountMinor: 0}],
  otherEvents: null, byDay: messageDays.map(({index, at}) => ({day: new Date(at).toISOString().slice(0, 10), count: 22,
    amountMinor: 400 + index}))};
export const messages: MessageChargesController = {period: "current", selectPeriod: noop,
  dates: {from: "2026-11-21", to: "2026-12-20"}, setDates: noop, state: "ready", charges, retry: noop};

export const hostBilling: HostBillingController = {
  phase: "ready", user: null, organizers: [{organizerId: "lantern", organizerName: "Lantern Lane"}],
  organizerId: "lantern", selectOrganizer: noop,
  trial: {state: "ended", startsAtMillis: trialEnd - 30 * day, endsAtMillis: trialEnd, daysLeft: null},
  plan: ticketing.plan, planView: ticketing, bills, messages, acting: false, actionError: null,
  buyToolsOnly: noop, cancelToolsOnly: noop, openPayment: noop, refresh: noop, nowMillis: now,
};
