import type {AdminListInboxItemsCallablePayload} from "../../../generated/contracts/adminListInboxItemsCallablePayload";
import type {AdminListInboxItemsCallableResponse} from "../../../generated/contracts/adminListInboxItemsCallableResponse";
import {dataMode} from "../../../shared/api/dataMode";
import {functions} from "../../../shared/api/firebaseFunctions";
import {httpsCallable} from "../../../shared/api/httpsCallable";

/** A website lead someone said they would come back to, and when. */
export interface LeadFollowUp {
  itemId: string;
  title: string;
  followUpAt: string;
  assigneeName: string | null;
}

const maxFollowUps = 50;

const sampleFollowUps = (): LeadFollowUp[] => [{itemId: "enquiry-lead-loft", title: "List a space: The Loft",
  followUpAt: new Date(Date.now() + 60_000).toISOString(), assigneeName: "Sample owner"}];

/** Leads to follow up, soonest first. A sales associate gets their own; the owner gets the team's. */
export async function listLeadFollowUps(): Promise<LeadFollowUp[]> {
  if (dataMode() === "sample") return sampleFollowUps();
  const name = "adminListInboxItems";
  const payload: AdminListInboxItemsCallablePayload = {scope: "followUps", type: null, city: null, limit: maxFollowUps, cursor: null, leads: true};
  const {validateAdminCallableRequest, validateAdminCallableResponse} =
    await import("../../../generated/validators/adminCallableValidators")
      .then((validators) => validators.loadAdminCallableValidators(name));
  validateAdminCallableRequest(name, payload);
  const {data} = await httpsCallable<AdminListInboxItemsCallablePayload, AdminListInboxItemsCallableResponse>(functions, name)(payload);
  validateAdminCallableResponse(name, data);
  return data.items.flatMap(({itemId, title, followUpAt, assigneeName}) =>
    followUpAt ? [{itemId, title, followUpAt, assigneeName: assigneeName ?? null}] : []);
}
