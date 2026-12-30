import * as admin from "firebase-admin";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import type {ManageOrganizerRefundsCallablePayload as Payload} from
  "../../../platform/generated/manageOrganizerRefundsCallablePayload";
import type {ManageOrganizerRefundsCallableResponse as Response} from
  "../../../platform/generated/manageOrganizerRefundsCallableResponse";
import {validateManageOrganizerRefundsCallablePayload} from
  "../../../platform/generated/validators/manageOrganizerRefundsInput";
import {validateManageOrganizerRefundsCallableResponse} from
  "../../../platform/generated/validators/manageOrganizerRefundsOutput";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {assertOrganizerCan} from
  "../../../platform/access/organizerManagerAuthority";
import {callableWithLimits, runCallable, type CallableContext,
  type CallableSpec} from "../../../platform/callables/callable";
import {customPolicy, type CallablePolicy} from
  "../../../platform/callables/policies";
import {GUEST_PAYMENTS, type GuestPaymentPurpose} from "../../payments/guestPayments";
import type {PaymentRoutingSnapshot} from "../../payments/paymentRouting";
import {PROVIDER_CAPABILITIES} from "../../payments/providerPort";
import {routedProvider} from "../../payments/checkout/nextAction";
import {publicPaymentExecutionFor} from
  "../../bookings/publicRegistration/runtime";
import {offerPaymentExecutionFor} from "../offerPayments/offerPaymentRuntime";
import {formPaymentExecutionFor} from
  "../formPayments/formPaymentRoutingRuntime";
import {readRecord} from
  "../../../platform/records/checkedReads";
import {validateOrganizerDocument} from
  "../../../platform/generated/validators/organizerDocument";
import {validateOrganizerFormPaymentDocument} from
  "../../../platform/generated/validators/organizerFormPaymentDocument";

/**
 * Refunds the organizer makes by hand (#2718). Where a payment's provider has
 * no refund API (its catalog `refund` ability is `manual`), a cancellation
 * leaves the payment refundPending and asks nothing of the provider. The
 * organizer refunds the guest in their own dashboard and confirms it here;
 * only then is the payment refunded, so the guest never sees a refund that
 * was not made. Whoever may see sales may list these refunds; only the
 * organizer's owner may confirm one.
 */
type Source = GuestPaymentPurpose;
type Refund = Response["refunds"][number];
type Actor = {uid: string};

const SOURCES: readonly Source[] = ["publicEvent", "offer", "form"];
/** Per ledger; the response holds at most one page of each. */
const PAGE = 100;
/** The projection surfaces/host/hostReadModels/saleViewStore.ts writes. */
const SALE_VIEWS = "hostSaleViews";

/**
 * Records, through the payment's own processor, a refund the organizer made
 * outside the provider.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {Source} source The ledger the payment belongs to.
 * @param {string} paymentId Payment id.
 * @param {string} byUid The organizer owner confirming it.
 * @return {Promise<string>} The payment's status afterwards.
 */
async function recordOrganizerRefund(db: FirebaseFirestore.Firestore,
  source: Source, paymentId: string, byUid: string): Promise<string> {
  if (source === "publicEvent") {
    return (await (await publicPaymentExecutionFor({db, paymentId}))
      .recordOutsideRefund(byUid)).status;
  }
  if (source === "offer") {
    return (await (await offerPaymentExecutionFor({db, paymentId}))
      .recordOutsideRefund(byUid)).status;
  }
  const payment = readRecord(await db
    .collection(GUEST_PAYMENTS).doc(paymentId).get(),
      validateOrganizerFormPaymentDocument);
  const {processor} = await formPaymentExecutionFor({db, paymentId, payment});
  return (await processor.recordOutsideRefund(paymentId, byUid)).status;
}

export interface OrganizerRefundDeps {
  db: () => FirebaseFirestore.Firestore;
  rateLimit: typeof checkRateLimit;
  recordRefund: typeof recordOrganizerRefund;
}

export const defaultOrganizerRefundDeps: OrganizerRefundDeps = {
  db: () => admin.firestore(),
  rateLimit: checkRateLimit,
  recordRefund: recordOrganizerRefund,
};

/**
 * Whoever may see the organizer's sales may list its refunds, as
 * firestore.rules lets them read the same payments in hostSaleViews. Only the
 * owner may confirm one: it tells the guest their money was sent back.
 * @param {Function} firestore Firestore, injectable for tests.
 * @return {CallablePolicy} The policy.
 */
export function organizerRefundsPolicy(
  firestore: () => FirebaseFirestore.Firestore = () => admin.firestore()):
  CallablePolicy<Payload, Actor> {
  return customPolicy<Payload, Actor>("organizerSalesOrOwner", {
    requiresSignIn: true,
    authorize: async (_request, data, uid) => {
      const snap = await firestore().collection("organizers")
        .doc(data.organizerId).get();
      if (!snap.exists) {
        throw new HttpsError("not-found", "Organizer not found.");
      }
      const organizer = readRecord(snap, validateOrganizerDocument);
      assertOrganizerCan(organizer, uid ?? "",
        data.action === "list" ? "sales" : "owner");
      return {uid: uid!};
    },
  });
}

/**
 * Lists the refunds the organizer makes by hand, or confirms one.
 * Policy: organizerSalesOrOwner (STR-10).
 * @param {OrganizerRefundDeps} deps Dependencies.
 * @param {CallablePolicy} policy Who may call; tests replace it.
 * @return {CallableSpec} The callable.
 */
export function manageOrganizerRefundsSpec(
  deps: OrganizerRefundDeps = defaultOrganizerRefundDeps,
  policy: CallablePolicy<Payload, Actor> = organizerRefundsPolicy()):
  CallableSpec<Payload, Actor, Response> {
  return {
    name: "manageOrganizerRefunds",
    policy,
    input: validateManageOrganizerRefundsCallablePayload,
    handle: (context) => handleOrganizerRefunds(context, deps),
  };
}

/**
 * The deployed path of manageOrganizerRefunds, for tests.
 * @internal Its tests call the deployed path here.
 */
export function manageOrganizerRefundsHandler(
  request: CallableRequest<unknown>,
  deps: OrganizerRefundDeps = defaultOrganizerRefundDeps,
  policy?: CallablePolicy<Payload, Actor>): Promise<Response> {
  return runCallable(manageOrganizerRefundsSpec(deps, policy), request);
}

async function handleOrganizerRefunds(
  {data, actor}: CallableContext<Payload, Actor>,
  deps: OrganizerRefundDeps): Promise<Response> {
  const db = deps.db();
  await deps.rateLimit(db, actor.uid, "manageOrganizerRefunds",
    {maxRequests: 30, windowMs: 60 * 1000});
  let confirmedStatus: string | null = null;
  if (data.action === "confirm") {
    const source = data.source!;
    const paymentId = data.paymentId!;
    const snap = await db.collection(GUEST_PAYMENTS).doc(paymentId).get();
    const payment = snap.exists ? snap.data() : undefined;
    if (!payment || payment.purpose !== source ||
        payment.organizerId !== data.organizerId ||
        payment.status !== "refundPending" || !refundsByHand(payment)) {
      throw new HttpsError("failed-precondition",
        "This payment is not waiting for a refund you make yourself.");
    }
    confirmedStatus = await deps.recordRefund(db, source, paymentId,
      actor.uid);
  }
  const result: Response = {refunds: await list(db, data.organizerId),
    confirmedStatus};
  if (!validateManageOrganizerRefundsCallableResponse(result)) {
    throw new HttpsError("internal", "Invalid organizer refunds.");
  }
  return result;
}

/**
 * Whether the payment's saved route runs on a provider with no refund API.
 * @param {FirebaseFirestore.DocumentData} payment The stored payment.
 * @return {boolean} True when the organizer must refund by hand.
 */
function refundsByHand(payment: FirebaseFirestore.DocumentData): boolean {
  const routing = payment.routing as PaymentRoutingSnapshot | undefined;
  if (!routing?.selection) return false;
  const provider = PROVIDER_CAPABILITIES[routedProvider(routing)];
  return provider?.refund === "manual";
}

async function list(db: FirebaseFirestore.Firestore, organizerId: string):
  Promise<Refund[]> {
  // Equality filters only, so the single-field indexes serve every query and
  // no composite index is needed.
  const pages = await Promise.all(SOURCES.map((source) =>
    db.collection(GUEST_PAYMENTS).where("purpose", "==", source)
      .where("organizerId", "==", organizerId)
      .where("status", "==", "refundPending").limit(PAGE).get()));
  const refunds = pages.flatMap((page, index) => page.docs.flatMap((doc) => {
    const payment = doc.data();
    if (!refundsByHand(payment)) return [];
    return [{source: SOURCES[index], paymentId: doc.id,
      amountMinor: payment.amountPaise as number,
      currency: payment.currency as string,
      dueSinceMillis: dueSinceMillis(payment)}];
  })).sort((a, b) => a.dueSinceMillis - b.dueSinceMillis ||
    a.paymentId.localeCompare(b.paymentId));
  const names = await saleNames(db, organizerId,
    refunds.map((refund) => refund.paymentId));
  return refunds.map((refund) => ({...refund,
    guestName: names.get(refund.paymentId)?.guestName ?? null,
    itemName: names.get(refund.paymentId)?.itemName ?? null}));
}

/**
 * Who paid and what for, as the Sales list already shows them. A payment
 * whose sale view is missing is left out, so its names read as null.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {string} organizerId The payments' organizer.
 * @param {string[]} paymentIds At most one page of each ledger.
 * @return {Promise<Map>} Names by payment id.
 */
async function saleNames(db: FirebaseFirestore.Firestore, organizerId: string,
  paymentIds: string[]):
  Promise<Map<string, Pick<Refund, "guestName" | "itemName">>> {
  if (paymentIds.length === 0) return new Map();
  const views = await db.getAll(...paymentIds.map((paymentId) =>
    db.collection(SALE_VIEWS).doc(paymentId)));
  return new Map(views.flatMap((view) => {
    const sale = view.data();
    if (sale?.organizerId !== organizerId) return [];
    return [[view.id, {guestName: sale.guestName as string | null,
      itemName: sale.itemName as string | null}] as const];
  }));
}

/**
 * When the refund became due: the cancellation request when the payment was
 * cancelled, otherwise its last update (an unfulfilled capture).
 * @param {FirebaseFirestore.DocumentData} payment The stored payment.
 * @return {number} Epoch milliseconds.
 */
function dueSinceMillis(payment: FirebaseFirestore.DocumentData): number {
  const requested = payment.cancellation?.requestedAtMillis;
  if (typeof requested === "number") return requested;
  const updatedAt = payment.updatedAt as
    FirebaseFirestore.Timestamp | undefined;
  return typeof updatedAt?.toMillis === "function" ? updatedAt.toMillis() : 0;
}

export const manageOrganizerRefunds = callableWithLimits(
  {timeoutSeconds: 60, maxInstances: 10},
  manageOrganizerRefundsSpec());
