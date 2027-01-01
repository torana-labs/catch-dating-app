import type {HostMembershipDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import type {ProviderSubscriptionSnapshot} from "./billingProvider";
import {pastDueGraceMillis} from "./entitlement";

export type MembershipIntent =
  | "memberPause"
  | "memberResume"
  | "memberCancel"
  | "hostCancel"
  | "accountDeleted"
  | "hostPause"
  | "hostResume";

export interface MembershipSeed {
  organizerId: string;
  uid: string;
  planId: string;
  planName: string;
  interval: HostMembershipDocument["interval"];
  priceInPaise: number;
  /** ISO 4217 code the purchase bills in; priceInPaise is its minor units. */
  currency: string;
  checkoutId: string;
}

export interface MembershipTransition {
  next: HostMembershipDocument | null;
  changed: boolean;
  /** -1, 0 or 1 change to the plan/program non-expired member counts. */
  countDelta: number;
  outcome: "applied" | "stale" | "ignored";
}

/** Statuses that accrue tenure; a host pause keeps the member's standing. */
function accruesTenure(status: HostMembershipDocument["status"],
  pause: HostMembershipDocument["pause"]): boolean {
  if (status === "paused") return pause?.initiator === "host";
  return status !== "expired";
}

const trialSkewMillis = 60_000;

function mappedStatus(params: {
  current: HostMembershipDocument | null;
  snapshot: ProviderSubscriptionSnapshot;
  observedAtMillis: number;
  intent: MembershipIntent | null;
}): {status: HostMembershipDocument["status"];
  reason: HostMembershipDocument["statusReason"]} | null {
  const {current, snapshot, intent} = params;
  const cancelAtPeriodEnd = intent === "memberCancel" ||
    intent === "hostCancel" ||
    current?.cancelAtPeriodEnd === true && intent !== "memberResume";
  switch (snapshot.status) {
  case "created":
    return null;
  case "authenticated":
    // A trial starts when the mandate is authorized; an immediate start
    // grants nothing until the first charge activates the subscription.
    if (snapshot.startAtMillis !== null &&
        snapshot.startAtMillis > params.observedAtMillis + trialSkewMillis) {
      return {status: cancelAtPeriodEnd ? "canceling" : "trialing",
        reason: null};
    }
    return current ? {status: current.status, reason: current.statusReason} :
      null;
  case "active":
    return {status: cancelAtPeriodEnd ? "canceling" : "active", reason: null};
  case "pending":
    return {status: "past_due", reason: null};
  case "halted":
    return {status: "expired", reason: "paymentFailed"};
  case "paused": {
    const initiator = intent === "hostPause" ? "host" :
      intent === "memberPause" ? "member" :
        current?.pause?.initiator ?? "member";
    return {status: "paused",
      reason: initiator === "host" ? "hostPaused" : "memberPaused"};
  }
  case "cancelled":
    return {status: "expired", reason: current?.cancelAtPeriodEnd ?
      "memberCanceled" : "providerCanceled"};
  case "completed":
  case "expired":
    return {status: "expired", reason: "planCompleted"};
  }
}

/** Tenure accumulates across stretches and survives a rejoin. */
function nextTenure(previous: HostMembershipDocument | null,
  status: HostMembershipDocument["status"],
  pause: HostMembershipDocument["pause"], nowMillis: number):
  Pick<HostMembershipDocument, "tenure" | "memberSinceMillis"> {
  const priorTenure = previous?.tenure ??
    {accumulatedMillis: 0, stretchStartedAtMillis: null};
  const wasAccruing = previous !== null &&
    accruesTenure(previous.status, previous.pause) &&
    priorTenure.stretchStartedAtMillis !== null;
  const accrues = accruesTenure(status, pause);
  let tenure = priorTenure;
  if (accrues && !wasAccruing) {
    tenure = {accumulatedMillis: priorTenure.accumulatedMillis,
      stretchStartedAtMillis: nowMillis};
  } else if (!accrues && wasAccruing) {
    tenure = {accumulatedMillis: priorTenure.accumulatedMillis +
      Math.max(0, nowMillis - priorTenure.stretchStartedAtMillis!),
    stretchStartedAtMillis: null};
  }
  return {tenure, memberSinceMillis: previous?.memberSinceMillis ??
    (accrues ? nowMillis : null)};
}

function carriedSavings(previous: HostMembershipDocument | null):
  Pick<HostMembershipDocument, "savedInPaise" | "memberPricedBookings"> {
  return {
    ...(previous?.savedInPaise === undefined ? {} :
      {savedInPaise: previous.savedInPaise}),
    ...(previous?.memberPricedBookings === undefined ? {} :
      {memberPricedBookings: previous.memberPricedBookings}),
  };
}

function materialFields(doc: HostMembershipDocument): string {
  const {revision, updatedAtMillis, providerEventAtMillis, savedInPaise,
    memberPricedBookings, ...rest} = doc;
  void revision; void updatedAtMillis; void providerEventAtMillis;
  void savedInPaise; void memberPricedBookings;
  return JSON.stringify(rest);
}

/**
 * A member the host paused keeps their benefits, and may have paid days left
 * when the subscription is cancelled: Razorpay can only end a paused one at
 * once. What is left is a paid period that nothing renews, so the membership
 * becomes prepaid and the daily renewal job ends it on its last day. It does
 * not matter whether our own cancellation or its webhook arrives first. Only
 * a deleted account ends at once.
 */
function paidDaysAfterHostPause(current: HostMembershipDocument,
  observedAtMillis: number, nowMillis: number): HostMembershipDocument {
  return {...current, status: "canceling", statusReason: null,
    cancelAtPeriodEnd: true, pause: null, billing: "prepaid",
    providerSubscriptionId: null, providerPlanId: null,
    prepaid: {lastPaymentId: null, atPeriodEnd: "expire",
      remindedPeriodEndMillis: null},
    providerEventAtMillis: Math.max(current.providerEventAtMillis,
      observedAtMillis),
    revision: current.revision + 1, updatedAtMillis: nowMillis};
}

/**
 * Pure membership transition from one provider snapshot, optionally
 * annotated with the local intent that caused it. Out-of-order provider
 * evidence never overwrites newer state; a local intent always applies
 * because it carries the provider response it just received.
 */
export function nextMembershipState(params: {
  current: HostMembershipDocument | null;
  snapshot: ProviderSubscriptionSnapshot;
  observedAtMillis: number;
  nowMillis: number;
  intent?: MembershipIntent | null;
  seed: MembershipSeed | null;
}): MembershipTransition {
  const {current, snapshot, nowMillis} = params;
  const intent = params.intent ?? null;
  const unchanged = (outcome: MembershipTransition["outcome"]) =>
    ({next: current, changed: false, countDelta: 0, outcome});

  if (current && intent === null &&
      params.observedAtMillis < current.providerEventAtMillis) {
    return unchanged("stale");
  }
  const sameSubscription = current?.providerSubscriptionId === snapshot.id;
  // A rejoin replaces an expired membership; evidence about any other
  // subscription never touches a current one.
  const replacing = current !== null && !sameSubscription &&
    current.status === "expired";
  if (current && !sameSubscription && !replacing) return unchanged("ignored");
  const base = sameSubscription ? current : null;
  if (!base && !params.seed) return unchanged("ignored");
  if (base && snapshot.status === "cancelled" &&
      intent !== "accountDeleted" && base.status === "paused" &&
      base.pause?.initiator === "host" &&
      (base.currentPeriodEndMillis ?? 0) > nowMillis) {
    return {next: paidDaysAfterHostPause(base, params.observedAtMillis,
      nowMillis), changed: true, countDelta: 0, outcome: "applied"};
  }

  const mapped = mappedStatus({current: base, snapshot,
    observedAtMillis: params.observedAtMillis, intent});
  if (!mapped) return unchanged("ignored");

  const seed = params.seed;
  const previous = current;
  const fresh = base === null;
  const status = mapped.status;
  const cancelAtPeriodEnd = status === "canceling" ||
    (status === "trialing" || status === "past_due" || status === "paused") &&
      (intent === "memberCancel" || intent === "hostCancel" ||
        base?.cancelAtPeriodEnd === true && intent !== "memberResume");
  const pause = status === "paused" ? {
    initiator: mapped.reason === "hostPaused" ? "host" as const :
      "member" as const,
    pausedAtMillis: base?.pause?.pausedAtMillis ?? nowMillis,
  } : null;
  const trialEndsAtMillis = status === "trialing" ?
    snapshot.startAtMillis : fresh ? null : base!.trialEndsAtMillis;
  const currentPeriodEndMillis = snapshot.currentEndMillis ??
    (status === "trialing" ? snapshot.startAtMillis :
      fresh ? null : base!.currentPeriodEndMillis);
  const currentPeriodStartMillis = snapshot.currentStartMillis ??
    (fresh ? null : base!.currentPeriodStartMillis);

  const {tenure, memberSinceMillis} = nextTenure(previous, status, pause,
    nowMillis);

  const next: HostMembershipDocument = {
    schemaVersion: 1,
    organizerId: fresh ? seed!.organizerId : base!.organizerId,
    uid: fresh ? seed!.uid : base!.uid,
    planId: fresh ? seed!.planId : base!.planId,
    planName: fresh ? seed!.planName : base!.planName,
    interval: fresh ? seed!.interval : base!.interval,
    status,
    statusReason: mapped.reason,
    priceInPaise: fresh ? seed!.priceInPaise : base!.priceInPaise,
    // A membership keeps the currency it was bought in.
    currency: fresh ? seed!.currency : base!.currency,
    currentPeriodStartMillis,
    currentPeriodEndMillis,
    trialEndsAtMillis,
    cancelAtPeriodEnd,
    pause,
    pastDueSinceMillis: status === "past_due" ?
      base?.pastDueSinceMillis ?? nowMillis : null,
    memberSinceMillis,
    tenure,
    provider: "razorpay",
    // Provider subscription snapshots only exist for providers whose
    // payments catalog recurring ability is native.
    billing: "subscription",
    providerSubscriptionId: snapshot.id,
    providerPlanId: snapshot.planId,
    providerEventAtMillis: Math.max(previous?.providerEventAtMillis ?? 0,
      params.observedAtMillis),
    lastCheckoutId: fresh ? seed!.checkoutId : base!.lastCheckoutId,
    revision: (previous?.revision ?? 0) + 1,
    createdAtMillis: previous?.createdAtMillis ?? nowMillis,
    updatedAtMillis: nowMillis,
    // The benefit-use trigger owns the savings totals; a transition (a
    // rejoin included, which keeps the same id) carries them unchanged.
    ...carriedSavings(previous),
  };
  if (previous && materialFields(previous) === materialFields(next)) {
    return {next: {...previous,
      providerEventAtMillis: next.providerEventAtMillis},
    changed: false, countDelta: 0, outcome: "applied"};
  }
  const counted = (doc: HostMembershipDocument | null) =>
    doc !== null && doc.status !== "expired" ? 1 : 0;
  return {next, changed: true, countDelta: counted(next) - counted(previous),
    outcome: "applied"};
}

/**
 * A local change to a prepaid membership; none reaches a provider.
 * periodEnded and renewalLapsed come from the daily renewal job.
 */
export type PrepaidMembershipIntent =
  Exclude<MembershipIntent, "hostCancel"> | "periodEnded" |
  "renewalLapsed";

export type PrepaidState = NonNullable<HostMembershipDocument["prepaid"]>;
export type PrepaidAtPeriodEnd = PrepaidState["atPeriodEnd"];

/** A prepaid membership before its first ledger write carries no block. */
export function prepaidStateOf(membership: HostMembershipDocument):
  PrepaidState {
  return membership.prepaid ?? {lastPaymentId: null, atPeriodEnd: "remind",
    remindedPeriodEndMillis: null};
}

/**
 * Whether only the days already paid for are left of a subscription the
 * organizer ended: no prepaid payment was ever made, so nothing can renew it
 * and the member cannot undo it.
 */
export function endedByOrganizer(membership: HostMembershipDocument):
  boolean {
  const {lastPaymentId, atPeriodEnd} = prepaidStateOf(membership);
  return membership.cancelAtPeriodEnd && lastPaymentId === null &&
    atPeriodEnd === "expire";
}

/**
 * Whether the paid period is over. The daily renewal job applies
 * prepaid.atPeriodEnd once it is; an intent that arrives after the end but
 * before that job applies it at once.
 */
export function prepaidPeriodEnded(membership: Pick<HostMembershipDocument,
  "currentPeriodEndMillis">, nowMillis: number): boolean {
  return membership.currentPeriodEndMillis === null ||
    membership.currentPeriodEndMillis <= nowMillis;
}

/**
 * Whether the grace period after the paid period is over too: a member who
 * has not renewed by then has lapsed.
 */
export function prepaidGraceEnded(membership: Pick<HostMembershipDocument,
  "currentPeriodEndMillis">, nowMillis: number): boolean {
  return membership.currentPeriodEndMillis === null ||
    membership.currentPeriodEndMillis + pastDueGraceMillis <= nowMillis;
}

/**
 * Pure transition of a prepaid membership from a member, host or account
 * intent. Each period is a one-off payment, so nothing is asked of the
 * provider and nothing is refunded: a pause or cancel takes effect when the
 * paid period ends, recorded in prepaid.atPeriodEnd for the daily renewal
 * job. Intents that do not apply to the current state are ignored.
 *
 * - memberCancel: canceling with cancelAtPeriodEnd; expires at the end.
 * - memberPause: benefits run to the end, then paused (memberPaused).
 * - memberResume: undoes a pending cancel or pause. A paused member resumes
 *   by paying a renewal, which the period ledger applies.
 * - hostPause: no reminder while the host is paused; at the end, paused
 *   (hostPaused) and still entitled. Past-due members pause at once. A
 *   pending member pause or cancel is the member's own and is kept.
 * - hostResume: host-paused members fall due now, with a fresh reminder; the
 *   paused stretch is not billed, so the due period ends at the resume.
 * - accountDeleted: expires at once.
 * - periodEnded (the daily renewal job, once the paid period is over):
 *   applies prepaid.atPeriodEnd. expire: expired (memberCanceled), with no
 *   grace. pause: paused (memberPaused). hostPause, or remind while the
 *   host's billing pause is pausing or paused: paused (hostPaused), still
 *   entitled. remind: past_due, the renewal due; benefits run through the
 *   grace period.
 * - renewalLapsed (the daily renewal job, behind its own switch): a member
 *   still due once the grace period after the period end is over expires
 *   (notRenewed). Never while the host's billing pause is on.
 *
 * `hostPaused` says whether the organizer's billing pause is pausing or
 * paused, so undoing a member intent restores the host's suppression.
 */
export function nextPrepaidState(params: {
  current: HostMembershipDocument;
  intent: PrepaidMembershipIntent;
  nowMillis: number;
  hostPaused: boolean;
}): MembershipTransition {
  const {current, intent, nowMillis} = params;
  const ignored: MembershipTransition = {next: current, changed: false,
    countDelta: 0, outcome: "ignored"};
  if (current.billing !== "prepaid" || current.status === "expired") {
    return ignored;
  }
  const prepaid = prepaidStateOf(current);
  const ended = prepaidPeriodEnded(current, nowMillis);
  const restored: PrepaidAtPeriodEnd = params.hostPaused ? "hostPause" :
    "remind";
  const reachable = ["active", "trialing", "past_due"]
    .includes(current.status);
  type Change = Partial<Pick<HostMembershipDocument, "status" |
    "statusReason" | "cancelAtPeriodEnd" | "pause" | "pastDueSinceMillis" |
    "currentPeriodEndMillis">> & {atPeriodEnd?: PrepaidAtPeriodEnd};
  const pausedNow = (initiator: "member" | "host"): Change => ({
    status: "paused",
    statusReason: initiator === "host" ? "hostPaused" : "memberPaused",
    pause: {initiator, pausedAtMillis: nowMillis}, pastDueSinceMillis: null,
    cancelAtPeriodEnd: false, atPeriodEnd: "remind"});
  const dueNow: Change = {status: "past_due", statusReason: null,
    pause: null, cancelAtPeriodEnd: false, pastDueSinceMillis: nowMillis,
    currentPeriodEndMillis: nowMillis, atPeriodEnd: "remind"};
  let change: Change | null = null;
  switch (intent) {
  case "memberCancel":
    if (!reachable || current.cancelAtPeriodEnd) break;
    change = {cancelAtPeriodEnd: true, atPeriodEnd: "expire",
      status: current.status === "past_due" ? "past_due" : "canceling"};
    break;
  case "memberPause":
    if (current.status !== "active") break;
    change = ended ? pausedNow("member") : {atPeriodEnd: "pause"};
    break;
  case "memberResume":
    if (endedByOrganizer(current)) break;
    if (current.cancelAtPeriodEnd) {
      const trialing = current.trialEndsAtMillis !== null &&
        current.trialEndsAtMillis > nowMillis;
      change = {cancelAtPeriodEnd: false, atPeriodEnd: restored,
        status: current.status !== "canceling" ? current.status :
          trialing ? "trialing" : "active"};
    } else if (prepaid.atPeriodEnd === "pause" && reachable) {
      change = {atPeriodEnd: restored};
    }
    break;
  case "hostPause":
    if (!reachable || prepaid.atPeriodEnd !== "remind" &&
        prepaid.atPeriodEnd !== "hostPause") break;
    change = current.status === "past_due" || ended ? pausedNow("host") :
      {atPeriodEnd: "hostPause"};
    break;
  case "hostResume":
    if (current.status === "paused") {
      if (current.pause?.initiator === "host") change = dueNow;
    } else if (reachable && prepaid.atPeriodEnd === "hostPause") {
      change = ended ? dueNow : {atPeriodEnd: "remind"};
    }
    break;
  case "accountDeleted":
    change = {status: "expired", statusReason: "memberCanceled",
      cancelAtPeriodEnd: false, pause: null, pastDueSinceMillis: null};
    break;
  case "periodEnded":
    if (!ended || !reachable && current.status !== "canceling") break;
    if (prepaid.atPeriodEnd === "expire" || current.cancelAtPeriodEnd) {
      change = {status: "expired", statusReason: "memberCanceled",
        cancelAtPeriodEnd: false, pause: null, pastDueSinceMillis: null};
    } else if (prepaid.atPeriodEnd === "pause") {
      change = pausedNow("member");
    } else if (prepaid.atPeriodEnd === "hostPause" || params.hostPaused) {
      change = pausedNow("host");
    } else if (current.status !== "past_due") {
      change = {status: "past_due", statusReason: null,
        pastDueSinceMillis: current.currentPeriodEndMillis ?? nowMillis};
    }
    break;
  case "renewalLapsed":
    if (current.status !== "past_due" || current.cancelAtPeriodEnd ||
        prepaid.atPeriodEnd !== "remind" || params.hostPaused ||
        !prepaidGraceEnded(current, nowMillis)) break;
    change = {status: "expired", statusReason: "notRenewed",
      cancelAtPeriodEnd: false, pause: null, pastDueSinceMillis: null};
    break;
  }
  if (!change) return ignored;
  const {atPeriodEnd, ...fields} = change;
  const status = fields.status ?? current.status;
  const pause = fields.pause === undefined ? current.pause : fields.pause;
  const next: HostMembershipDocument = {
    ...current,
    ...fields,
    ...nextTenure(current, status, pause, nowMillis),
    prepaid: {...prepaid, atPeriodEnd: atPeriodEnd ?? prepaid.atPeriodEnd},
    revision: current.revision + 1,
    updatedAtMillis: nowMillis,
  };
  if (materialFields(current) === materialFields(next)) {
    return {...ignored, outcome: "applied"};
  }
  const counted = (doc: HostMembershipDocument) =>
    doc.status !== "expired" ? 1 : 0;
  return {next, changed: true, countDelta: counted(next) - counted(current),
    outcome: "applied"};
}

const dayMillis = 24 * 60 * 60 * 1000;

/**
 * How long before a prepaid period ends its renewal can be paid: the
 * reminder lead. Paying early extends from the old end, so the window is
 * also the most a member can pay ahead: one period.
 */
export const prepaidRenewalLeadMillis: Readonly<Record<
  HostMembershipDocument["interval"], number>> = {
    monthly: 3 * dayMillis,
    annual: 7 * dayMillis,
  };

/**
 * A moment some UTC calendar months later, on the same day of the month or
 * the month's last day when it is shorter.
 * @param {number} millis The start.
 * @param {number} months Months to add.
 * @return {number} The moment, in epoch milliseconds.
 */
export function addUtcCalendarMonths(millis: number, months: number): number {
  const at = new Date(millis);
  const year = at.getUTCFullYear();
  const month = at.getUTCMonth() + months;
  const lastDay = new Date(Date.UTC(year, month + 1, 0)).getUTCDate();
  return Date.UTC(year, month, Math.min(at.getUTCDate(), lastDay),
    at.getUTCHours(), at.getUTCMinutes(), at.getUTCSeconds(),
    at.getUTCMilliseconds());
}

/** When a prepaid membership's renewal can first be paid; null when its
 * period has no end, so it can be paid now. */
export function prepaidRenewalOpensAtMillis(membership: Pick<
  HostMembershipDocument, "currentPeriodEndMillis" | "interval">):
  number | null {
  return membership.currentPeriodEndMillis === null ? null :
    membership.currentPeriodEndMillis -
      prepaidRenewalLeadMillis[membership.interval];
}

/**
 * The period one prepaid payment buys. Paid before the old period end plus
 * the grace period, it extends from the old end; otherwise, or with no
 * current period, it starts at capture. It lasts one UTC calendar month or
 * twelve.
 * @param {object} params The period being renewed, if any, the interval and
 *   when the payment was captured.
 * @return {object} The period's start and end.
 */
export function prepaidPeriodFor(params: {
  renewsPeriodEndMillis: number | null;
  interval: HostMembershipDocument["interval"];
  capturedAtMillis: number;
}): {startMillis: number; endMillis: number} {
  const {renewsPeriodEndMillis: oldEnd, capturedAtMillis} = params;
  const startMillis = oldEnd !== null &&
    capturedAtMillis < oldEnd + pastDueGraceMillis ? oldEnd :
    capturedAtMillis;
  return {startMillis, endMillis: addUtcCalendarMonths(startMillis,
    params.interval === "annual" ? 12 : 1)};
}

/** What a captured prepaid payment applies, frozen on the payment. */
export interface PrepaidPaymentSeed {
  organizerId: string;
  uid: string;
  planId: string;
  planName: string;
  interval: HostMembershipDocument["interval"];
  priceInPaise: number;
  currency: string;
  checkoutId: string;
  paymentId: string;
  payment: NonNullable<HostMembershipDocument["payment"]>;
}

/**
 * Pure transition of a membership from one captured prepaid payment. A
 * current prepaid membership renews: the paid period follows prepaidPeriodFor
 * and the member is active again (a pending cancel is kept, so the member
 * still leaves at the new end). Anything else (no membership, or an expired
 * one, which keeps its tenure and savings) joins anew. The caller has
 * already proved the payment may apply.
 */
export function nextPrepaidPaymentState(params: {
  current: HostMembershipDocument | null;
  seed: PrepaidPaymentSeed;
  capturedAtMillis: number;
  nowMillis: number;
  hostPaused: boolean;
}): MembershipTransition & {period: {startMillis: number;
  endMillis: number}} {
  const {current, seed, capturedAtMillis, nowMillis} = params;
  const renewing = current !== null && current.status !== "expired" &&
    current.billing === "prepaid" ? current : null;
  const period = prepaidPeriodFor({renewsPeriodEndMillis:
    renewing?.currentPeriodEndMillis ?? null, interval: seed.interval,
  capturedAtMillis});
  const restored: PrepaidAtPeriodEnd = params.hostPaused ? "hostPause" :
    "remind";
  let next: HostMembershipDocument;
  if (renewing) {
    const prepaid = prepaidStateOf(renewing);
    const status = renewing.cancelAtPeriodEnd ? "canceling" : "active";
    next = {
      ...renewing,
      status,
      statusReason: null,
      pause: null,
      pastDueSinceMillis: null,
      currentPeriodStartMillis: period.startMillis,
      currentPeriodEndMillis: period.endMillis,
      ...nextTenure(renewing, status, null, nowMillis),
      prepaid: {...prepaid, lastPaymentId: seed.paymentId,
        // A paused member resumes by paying; any other pending change
        // stays for the new period end.
        atPeriodEnd: renewing.status === "paused" ? restored :
          prepaid.atPeriodEnd},
      providerEventAtMillis: Math.max(renewing.providerEventAtMillis,
        capturedAtMillis),
      lastCheckoutId: seed.checkoutId,
      revision: renewing.revision + 1,
      updatedAtMillis: nowMillis,
    };
  } else {
    next = {
      schemaVersion: 1,
      organizerId: seed.organizerId,
      uid: seed.uid,
      planId: seed.planId,
      planName: seed.planName,
      interval: seed.interval,
      status: "active",
      statusReason: null,
      priceInPaise: seed.priceInPaise,
      currency: seed.currency,
      currentPeriodStartMillis: period.startMillis,
      currentPeriodEndMillis: period.endMillis,
      trialEndsAtMillis: null,
      cancelAtPeriodEnd: false,
      pause: null,
      pastDueSinceMillis: null,
      ...nextTenure(current, "active", null, nowMillis),
      provider: seed.payment.provider,
      billing: "prepaid",
      providerSubscriptionId: null,
      providerPlanId: null,
      prepaid: {lastPaymentId: seed.paymentId, atPeriodEnd: restored,
        remindedPeriodEndMillis: null},
      payment: {...seed.payment},
      providerEventAtMillis: Math.max(current?.providerEventAtMillis ?? 0,
        capturedAtMillis),
      lastCheckoutId: seed.checkoutId,
      revision: (current?.revision ?? 0) + 1,
      createdAtMillis: current?.createdAtMillis ?? nowMillis,
      updatedAtMillis: nowMillis,
      ...carriedSavings(current),
    };
  }
  const counted = (doc: HostMembershipDocument | null) =>
    doc !== null && doc.status !== "expired" ? 1 : 0;
  return {next, changed: true, countDelta: counted(next) - counted(current),
    outcome: "applied", period};
}
