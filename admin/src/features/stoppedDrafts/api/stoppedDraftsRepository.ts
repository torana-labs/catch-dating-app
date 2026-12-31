import {loadAdminCallableValidators} from "../../../generated/validators/adminCallableValidators";
import type {AdminListStoppedDraftsCallablePayload} from "../../../generated/contracts/adminListStoppedDraftsCallablePayload";
import type {AdminListStoppedDraftsCallableResponse} from "../../../generated/contracts/adminListStoppedDraftsCallableResponse";
import {dataMode} from "../../../shared/api/dataMode";
import {generatedMarketCities} from "../../../shared/config/generated/marketCatalog";
import {functions} from "../../../shared/api/firebaseFunctions";
import {httpsCallable} from "../../../shared/api/httpsCallable";

export type StoppedDrafts = AdminListStoppedDraftsCallableResponse;
export type StoppedDraft = StoppedDrafts["rows"][number];
export interface StoppedDraftsQuery {
  includeClaimed: boolean;
  includeTest: boolean;
}

/** Hosts who started a draft with a website tool and stopped. */
export async function loadStoppedDrafts(query: StoppedDraftsQuery): Promise<StoppedDrafts> {
  const payload: AdminListStoppedDraftsCallablePayload = {...(query.includeClaimed ? {includeClaimed: true} : {}), ...(query.includeTest ? {includeTest: true} : {})};
  if (dataMode() === "sample") return sampleStoppedDrafts(query.includeClaimed);
  const {validateAdminCallableRequest, validateAdminCallableResponse} = await loadAdminCallableValidators("adminListStoppedDrafts");
  validateAdminCallableRequest("adminListStoppedDrafts", payload);
  const response = await httpsCallable<AdminListStoppedDraftsCallablePayload, StoppedDrafts>(functions, "adminListStoppedDrafts")(payload);
  validateAdminCallableResponse("adminListStoppedDrafts", response.data);
  return response.data;
}

const sampleCities = generatedMarketCities.filter((city) => city.websiteListed).map((city) => city.label);

// Sample mode. Synthetic drafts and a reserved number.
export function sampleStoppedDrafts(includeClaimed = false): StoppedDrafts {
  const row = (organizerId: string, draft: Partial<StoppedDraft>): StoppedDraft => ({organizerId, name: "Driftwood Bay Runners", cityLabel: sampleCities[0] ?? null, tool: "page",
    tools: ["page"], page: "/run-clubs/", claimed: false, startedAt: "2026-12-20T09:00:00.000Z", lastStepAt: "2026-12-21T09:00:00.000Z", daysLeft: 20,
    contact: "mayMessage", phone: "+919000000001", ...draft});
  const rows = [
    row("sample-old", {name: "Lantern Lane Social", cityLabel: sampleCities[1] ?? null, tool: "guests", tools: ["event", "guests"], page: null, daysLeft: 2,
      lastStepAt: "2026-12-03T09:00:00.000Z", startedAt: "2026-12-03T08:00:00.000Z", contact: "notTold", phone: null}),
    row("sample-page", {}),
    row("sample-setup", {name: "Sunrise Social Club", cityLabel: sampleCities[2] ?? null, tool: "setup", tools: [], page: "/supper-clubs/", daysLeft: 27, contact: "optedOut", phone: null}),
  ];
  const claimed = row("sample-claimed", {name: "Quayside Supper Club", tool: "event", tools: ["event"], claimed: true, daysLeft: null});
  return {generatedAt: "2026-12-31T09:00:00.000Z", complete: true, totals: {unclaimed: 3, mayMessage: 1, claimed: 1, test: 1},
    rows: includeClaimed ? [...rows, claimed] : rows};
}
