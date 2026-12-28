import {httpsCallable} from "../../../shared/api/httpsCallable";
import {functions} from "../../../shared/api/firebaseFunctions";
import {dataMode} from "../../../shared/api/dataMode";
import {loadAdminCallableValidators} from
  "../../../generated/validators/adminCallableValidators";
import type {PartnerWordingChannel} from "../../../shared/domain/partnerWording";
import type {ApprovedClause} from "../model/salesIntelligenceTypes";
import {salesIntelligenceApi} from "./salesIntelligenceRepository";

export interface WordingScope {
  partnerUid: string; organizerId: string; campaignId: string;
  channel: PartnerWordingChannel; assetIds: string[];
}
export interface WordingPreview extends WordingScope {
  grantId: string; expectedMembershipRevision: number; expectedGrantRevision: number;
  sourceHash: string; expiresBefore: string;
  assets: Array<{assetId: string; kind: string; text: string; validUntil: string}>;
}
export interface WordingApproval extends WordingScope {
  requestId: string; expectedMembershipRevision: number; expectedGrantRevision: number;
  sourceHash: string; expiresAt: string; reason: string;
}
export interface WordingEnd {
  requestId: string; partnerUid: string; grantId: string;
  expectedMembershipRevision: number; expectedGrantRevision: number; reason: string;
}
interface WordingResult {partnerUid: string; grantId: string; revision: number; status: "active" | "revoked"}
export interface SalesPartnerWordingApi {
  choices(organizerId: string): Promise<ApprovedClause[]>;
  preview(scope: WordingScope): Promise<WordingPreview>;
  approve(input: WordingApproval): Promise<WordingResult>;
  end(input: WordingEnd): Promise<WordingResult>;
}

async function call<T>(name: string, input: unknown): Promise<T> {
  if (dataMode() === "sample") throw new Error("Partner wording needs a live administrator session.");
  const {validateAdminCallableRequest, validateAdminCallableResponse} =
    await loadAdminCallableValidators(name);
  validateAdminCallableRequest(name, input);
  const value = (await httpsCallable<unknown, unknown>(functions, name)(input)).data;
  validateAdminCallableResponse(name, value);
  return value as T;
}

function confirmed(value: WordingResult, input: {partnerUid: string; expectedGrantRevision: number},
  status: WordingResult["status"]): WordingResult {
  if (value.partnerUid !== input.partnerUid || value.status !== status ||
      value.revision !== input.expectedGrantRevision + 1) {
    throw new Error("The change was not confirmed. Retry the same request to check whether it went through.");
  }
  return value;
}

export const salesPartnerWordingApi: SalesPartnerWordingApi = {
  choices: async (organizerId) => {
    if (dataMode() === "sample") return [];
    const {clauses, evaluatedAt} = await salesIntelligenceApi.catalog(organizerId);
    // Only approved, current wording that needs nobody's permission may leave the team.
    return clauses.filter((clause) => clause.state === "approved" && clause.kind !== "observation" &&
      clause.permission === "not_required" && Date.parse(clause.validUntil) > Date.parse(evaluatedAt));
  },
  preview: (scope) => call("adminPreviewSalesPartnerMarketing", scope),
  approve: async (input) => confirmed(await call("adminApproveSalesPartnerMarketing", input), input, "active"),
  end: async (input) => confirmed(await call("adminRevokeSalesPartnerMarketing", input), input, "revoked"),
};
