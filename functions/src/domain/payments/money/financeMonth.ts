import * as admin from "firebase-admin";
import {HttpsError, type CallableRequest} from
  "firebase-functions/v2/https";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import type {
  NominatorCreditDocument,
  OrganizerBillDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import type {AdminGetFinanceMonthCallablePayload as Payload} from
  "../../../platform/generated/adminGetFinanceMonthCallablePayload";
import type {AdminGetFinanceMonthCallableResponse as Result} from
  "../../../platform/generated/adminGetFinanceMonthCallableResponse";
import type {AdminManagePlatformCostsCallableResponse as Costs} from
  "../../../platform/generated/adminManagePlatformCostsCallableResponse";
import {validateAdminGetFinanceMonthCallablePayload} from
  "../../../platform/generated/validators/adminGetFinanceMonthInput";
import {validateAdminGetFinanceMonthCallableResponse} from
  "../../../platform/generated/validators/adminGetFinanceMonthOutput";
import {
  billOwnGstMinor,
  billOwnPaidMinor,
  billOwnTotalMinor,
  monthOf,
  monthWindow,
} from "./billComputation";
import {moneyRoles, readMoneySettings} from "./moneySettings";
import {nominatorCreditsCollection} from "./nominatorCredits";
import {organizerBillsCollection} from "./organizerBills";
import {listMonthCosts, recordedWhatsappCost} from "./platformCosts";
import {
  callableWithLimits,
  type CallableContext,
  type CallableSpec,
  runCallable,
} from "../../../platform/callables/callable";
import {adminRoles} from "../../../platform/callables/policies";
import type {AdminContext} from "../../../platform/access/adminAuth";
import {readRecord} from
  "../../../platform/records/checkedReads";
import {validateNominatorCreditDocument} from
  "../../../platform/generated/validators/nominatorCreditDocument";
import {validateOrganizerBillDocument} from
  "../../../platform/generated/validators/organizerBillDocument";

/**
 * Finance for one month, line by line, from the month's bills, its costs
 * and the nominator credit paid in it. Ticket sales are the organizers'
 * money; Catch earned what the bills came to, less the message charges they
 * pass on.
 */
const billedStatuses = new Set(["toSend", "sent", "paid", "writtenOff"]);

/**
 * Builds the month.
 * @param {object} input Month, bills by month, costs, credit and GST setting.
 * @return {Result} Finance month.
 */
export function buildFinanceMonth(input: {
  month: string; nowMillis: number;
  billsByMonth: Map<string, OrganizerBillDocument[]>; seriesMonths: string[];
  costs: Costs; creditsPaid: NominatorCreditDocument[];
  gstRegistered: boolean;
}): Result {
  const bills = input.billsByMonth.get(input.month) ?? [];
  const billed = bills.filter((bill) => billedStatuses.has(bill.status));
  const sum = (list: OrganizerBillDocument[],
    pick: (bill: OrganizerBillDocument) => number) =>
    list.reduce((total, bill) => total + pick(bill), 0);
  const grossMinor = sum(bills, (bill) => bill.sales.grossMinor);
  const refundedMinor = sum(bills, (bill) => bill.sales.refundedMinor);
  const uncappedMinor = sum(bills, (bill) => bill.commission.uncappedMinor);
  const commissionMinor = sum(bills, (bill) => bill.commission.amountMinor);
  // Message charges are passed on at cost: billed, and not earned.
  const billedMinor = sum(billed, billOwnTotalMinor);
  const messagesMinor = sum(billed, (bill) => bill.messages ?
    bill.messages.totalMinor - bill.messages.gstMinor : 0);
  const gstMinor = sum(billed, (bill) => bill.gst.amountMinor);
  const lines: Result["costs"]["lines"] = input.costs.costs.map((cost) => ({
    category: cost.category, amountMinor: cost.amountMinor,
    source: cost.source, note: cost.note}));
  if (input.costs.whatsapp.usesEstimate &&
      input.costs.whatsapp.estimateMinor > 0) {
    lines.push({category: "whatsapp",
      amountMinor: input.costs.whatsapp.estimateMinor, source: "estimate",
      note: `${input.costs.whatsapp.messageCount} messages`});
  }
  const recorded = recordedWhatsappCost(input.costs);
  if (recorded) {
    lines.push({category: "whatsapp", amountMinor: recorded.amountMinor,
      source: "recorded", note: `${recorded.messageCount} messages`});
  }
  const creditPaid = input.creditsPaid.reduce((total, credit) =>
    total + credit.creditMinor, 0);
  const costsTotal = input.costs.totalMinor + creditPaid;
  const earnedBeforeGst = billedMinor - sum(billed, billOwnGstMinor);
  const current = monthOf(input.nowMillis);
  return {
    month: input.month,
    sales: {grossMinor, refundedMinor, netMinor: grossMinor - refundedMinor,
      events: sum(bills, (bill) => bill.sales.eventCount),
      organizers: bills.length,
      payments: sum(bills, (bill) => bill.sales.paymentCount)},
    earned: {uncappedMinor,
      capsAndTermsMinor: Math.max(0, uncappedMinor - commissionMinor),
      trialWaivedMinor: sum(bills, (bill) => bill.commission.trialWaivedMinor),
      billedMinor, billedOrganizers: billed.filter((bill) =>
        !bill.messages || billOwnTotalMinor(bill) > 0).length,
      cappedOrganizers: bills.filter((bill) => bill.commission.capped).length,
      ownTermsOrganizers: bills.filter((bill) => bill.terms.ownTerms).length,
      freeOrganizers: bills.filter((bill) => bill.status === "free").length,
      paidMinor: sum(bills, billOwnPaidMinor),
      writtenOffMinor: sum(bills.filter((bill) =>
        bill.status === "writtenOff"), billOwnTotalMinor)},
    messages: {billedMinor: messagesMinor},
    costs: {lines, nominatorCreditPaidMinor: creditPaid,
      totalMinor: costsTotal,
      whatsappIsEstimate: input.costs.whatsapp.usesEstimate,
      whatsappMessages: recorded?.messageCount ??
        input.costs.whatsapp.messageCount},
    notCatch: {providerFeeMinor: sum(bills, (bill) =>
      bill.sales.providerFeeMinor),
    providerTaxMinor: sum(bills, (bill) => bill.sales.providerTaxMinor),
    gstRegistered: input.gstRegistered, gstMinor},
    // The WhatsApp cost is in the costs, so what organizers were billed for
    // it comes back in here.
    leftOverMinor: earnedBeforeGst + messagesMinor - costsTotal,
    series: input.seriesMonths.map((month) => {
      const list = input.billsByMonth.get(month) ?? [];
      return {month, salesMinor: sum(list, (bill) =>
        bill.sales.grossMinor - bill.sales.refundedMinor),
      earnedMinor: sum(list.filter((bill) => billedStatuses.has(bill.status)),
        (bill) => billOwnTotalMinor(bill) - billOwnGstMinor(bill)),
      partial: month >= current};
    }),
  };
}

/**
 * The owner reads one month of Finance.
 * Policy: moneyRoles (STR-10).
 * @return {CallableSpec} The callable.
 */
export function adminGetFinanceMonthSpec():
  CallableSpec<Payload, AdminContext, Result> {
  return {
    name: "adminGetFinanceMonth",
    policy: adminRoles(moneyRoles),
    input: validateAdminGetFinanceMonthCallablePayload,
    handle: (context) => adminGetFinanceMonthWork(context),
  };
}

/** The deployed path of adminGetFinanceMonth, for tests. */
export function adminGetFinanceMonthHandler(
  request: CallableRequest<unknown>):
  Promise<Result> {
  return runCallable(adminGetFinanceMonthSpec(), request);
}

async function adminGetFinanceMonthWork(
  {data, actor}: CallableContext<Payload, AdminContext>):
  Promise<Result> {
  const db = admin.firestore();
  await checkRateLimit(db, actor.uid, "adminGetFinanceMonth",
    {maxRequests: 30, windowMs: 60 * 1000});
  const seriesMonths = [data.month];
  while (seriesMonths.length < 6) {
    seriesMonths.unshift(monthOf(monthWindow(seriesMonths[0]).startMillis - 1));
  }
  const {startMillis, endMillis} = monthWindow(data.month);
  const [billsSnap, costs, creditsSnap, {settings}] = await Promise.all([
    db.collection(organizerBillsCollection)
      .where("month", "in", seriesMonths).limit(6000).get(),
    listMonthCosts(db, data.month),
    db.collection(nominatorCreditsCollection)
      .where("paidAtMillis", ">=", startMillis)
      .where("paidAtMillis", "<", endMillis).limit(5000).get(),
    readMoneySettings(db),
  ]);
  const billsByMonth = new Map<string, OrganizerBillDocument[]>();
  for (const doc of billsSnap.docs) {
    const bill = readRecord(doc,
      validateOrganizerBillDocument);
    billsByMonth.set(bill.month, [...(billsByMonth.get(bill.month) ?? []),
      bill]);
  }
  const result = buildFinanceMonth({month: data.month, nowMillis: Date.now(),
    billsByMonth, seriesMonths, costs, gstRegistered: settings.gstRegistered,
    creditsPaid: creditsSnap.docs.map((doc) =>
      readRecord(doc,
        validateNominatorCreditDocument))});
  if (!validateAdminGetFinanceMonthCallableResponse(result)) {
    throw new HttpsError("internal", "Finance could not be read.");
  }
  return result;
}

export const adminGetFinanceMonth = callableWithLimits(
  {timeoutSeconds: 60, maxInstances: 5},
  adminGetFinanceMonthSpec());
