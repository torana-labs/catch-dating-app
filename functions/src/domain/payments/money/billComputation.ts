import type {CommercialTerms, CommercialTermsSnapshot} from
  "../commercialTerms/terms";
import type {MoneySettingsDocument, OrganizerBillDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import type {MessageWindow} from "./messageChargeTotals";

/**
 * Pure rules for organizer bills: India-time calendar months, financial
 * years and invoice numbers, and what one organizer owes for one month.
 */
export type MoneySettings = MoneySettingsDocument["settings"];

// The owner's decisions of 1 Nov 2026: not GST registered, 10% nominator
// credit from the first paid bill, lapsing after 90 days with no claim, paid
// on the 10th over ₹500, never to sales associates. On 16 Nov 2026 the owner
// cut the credit from 12 months to 6, because the offer is open to everyone.
export const defaultMoneySettings: MoneySettings = {
  gstRegistered: false,
  gstRateBasisPoints: 1800,
  billDueDayOfMonth: 15,
  nominatorCredit: {rateBasisPoints: 1000, months: 6, lapseDays: 90,
    minimumPayoutMinor: 50_000, payoutDayOfMonth: 10,
    earningRoles: ["partner", "guest", "organizer"]},
};

const istOffsetMillis = (5 * 60 + 30) * 60 * 1000;
const monthPattern = /^([0-9]{4})-(0[1-9]|1[0-2])$/u;

/**
 * The first and last instant of a calendar month in India time.
 * @param {string} month YYYY-MM.
 * @return {object} Start (inclusive) and end (exclusive) epoch millis.
 */
export function monthWindow(month: string):
  {startMillis: number; endMillis: number} {
  const match = monthPattern.exec(month);
  if (!match) throw new RangeError(`Invalid month ${month}`);
  const year = Number(match[1]);
  const index = Number(match[2]) - 1;
  return {startMillis: Date.UTC(year, index, 1) - istOffsetMillis,
    endMillis: Date.UTC(year, index + 1, 1) - istOffsetMillis};
}

/**
 * The India-time calendar month an instant falls in.
 * @param {number} millis Epoch millis.
 * @return {string} YYYY-MM.
 */
export function monthOf(millis: number): string {
  const ist = new Date(millis + istOffsetMillis);
  return `${ist.getUTCFullYear()}-` +
    String(ist.getUTCMonth() + 1).padStart(2, "0");
}

/**
 * The month before a month.
 * @param {string} month YYYY-MM.
 * @return {string} YYYY-MM.
 */
export function previousMonth(month: string): string {
  return monthOf(monthWindow(month).startMillis - 1);
}

/**
 * Whole months from one month to another (0 for the same month).
 * @param {string} from YYYY-MM.
 * @param {string} to YYYY-MM.
 * @return {number} Months between.
 */
export function monthsBetween(from: string, to: string): number {
  const [fy, fm] = from.split("-").map(Number);
  const [ty, tm] = to.split("-").map(Number);
  return (ty - fy) * 12 + (tm - fm);
}

/**
 * The Indian financial year (April to March) an instant falls in.
 * @param {number} millis Epoch millis.
 * @return {string} As 2026-27.
 */
export function financialYearOf(millis: number): string {
  const ist = new Date(millis + istOffsetMillis);
  const start = ist.getUTCMonth() >= 3 ? ist.getUTCFullYear() :
    ist.getUTCFullYear() - 1;
  return `${start}-${String((start + 1) % 100).padStart(2, "0")}`;
}

/**
 * An invoice number in a financial year's sequence.
 * @param {string} financialYear As 2026-27.
 * @param {number} number Position in the sequence, from 1.
 * @return {string} As 2026-27/031.
 */
export function invoiceNumber(financialYear: string, number: number): string {
  return `${financialYear}/${String(number).padStart(3, "0")}`;
}

/**
 * When a month's bill falls due: the end of the due day of the next month,
 * India time.
 * @param {string} month Billed month.
 * @param {number} dueDay Day of the next month.
 * @return {number} Epoch millis.
 */
export function dueAtMillis(month: string, dueDay: number): number {
  const next = monthWindow(month).endMillis;
  return next + dueDay * 24 * 60 * 60 * 1000 - 1;
}

/** One payment into the organizer's own account that may carry commission. */
export interface BillablePayment {
  purpose: CommercialTermsSnapshot["purpose"];
  moneyFlow: "hostCollected" | "platformSplit" | null;
  amountMinor: number;
  refundedMinor: number;
  capturedAtMillis: number;
  eventId: string | null;
  providerFeeMinor: number;
  providerTaxMinor: number;
  snapshot: CommercialTermsSnapshot | null;
  /**
   * Catch's fee already taken at source from a platformSplit payment. It
   * counts toward the same cycle cap as invoiced commission. Absent is 0.
   */
  withheldMinor?: number;
}

export interface BillInput {
  payments: BillablePayment[];
  terms: CommercialTerms;
  trialEndsAtMillis: number | null;
  gstRegistered: boolean;
  gstRateBasisPoints: number;
  /** The period's cap; defaults to the terms' cap per cycle. */
  capMinor?: number | null;
  /** Tools-only OR ticketing, never both; defaults to ticketing. */
  plan?: {kind: "ticketing"} | {kind: "toolsOnly"; feeMinor: number};
  /**
   * Refund credit owed from earlier bills, oldest first. It comes off the
   * amount before GST, never below zero; the rest carries forward.
   */
  credit?: RefundCreditSource[];
}

/** One earlier bill's refund credit still owed. */
export interface RefundCreditSource {
  billId: string;
  cycleNumber: number | null;
  invoiceNumber: string | null;
  refundedMinor: number;
  creditMinor: number;
}

export type RefundCredit = NonNullable<OrganizerBillDocument["refundCredit"]>;

export type BillFigures = Pick<OrganizerBillDocument, "sales" | "commission" |
  "gst" | "totalMinor" | "trialEndsAtMillis"> &
  {plan: NonNullable<OrganizerBillDocument["plan"]>;
    refundCredit: RefundCredit | null};

const creditLineLimit = 24;

/**
 * Applies refund credit to an amount before GST: oldest credit first, never
 * more than the amount; what is left carries forward.
 * @param {number} amountMinor The bill's amount before GST.
 * @param {RefundCreditSource[]} sources Credit owed, oldest first.
 * @return {RefundCredit|null} The credit, or null when none is owed.
 */
export function applyRefundCredit(amountMinor: number,
  sources: RefundCreditSource[]): RefundCredit | null {
  const owed = sources.filter((source) => source.creditMinor > 0);
  if (owed.length === 0) return null;
  let room = Math.max(0, amountMinor);
  let availableMinor = 0;
  const lines = owed.map((source) => {
    availableMinor += source.creditMinor;
    const appliedMinor = Math.min(room, source.creditMinor);
    room -= appliedMinor;
    return {...source, appliedMinor};
  });
  const appliedMinor = lines.reduce((sum, line) => sum + line.appliedMinor,
    0);
  return {availableMinor, appliedMinor,
    carriedForwardMinor: availableMinor - appliedMinor,
    // Applied lines first, so none is lost to the line limit.
    lines: [...lines.filter((line) => line.appliedMinor > 0),
      ...lines.filter((line) => line.appliedMinor === 0)]
      .slice(0, creditLineLimit)};
}

/**
 * What one organizer owes Catch for one billing period. Only hostCollected
 * payments are billed: a platformSplit payment already had Catch's fee taken
 * at source. Withheld and invoiced commission share one cap: the withheld
 * fees fill it first, invoiced commission takes only the room left, and
 * withholding above the cap is credited back on the bill (owner call,
 * 18 Dec 2026). Each payment uses its frozen terms, or the current terms
 * when it froze none; payments before the trial ends are free; the
 * period's total is capped (per cycle, by the current terms unless a cycle
 * cap is given); a tools-only period bills the flat tools-only fee and no
 * commission; GST applies only while registered.
 * @param {BillInput} input Payments, terms, trial end and tax setting.
 * @return {BillFigures} The bill's figures.
 */
export function computeBill(input: BillInput): BillFigures {
  const {terms} = input;
  const billed = input.payments.filter((payment) =>
    payment.moneyFlow === "hostCollected");
  let grossMinor = 0;
  let refundedMinor = 0;
  let baseMinor = 0;
  let uncappedMinor = 0;
  let trialWaivedMinor = 0;
  let providerFeeMinor = 0;
  let providerTaxMinor = 0;
  let unsnapshottedCount = 0;
  const events = new Set<string>();
  for (const payment of billed) {
    const frozen = payment.snapshot;
    if (!frozen) unsnapshottedCount++;
    const counts = frozen ? frozen.purposeTerms.countsTowardCommission :
      terms.purposes[payment.purpose].countsTowardCommission;
    grossMinor += payment.amountMinor;
    refundedMinor += payment.refundedMinor;
    providerFeeMinor += payment.providerFeeMinor;
    providerTaxMinor += payment.providerTaxMinor;
    if (payment.eventId) events.add(payment.eventId);
    if (!counts) continue;
    const commission = frozen?.commission ?? terms.commission;
    const base = commission.base === "gross" ? payment.amountMinor :
      Math.max(0, payment.amountMinor - payment.refundedMinor);
    baseMinor += base;
    const fee = Math.floor(base * commission.rateBasisPoints / 10_000);
    if (input.trialEndsAtMillis !== null &&
        payment.capturedAtMillis < input.trialEndsAtMillis) {
      trialWaivedMinor += fee;
    } else {
      uncappedMinor += fee;
    }
  }
  // A Route refund reverses the transfer and returns Catch's fee with the
  // payment, so a fully refunded payment withheld nothing.
  const withheldMinor = input.payments
    .filter((payment) => payment.moneyFlow === "platformSplit" &&
      payment.refundedMinor < payment.amountMinor)
    .reduce((sum, payment) => sum + (payment.withheldMinor ?? 0), 0);
  const capMinor = input.capMinor === undefined ? terms.commission.capMinor :
    input.capMinor;
  const commissionMinor = capMinor === null ? uncappedMinor :
    Math.min(uncappedMinor, Math.max(0, capMinor - withheldMinor));
  const overCapWithheldMinor = capMinor === null ? 0 :
    Math.max(0, withheldMinor - capMinor);
  // A tools-only period bills the flat fee instead of any commission.
  const toolsOnly = input.plan?.kind === "toolsOnly" ? input.plan : null;
  const grossAmountMinor = toolsOnly ? toolsOnly.feeMinor : commissionMinor;
  // Refund credit from earlier bills comes off before GST, never below zero.
  const refundCredit = applyRefundCredit(grossAmountMinor,
    input.credit ?? []);
  const amountMinor = grossAmountMinor - (refundCredit?.appliedMinor ?? 0);
  const rate = input.gstRegistered ? input.gstRateBasisPoints : 0;
  const exclusive = terms.commission.taxTreatment === "exclusive";
  const gstMinor = gstOn(amountMinor, rate, exclusive);
  return {
    sales: {paymentCount: billed.length, eventCount: events.size, grossMinor,
      refundedMinor, baseMinor, providerFeeMinor, providerTaxMinor,
      unsnapshottedCount},
    commission: {rateBasisPoints: terms.commission.rateBasisPoints,
      uncappedMinor, capMinor,
      capped: !toolsOnly && commissionMinor < uncappedMinor,
      trialWaivedMinor, amountMinor: toolsOnly ? 0 : commissionMinor,
      ...(withheldMinor === 0 ? {} : {withheldMinor, overCapWithheldMinor})},
    gst: {registered: input.gstRegistered, rateBasisPoints: rate,
      amountMinor: gstMinor},
    totalMinor: exclusive ? amountMinor + gstMinor : amountMinor,
    trialEndsAtMillis: input.trialEndsAtMillis,
    plan: toolsOnly ?
      {kind: "toolsOnly", toolsOnlyFeeMinor: toolsOnly.feeMinor} :
      {kind: "ticketing", toolsOnlyFeeMinor: null},
    refundCredit,
  };
}

/**
 * GST on an amount: on top of it, or the part of it that is GST.
 * @param {number} amountMinor The amount.
 * @param {number} rateBasisPoints The rate; 0 while not registered.
 * @param {boolean} exclusive Whether GST comes on top.
 * @return {number} GST in minor units.
 */
function gstOn(amountMinor: number, rateBasisPoints: number,
  exclusive: boolean): number {
  return !rateBasisPoints ? 0 : exclusive ?
    Math.round(amountMinor * rateBasisPoints / 10_000) :
    amountMinor - Math.round(amountMinor * 10_000 /
      (10_000 + rateBasisPoints));
}

/** Message charges alone are billed only from this much (100 rupees). */
export const messagesAloneMinimumMinor = 10_000;

/**
 * A bill's figures with its message charges on top. They are what WhatsApp
 * charged, so nothing that lowers Catch's own fee touches them: not the
 * cap, the refund credit, the free trial or a host referral reward.
 * @param {BillFigures} figures The bill without them.
 * @param {MessageWindow|null} window The charges, or null when none.
 * @param {CommercialTerms} terms The organizer's terms, for the tax side.
 * @return {object} The figures and the bill's message line.
 */
export function billWithMessages(figures: BillFigures,
  window: MessageWindow | null, terms: Pick<CommercialTerms, "commission">):
  BillFigures & Pick<OrganizerBillDocument, "messages"> {
  if (!window) return {...figures, messages: null};
  const exclusive = terms.commission.taxTreatment === "exclusive";
  const gstMinor = gstOn(window.amountMinor, figures.gst.rateBasisPoints,
    exclusive);
  const totalMinor = window.amountMinor + (exclusive ? gstMinor : 0);
  return {...figures,
    gst: {...figures.gst, amountMinor: figures.gst.amountMinor + gstMinor},
    totalMinor: figures.totalMinor + totalMinor,
    messages: {fromMillis: window.fromMillis, toMillis: window.toMillis,
      count: window.count, amountMinor: window.amountMinor, gstMinor,
      totalMinor, byCategory: window.byCategory}};
}

type BillTotals = Pick<OrganizerBillDocument, "totalMinor" | "messages">;

/**
 * What a bill charges for Catch itself: its total without the message
 * charges it passes on, which are not Catch's income.
 * @param {BillTotals} bill A bill.
 * @return {number} Minor units, GST included.
 */
export function billOwnTotalMinor(bill: BillTotals): number {
  return bill.totalMinor - (bill.messages?.totalMinor ?? 0);
}

/** The GST on that part of the bill. */
export function billOwnGstMinor(bill: Pick<OrganizerBillDocument, "gst" |
  "messages">): number {
  return bill.gst.amountMinor - (bill.messages?.gstMinor ?? 0);
}

/** What was paid toward that part; a part payment counts in proportion. */
export function billOwnPaidMinor(bill: BillTotals &
  Pick<OrganizerBillDocument, "paidMinor">): number {
  const paid = bill.paidMinor ?? 0;
  if (!bill.messages || bill.totalMinor <= 0) return paid;
  return Math.floor(billOwnTotalMinor(bill) * paid / bill.totalMinor);
}

/**
 * What the organizer paid Catch before GST, the base for nominator credit:
 * never the message charges the bill passes on. Whether GST was added on top
 * or included, the total less its GST is the part before GST; a part payment
 * counts in proportion.
 * @param {OrganizerBillDocument} bill A paid bill.
 * @return {number} Minor units.
 */
export function billPaidBeforeGst(bill: OrganizerBillDocument): number {
  const beforeGst = billOwnTotalMinor(bill) - billOwnGstMinor(bill);
  const paid = bill.paidMinor ?? bill.totalMinor;
  if (bill.totalMinor <= 0) return 0;
  return Math.floor(beforeGst * Math.min(paid, bill.totalMinor) /
    bill.totalMinor);
}
