import * as admin from "firebase-admin";
import {FieldPath} from "firebase-admin/firestore";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import {callableWithLimits} from "../../../platform/callables/callable";
import {organizerManagers} from "../../../platform/callables/policies";
import {requireAuth} from "../../../platform/access/auth";
import type {HostMembershipChargeDocument, OrganizerDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import type {GetHostMembershipSalesCallablePayload} from
  "../../../platform/generated/getHostMembershipSalesCallablePayload";
import type {GetHostMembershipSalesCallableResponse} from
  "../../../platform/generated/getHostMembershipSalesCallableResponse";
import {validateGetHostMembershipSalesCallablePayload} from
  "../../../platform/generated/validators/getHostMembershipSalesInput";
import {validateHostMembershipChargeDocument} from
  "../../../platform/generated/validators/hostMembershipChargeDocument";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import {monthWindow} from "./billComputation";
import {canReadSales, readMonthSalesByCurrency, SALES_OWNER_ONLY,
  SALES_REPORT_CAP} from "./organizerSalesReport";

const pageSize = 500;

export type MembershipTotal =
  GetHostMembershipSalesCallableResponse["totals"][number];

/**
 * What an organizer's members paid from one India-time month through another,
 * one total per currency. Test charges are not money, so they never count. A
 * charge that breaks its contract stops the report: a total that leaves money
 * out is worse than none.
 */
export async function readMembershipSales(db: FirebaseFirestore.Firestore,
  input: {organizerId: string; fromMonth: string; toMonth: string},
  limits = {cap: SALES_REPORT_CAP, pageSize}): Promise<MembershipTotal[]> {
  /* firestore-index: hostMembershipCharges (
    organizerId:ASCENDING, createdAtMillis:ASCENDING) */
  const query = db.collection("hostMembershipCharges")
    .where("organizerId", "==", input.organizerId)
    .where("createdAtMillis", ">=", monthWindow(input.fromMonth).startMillis)
    .where("createdAtMillis", "<", monthWindow(input.toMonth).endMillis)
    .orderBy("createdAtMillis", "asc").orderBy(FieldPath.documentId(), "asc");
  const totals = new Map<string, MembershipTotal>();
  let read = 0;
  let last: FirebaseFirestore.QueryDocumentSnapshot | null = null;
  for (;;) {
    const size = Math.min(limits.pageSize, limits.cap + 1 - read);
    const {docs}: FirebaseFirestore.QuerySnapshot = await (last ?
      query.startAfter(last) : query).limit(size).get();
    read += docs.length;
    if (read > limits.cap) {
      throw new HttpsError("resource-exhausted", "There are more than " +
        `${limits.cap.toLocaleString("en-US")} membership payments, too ` +
        "many to add up here.");
    }
    for (const doc of docs) add(totals, doc);
    if (docs.length < size) break;
    last = docs[docs.length - 1];
  }
  return [...totals.values()].sort((left, right) =>
    left.currency < right.currency ? -1 : 1);
}

function add(totals: Map<string, MembershipTotal>,
  doc: FirebaseFirestore.QueryDocumentSnapshot): void {
  const data: unknown = doc.data();
  if (!validateHostMembershipChargeDocument(data)) {
    throw new HttpsError("data-loss",
      "A membership payment could not be read, so the total isn't shown.",
      {path: doc.ref.path});
  }
  const charge = data as HostMembershipChargeDocument;
  if (charge.mode === "test") return;
  const total = totals.get(charge.currency) ?? {currency: charge.currency,
    chargeCount: 0, paidMinor: 0, receivedMinor: 0};
  total.chargeCount += 1;
  total.paidMinor += charge.amountPaise;
  // A charge from before moneyFlow existed was split from Catch's account.
  total.receivedMinor += charge.moneyFlow === "hostCollected" ?
    charge.amountPaise : charge.transferAmountPaise;
  totals.set(charge.currency, total);
}

interface MembershipSalesDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
}

const defaultDeps: MembershipSalesDeps = {
  firestore: () => admin.firestore(), checkRateLimit,
};

/**
 * The month's sales by currency, or nothing when there are too many to add up
 * here; the app then adds them up as it did before.
 */
async function salesOf(db: FirebaseFirestore.Firestore, organizerId: string,
  month: string):
  Promise<Pick<GetHostMembershipSalesCallableResponse, "sales">> {
  try {
    const totals = await readMonthSalesByCurrency(db, {organizerId, month});
    return {sales: totals.map((total) => ({currency: total.currency,
      paymentCount: total.salesCount, placeCount: total.placeCount,
      amountMinor: total.grossMinor, refundedMinor: total.refundedMinor,
      providerFeeMinor: total.feesMinor}))};
  } catch (error) {
    if (error instanceof HttpsError && error.code === "resource-exhausted") {
      return {};
    }
    throw error;
  }
}

/** One month's membership money and sales by currency, for Host Sales. */
export async function getHostMembershipSalesHandler(
  request: CallableRequest<unknown>, deps: MembershipSalesDeps = defaultDeps,
): Promise<GetHostMembershipSalesCallableResponse> {
  const uid = requireAuth(request);
  const {organizerId, month} =
    validateCallableWithAjv<GetHostMembershipSalesCallablePayload>(
      request, validateGetHostMembershipSalesCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, uid, "getHostMembershipSales",
    {maxRequests: 60, windowMs: 60 * 1000});
  const organizer = (await db.collection("organizers").doc(organizerId).get())
    .data() as OrganizerDocument | undefined;
  if (!canReadSales(organizer, uid)) {
    throw new HttpsError("permission-denied", SALES_OWNER_ONLY);
  }
  const [totals, sales] = await Promise.all([
    readMembershipSales(db, {organizerId, fromMonth: month, toMonth: month}),
    salesOf(db, organizerId, month)]);
  return {organizerId, month, totals, ...sales};
}

export const getHostMembershipSales = callableWithLimits(
  {timeoutSeconds: 60, maxInstances: 20},
  {
    name: "getHostMembershipSales",
    policy: organizerManagers,
    input: validateGetHostMembershipSalesCallablePayload,
    handler: (request) => getHostMembershipSalesHandler(request),
  },
);
