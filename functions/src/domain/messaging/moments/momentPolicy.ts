/**
 * Per-recipient delivery policy for moments. This is the single place that
 * decides send vs defer vs suppress for a resolved recipient, shared across
 * initiation kinds and channels. It is pure: the runner injects facts it
 * fetched (consent state, preference flag, cap counters, local time), so the
 * same rules cover phone-record guests and signed-in app users.
 */

import {inQuietHours, reachedDailyLimit, type QuietHours} from
  "../../../platform/messaging/quietHours";
import {channelRefusal, permissionFrom} from
  "../../../platform/messaging/channelRefusal";
import type {MomentDefinition} from "./momentModel";

/** The longest before a function that a cars message still counts as now. */
const CARS_LEAVING_WINDOW_MINUTES = 180;

/**
 * A time-critical moment is worthless once late, so it skips quiet hours and
 * the daily cap (consent and preference opt-outs still apply). There are
 * three: the system start reminder, a program's "your car is ready" shortly
 * before its function, and a late arrival alert to the staff on duty.
 *
 * The class is derived from the moment's shape, not stored, so moments saved
 * before a rule existed get it too, and no other organizer-authored message
 * can opt itself out of quiet hours.
 */
export function isTimeCriticalMoment(moment: MomentDefinition): boolean {
  return isStartReminder(moment) || isCarsLeaving(moment) ||
    isLateArrivalAlert(moment);
}

function isStartReminder({initiation, action, origin}: MomentDefinition) {
  return origin === "systemDefault" &&
    action.kind === "push" &&
    action.notificationType === "eventReminder" &&
    initiation.kind === "anchored" &&
    initiation.anchorKind === "scopeStart" &&
    initiation.offsetMinutes <= 0 &&
    (initiation.offsetDays ?? 0) === 0 &&
    (initiation.offsetMonths ?? 0) === 0;
}

function isCarsLeaving({initiation, action, audience}: MomentDefinition) {
  return action.kind === "sendTemplate" &&
    action.templateId === "program_transport_ready" &&
    audience.kind === "functionGuests" &&
    initiation.kind === "anchored" &&
    initiation.anchorKind === "functionStart" &&
    initiation.anchorId === audience.functionId &&
    initiation.offsetMinutes <= 0 &&
    initiation.offsetMinutes >= -CARS_LEAVING_WINDOW_MINUTES &&
    (initiation.offsetDays ?? 0) === 0 &&
    (initiation.offsetMonths ?? 0) === 0;
}

function isLateArrivalAlert({initiation, action, audience}: MomentDefinition) {
  return action.kind === "staffAttention" &&
    audience.kind === "staffDuty" &&
    initiation.kind === "triggered" &&
    initiation.triggerKind === "lateArrivalAtHotel";
}

export type RecipientEndpoint = {
  kind: "phone";
  e164: string;
} | {
  kind: "uid";
  uid: string;
};

/**
 * Consent facts for a phone recipient. Exactly one source applies per
 * recipient: a program household's explicit tick, or a CRM contact's
 * channel state + organizer communication preference.
 */
export interface ConsentFacts {
  /** Program household consent. `undefined` = no record (absent ≠ decline). */
  householdConsentGranted?: boolean | null;
  /** They haven't answered, and their program's host hasn't confirmed that
   *  they agreed (programWhatsappPermission). */
  awaitsHostConfirmation?: boolean;
  /** CRM path: resolved whatsapp permission state. */
  communicationPermission?: "optedIn" | "optedOut" | "unknown";
  /** CRM path: provider/admin suppression on the endpoint. */
  endpointSuppressed?: boolean;
}

export interface PolicyInput {
  endpoint: RecipientEndpoint;
  consent: ConsentFacts;
  /** Whether this send requires explicit consent (WhatsApp templates do;
   *  push honors the user's preference instead). */
  explicitConsentRequired: boolean;
  quietHours: QuietHours | null;
  localMinuteOfDay: number;
  sentTodayForEndpoint: number;
  dailyCap: number;
  /** The run can't be tried again: what still waits for the host is off. */
  lastTry: boolean;
  /** Time-critical sends skip the daily cap and quiet hours
   *  (`isTimeCriticalMoment`). */
  timeCritical: boolean;
}

export type SuppressionReason =
  "noEndpoint" | "preferenceOff" | "noConsent" | "optedOut" |
    "endpointSuppressed" | "dailyCap" |
    // Shared delivery core outcomes for durable-intent sends.
    "deliveryConflict" | "superseded" | "expired" | "programEnded" |
    "recipientWithdrawn" | "permissionRevoked" | "hostReview" |
    // The host never confirmed that the household agreed, and it was too late.
    "hostConfirmation" |
    // CRM frequency ledger cap (distinct from the per-day send cap).
    "frequencyCapped";

export type PolicyDecision = {
  kind: "send";
} | {
  kind: "defer";
  reason: "quietHours" | "travelLead" | "delivery" | "hostConfirmation";
} | {
  kind: "suppress";
  reason: SuppressionReason;
};

/**
 * What the message module says about this phone: a contact needs a yes to the
 * organizer's messages; a program's guest only has to not have said no.
 */
function phoneRefusal(e164: string, consent: ConsentFacts):
  "optedOut" | "noConsent" | null {
  const contact = consent.communicationPermission;
  const household = consent.householdConsentGranted;
  const refusal = channelRefusal(
    contact ? "organizerAutomation" : "programReminder", "whatsapp", {
      phoneE164: e164, reachable: true,
      permission: contact ? permissionFrom(contact) :
        household === false ? "stopped" : household ? "granted" : "unknown"});
  return refusal && (refusal === "stopped" && contact ? "optedOut" :
    "noConsent");
}

export function evaluateRecipientPolicy(input: PolicyInput): PolicyDecision {
  const {endpoint, consent} = input;
  if (endpoint.kind === "uid") {
    // A uid endpoint is always deliverable: the send lands as an in-app
    // activity item, and the FCM leg is gated separately at delivery by
    // the user's own notification preference and token.
    if (consent.communicationPermission === "optedOut") {
      return {kind: "suppress", reason: "preferenceOff"};
    }
  } else {
    if (endpoint.e164.trim().length === 0) {
      return {kind: "suppress", reason: "noEndpoint"};
    }
    if (consent.endpointSuppressed === true) {
      return {kind: "suppress", reason: "endpointSuppressed"};
    }
    const reason = phoneRefusal(endpoint.e164, consent);
    if (reason && (input.explicitConsentRequired || reason !== "noConsent")) {
      return {kind: "suppress", reason};
    }
    if (consent.awaitsHostConfirmation) {
      return {kind: input.lastTry ? "suppress" : "defer",
        reason: "hostConfirmation"};
    }
  }
  if (input.timeCritical) return {kind: "send"};
  if (reachedDailyLimit(input.dailyCap, input.sentTodayForEndpoint)) {
    return {kind: "suppress", reason: "dailyCap"};
  }
  if (input.quietHours !== null &&
      inQuietHours(input.quietHours, input.localMinuteOfDay)) {
    return {kind: "defer", reason: "quietHours"};
  }
  return {kind: "send"};
}

/** Rollup of a policy evaluation over a resolved recipient set. */
export interface PolicyRollup {
  send: number;
  deferred: number;
  suppressed: Partial<Record<SuppressionReason, number>>;
}

export function rollupPolicy(
  decisions: ReadonlyArray<PolicyDecision>,
): PolicyRollup {
  const rollup: PolicyRollup = {send: 0, deferred: 0, suppressed: {}};
  for (const decision of decisions) {
    if (decision.kind === "send") rollup.send += 1;
    else if (decision.kind === "defer") rollup.deferred += 1;
    else {
      rollup.suppressed[decision.reason] =
        (rollup.suppressed[decision.reason] ?? 0) + 1;
    }
  }
  return rollup;
}
