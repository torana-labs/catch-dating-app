import {loadAdminCallableValidators} from "../../../generated/validators/adminCallableValidators";
import type {AdminGetHostSourcesCallablePayload} from "../../../generated/contracts/adminGetHostSourcesCallablePayload";
import type {AdminGetHostSourcesCallableResponse} from "../../../generated/contracts/adminGetHostSourcesCallableResponse";
import {dataMode} from "../../../shared/api/dataMode";
import {functions} from "../../../shared/api/firebaseFunctions";
import {httpsCallable} from "../../../shared/api/httpsCallable";

export type HostSources = AdminGetHostSourcesCallableResponse;
export type HostSourcesRange = HostSources["range"];
export interface HostSourcesQuery {
  range: HostSourcesRange;
  includeTest: boolean;
}

/** Which pages and campaigns bring hosts. */
export async function loadHostSources({range, includeTest}: HostSourcesQuery): Promise<HostSources> {
  const payload: AdminGetHostSourcesCallablePayload = {range, ...(includeTest ? {includeTest} : {})};
  if (dataMode() === "sample") return sampleHostSources(range);
  const {validateAdminCallableRequest, validateAdminCallableResponse} = await loadAdminCallableValidators("adminGetHostSources");
  validateAdminCallableRequest("adminGetHostSources", payload);
  const response = await httpsCallable<AdminGetHostSourcesCallablePayload, HostSources>(functions, "adminGetHostSources")(payload);
  validateAdminCallableResponse("adminGetHostSources", response.data);
  return response.data;
}

const counts = (leads: number, signedUp: number, paying: number) => ({leads, signedUp, paying});

// Sample mode. Synthetic counts.
export function sampleHostSources(range: HostSourcesRange = "90d"): HostSources {
  return {range, generatedAtMillis: Date.parse("2026-12-31T09:00:00Z"), complete: true, totals: counts(64, 17, 5), campaignKnown: 38, testLeads: 3,
    pages: [
      {kind: "page", path: "/run-clubs/", counts: counts(21, 8, 3)},
      {kind: "page", path: "/start/walkthrough/", counts: counts(14, 5, 1)},
      {kind: "page", path: "/weddings/apply/", counts: counts(9, 2, 1)},
      {kind: "metaForm", path: null, counts: counts(8, 1, 0)},
      {kind: "page", path: "/", counts: counts(7, 1, 0)},
      {kind: "unknown", path: null, counts: counts(5, 0, 0)},
    ],
    campaigns: [
      {source: "meta", medium: "paid_social", campaign: "host_acquisition_2026", counts: counts(16, 4, 1)},
      {source: "google", medium: "cpc", campaign: "launch_2026", counts: counts(9, 4, 2)},
      {source: "newsletter", medium: "email", campaign: null, counts: counts(3, 1, 0)},
    ]};
}
