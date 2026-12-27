import {CallableRequest} from "firebase-functions/v2/https";
import {listingSuppressionHmacKey} from "../../platform/listingSuppressions/registry";
import {adminUpdateOrganizerDetailsHandler} from "./organizerDetails";
import {checkOrganizerSuppression} from "../../domain/sales/outreach";
import {executeSalesAction} from "../../domain/sales/service";
import type {SalesPrincipal} from "../../domain/sales/types";
import {intelligenceContext} from "../../domain/sales/salesIntelligence/callables";
import {listOutreachProposals, reviewOutreachProposal,
  type ProposalReviewDeps} from "../../domain/sales/salesIntelligence/outreachProposals";
import {adminOwner, salesTeam} from "../../platform/callables/policies";
import {callableWithSecrets, checkedByHandler} from
  "../../platform/callables/callable";

// The two Admin calls for new hosts' first messages. They live here, not with
// the Sales calls, because approving also saves the handle through Admin's
// organizer editor. Both check the do-not-contact list, so both bind its key.
const limits = {concurrency: 10, maxInstances: 5, timeoutSeconds: 60};

async function proposalContext(request: CallableRequest<unknown>,
  action: string, mutation: boolean):
  Promise<{principal: SalesPrincipal; deps: ProposalReviewDeps}> {
  const {principal, deps} =
    await intelligenceContext(request, action, mutation);
  return {principal, deps: {...deps, suppression: checkOrganizerSuppression,
    act: (salesAction, payload) =>
      executeSalesAction(principal, salesAction, payload, {
        firestore: () => deps.db, now: deps.now,
        authorizeInTransaction: () => deps.authorize(principal, true)}),
    saveHandle: async (organizerId, instagramHandle, reviewNote) => {
      await adminUpdateOrganizerDetailsHandler({...request,
        data: {organizerId, fields: {instagramHandle}, reviewNote}});
    }}};
}

export const adminListSalesOutreachProposals = callableWithSecrets(
  [listingSuppressionHmacKey],
  limits,
  {
    name: "adminListSalesOutreachProposals",
    policy: salesTeam,
    input: checkedByHandler,
    handler: async (request) => {
      const {principal, deps} =
        await proposalContext(request, "proposal.list", false);
      return listOutreachProposals(deps, principal, request.data);
    },
  },
);

export const adminReviewSalesOutreachProposal = callableWithSecrets(
  [listingSuppressionHmacKey],
  limits,
  {
    name: "adminReviewSalesOutreachProposal",
    policy: adminOwner,
    input: checkedByHandler,
    handler: async (request) => {
      const {principal, deps} =
        await proposalContext(request, "proposal.review", true);
      return reviewOutreachProposal(deps, principal, request.data);
    },
  },
);
