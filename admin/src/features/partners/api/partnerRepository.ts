import {httpsCallable} from "../../../shared/api/httpsCallable";
import {functions} from "../../../shared/api/firebaseFunctions";
import {parsePartnerWorkspace} from "./partnerWorkspaceResponse";
export interface PartnerLead {
  assignment: {organizerId: string; revision: number; status: "offered" | "accepted";
    nextAction: string; reviewAt: string; expiresAt: string;
    relationshipContext: string | null; channel: string | null};
  organizer: {organizerId: string; name: string; city: string | null; claimState: "unclaimed" | "claimPending" | "claimed" | "verified" | "suppressed"};
}
export interface PartnerWordingGrant {
  grantId: string; revision: number; organizerId: string; campaignId: string;
  channel: "email" | "whatsapp" | "other"; expiresAt: string;
}
export interface PartnerWorkspace {
  membership: {uid: string; displayName: string; termsVersion: "referral-preview-v1"; expiresAt: string};
  leads: PartnerLead[];
  submissions: Array<{intentId: string; status: "needs_identity_review" | "linked" | "dismissed"; name: string; organizerId: string | null}>;
  /** Missing until the server that lists them is out. */
  permissions?: PartnerWordingGrant[];
  nextCursor: string | null; sendAuthority: false;
}
export async function readPartnerWorkspace(cursor: string | null, actorUid: string): Promise<PartnerWorkspace> {
  const response = await httpsCallable<{cursor: string | null}, unknown>(functions,
    "getSalesPartnerWorkspace")({cursor});
  const workspace = parsePartnerWorkspace(response.data);
  if (workspace.membership.uid !== actorUid) throw new Error("You are signed in as someone else now. Sign in again.");
  return workspace;
}
export async function writePartner(action: "register" | "nominate" | "decide" | "update",
  payload: Record<string, unknown>) {
  const name = {register: "registerSalesPartner", nominate: "nominateSalesOrganizer",
    decide: "decideSalesPartnerAssignment", update: "updateSalesPartnerAssignment"}[action];
  return (await httpsCallable(functions, name)(payload)).data;
}
