import {createHash} from "node:crypto";
import {getDraftJob, jobIdFor} from "../admin/salesIntelligence/job";
import {generateSalesOutreachDraft} from "../admin/salesIntelligence/runtime";
import {
  getIntelligenceCatalog,
  saveIntelligenceClause,
  type IntelligenceDeps,
} from "../admin/salesIntelligence/service";
import type {SalesPrincipal} from "../admin/sales/types";
import {GatewayError, type AssistantAuthorization,
  type AssistantPrincipal} from "./gateway";

export {DRAFTING_ACTIONS} from "./actions";

/*
 * Drafting through the assistant door. An agent reads an organizer's clauses
 * and evidence, saves clauses, and asks for a draft from approved clauses.
 * It never approves, copies or sends a draft: the employee reviews the exact
 * text in Admin, and only then does it enter the outreach queue.
 *
 * A clause the agent writes is saved unapproved. One that repeats an Owner
 * template word for word is approved by the template (see
 * admin/salesIntelligence saveIntelligenceClause).
 *
 * The Sales intelligence services take employee principals only. Here they
 * run as the employee the delegation acts for, with the Owner role removed,
 * and their authorize hook re-runs the delegation check for the one
 * organizer the request names: current client and employee users, the live
 * delegation, its actions and its organizers. Request IDs are namespaced by
 * client, so an agent's receipts and jobs never meet the employee's own.
 */
/** The organizer a drafting request is about, which scopes every check. */
function draftingOrganizer(payload: Record<string, unknown>): unknown {
  const source = payload.sourceRequest;
  return source && typeof source === "object" && !Array.isArray(source) ?
    (source as Record<string, unknown>).organizerId : payload.organizerId;
}

/** Namespaces an agent's request ID (at most 80 characters) by client. */
export function scopedRequestId(principal: AssistantPrincipal,
  value: unknown): string {
  if (typeof value !== "string" || value.length > 80) {
    throw new GatewayError(400,
      "A requestId of at most 80 characters is required.");
  }
  const client = createHash("sha256").update(principal.clientId).digest("hex")
    .slice(0, 8);
  return `asst-${client}:${value}`;
}

/** Runs one drafting action for a delegated client. */
export async function executeDrafting(db: FirebaseFirestore.Firestore,
  principal: AssistantPrincipal, action: string,
  payload: Record<string, unknown>, now: () => Date,
  authorization: AssistantAuthorization): Promise<unknown> {
  const organizerId = draftingOrganizer(payload);
  if (typeof organizerId !== "string" || principal.queueWide ||
      !principal.organizerIds.includes(organizerId)) {
    throw new GatewayError(403, "Host is outside delegation.");
  }
  const employee: SalesPrincipal = {uid: principal.uid,
    roles: principal.roles.filter((role) => role !== "adminOwner")};
  const deps: IntelligenceDeps = {db, now, authorize: async (_actor, owner) => {
    if (owner) {
      throw new GatewayError(403, "Owner review stays in Admin.");
    }
    await authorization.authorizeRead(db, principal, action, organizerId);
  }};
  switch (action) {
  case "drafting.catalog":
    return getIntelligenceCatalog(deps, employee, {organizerId});
  case "drafting.saveClause":
    return saveIntelligenceClause(deps, employee,
      {...payload, requestId: scopedRequestId(principal, payload.requestId)});
  case "drafting.generate":
    return generateSalesOutreachDraft(deps, employee,
      {...payload, requestId: scopedRequestId(principal, payload.requestId)});
  case "drafting.job": {
    const request = scopedRequestId(principal, payload.requestId);
    // The job must be about the organizer the request names, which is the
    // one the checks above are scoped to.
    const job = (await db.collection("salesOutreachJobs")
      .doc(jobIdFor(employee.uid, request)).get()).data();
    if (!job || job.sourceRequest?.organizerId !== organizerId) {
      throw new GatewayError(404, "Draft request not found.");
    }
    return getDraftJob(deps, employee, {requestId: request});
  }
  default:
    throw new GatewayError(404, "Unknown action.");
  }
}
