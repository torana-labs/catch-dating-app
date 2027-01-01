import {formatHomeAmount} from "@catch/web-data/money";
import {interpolateContent as fill} from "@content/interpolate";
import {hostBillingCopy as copy} from "../../../content/hostBilling";
import type {
  GetOrganizerBillingStatusCallableResponse,
  ListOrganizerBillsCallableResponse,
  ManageOrganizerBillingPlanCallableResponse,
} from "./contracts";

/**
 * The host billing portal's data, parsed from the owner's
 * hostOrganizerBillingViews row (trial facts and plan, #2306), the
 * manageOrganizerBillingPlan callable (prices and the tools-only purchase),
 * and from the hostOrganizerBillViews
 * listener (bills, each the listOrganizerBills row shape). The
 * types come from the generated contracts in functions/src/platform/generated,
 * so a contract change fails the website typecheck. Parsing stays defensive:
 * a reply is read field by field (keyed by the contract) so an older or
 * newer server degrades to "unavailable" instead of breaking.
 */
type RawTrial = GetOrganizerBillingStatusCallableResponse["trial"];
type RawPlanView = ManageOrganizerBillingPlanCallableResponse;
type RawBill = ListOrganizerBillsCallableResponse["bills"][number];
type RawRefundCredit = NonNullable<RawBill["refundCredit"]>;

export type TrialStatus = Pick<RawTrial, "state" | "startsAtMillis" | "endsAtMillis" | "daysLeft">;
export type PlanStatus = GetOrganizerBillingStatusCallableResponse["plan"];
export type PlanPrices = NonNullable<RawPlanView["prices"]>;
export type PlanView = Omit<RawPlanView, "organizerId">;
export type BillStatus = RawBill["status"];

/** One bill as the portal shows it, derived from a hostOrganizerBillViews row's bill. */
export interface Bill {
  billId: RawBill["billId"];
  month: RawBill["month"];
  periodKind: RawBill["periodKind"];
  /** Null when an older server sent no period. */
  periodStartMillis: RawBill["periodStartMillis"] | null;
  periodEndMillis: RawBill["periodEndMillis"] | null;
  toolsOnly: boolean;
  status: BillStatus;
  /** Gross sales less refunds. */
  salesMinor: number;
  commissionMinor: RawBill["commission"]["amountMinor"];
  capped: RawBill["commission"]["capped"];
  gstMinor: RawBill["gst"]["amountMinor"];
  totalMinor: RawBill["totalMinor"];
  /** Credit taken off this bill for refunds after an earlier bill was sent. */
  refundCreditMinor?: RawRefundCredit["appliedMinor"];
  /** Refund credit left over, carried to the next bill. */
  refundCreditCarriedMinor?: RawRefundCredit["carriedForwardMinor"];
  /** WhatsApp message charges in the total, before GST. */
  messagesMinor?: NonNullable<RawBill["messages"]>["amountMinor"];
  invoiceNumber: RawBill["invoiceNumber"];
  dueAtMillis: RawBill["dueAtMillis"];
  /** Only for an unpaid bill, and only an https URL. */
  paymentUrl: RawBill["paymentUrl"];
  paidAtMillis: RawBill["paidAtMillis"];
}

/** A reply not yet trusted: only the contract's keys, every value unknown. */
type Untrusted<T> = {[K in keyof T]?: unknown};

const record = <T,>(value: unknown): Untrusted<T> | null =>
  value !== null && typeof value === "object" && !Array.isArray(value) ? value as Untrusted<T> : null;
const millis = (value: unknown): number | null =>
  typeof value === "number" && Number.isSafeInteger(value) && value >= 0 ? value : null;
const minor = (value: unknown): number =>
  typeof value === "number" && Number.isSafeInteger(value) && value >= 0 ? value : 0;
const httpsUrl = (value: unknown): string | null =>
  typeof value === "string" && value.startsWith("https://") ? value : null;
/** Every value of a contract enum; the Record makes a new contract value a type error here. */
const members = <T extends string>(all: Record<T, true>): readonly T[] => Object.keys(all) as T[];
const oneOf = <T extends string>(values: readonly T[], value: unknown): T | undefined =>
  values.find((item) => item === value);

const planStatuses = members<PlanStatus["status"]>({none: true, pendingPayment: true, active: true, ended: true});
const billStatuses = members<BillStatus>({sent: true, paid: true, writtenOff: true, free: true});

const dayMillis = 24 * 60 * 60 * 1000;

/**
 * The trial from a hostOrganizerBillingViews trial (#2306) at nowMillis,
 * exactly as the server's computeTrialStatus derives it: days null means
 * Catch's terms are unset, no start means it has not started, and the days
 * left round up while it is scheduled or running.
 */
export function trialFromView(value: unknown, nowMillis: number): TrialStatus {
  const raw = record<{days: unknown; startsAtMillis: unknown; endsAtMillis: unknown}>(value);
  const days = typeof raw?.days === "number" && Number.isSafeInteger(raw.days) ? raw.days : null;
  if (days === null) return {state: "unconfigured", startsAtMillis: null, endsAtMillis: null, daysLeft: null};
  const startsAtMillis = millis(raw?.startsAtMillis);
  const endsAtMillis = millis(raw?.endsAtMillis);
  const base = {startsAtMillis, endsAtMillis, daysLeft: null};
  if (startsAtMillis === null || endsAtMillis === null) return {...base, state: days > 0 ? "notStarted" : "none"};
  if (days <= 0) return {...base, state: "none"};
  if (nowMillis >= endsAtMillis) return {...base, state: "ended"};
  const daysLeft = Math.ceil((endsAtMillis - Math.max(nowMillis, startsAtMillis)) / dayMillis);
  return {...base, state: nowMillis < startsAtMillis ? "scheduled" : "active", daysLeft};
}

export function parsePlanStatus(value: unknown): PlanStatus {
  const raw = record<PlanStatus>(value);
  return {plan: raw?.plan === "toolsOnly" ? "toolsOnly" : "ticketing",
    status: oneOf(planStatuses, raw?.status) ?? "none",
    startsAtMillis: millis(raw?.startsAtMillis), endsAtMillis: millis(raw?.endsAtMillis)};
}

export function parsePlanView(value: unknown): PlanView {
  const raw = record<RawPlanView>(value);
  const prices = record<PlanPrices>(raw?.prices);
  return {plan: parsePlanStatus(raw?.plan), revision: minor(raw?.revision),
    paymentUrl: httpsUrl(raw?.paymentUrl),
    amountDueMinor: raw?.amountDueMinor === null || raw?.amountDueMinor === undefined ? null : minor(raw.amountDueMinor),
    prices: prices ? {toolsOnlyFeeMinor: minor(prices.toolsOnlyFeeMinor),
      commissionRateBasisPoints: minor(prices.commissionRateBasisPoints),
      commissionCapMinor: prices.commissionCapMinor === null ? null : minor(prices.commissionCapMinor),
      cycleDays: minor(prices.cycleDays) || 30, gstRegistered: prices.gstRegistered === true,
      gstRateBasisPoints: minor(prices.gstRateBasisPoints),
      // A server from before the field billed GST on top.
      taxTreatment: prices.taxTreatment === "inclusive" ? "inclusive" : "exclusive"} : null};
}

export function parseBills(value: unknown): Bill[] {
  const bills = record<ListOrganizerBillsCallableResponse>(value)?.bills;
  if (!Array.isArray(bills)) return [];
  return bills.flatMap((item: unknown): Bill[] => {
    const raw = record<RawBill>(item);
    const status = oneOf(billStatuses, raw?.status);
    if (!raw || typeof raw.billId !== "string" || typeof raw.month !== "string" || !status) return [];
    const sales = record<RawBill["sales"]>(raw.sales);
    const commission = record<RawBill["commission"]>(raw.commission);
    return [{billId: raw.billId, month: raw.month,
      periodKind: raw.periodKind === "cycle" ? "cycle" : "calendarMonth",
      periodStartMillis: millis(raw.periodStartMillis), periodEndMillis: millis(raw.periodEndMillis),
      toolsOnly: raw.plan === "toolsOnly", status,
      salesMinor: Math.max(0, minor(sales?.grossMinor) - minor(sales?.refundedMinor)),
      commissionMinor: minor(commission?.amountMinor), capped: commission?.capped === true,
      gstMinor: minor(record<RawBill["gst"]>(raw.gst)?.amountMinor), totalMinor: minor(raw.totalMinor),
      refundCreditMinor: minor(record<RawRefundCredit>(raw.refundCredit)?.appliedMinor),
      refundCreditCarriedMinor: minor(record<RawRefundCredit>(raw.refundCredit)?.carriedForwardMinor),
      messagesMinor: minor(record<NonNullable<RawBill["messages"]>>(raw.messages)?.amountMinor),
      invoiceNumber: typeof raw.invoiceNumber === "string" ? raw.invoiceNumber : null,
      dueAtMillis: millis(raw.dueAtMillis), paymentUrl: status === "sent" ? httpsUrl(raw.paymentUrl) : null,
      paidAtMillis: millis(raw.paidAtMillis)}];
  });
}

const india = "Asia/Kolkata";
const dayFormat = new Intl.DateTimeFormat("en-IN", {day: "numeric", month: "short", year: "numeric", timeZone: india});
const dayNoYear = new Intl.DateTimeFormat("en-IN", {day: "numeric", month: "short", timeZone: india});

/** A date in India time: 19 Nov 2026. */
export function dayLabel(atMillis: number): string {
  return dayFormat.format(atMillis);
}

/** Paise as rupees, Indian grouping: ₹10,000, or ₹1,500.50 with paise. */
export const rupees = (minorUnits: number): string => formatHomeAmount(minorUnits);

/** A rate in basis points: 500 → 5%. */
export function percent(basisPoints: number): string {
  return `${(basisPoints / 100).toLocaleString("en-IN", {maximumFractionDigits: 2})}%`;
}

/** A bill's period: 9 Nov – 8 Dec 2026 for a cycle, October 2026 for a month. */
export function billPeriod(bill: Bill): string {
  if (bill.periodKind === "cycle" && bill.periodStartMillis !== null && bill.periodEndMillis !== null) {
    return `${dayNoYear.format(bill.periodStartMillis)} – ${dayFormat.format(bill.periodEndMillis - 1)}`;
  }
  const [year, month] = bill.month.split("-").map(Number);
  return new Intl.DateTimeFormat("en-IN", {month: "long", year: "numeric", timeZone: "UTC"})
    .format(Date.UTC(year, (month || 1) - 1, 15));
}

export function isOverdue(bill: Bill, nowMillis: number): boolean {
  return bill.status === "sent" && bill.dueAtMillis !== null && bill.dueAtMillis < nowMillis;
}

/** How GST sits in the prices shown: none while Catch is not registered, otherwise inside them or on top. */
export function gstLine(prices: PlanPrices): "gstOff" | "gstIncluded" | "gstOnTop" {
  if (!prices.gstRegistered) return "gstOff";
  return prices.taxTreatment === "inclusive" ? "gstIncluded" : "gstOnTop";
}

/** What the owner may do with the plan now. */
export function planActions(view: PlanView, nowMillis: number):
  {canBuy: boolean; canPay: boolean; canCancel: boolean} {
  const {plan} = view;
  const activeToolsOnly = plan.plan === "toolsOnly" && plan.status === "active" &&
    (plan.endsAtMillis === null || plan.endsAtMillis > nowMillis);
  return {
    canBuy: view.prices !== null && !activeToolsOnly && plan.status !== "pendingPayment",
    canPay: plan.status === "pendingPayment" && view.paymentUrl !== null,
    canCancel: plan.plan === "toolsOnly" && (plan.status === "pendingPayment" ||
      activeToolsOnly && plan.endsAtMillis === null),
  };
}

/** Where the free trial stands, in words. */
export function trialText(trial: TrialStatus): string {
  const end = trial.endsAtMillis === null ? "" : dayLabel(trial.endsAtMillis);
  switch (trial.state) {
  case "notStarted": return copy.trial.notStarted;
  case "scheduled": return fill(copy.trial.scheduled,
    {date: trial.startsAtMillis === null ? "" : dayLabel(trial.startsAtMillis)});
  case "active": return trial.daysLeft === 1 ? fill(copy.trial.activeOne, {date: end}) :
    fill(copy.trial.active, {days: `${trial.daysLeft ?? 0} days`, date: end});
  case "ended": return fill(copy.trial.ended, {date: end});
  case "none": return copy.trial.none;
  default: return copy.trial.unconfigured;
  }
}
