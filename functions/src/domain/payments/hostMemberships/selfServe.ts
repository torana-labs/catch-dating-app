import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import type {ManageMyHostMembershipCallablePayload as Payload} from
  "../../../platform/generated/manageMyHostMembershipCallablePayload";
import type {ManageMyHostMembershipCallableResponse as Response} from
  "../../../platform/generated/manageMyHostMembershipCallableResponse";
import {validateManageMyHostMembershipCallablePayload} from
  "../../../platform/generated/validators/manageMyHostMembershipInput";
import {validateManageMyHostMembershipCallableResponse} from
  "../../../platform/generated/validators/manageMyHostMembershipOutput";
import {requireAuth} from "../../../platform/access/auth";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import {
  defaultHostMembershipCallableDeps,
  type HostMembershipCallableDeps,
} from "./callableDeps";
import type {
  HostMembershipDocument,
  HostMembershipProgramDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {
  applyPrepaidIntent,
  applySubscriptionSnapshot,
  readMembership,
  readProgram,
  subscriptionIdOf,
} from "./membershipStore";
import {bindingOf, membershipsUnavailable, providerFor} from "./runtime";
import {
  endedByOrganizer,
  prepaidStateOf,
  type MembershipIntent,
  type PrepaidMembershipIntent,
} from "./stateMachine";
import {recordOwner} from "../../../platform/callables/policies";
import {callableWithLimits} from "../../../platform/callables/callable";

const allowed: Record<Payload["action"], readonly string[]> = {
  pause: ["active"],
  resume: ["paused"],
  cancelAtPeriodEnd: ["active", "trialing", "past_due"],
};

/** Member self-serve pause, resume and cancel-at-period-end. */
export async function manageMyHostMembershipHandler(
  request: CallableRequest<unknown>,
  deps: HostMembershipCallableDeps = defaultHostMembershipCallableDeps,
): Promise<Response> {
  const uid = requireAuth(request);
  const data = validateCallableWithAjv<Payload>(request,
    validateManageMyHostMembershipCallablePayload);
  const db = deps.db();
  await deps.checkRateLimit(db, uid, "manageMyHostMembership", {
    maxRequests: 10, windowMs: 60 * 1000});
  const {membership, program} = await db.runTransaction(async (tx) => {
    const membership = await readMembership(db, tx, data.membershipId);
    const program = membership ?
      await readProgram(db, tx, membership.organizerId) : null;
    return {membership, program};
  });
  if (!membership || membership.uid !== uid) {
    throw new HttpsError("not-found",
      "We couldn't find that membership. It may have been removed.");
  }
  if (membership.billing === "prepaid") {
    return managePrepaidMembership(data, membership, program, deps);
  }
  if (!allowed[data.action].includes(membership.status)) {
    throw new HttpsError("failed-precondition",
      "This membership cannot be changed that way right now.");
  }
  if (data.action === "resume" && (membership.pause?.initiator !== "member" ||
      program?.billingPause.state !== "active")) {
    throw new HttpsError("failed-precondition",
      "Your organizer has paused billing. It resumes when they restart it.");
  }
  if (data.action === "cancelAtPeriodEnd" && membership.cancelAtPeriodEnd) {
    return respond(data.membershipId, membership);
  }
  if (!program) membershipsUnavailable();
  const binding = bindingOf(membership.payment ?? program.payment);
  const provider = await providerFor(deps, membership.organizerId, binding);
  const id = subscriptionIdOf(membership);
  const snapshot = data.action === "pause" ? await provider.pause(id) :
    data.action === "resume" ? await provider.resume(id) :
      await provider.cancelAtPeriodEnd(id);
  const intent: MembershipIntent = data.action === "pause" ? "memberPause" :
    data.action === "resume" ? "memberResume" : "memberCancel";
  const nowMillis = deps.nowMillis();
  const applied = await applySubscriptionSnapshot({db, snapshot,
    observedAtMillis: nowMillis, nowMillis, intent,
    catchProject: deps.catchProject(),
    expectedMembershipId: data.membershipId, deliveredBy: binding});
  if (!applied.membership) {
    throw new HttpsError("internal", "Membership could not be updated.");
  }
  return respond(data.membershipId, applied.membership);
}

const prepaidIntents: Record<Payload["action"], PrepaidMembershipIntent> = {
  pause: "memberPause",
  resume: "memberResume",
  cancelAtPeriodEnd: "memberCancel",
};

function unchangeable(): never {
  throw new HttpsError("failed-precondition",
    "This membership cannot be changed that way right now.");
}

/**
 * Prepaid billing: each period is a one-off payment, so a member action only
 * changes the membership record. Pause and cancel take effect at the period
 * end, resume undoes either before then, and nothing is refunded.
 */
async function managePrepaidMembership(data: Payload,
  membership: HostMembershipDocument,
  program: HostMembershipProgramDocument | null,
  deps: HostMembershipCallableDeps): Promise<Response> {
  const atPeriodEnd = prepaidStateOf(membership).atPeriodEnd;
  const status = membership.status;
  switch (data.action) {
  case "pause":
    if (status !== "active") unchangeable();
    if (atPeriodEnd === "pause") return respond(data.membershipId, membership);
    break;
  case "cancelAtPeriodEnd":
    if (!["active", "trialing", "past_due"].includes(status)) unchangeable();
    if (membership.cancelAtPeriodEnd) {
      return respond(data.membershipId, membership);
    }
    break;
  case "resume":
    if (status === "paused") {
      if (membership.pause?.initiator === "host" &&
          program?.billingPause.state !== "active") {
        throw new HttpsError("failed-precondition",
          "Your organizer has paused billing. It resumes when they " +
          "restart it.");
      }
      throw new HttpsError("failed-precondition",
        "Renew your membership to resume it.");
    }
    if (endedByOrganizer(membership) ||
        !membership.cancelAtPeriodEnd && atPeriodEnd !== "pause") {
      unchangeable();
    }
    break;
  }
  if (!program) membershipsUnavailable();
  const applied = await applyPrepaidIntent({db: deps.db(),
    membershipId: data.membershipId, intent: prepaidIntents[data.action],
    nowMillis: deps.nowMillis()});
  if (!applied.membership) {
    throw new HttpsError("internal", "Membership could not be updated.");
  }
  return respond(data.membershipId, applied.membership);
}

function respond(membershipId: string, membership: {
  status: Response["status"]; cancelAtPeriodEnd: boolean;
  currentPeriodEndMillis: number | null;
  billing?: HostMembershipDocument["billing"];
  prepaid?: HostMembershipDocument["prepaid"]}): Response {
  const response: Response = {membershipId, status: membership.status,
    cancelAtPeriodEnd: membership.cancelAtPeriodEnd,
    currentPeriodEndMillis: membership.currentPeriodEndMillis};
  if (membership.billing === "prepaid") {
    response.atPeriodEnd = (membership.prepaid ?? {atPeriodEnd: "remind"})
      .atPeriodEnd;
  }
  if (!validateManageMyHostMembershipCallableResponse(response)) {
    throw new HttpsError("internal", "Invalid membership.");
  }
  return response;
}

export const manageMyHostMembership = callableWithLimits(
  {timeoutSeconds: 60,
    maxInstances: 20},
  {
    name: "manageMyHostMembership",
    policy: recordOwner,
    input: validateManageMyHostMembershipCallablePayload,
    handler: (request) => manageMyHostMembershipHandler(request),
  },
);
