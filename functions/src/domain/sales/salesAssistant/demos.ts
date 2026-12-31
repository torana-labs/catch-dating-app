import {adminGetBlueprint, adminGetCapability, saveBlueprint,
  type DemoActor, type DemoDeps} from "../salesDemo/service";
import type {CurrentUser} from "../salesDemo/model";
import {scopedRequestId} from "./drafting";
import {coversOrganizer, GatewayError, outsideHosts,
  type AssistantAuthorization,
  type AssistantPrincipal} from "./gateway";

export {DEMO_ACTIONS} from "./actions";

/*
 * Sales demo blueprints through the assistant door. An agent fills a
 * blueprint for one organizer its delegation names: the preview copy, the
 * form review and field mappings, and the setup plan, including the
 * organizer's own form as it read it (domain/sales/salesDemo/setupPlan.ts). These are
 * the Admin's own salesDemo services, so every rule the Owner's save
 * follows applies unchanged: the capability and evidence gates, the Sales
 * account and privacy checks, revisions, receipts and the audit log.
 *
 * The agent only drafts. It can't change a reviewed or withdrawn
 * blueprint, review one, or issue an invitation: the Admin Owner reviews
 * the draft in Admin, and only a reviewed blueprint can be sent.
 */

/** Runs one demo action for a delegated client. */
export async function executeDemos(db: FirebaseFirestore.Firestore,
  principal: AssistantPrincipal, action: string,
  payload: Record<string, unknown>, now: () => Date,
  authorization: AssistantAuthorization,
  getUser: (uid: string) => Promise<CurrentUser>): Promise<unknown> {
  const organizerId = payload.organizerId;
  if (typeof organizerId !== "string" || principal.queueWide ||
      !coversOrganizer(principal, organizerId)) {
    throw outsideHosts();
  }
  const actor: DemoActor = {organizerId,
    roles: principal.roles.filter((role) => role !== "adminOwner"),
    authorize: (tx) => tx ?
      authorization.authorizeInTransaction(tx, db, principal, action,
        organizerId) :
      authorization.authorizeRead(db, principal, action, organizerId)};
  // No grant key: anything that would sign an invitation fails closed.
  const deps: DemoDeps = {db, now, getUser, tokenKey: () => new Uint8Array()};
  const identity = {uid: principal.uid, token: {}};
  switch (action) {
  case "demos.capability":
    return adminGetCapability(deps, identity, {}, actor);
  case "demos.blueprint":
    return adminGetBlueprint(deps, identity,
      {blueprintId: payload.blueprintId}, actor);
  case "demos.saveBlueprint":
    return saveBlueprint(deps, identity, {...payload, candidateId: null,
      opportunityId: payload.opportunityId ?? null,
      requestId: scopedRequestId(principal, payload.requestId)}, actor);
  default:
    throw new GatewayError(404, "Unknown action.");
  }
}
