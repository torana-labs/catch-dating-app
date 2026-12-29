import {httpsCallable} from "../../../shared/api/httpsCallable";
import {loadAdminCallableValidators} from
  "../../../generated/validators/adminCallableValidators";
import type {AdminManageCustomDomainsCallablePayload} from
  "../../../generated/contracts/adminManageCustomDomainsCallablePayload";
import type {AdminManageCustomDomainsCallableResponse} from
  "../../../generated/contracts/adminManageCustomDomainsCallableResponse";
import {dataMode} from "../../../shared/api/dataMode";
import {functions} from "../../../shared/api/firebaseFunctions";

export type WebAddresses = AdminManageCustomDomainsCallableResponse;
/** One organizer's own web address, and where it stands. */
export type WebAddress = WebAddresses["domains"][number];
export type WebAddressAction = Exclude<AdminManageCustomDomainsCallablePayload["action"], "list">;
export interface WebAddressDecision {
  action: WebAddressAction;
  hostname: string;
  generation: number;
  note: string | null;
}

const name = "adminManageCustomDomains";
const day = 86_400_000;

function sampleAddresses(): WebAddress[] {
  const base = {generation: 1, reviewReason: null, suspensionReason: null, providerErrors: [],
    reservedAtMillis: Date.now() - 2 * day, activatedAtMillis: null, lastCheckedAtMillis: Date.now()};
  return [
    {...base, hostname: "www.harbor-payments.example", organizerId: "sample-one", organizerName: "Harbor Lane Runners",
      status: "verified", reviewState: "held", reviewReason: "Contains the word payments"},
    {...base, hostname: "www.moonmoth.example", organizerId: "sample-two", organizerName: "Moonmoth",
      status: "active", reviewState: "none", activatedAtMillis: Date.now() - day},
  ];
}
let samples = sampleAddresses();

/** Puts the sample addresses back, for tests. */
export function resetSampleWebAddresses(): void {
  samples = sampleAddresses();
}

function decideSample({action, hostname, note}: WebAddressDecision): void {
  samples = samples.map((item) => item.hostname !== hostname ? item :
    action === "approve" ? {...item, reviewState: "approved"} :
      action === "suspend" ? {...item, status: "suspended", suspensionReason: note} :
        {...item, status: item.activatedAtMillis === null ? "verified" : "active", suspensionReason: null});
}

async function call(payload: AdminManageCustomDomainsCallablePayload): Promise<WebAddresses> {
  const {validateAdminCallableRequest, validateAdminCallableResponse} = await loadAdminCallableValidators(name);
  validateAdminCallableRequest(name, payload);
  const result = await httpsCallable<typeof payload, WebAddresses>(functions, name)(payload);
  validateAdminCallableResponse(name, result.data);
  return result.data;
}

export async function loadWebAddresses(): Promise<WebAddresses> {
  return dataMode() === "sample" ? {domains: samples} :
    call({action: "list", hostname: null, generation: null, note: null});
}

/** Decides about one address and returns the list as it stands after. */
export async function decideWebAddress(decision: WebAddressDecision): Promise<WebAddresses> {
  if (dataMode() !== "sample") return call(decision);
  decideSample(decision);
  return {domains: samples};
}
