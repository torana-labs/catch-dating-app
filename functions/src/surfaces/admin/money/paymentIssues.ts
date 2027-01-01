import {bookingPayments} from "../../../domain/payments/bookingPayments";
import {GUEST_PAYMENTS} from "../../../domain/payments/guestPayments";
import * as admin from "firebase-admin";
import * as logger from "firebase-functions/logger";
import {Timestamp} from "firebase-admin/firestore";
import {HttpsError, type CallableRequest} from
  "firebase-functions/v2/https";
import {setAdminAuditLogInTransaction} from "../../../platform/access/adminAudit";
import {publicPaymentExecutionFor} from
  "../../../domain/bookings/publicRegistration/runtime";
import {offerPaymentExecutionFor} from
  "../../../domain/forms/offerPayments/offerPaymentRuntime";
import {prepaidPaymentExecutionFor} from
  "../../../domain/payments/hostMemberships/prepaidRuntime";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import type {
  MoneyIssueResolutionDocument,
  OrganizerBillDocument,
  PaymentDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import type {AdminManagePaymentIssuesCallablePayload as Payload} from
  "../../../platform/generated/adminManagePaymentIssuesCallablePayload";
import type {AdminManagePaymentIssuesCallableResponse as Result} from
  "../../../platform/generated/adminManagePaymentIssuesCallableResponse";
import {validateAdminManagePaymentIssuesCallablePayload} from
  "../../../platform/generated/validators/adminManagePaymentIssuesInput";
import {validateAdminManagePaymentIssuesCallableResponse} from
  "../../../platform/generated/validators/adminManagePaymentIssuesOutput";
import {validateMoneyIssueResolutionDocument} from
  "../../../platform/generated/validators/moneyIssueResolutionDocument";
import {moneyRoles} from "../../../domain/payments/money/moneySettings";
import {organizerBillsCollection} from "../../../domain/payments/money/organizerBills";
import {razorpayKeySecret} from "../../../domain/payments/razorpay";
import {stripeSecretKey} from "../../../domain/payments/stripe";
import {NativeCancellationRefundProvider} from
  "../../../domain/payments/legacyRefunds/provider";
import {publicPaymentLedger} from
  "../../../domain/payments/publicEventPayments";
import {cancelPaidEventAdmission} from
  "../../../domain/bookings/eventCheckout/eventPaymentCancellation";
import {duplicatePayment, recordDuplicatePaymentRefund} from
  "../../../domain/bookings/duplicatePayments";
import {pastDeletionRefunds, startPastDeletionRefund,
  type PastDeletionRefund} from
  "../../../domain/bookings/pastDeletionRefunds";
import {readPublicPaidAdmission} from
  "../../../domain/bookings/publicRegistration/admissionProof";
import {cancelPaidOfferForCancelledEvent} from
  "../../../domain/forms/offerPayments/offerPaymentCancellation";
import {
  callableWithSecrets,
  type CallableContext,
  type CallableSpec,
  runCallable,
} from "../../../platform/callables/callable";
import {adminRoles} from "../../../platform/callables/policies";
import type {AdminContext} from "../../../platform/access/adminAuth";
import {BRAND} from "../../../platform/generated/brand";
import {formatMinorAmount, HOME_CURRENCY} from "../../../platform/locations/marketConfig";
import {issueResolutionsCollection, resolutionId, stageIssueResolution} from
  "../../../domain/payments/issueResolutions";

/**
 * Money's issues: a guest paid and has no booking or membership, a refund was
 * asked and not sent, a payment needs review, or an organizer's bill is
 * overdue. Website, offer and prepaid membership checkouts can be re-checked with their own provider at
 * once, and a refund the provider could not make can be recorded once the
 * organizer has made it another way.
 */
type Issue = Result["issues"][number];
type Raw = Record<string, unknown>;
type CheckoutSource = "publicEvent" | "offer" | "membership";

const minute = 60 * 1000;
const checkoutSources: CheckoutSource[] =
  ["publicEvent", "offer", "membership"];
// A capture the 5-minute sweep has not admitted within 15 minutes, or a
// refund still pending after a day, is waiting on a person.
const capturedGraceMillis = 15 * minute;
const refundGraceMillis = 24 * 60 * minute;

/** A record's currency code, or the home currency when it has none. */
const currencyOf = (value: unknown) => typeof value === "string" &&
  /^[A-Za-z]{3}$/u.test(value) ? value.toUpperCase() : HOME_CURRENCY;

const millisOf = (value: unknown) => value instanceof Timestamp ?
  value.toMillis() : typeof value === "number" ? value : null;

/**
 * When a checkout's refund became due. Not updatedAt: the 5-minute recovery
 * sweep stamps updatedAt on every attempt, so a refund that keeps failing
 * would never look a day old. A cancellation records when it asked; a
 * capture that arrived after its place was released owes the refund from
 * the capture.
 * @param {Raw} data Payment record.
 * @return {number|null} Millis, or null when the record says nothing.
 */
export function refundDueSinceMillis(data: Raw): number | null {
  const cancellation = data.cancellation as Raw | null | undefined;
  return millisOf(cancellation?.requestedAtMillis) ??
    millisOf(data.capturedAt) ?? millisOf(data.createdAt) ??
    millisOf(data.updatedAt);
}

/** Someone is waiting to delete their account and only staff can help. */
const deletionBlockedTitle = "Booking blocks account deletion";

const blocksDeletion = (data: Raw) =>
  millisOf(data.deletionBlockedAtMillis) !== null && data.userDeleted !== true;

/**
 * A website, offer or membership checkout as an issue, or null when nothing waits.
 * @param {CheckoutSource} source Guest payment purpose.
 * @param {string} id Payment id.
 * @param {Raw} data Payment record.
 * @param {number} nowMillis Now.
 * @return {Issue|null} Issue.
 */
export function checkoutIssue(source: CheckoutSource, id: string, data: Raw,
  nowMillis: number): Issue | null {
  const status = String(data.status);
  const updated = millisOf(data.updatedAt) ?? millisOf(data.createdAt) ?? 0;
  const captured = millisOf(data.capturedAt);
  const refundDue = refundDueSinceMillis(data) ?? 0;
  const membership = source === "membership";
  const fulfilled = membership ? data.chargeId : data.admissionReceiptId;
  let kind: Issue["kind"];
  let title: string;
  const amount = Number(data.amountPaise) || 0;
  const currency = currencyOf(data.currency);
  const money = formatMinorAmount(amount, currency);
  if (status === "captured" && !fulfilled && captured !== null &&
      nowMillis - captured >= capturedGraceMillis) {
    kind = "payment";
    title = membership ? `${money} paid, membership not updated` :
      `${money} paid, booking not confirmed`;
  } else if (status === "refundPending" &&
      nowMillis - refundDue >= refundGraceMillis) {
    kind = "refund";
    title = "Refund asked, not sent";
  } else if (status === "reviewRequired") {
    kind = "review";
    title = `${money} payment needs a look`;
  } else if (blocksDeletion(data) && status === "admitted" &&
      !data.cancellation) {
    kind = "review";
    title = deletionBlockedTitle;
  } else {
    return null;
  }
  const guest = typeof data.displayName === "string" ? data.displayName :
    membership ? "A member" : "A guest";
  const event = membership ?
    typeof data.planName === "string" ? data.planName : "a membership" :
    typeof data.eventName === "string" ? data.eventName :
      typeof data.eventId === "string" ? data.eventId : "an event";
  return {issueId: `${source}:${id}`, kind, source, targetId: id, title,
    subtitle: `${guest} · ${event}`.slice(0, 200),
    organizerId: typeof data.organizerId === "string" ? data.organizerId : null,
    organizerName: null, amountMinor: amount, currency,
    waitingSinceMillis: kind === "payment" ? captured! :
      kind === "refund" ? refundDue : status === "admitted" ?
        millisOf(data.deletionBlockedAtMillis) ?? updated : updated, status,
    lastErrorCode: typeof data.lastErrorCode === "string" ?
      data.lastErrorCode : null,
    providerPaymentId: typeof data.providerPaymentId === "string" ?
      data.providerPaymentId : null,
    eventId: typeof data.eventId === "string" ? data.eventId : null,
    canConfirmBooking: kind === "payment",
    canSendRefund: kind === "refund",
    // A membership period that was applied is never taken back.
    canRecordRefund: kind !== "payment" && status !== "admitted" && !(membership && fulfilled) &&
      Number(data.refundedAmountPaise) === 0 &&
      typeof data.providerPaymentId === "string",
    resolution: null};
}

/**
 * A native app payment that charged a guest without a booking, whose refund
 * failed or is a day late, or whose booking could not be cancelled for an
 * account deletion. These came through Catch's own account (now retired) and
 * are handled in that provider's dashboard, then closed here.
 * @param {string} id Payment id.
 * @param {Raw} data Payment record.
 * @param {number} nowMillis Now.
 * @return {Issue|null} Issue.
 */
export function nativeIssue(id: string, data: Raw, nowMillis: number):
  Issue | null {
  const refund = data.cancellationRefund as
    PaymentDocument["cancellationRefund"] | undefined;
  // The job gives up on a refund the provider turned down, and keeps trying
  // one it cannot match to its order. Both end with a person.
  const refundStuck = refund?.state === "reviewRequired";
  const refundLate = refund?.state === "pending" &&
    nowMillis - refund.requestedAtMillis >= refundGraceMillis;
  const refundFailed = data.status === "refundFailed" || refundStuck;
  const noBooking = data.signUpFailed === true;
  const waitsForDeletion = !refund && data.status === "completed" &&
    blocksDeletion(data);
  if (!refundFailed && !refundLate && !noBooking && !waitsForDeletion) {
    return null;
  }
  const paid = Number(data.amountMinor ?? data.amount) || 0;
  const amount = refund && (refundStuck || refundLate) ?
    refund.targetAmountMinor - refund.confirmedAmountMinor : paid;
  const currency = currencyOf(data.currency);
  return {issueId: `payments:${id}`,
    kind: refundFailed || refundLate ? "refund" :
      noBooking ? "payment" : "review",
    source: "payments", targetId: id,
    title: refundFailed ? "Refund failed" :
      refundLate ? "Refund asked, not sent" :
        noBooking ? `${formatMinorAmount(amount, currency)} paid in the ` +
          "app, no booking" : deletionBlockedTitle,
    subtitle: `App payment · ${String(data.eventId ?? "an event")}`
      .slice(0, 200),
    organizerId: null, organizerName: null, amountMinor: amount, currency,
    waitingSinceMillis: (refundStuck || refundLate ?
      refund.requestedAtMillis : waitsForDeletion && !noBooking ?
        millisOf(data.deletionBlockedAtMillis) : null) ??
      millisOf(data.updatedAt) ?? millisOf(data.createdAt) ?? 0,
    // A late refund that is then turned down is a new issue once closed.
    status: refundStuck ? "reviewRequired" : refundLate ? "refundPending" :
      String(data.status),
    lastErrorCode: refund?.lastErrorCode ?? null,
    providerPaymentId: typeof data.paymentId === "string" ?
      data.paymentId : id,
    eventId: typeof data.eventId === "string" ? data.eventId : null,
    canConfirmBooking: false, canSendRefund: false, canRecordRefund: false,
    resolution: null};
}

/**
 * A paid booking someone still had when their account was deleted, before
 * deletions refunded them. Nothing is sent until staff send it here.
 * @param {PastDeletionRefund} refund What the event's rules give back.
 * @return {Issue} Issue.
 */
export function pastDeletionIssue(refund: PastDeletionRefund): Issue {
  return {issueId: `${refund.source}:${refund.paymentId}`,
    kind: refund.unclear ? "review" : "refund", source: refund.source,
    targetId: refund.paymentId,
    title: refund.unclear ? "Account deleted, needs a look" :
      "Account deleted, not refunded",
    subtitle: `Deleted guest · ${refund.eventName ?? refund.eventId}`
      .slice(0, 200),
    organizerId: refund.organizerId, organizerName: null,
    amountMinor: refund.refundMinor, currency: currencyOf(refund.currency),
    waitingSinceMillis: refund.deletedAtMillis, status: refund.status,
    lastErrorCode: null, providerPaymentId: refund.providerPaymentId,
    eventId: refund.eventId, canConfirmBooking: false,
    canSendRefund: !refund.unclear, canRecordRefund: false, resolution: null};
}

/**
 * An overdue bill as an issue.
 * @param {OrganizerBillDocument} bill Bill.
 * @param {number} nowMillis Now.
 * @return {Issue|null} Issue.
 */
export function billIssue(bill: OrganizerBillDocument, nowMillis: number):
  Issue | null {
  if (bill.status !== "sent" || bill.dueAtMillis === null ||
      bill.dueAtMillis >= nowMillis) return null;
  return {issueId: `organizerBills:${bill.billId}`, kind: "bill",
    source: "organizerBills", targetId: bill.billId,
    title: `${BRAND.name} bill unpaid`,
    subtitle: `${bill.month} · ${formatMinorAmount(bill.totalMinor,
      HOME_CURRENCY)} · ${bill.invoiceNumber ?? ""}`.slice(0, 200),
    organizerId: bill.organizerId, organizerName: bill.organizerName,
    amountMinor: bill.totalMinor, currency: HOME_CURRENCY,
    waitingSinceMillis: bill.dueAtMillis,
    status: "overdue", lastErrorCode: null, providerPaymentId: null,
    eventId: null, canConfirmBooking: false, canSendRefund: false,
    canRecordRefund: false, resolution: null};
}

/**
 * A bill whose withheld fees went over the cap: Catch owes the organizer
 * the difference until staff pay it back and resolve the issue.
 * @param {OrganizerBillDocument} bill Bill.
 * @return {Issue|null} Issue.
 */
export function overCapWithholdingIssue(bill: OrganizerBillDocument):
  Issue | null {
  const owedMinor = bill.commission.overCapWithheldMinor ?? 0;
  if (owedMinor <= 0) return null;
  return {issueId: `organizerBills:${bill.billId}:overCapWithheld`,
    kind: "bill", source: "organizerBills", targetId: bill.billId,
    title: "Fees withheld over the cap",
    subtitle: `${bill.month} · return ${formatMinorAmount(owedMinor,
      HOME_CURRENCY)} to the organizer`.slice(0, 200),
    organizerId: bill.organizerId, organizerName: bill.organizerName,
    amountMinor: owedMinor, currency: HOME_CURRENCY,
    waitingSinceMillis: bill.periodEndMillis,
    status: "creditOwed", lastErrorCode: null, providerPaymentId: null,
    eventId: null, canConfirmBooking: false, canSendRefund: false,
    canRecordRefund: false, resolution: null};
}

/**
 * Every open issue, oldest first, without those already resolved.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {number} nowMillis Now.
 * @return {Promise<Issue[]>} Open issues.
 */
export async function openIssues(db: FirebaseFirestore.Firestore,
  nowMillis: number): Promise<Issue[]> {
  const [checkouts, signUpFailed, refundFailed, refundsDue, blocked,
    pastDeletions, bills, overCap] =
    await Promise.all([
      Promise.all(checkoutSources.map(async (source) => (await db
        .collection(GUEST_PAYMENTS).where("purpose", "==", source)
        .where("status", "in",
          ["captured", "refundPending", "reviewRequired"])
      // Least recently touched first, so a backlog past the limit drops the
      // newest records, not an arbitrary page. The recovery sweep's
      // purpose, status, updatedAt index serves this.
        .orderBy("updatedAt").limit(300).get())
        .docs.map((doc) => checkoutIssue(source, doc.id, doc.data(),
          nowMillis)))),
      bookingPayments(db).where("signUpFailed", "==", true).limit(100)
        .get(),
      bookingPayments(db).where("status", "==", "refundFailed")
        .limit(100).get(),
      bookingPayments(db)
        .where("cancellationRefund.state", "in",
          ["pending", "reviewRequired"])
        .orderBy("cancellationRefund.nextAttemptAtMillis").limit(300).get(),
      db.collection(GUEST_PAYMENTS).where("deletionBlockedAtMillis", ">", 0)
        .limit(300).get(),
      pastDeletionRefunds(db),
      db.collection(organizerBillsCollection).where("status", "==", "sent")
        .limit(1000).get(),
      db.collection(organizerBillsCollection)
        .where("commission.overCapWithheldMinor", ">", 0).limit(200).get(),
    ]);
  const issues = [...checkouts.flat(),
    ...[...signUpFailed.docs, ...refundFailed.docs, ...refundsDue.docs]
      .map((doc) => nativeIssue(doc.id, doc.data(), nowMillis)),
    ...await Promise.all(blocked.docs.map((doc) => {
      const source = checkoutSources.find((entry) =>
        entry === doc.get("purpose"));
      return source ? checkoutIssue(source, doc.id, doc.data(), nowMillis) :
        blockedAppIssue(db, doc, nowMillis);
    })),
    ...pastDeletions.map(pastDeletionIssue),
    ...bills.docs.map((doc) => billIssue(doc.data() as OrganizerBillDocument,
      nowMillis)),
    ...overCap.docs.map((doc) =>
      overCapWithholdingIssue(doc.data() as OrganizerBillDocument))]
    .filter((issue): issue is Issue => issue !== null);
  const unique = [...new Map(issues.map((issue) =>
    [issue.issueId, issue])).values()];
  const resolutions = unique.length ? await db.getAll(...unique.map((issue) =>
    db.collection(issueResolutionsCollection)
      .doc(resolutionId(issue.issueId)))) : [];
  const resolved = new Map(resolutions.filter((snap) => snap.exists)
    .map((snap) => [snap.get("issueId") as string,
      snap.data() as MoneyIssueResolutionDocument]));
  // A record that moved on after being closed is a new issue.
  const open = await withEventNames(db, unique.filter((issue) =>
    resolved.get(issue.issueId)?.statusAtResolution !== issue.status));
  const organizerIds = [...new Set(open.flatMap((issue) =>
    issue.organizerId && !issue.organizerName ? [issue.organizerId] : []))];
  const organizers = organizerIds.length ? await db.getAll(...organizerIds
    .map((id) => db.collection("organizers").doc(id))) : [];
  const names = new Map(organizers.map((snap) => [snap.id,
    typeof snap.get("name") === "string" ? snap.get("name") as string :
      null]));
  return open.map((issue) => ({...issue, organizerName: issue.organizerName ??
    (issue.organizerId ? names.get(issue.organizerId) ?? null : null)}))
    .sort((a, b) => a.waitingSinceMillis - b.waitingSinceMillis);
}

/**
 * An in-app payment that blocks an account deletion. When its booking was
 * paid for twice, only the extra payment is shown, and staff can record that
 * they gave it back. Any other one needs a closer look first.
 */
async function blockedAppIssue(db: FirebaseFirestore.Firestore,
  doc: FirebaseFirestore.QueryDocumentSnapshot, nowMillis: number):
  Promise<Issue | null> {
  const issue = nativeIssue(doc.id, doc.data(), nowMillis);
  if (issue?.title !== deletionBlockedTitle) return issue;
  const duplicate = await duplicatePayment(db, doc.id,
    doc.data() as PaymentDocument);
  if (!duplicate) return issue;
  return duplicate.ownsBooking ? null : {...issue, canRecordRefund: true};
}

/** Names the event, and its organizer, where a payment only keeps its id. */
async function withEventNames(db: FirebaseFirestore.Firestore,
  issues: Issue[]): Promise<Issue[]> {
  const unnamed = (issue: Issue) => issue.eventId !== null &&
    issue.subtitle.endsWith(` · ${issue.eventId}`);
  const ids = [...new Set(issues.filter(unnamed)
    .map((issue) => issue.eventId!))];
  if (!ids.length) return issues;
  const events = new Map((await db.getAll(...ids.map((id) =>
    db.collection("events").doc(id)))).map((snap) => [snap.id, snap]));
  return issues.map((issue) => {
    const event = unnamed(issue) ? events.get(issue.eventId!) : undefined;
    if (!event?.exists) return issue;
    const name = event.get("name");
    const organizerId = event.get("organizerId");
    return {...issue,
      subtitle: typeof name === "string" && name ?
        `${issue.subtitle.slice(0, -issue.eventId!.length)}${name}`
          .slice(0, 200) : issue.subtitle,
      organizerId: issue.organizerId ??
        (typeof organizerId === "string" ? organizerId : null)};
  });
}

function counts(issues: Issue[]): Result["counts"] {
  const result = {all: issues.length, payment: 0, refund: 0, review: 0,
    bill: 0};
  for (const issue of issues) result[issue.kind]++;
  return result;
}

const executions = {
  publicEvent: publicPaymentExecutionFor,
  offer: offerPaymentExecutionFor,
  membership: prepaidPaymentExecutionFor,
} satisfies Record<CheckoutSource, unknown>;

const executionFor = (db: FirebaseFirestore.Firestore,
  source: CheckoutSource, paymentId: string) =>
  executions[source]({db, paymentId});

/**
 * Re-checks a checkout with its own provider now; the processor admits the
 * guest (or applies the member's period) when the payment is captured and the
 * place is still held, starts the refund when it is not, and sends a refund
 * that is due.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {CheckoutSource} source Guest payment purpose.
 * @param {string} paymentId Payment id.
 * @return {Promise<string>} Status afterwards.
 */
async function reconcileCheckout(db: FirebaseFirestore.Firestore,
  source: CheckoutSource, paymentId: string): Promise<string> {
  const after = await (await executionFor(db, source, paymentId)).reconcile();
  return after.status;
}

/**
 * Records a refund the organizer made outside the provider.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {CheckoutSource} source Guest payment purpose.
 * @param {string} paymentId Payment id.
 * @param {string} byUid Staff member recording it.
 * @return {Promise<string>} Status afterwards.
 */
async function recordCheckoutRefund(db: FirebaseFirestore.Firestore,
  source: CheckoutSource, paymentId: string, byUid: string): Promise<string> {
  const after = await (await executionFor(db, source, paymentId))
    .recordOutsideRefund(byUid);
  return after.status;
}

/**
 * Saves the refund of one booking of a deleted account; the payment jobs pay
 * it out.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {Issue} issue The issue staff saw, with its amount.
 * @param {number} nowMillis Now.
 * @return {Promise<string>} Status afterwards.
 */
async function sendPastDeletionRefund(db: FirebaseFirestore.Firestore,
  issue: Issue, nowMillis: number): Promise<string> {
  const refund = (await pastDeletionRefunds(db)).find((entry) =>
    entry.source === issue.source && entry.paymentId === issue.targetId &&
    entry.refundMinor === issue.amountMinor);
  if (!refund) {
    throw new HttpsError("failed-precondition",
      "This issue is no longer open. Reload Money.");
  }
  const provider = new NativeCancellationRefundProvider();
  await startPastDeletionRefund({db, refund, nowMillis}, {
    authorizeRazorpayRefund: (payment) =>
      provider.authorizeRazorpayRefund(payment),
    cancelPaidAdmission: {
      publicEvent: (input) => cancelPaidEventAdmission({...input,
        ledger: publicPaymentLedger, readAdmission: readPublicPaidAdmission}),
      offer: cancelPaidOfferForCancelledEvent,
    }});
  return "refundPending";
}

interface Dependencies {
  db: () => FirebaseFirestore.Firestore;
  now: () => number;
  reconcile: typeof reconcileCheckout;
  recordRefund: typeof recordCheckoutRefund;
  sendPastDeletionRefund?: typeof sendPastDeletionRefund;
}
const defaults: Dependencies = {db: () => admin.firestore(), now: Date.now,
  reconcile: reconcileCheckout, recordRefund: recordCheckoutRefund};

/**
 * The owner reads Money's issues or acts on one.
 * Policy: moneyRoles (STR-10).
 * @param {Dependencies} deps Dependencies.
 * @return {CallableSpec} The callable.
 */
export function adminManagePaymentIssuesSpec(deps: Dependencies = defaults):
  CallableSpec<Payload, AdminContext, Result> {
  return {
    name: "adminManagePaymentIssues",
    policy: adminRoles(moneyRoles),
    input: validateAdminManagePaymentIssuesCallablePayload,
    handle: (context) => adminManagePaymentIssuesWork(context, deps),
  };
}

/** The deployed path of adminManagePaymentIssues, for tests. */
export function adminManagePaymentIssuesHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults):
  Promise<Result> {
  return runCallable(adminManagePaymentIssuesSpec(deps), request);
}

async function adminManagePaymentIssuesWork(
  {request, data, actor}: CallableContext<Payload, AdminContext>,
  deps: Dependencies):
  Promise<Result> {
  if ((data.action === "list") !== (data.issueId === null)) {
    throw new HttpsError("invalid-argument", "Invalid issue action.");
  }
  const db = deps.db();
  await checkRateLimit(db, actor.uid, "adminManagePaymentIssues",
    {maxRequests: 60, windowMs: 60 * 1000});
  let outcome: Result["outcome"] = null;
  if (data.action !== "list") {
    const issue = (await openIssues(db, deps.now())).find((entry) =>
      entry.issueId === data.issueId);
    if (!issue) {
      throw new HttpsError("failed-precondition",
        "This issue is no longer open. Reload Money.");
    }
    let action: MoneyIssueResolutionDocument["action"] = "closed";
    let statusAfter = issue.status;
    const source = issue.source as CheckoutSource;
    const recheck = async () => {
      try {
        return await deps.reconcile(db, source, issue.targetId);
      } catch (error) {
        logger.warn("Payment issue reconciliation failed.", {
          issueId: issue.issueId,
          error: error instanceof Error ? error.message : String(error)});
        throw new HttpsError("unavailable",
          "The payment provider could not be checked just now. " +
          "Try again shortly.");
      }
    };
    if (data.action === "confirmBooking") {
      if (!issue.canConfirmBooking) {
        throw new HttpsError("failed-precondition",
          "Only a website, offer or membership payment can be confirmed here.");
      }
      statusAfter = await recheck();
      outcome = {issueId: issue.issueId, statusAfter,
        result: statusAfter === "admitted" ? "admitted" :
          statusAfter === "applied" ? "applied" :
            ["refundPending", "refunded"].includes(statusAfter) ? "refunding" :
              "stillWaiting"};
      action = "confirmedBooking";
      if (outcome.result === "stillWaiting") statusAfter = "";
    } else if (data.action === "sendRefund") {
      if (!issue.canSendRefund) {
        throw new HttpsError("failed-precondition",
          "Only a refund that is due can be sent here.");
      }
      // A booking that was never cancelled: this starts its refund.
      const begins = issue.source === "payments" ||
        issue.status === "admitted";
      statusAfter = begins ? await (deps.sendPastDeletionRefund ??
        sendPastDeletionRefund)(db, issue, deps.now()) : await recheck();
      outcome = {issueId: issue.issueId, statusAfter,
        result: begins ? "refunding" :
          statusAfter === "refunded" ? "refunded" : "stillWaiting"};
      action = "sentRefund";
      // A refund still on its way, or one that failed into review, stays
      // open (or opens as a review issue) instead of being closed here.
      if (outcome.result === "stillWaiting") statusAfter = "";
    } else if (data.action === "recordRefund") {
      if (!issue.canRecordRefund) {
        throw new HttpsError("failed-precondition",
          "Only a payment waiting for a refund can be recorded as refunded.");
      }
      if (!data.note?.trim()) {
        throw new HttpsError("invalid-argument",
          issue.source === "payments" ? "Say how the guest was refunded." :
            "Say how the organizer refunded the guest.");
      }
      // An app booking paid for twice: the extra payment was given back.
      statusAfter = issue.source === "payments" ?
        await recordDuplicatePaymentRefund(db, issue.targetId, deps.now()) :
        await deps.recordRefund(db, source, issue.targetId, actor.uid);
      outcome = {issueId: issue.issueId, result: "refunded", statusAfter};
      action = "recordedRefund";
    } else {
      outcome = {issueId: issue.issueId, result: "closed", statusAfter};
    }
    if (statusAfter) {
      const resolution: MoneyIssueResolutionDocument = {schemaVersion: 1,
        resolutionId: resolutionId(issue.issueId), issueId: issue.issueId,
        kind: issue.kind,
        statusAtResolution: issue.status, action,
        note: data.note?.trim() || null, resolvedAtMillis: deps.now(),
        resolvedByUid: actor.uid, title: issue.title,
        organizerName: issue.organizerName};
      if (!validateMoneyIssueResolutionDocument(resolution)) {
        throw new HttpsError("internal", "Invalid resolution.");
      }
      await db.runTransaction(async (tx) => {
        stageIssueResolution(tx, db, resolution);
        setAdminAuditLogInTransaction(tx, db, actor, {
          action: `adminManagePaymentIssues.${data.action}`,
          targetPath: `${issue.source}/${issue.targetId}`, request,
          before: {status: issue.status}, after: {status: statusAfter},
          note: resolution.note,
          serverTimestamp: () =>
            admin.firestore.FieldValue.serverTimestamp(),
        });
      });
    }
  }
  let issues: Issue[];
  if (data.view === "open") {
    issues = await openIssues(db, deps.now());
  } else {
    const snap = await db.collection(issueResolutionsCollection)
      .orderBy("resolvedAtMillis", "desc").limit(200).get();
    issues = snap.docs.map((doc) => {
      const resolution = doc.data() as MoneyIssueResolutionDocument;
      const [source, ...rest] = resolution.issueId.split(":");
      return {issueId: resolution.issueId, kind: resolution.kind,
        source: source as Issue["source"], targetId: rest.join(":"),
        title: resolution.title, subtitle: resolution.note ?? "",
        organizerId: null, organizerName: resolution.organizerName,
        amountMinor: 0, currency: HOME_CURRENCY,
        waitingSinceMillis: resolution.resolvedAtMillis,
        status: resolution.statusAtResolution, lastErrorCode: null,
        providerPaymentId: null, eventId: null, canConfirmBooking: false,
        canSendRefund: false, canRecordRefund: false, resolution};
    });
  }
  const result: Result = {view: data.view, issues, counts: counts(issues),
    outcome};
  if (!validateAdminManagePaymentIssuesCallableResponse(result)) {
    throw new HttpsError("internal", "Invalid money issues.");
  }
  return result;
}

// Retrying a payment issue runs the payment's saved route, which may be
// Stripe. Refunding an app booking first proves its Razorpay order.
export const adminManagePaymentIssues = callableWithSecrets(
  [stripeSecretKey, razorpayKeySecret], {timeoutSeconds: 120, maxInstances: 5},
  adminManagePaymentIssuesSpec());
