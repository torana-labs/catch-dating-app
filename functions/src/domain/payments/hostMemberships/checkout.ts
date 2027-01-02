import {prepaidSalesOpen} from "./prepaidSales";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import type {
  HostMembershipCheckoutDocument,
  HostMembershipDocument,
  HostMembershipPlanDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import type {ManageHostMembershipCheckoutCallablePayload as Payload} from
  "../../../platform/generated/manageHostMembershipCheckoutCallablePayload";
import type {ManageHostMembershipCheckoutCallableResponse as Response} from
  "../../../platform/generated/manageHostMembershipCheckoutCallableResponse";
import {validateHostMembershipCheckoutDocument} from
  "../../../platform/generated/validators/hostMembershipCheckoutDocument";
import {validateManageHostMembershipCheckoutCallablePayload} from
  "../../../platform/generated/validators/manageHostMembershipCheckoutInput";
import {validateManageHostMembershipCheckoutCallableResponse} from
  "../../../platform/generated/validators/manageHostMembershipCheckoutOutput";
import {requireAuth} from "../../../platform/access/auth";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import {
  defaultHostMembershipCallableDeps,
  type HostMembershipCallableDeps,
} from "./callableDeps";
import {hostMembershipId, newHostMembershipCheckoutId} from "./ids";
import {
  membershipUnavailable,
  readReadyMembershipConnection,
  requireMembershipTerms,
  resolveMembershipMode,
} from "./paymentMode";
import {priceAccountFor, priceOnAccount} from "./plans";
import {
  bindingOf,
  providerFor,
  sameBinding,
  type MembershipPaymentBinding,
} from "./runtime";
import {
  applySubscriptionSnapshot,
  collections,
  readCheckout,
  readMembership,
  readPlan,
  readProgram,
} from "./membershipStore";
import {hostedCheckoutNextAction} from "../checkout/nextAction";
import {MEMBERSHIP_PAYMENT_COLLECTION, newMembershipPayment} from
  "./prepaidPayment";
import {
  assertPrepaidRoutingCurrent,
  membershipBillingOf,
  preparePrepaidRouting,
} from "./prepaidRouting";
import {prepaidRenewalOpensAtMillis} from "./stateMachine";
import {signedInWithin} from "../../../platform/callables/policies";
import {callableWithLimits} from "../../../platform/callables/callable";

export const checkoutWindowMillis = 30 * 60 * 1000;
const dayMillis = 24 * 60 * 60 * 1000;

function unavailable(message: string): never {
  throw new HttpsError("failed-precondition", message);
}

function responseFor(checkoutId: string,
  checkout: HostMembershipCheckoutDocument,
  membership: {id: string; status: Response["membershipStatus"]} | null):
  Response {
  const response: Response = {checkoutId, state: checkout.state,
    authorizationUrl: checkout.state === "open" ?
      checkout.authorizationUrl : null,
    expiresAtMillis: checkout.expiresAtMillis,
    membershipId: membership?.id ?? null,
    membershipStatus: membership?.status ?? null};
  if (!validateManageHostMembershipCheckoutCallableResponse(response)) {
    throw new HttpsError("internal", "Invalid membership checkout.");
  }
  return response;
}

type Prepare = Extract<Payload, {action: "prepare"}>;

/**
 * New members may only join while the program's binding is still the
 * organizer's effective mode, its account is still ready, and Catch's terms
 * resolve. Each fails closed with the host-facing reason.
 */
async function requireCurrentBinding(params: {
  db: FirebaseFirestore.Firestore; tx: FirebaseFirestore.Transaction;
  organizerId: string; binding: MembershipPaymentBinding; nowMillis: number;
}): Promise<void> {
  const {db, tx, organizerId, binding, nowMillis} = params;
  const mode = await resolveMembershipMode({db, tx, organizerId});
  if (mode.moneyFlow !== binding.moneyFlow || mode.mode !== binding.mode) {
    unavailable("This organizer is not taking new members right now.");
  }
  if (binding.moneyFlow === "hostCollected") {
    const {connectionId, connection} = await readReadyMembershipConnection({
      db, tx, organizerId, mode: binding.mode, nowMillis});
    if (connectionId !== binding.bindingId ||
        connection.accountId !== binding.providerAccountId) {
      membershipUnavailable("razorpayNeedsAttention");
    }
  }
  await requireMembershipTerms({db, tx, organizerId,
    moneyFlow: binding.moneyFlow, currency: mode.currency, nowMillis});
}

async function prepare(deps: HostMembershipCallableDeps, uid: string,
  data: Prepare): Promise<Response> {
  const db = deps.db();
  const nowMillis = deps.nowMillis();
  // The program's binding decides which account owns the subscription. It
  // is read first so the price account can be resolved, then rechecked
  // inside the reservation transaction.
  const bound = await db.runTransaction((tx) =>
    readProgram(db, tx, data.organizerId));
  if (!bound) {
    unavailable("This organizer is not taking new members right now.");
  }
  const binding = bindingOf(bound.payment);
  if (membershipBillingOf(binding.provider) === "prepaid") {
    return preparePrepaid(deps, uid, data, binding);
  }
  const priceAccount = await priceAccountFor(deps, binding)
    .catch(() => membershipUnavailable("providerUnavailable"));
  const reserved = await db.runTransaction(async (tx) => {
    const membershipId = hostMembershipId(data.organizerId, uid);
    const [program, plan, membership, deleted, mine] = await Promise.all([
      readProgram(db, tx, data.organizerId),
      readPlan(db, tx, data.planId),
      readMembership(db, tx, membershipId),
      tx.get(db.collection("deletedUsers").doc(uid)),
      tx.get(db.collection(collections.checkouts).where("uid", "==", uid)
        .where("state", "in", ["creating", "open"]).limit(20)),
    ]);
    if (deleted.exists) unavailable("Account is unavailable.");
    if (!program || program.state !== "enabled" ||
        program.billingPause.state !== "active" ||
        !sameBinding(bindingOf(program.payment), binding)) {
      unavailable("This organizer is not taking new members right now.");
    }
    await requireCurrentBinding({db, tx, organizerId: data.organizerId,
      binding, nowMillis});
    if (!plan || plan.organizerId !== data.organizerId ||
        plan.status !== "published") {
      unavailable("This plan is not available.");
    }
    const price = plan.prices[data.interval];
    if (!price?.providerPriceIds.razorpay ||
        !priceOnAccount(price, binding, priceAccount)) {
      unavailable("This plan is not available.");
    }
    if (membership && membership.status !== "expired") {
      throw new HttpsError("already-exists",
        "You already have a membership with this organizer.");
    }
    for (const doc of mine.docs) {
      const existing = doc.data();
      if (validateHostMembershipCheckoutDocument(existing) &&
          existing.organizerId === data.organizerId &&
          existing.planId === data.planId &&
          existing.interval === data.interval &&
          existing.expiresAtMillis > nowMillis &&
          existing.state === "open") {
        return {checkoutId: doc.id, checkout: existing, create: false};
      }
    }
    if (plan.memberCap !== null) {
      const open = await tx.get(db.collection(collections.checkouts)
        .where("planId", "==", data.planId)
        .where("state", "in", ["creating", "open"])
        .where("expiresAtMillis", ">", nowMillis)
        .limit(plan.memberCap + 1));
      if (plan.activeMemberCount + open.size >= plan.memberCap) {
        unavailable("This plan is full.");
      }
    }
    const checkoutId = newHostMembershipCheckoutId();
    const checkout: HostMembershipCheckoutDocument = {schemaVersion: 1,
      organizerId: data.organizerId, planId: data.planId, uid,
      interval: data.interval, priceInPaise: price.amountPaise,
      state: "creating", provider: "razorpay", providerSubscriptionId: null,
      payment: {...binding},
      authorizationUrl: null, expiresAtMillis: nowMillis + checkoutWindowMillis,
      createdAtMillis: nowMillis, updatedAtMillis: nowMillis};
    tx.create(db.collection(collections.checkouts).doc(checkoutId), checkout);
    return {checkoutId, checkout, create: true,
      providerPriceId: price.providerPriceIds.razorpay,
      trialDays: plan.trialDays};
  });
  if (!reserved.create) {
    return responseFor(reserved.checkoutId, reserved.checkout, null);
  }
  const ref = db.collection(collections.checkouts).doc(reserved.checkoutId);
  try {
    const provider = await providerFor(deps, data.organizerId, binding);
    const created = await provider.createSubscription({
      providerPriceId: reserved.providerPriceId!, interval: data.interval,
      startAtMillis: reserved.trialDays ?
        nowMillis + reserved.trialDays! * dayMillis : null,
      notes: {catchProject: deps.catchProject(),
        catchCheckoutId: reserved.checkoutId, organizerId: data.organizerId,
        planId: data.planId, uid}});
    const opened: HostMembershipCheckoutDocument = {...reserved.checkout,
      state: "open", providerSubscriptionId: created.providerSubscriptionId,
      authorizationUrl: created.authorizationUrl,
      updatedAtMillis: deps.nowMillis()};
    await ref.set(opened);
    return responseFor(reserved.checkoutId, opened, null);
  } catch (error) {
    await ref.update({state: "failed", updatedAtMillis: deps.nowMillis()});
    if (error instanceof HttpsError) throw error;
    unavailable("Membership checkout could not start. Please try again.");
  }
}

async function refresh(deps: HostMembershipCallableDeps, uid: string,
  checkoutId: string): Promise<Response> {
  const db = deps.db();
  const checkout = await db.runTransaction((tx) =>
    readCheckout(db, tx, checkoutId));
  if (!checkout || checkout.uid !== uid) {
    throw new HttpsError("not-found",
      "We couldn't find that payment. It may have been removed.");
  }
  if (checkout.paymentId) {
    return refreshPrepaid(deps, checkoutId, checkout, checkout.paymentId);
  }
  if (!checkout.providerSubscriptionId ||
      !["open", "authorized"].includes(checkout.state)) {
    return responseFor(checkoutId, checkout, null);
  }
  const program = checkout.payment ? null : await db.runTransaction((tx) =>
    readProgram(db, tx, checkout.organizerId));
  const payment = checkout.payment ?? program?.payment;
  if (!payment) {
    throw new HttpsError("not-found",
      "We couldn't find that payment. It may have been removed.");
  }
  const provider = await providerFor(deps, checkout.organizerId,
    bindingOf(payment));
  const snapshot = await provider.fetchSubscription(
    checkout.providerSubscriptionId);
  const nowMillis = deps.nowMillis();
  const applied = await applySubscriptionSnapshot({db, snapshot,
    observedAtMillis: nowMillis, nowMillis,
    catchProject: deps.catchProject(), deliveredBy: bindingOf(payment)});
  let current = await db.runTransaction((tx) =>
    readCheckout(db, tx, checkoutId));
  if (current && current.state === "open" &&
      current.expiresAtMillis <= nowMillis && snapshot.status === "created") {
    await db.collection(collections.checkouts).doc(checkoutId)
      .update({state: "expired", updatedAtMillis: nowMillis});
    current = {...current, state: "expired"};
  }
  const membership = applied.membership &&
    applied.membership.providerSubscriptionId === snapshot.id ?
    {id: applied.membershipId!, status: applied.membership.status} : null;
  return responseFor(checkoutId, current ?? checkout, membership);
}

function planUnavailable(): never {
  unavailable("This plan is not available.");
}

/** What a prepaid attempt pays for, read before its route is prepared. */
interface PrepaidAttempt {
  kind: "join" | "renewal";
  renewsPeriodEndMillis: number | null;
  amountPaise: number;
  currency: string;
}

/**
 * Whether a member may pay a prepaid period now, and for what. A current
 * prepaid membership renews at its own price once the renewal window opens
 * (the reminder lead before its period ends), so a member pays at most one
 * period ahead; anyone else joins at the plan's price. Prepaid plans offer
 * no trial.
 */
function prepaidAttempt(params: {
  data: Prepare; plan: HostMembershipPlanDocument | null;
  membership: HostMembershipDocument | null; currency: string;
  nowMillis: number;
}): PrepaidAttempt {
  const {data, plan, membership, nowMillis} = params;
  if (!plan || plan.organizerId !== data.organizerId) planUnavailable();
  const current = membership && membership.status !== "expired" ?
    membership : null;
  if (current) {
    if (current.billing !== "prepaid" || current.planId !== data.planId ||
        current.interval !== data.interval) {
      throw new HttpsError("already-exists",
        "You already have a membership with this organizer.");
    }
    if (current.cancelAtPeriodEnd) {
      unavailable("Undo your cancellation to renew your membership.");
    }
    if (current.status === "paused" && current.pause?.initiator === "host") {
      unavailable("Your organizer has paused billing. It resumes when " +
        "they restart it.");
    }
    const opensAt = prepaidRenewalOpensAtMillis(current);
    if (opensAt !== null && nowMillis < opensAt) {
      unavailable("Your membership is paid up. You can renew it near the " +
        "end of your current period.");
    }
    if (plan.status === "draft" || current.currentPeriodEndMillis === null) {
      planUnavailable();
    }
    return {kind: "renewal",
      renewsPeriodEndMillis: current.currentPeriodEndMillis,
      amountPaise: current.priceInPaise, currency: current.currency};
  }
  // New prepaid members wait for a member-facing renewal path.
  if (!prepaidSalesOpen()) {
    unavailable("This organizer is not taking new members right now.");
  }
  const price = plan.prices[data.interval];
  if (plan.status !== "published" || !price || plan.trialDays > 0) {
    planUnavailable();
  }
  return {kind: "join",
    renewsPeriodEndMillis: membership?.currentPeriodEndMillis ?? null,
    amountPaise: price.amountPaise, currency: params.currency};
}

const sameAttempt = (left: PrepaidAttempt, right: PrepaidAttempt) =>
  left.kind === right.kind &&
  left.renewsPeriodEndMillis === right.renewsPeriodEndMillis &&
  left.amountPaise === right.amountPaise && left.currency === right.currency;

/**
 * A prepaid period: the checkout and its guestPayments payment open together
 * in one transaction, then the shared processor opens the provider's page.
 * The checkout holds plan capacity for a join until the payment's hold ends.
 */
async function preparePrepaid(deps: HostMembershipCallableDeps, uid: string,
  data: Prepare, binding: MembershipPaymentBinding): Promise<Response> {
  const db = deps.db();
  const nowMillis = deps.nowMillis();
  const notTaking = (): never =>
    unavailable("This organizer is not taking new members right now.");
  const membershipId = hostMembershipId(data.organizerId, uid);
  const mode = await resolveMembershipMode({db, organizerId: data.organizerId});
  if (mode.billing !== "prepaid" || mode.mode !== binding.mode) notTaking();
  const attempt = await db.runTransaction(async (tx) => {
    const [plan, membership] = await Promise.all([
      readPlan(db, tx, data.planId), readMembership(db, tx, membershipId)]);
    return prepaidAttempt({data, plan, membership, currency: mode.currency,
      nowMillis});
  });
  const routing = await preparePrepaidRouting({db,
    organizerId: data.organizerId, binding, amountMinor: attempt.amountPaise,
    currency: attempt.currency, nowMillis}).catch(() =>
    membershipUnavailable("accountNotConnected"));
  const reserved = await db.runTransaction(async (tx) => {
    const [program, plan, membership, deleted, mine] = await Promise.all([
      readProgram(db, tx, data.organizerId),
      readPlan(db, tx, data.planId),
      readMembership(db, tx, membershipId),
      tx.get(db.collection("deletedUsers").doc(uid)),
      tx.get(db.collection(collections.checkouts).where("uid", "==", uid)
        .where("state", "in", ["creating", "open"]).limit(20)),
    ]);
    if (deleted.exists) unavailable("Account is unavailable.");
    if (!program || program.state !== "enabled" ||
        program.billingPause.state !== "active" ||
        !sameBinding(bindingOf(program.payment), binding)) notTaking();
    // Terms were frozen on the route when configured (see
    // membershipReadiness); a prepaid period does not require them.
    await assertPrepaidRoutingCurrent({db, tx, snapshot: routing,
      nowMillis});
    const current = prepaidAttempt({data, plan, membership,
      currency: mode.currency, nowMillis});
    if (!sameAttempt(current, attempt) || !plan) {
      throw new HttpsError("aborted",
        "Your membership changed. Please try again.");
    }
    for (const doc of mine.docs) {
      const existing = doc.data();
      if (validateHostMembershipCheckoutDocument(existing) &&
          existing.paymentId && existing.organizerId === data.organizerId &&
          existing.planId === data.planId &&
          existing.interval === data.interval &&
          existing.expiresAtMillis > nowMillis &&
          existing.state === "open") {
        return {checkoutId: doc.id, checkout: existing, create: false};
      }
    }
    // A renewal never adds a member, so it is never refused for capacity
    // and its checkout holds no place. A join counts the joins still holding
    // a place, skipping open renewals. Renewals come from current members
    // (one open checkout each), so open renewals plus the joins that fit
    // number at most the cap: the page reads one more, and a full page
    // fails closed.
    if (attempt.kind === "join" && plan.memberCap !== null) {
      const pageSize = plan.memberCap + 1;
      const open = await tx.get(db.collection(collections.checkouts)
        .where("planId", "==", data.planId)
        .where("state", "in", ["creating", "open"])
        .where("expiresAtMillis", ">", nowMillis)
        .limit(pageSize));
      const holding = open.docs.filter((doc) =>
        doc.data().prepaidKind !== "renewal").length;
      if (open.size >= pageSize ||
          plan.activeMemberCount + holding >= plan.memberCap) {
        unavailable("This plan is full.");
      }
    }
    const checkoutId = newHostMembershipCheckoutId();
    const {paymentId, payment} = newMembershipPayment({
      organizerId: data.organizerId, uid, membershipId, checkoutId,
      plan, planId: data.planId, interval: data.interval,
      kind: attempt.kind, renewsPeriodEndMillis: attempt.renewsPeriodEndMillis,
      routing, nowMillis});
    const checkout: HostMembershipCheckoutDocument = {schemaVersion: 1,
      organizerId: data.organizerId, planId: data.planId, uid,
      interval: data.interval, priceInPaise: attempt.amountPaise,
      state: "creating", provider: binding.provider,
      providerSubscriptionId: null, payment: {...binding},
      authorizationUrl: null, paymentId, prepaidKind: attempt.kind,
      expiresAtMillis: payment.checkoutExpiresAt.toMillis(),
      createdAtMillis: nowMillis, updatedAtMillis: nowMillis};
    tx.create(db.collection(collections.checkouts).doc(checkoutId), checkout);
    tx.create(db.collection(MEMBERSHIP_PAYMENT_COLLECTION).doc(paymentId),
      payment);
    return {checkoutId, checkout, create: true};
  });
  if (!reserved.create) {
    return responseFor(reserved.checkoutId, reserved.checkout, null);
  }
  const ref = db.collection(collections.checkouts).doc(reserved.checkoutId);
  const paymentId = reserved.checkout.paymentId!;
  try {
    const processor = await deps.prepaidExecution({db, paymentId});
    const payment = await processor.ensureOrder();
    const page = payment.status === "checkoutReady" &&
      payment.providerOrderId ? hostedCheckoutNextAction(payment.routing,
        payment.providerOrderId, payment.providerPageUrl ?? null) : null;
    if (page?.type !== "redirect") {
      throw new Error("The payment page is unavailable.");
    }
    const opened = await db.runTransaction(async (tx) => {
      const current = await readCheckout(db, tx, reserved.checkoutId);
      if (!current || current.state !== "creating") return current;
      const next: HostMembershipCheckoutDocument = {...current,
        state: "open", authorizationUrl: page.url,
        updatedAtMillis: deps.nowMillis()};
      tx.set(ref, next);
      return next;
    });
    return responseFor(reserved.checkoutId, opened ?? reserved.checkout,
      null);
  } catch (error) {
    await ref.update({state: "failed", updatedAtMillis: deps.nowMillis()});
    if (error instanceof HttpsError) throw error;
    unavailable("Membership checkout could not start. Please try again.");
  }
}

/**
 * A prepaid checkout's progress: the shared processor looks the payment up
 * with its provider, then applies or refunds it.
 */
async function refreshPrepaid(deps: HostMembershipCallableDeps,
  checkoutId: string, checkout: HostMembershipCheckoutDocument,
  paymentId: string): Promise<Response> {
  const db = deps.db();
  if (!["authorized", "expired"].includes(checkout.state)) {
    const processor = await deps.prepaidExecution({db, paymentId});
    await processor.reconcile();
  }
  const {current, membership} = await db.runTransaction(async (tx) => {
    const current = await readCheckout(db, tx, checkoutId);
    const membershipId = hostMembershipId(checkout.organizerId, checkout.uid);
    const membership = current?.state === "authorized" ?
      await readMembership(db, tx, membershipId) : null;
    return {current, membership: membership ?
      {id: membershipId, status: membership.status} : null};
  });
  return responseFor(checkoutId, current ?? checkout, membership);
}

/** Starts or refreshes a member's membership purchase. */
export async function manageHostMembershipCheckoutHandler(
  request: CallableRequest<unknown>,
  deps: HostMembershipCallableDeps = defaultHostMembershipCallableDeps,
): Promise<Response> {
  const uid = requireAuth(request);
  const data = validateCallableWithAjv<Payload>(request,
    validateManageHostMembershipCheckoutCallablePayload);
  await deps.checkRateLimit(deps.db(), uid, "manageHostMembershipCheckout", {
    maxRequests: 20, windowMs: 60 * 1000});
  return data.action === "prepare" ? prepare(deps, uid, data) :
    refresh(deps, uid, data.checkoutId);
}

export const manageHostMembershipCheckout = callableWithLimits(
  {timeoutSeconds: 60,
    maxInstances: 20},
  {
    name: "manageHostMembershipCheckout",
    policy: signedInWithin("starting or following their own membership"),
    input: validateManageHostMembershipCheckoutCallablePayload,
    handler: (request) => manageHostMembershipCheckoutHandler(request),
  },
);
