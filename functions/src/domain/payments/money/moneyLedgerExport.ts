import * as admin from "firebase-admin";
import {HttpsError, type CallableRequest} from
  "firebase-functions/v2/https";
import {csvField} from "../../../platform/records/csv";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import type {
  OrganizerBillDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import type {AdminExportMoneyLedgerCallablePayload as Payload} from
  "../../../platform/generated/adminExportMoneyLedgerCallablePayload";
import type {AdminExportMoneyLedgerCallableResponse as Result} from
  "../../../platform/generated/adminExportMoneyLedgerCallableResponse";
import {validateAdminExportMoneyLedgerCallablePayload} from
  "../../../platform/generated/validators/adminExportMoneyLedgerInput";
import {validateAdminExportMoneyLedgerCallableResponse} from
  "../../../platform/generated/validators/adminExportMoneyLedgerOutput";
import {billOwnTotalMinor, monthWindow} from "./billComputation";
import {moneyRoles} from "./moneySettings";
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
import {BRAND} from "../../../platform/generated/brand";
import {currencyMinorUnitExponent, HOME_CURRENCY} from
  "../../../platform/locations/marketConfig";
import {readRecord} from
  "../../../platform/records/checkedReads";
import {validateNominatorCreditDocument} from
  "../../../platform/generated/validators/nominatorCreditDocument";
import {validateOrganizerBillDocument} from
  "../../../platform/generated/validators/organizerBillDocument";

/**
 * Catch's ledger for one month, for the accountant's Zoho Books import:
 * bills issued (by the month billed), bill payments received, nominator
 * credit paid out, and costs. Ticket sales are the organizers' money and
 * stay out.
 */
export interface LedgerRow {
  date: string;
  type: "Invoice" | "Payment received" | "Nominator credit paid" | "Cost";
  reference: string;
  party: string;
  description: string;
  amountMinor: number;
  gstMinor: number;
  status: string;
}

// Catch keeps its books in the market catalog's home currency, so every
// amount, and the column names the accountant's import maps, name it.
const header = ["Date", "Type", "Reference", "Party", "Description",
  `Amount (${HOME_CURRENCY})`, `GST (${HOME_CURRENCY})`, "Status"];

/**
 * India-time calendar date of an instant.
 * @param {number} millis Epoch millis.
 * @return {string} YYYY-MM-DD.
 */
export function istDate(millis: number): string {
  return new Date(millis + 330 * 60 * 1000).toISOString().slice(0, 10);
}

const homeExponent = currencyMinorUnitExponent(HOME_CURRENCY) ?? 2;
const homeAmount = (minor: number) =>
  (minor / 10 ** homeExponent).toFixed(homeExponent);

/**
 * Renders ledger rows as CSV, oldest first.
 * @param {LedgerRow[]} rows Ledger rows.
 * @return {string} CSV text with a header row.
 */
export function ledgerCsv(rows: LedgerRow[]): string {
  const sorted = [...rows].sort((a, b) => a.date.localeCompare(b.date) ||
    a.type.localeCompare(b.type) || a.reference.localeCompare(b.reference));
  return [header, ...sorted.map((row) => [row.date, row.type, row.reference,
    row.party, row.description, homeAmount(row.amountMinor),
    homeAmount(row.gstMinor), row.status])]
    .map((fields) => fields.map(csvField).join(",")).join("\n") + "\n";
}

/** What an invoice was for; message charges are passed on, not earned. */
function invoiceDescription(bill: OrganizerBillDocument): string {
  const messages = bill.messages?.totalMinor ?
    `WhatsApp message charges of ${homeAmount(bill.messages.totalMinor)}` :
    null;
  if (messages && billOwnTotalMinor(bill) === 0) {
    return `${messages} for ${bill.month}`;
  }
  return `Commission for ${bill.month}` +
    (bill.commission.capped ? " (capped)" : "") +
    (messages ? `, plus ${messages}` : "");
}

/**
 * The ledger rows for one month.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {string} month YYYY-MM.
 * @return {Promise<LedgerRow[]>} Rows.
 */
export async function monthLedgerRows(db: FirebaseFirestore.Firestore,
  month: string): Promise<LedgerRow[]> {
  const {startMillis, endMillis} = monthWindow(month);
  const [billed, paid, credits, costs] = await Promise.all([
    db.collection(organizerBillsCollection).where("month", "==", month)
      .limit(2000).get(),
    db.collection(organizerBillsCollection)
      .where("paidAtMillis", ">=", startMillis)
      .where("paidAtMillis", "<", endMillis).limit(2000).get(),
    db.collection(nominatorCreditsCollection)
      .where("paidAtMillis", ">=", startMillis)
      .where("paidAtMillis", "<", endMillis).limit(5000).get(),
    listMonthCosts(db, month),
  ]);
  const rows: LedgerRow[] = [];
  for (const doc of billed.docs) {
    const bill = readRecord(doc,
      validateOrganizerBillDocument);
    if (!bill.invoiceNumber || bill.sentAtMillis === null) continue;
    rows.push({date: istDate(bill.sentAtMillis), type: "Invoice",
      reference: bill.invoiceNumber, party: bill.organizerName,
      description: invoiceDescription(bill),
      amountMinor: bill.totalMinor, gstMinor: bill.gst.amountMinor,
      status: bill.status});
  }
  for (const doc of paid.docs) {
    const bill = readRecord(doc,
      validateOrganizerBillDocument);
    if (bill.paidAtMillis === null) continue;
    rows.push({date: istDate(bill.paidAtMillis), type: "Payment received",
      reference: bill.invoiceNumber ?? bill.billId, party: bill.organizerName,
      description: bill.paidVia === "paymentLink" ?
        "Paid by Razorpay payment link" : `Marked paid by ${BRAND.name}`,
      amountMinor: bill.paidMinor ?? bill.totalMinor, gstMinor: 0,
      status: "paid"});
  }
  for (const doc of credits.docs) {
    const credit = readRecord(doc,
      validateNominatorCreditDocument);
    rows.push({date: istDate(credit.paidAtMillis ?? startMillis),
      type: "Nominator credit paid", reference: credit.creditId,
      party: credit.nominatorUid,
      description: `${credit.nominatorRole} credit for ${
        credit.organizerName}, ${credit.billMonth}`,
      amountMinor: credit.creditMinor, gstMinor: 0, status: "paid"});
  }
  const lastDay = istDate(endMillis - 1);
  for (const cost of costs.costs) {
    rows.push({date: lastDay, type: "Cost", reference: cost.costId,
      party: cost.category, description: cost.note ?? cost.category,
      amountMinor: cost.amountMinor, gstMinor: 0, status: cost.source});
  }
  const recorded = recordedWhatsappCost(costs);
  if (recorded) {
    rows.push({date: lastDay, type: "Cost", reference: `${month}_whatsapp`,
      party: "whatsapp", description: `Recorded: ${
        recorded.messageCount} messages, no invoice entered`,
      amountMinor: recorded.amountMinor, gstMinor: 0, status: "recorded"});
  }
  if (costs.whatsapp.usesEstimate && costs.whatsapp.estimateMinor > 0) {
    rows.push({date: lastDay, type: "Cost", reference: `${month}_whatsapp`,
      party: "whatsapp", description: `Estimate: ${
        costs.whatsapp.messageCount} messages, no invoice entered`,
      amountMinor: costs.whatsapp.estimateMinor, gstMinor: 0,
      status: "estimate"});
  }
  return rows;
}

/**
 * The owner downloads a month's ledger as CSV.
 * Policy: moneyRoles (STR-10).
 * @return {CallableSpec} The callable.
 */
export function adminExportMoneyLedgerSpec():
  CallableSpec<Payload, AdminContext, Result> {
  return {
    name: "adminExportMoneyLedger",
    policy: adminRoles(moneyRoles),
    input: validateAdminExportMoneyLedgerCallablePayload,
    handle: (context) => adminExportMoneyLedgerWork(context),
  };
}

/** The deployed path of adminExportMoneyLedger, for tests. */
export function adminExportMoneyLedgerHandler(
  request: CallableRequest<unknown>):
  Promise<Result> {
  return runCallable(adminExportMoneyLedgerSpec(), request);
}

async function adminExportMoneyLedgerWork(
  {data, actor}: CallableContext<Payload, AdminContext>):
  Promise<Result> {
  const db = admin.firestore();
  await checkRateLimit(db, actor.uid, "adminExportMoneyLedger",
    {maxRequests: 10, windowMs: 60 * 1000});
  const rows = await monthLedgerRows(db, data.month);
  const result: Result = {month: data.month,
    fileName: `catch-ledger-${data.month}.csv`, csv: ledgerCsv(rows),
    rowCount: rows.length};
  if (!validateAdminExportMoneyLedgerCallableResponse(result)) {
    throw new HttpsError("internal", "The ledger is too large to export.");
  }
  return result;
}

export const adminExportMoneyLedger = callableWithLimits(
  {timeoutSeconds: 120, maxInstances: 3},
  adminExportMoneyLedgerSpec());
