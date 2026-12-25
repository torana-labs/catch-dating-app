import {httpsCallable} from "../../../shared/api/httpsCallable";
import {loadAdminCallableValidators} from
  "../../../generated/validators/adminCallableValidators";
import {dataMode} from "../../../shared/api/dataMode";
import {functions} from "../../../shared/api/firebaseFunctions";

/**
 * Settings → Payments' founding places: in each open city a set number of new
 * hosts get longer free trials. The generated validators check both shapes
 * against contracts/callables/admin_manage_founding_host_offers_payload and
 * its response on every call.
 */
export interface FoundingOffer {
  marketId: string;
  citySlug: string;
  revision: number;
  status: "open" | "soldOut" | "closed";
  cap: number;
  takenCount: number;
  placesLeft: number;
  trialDays: number;
  endsAtMillis: number | null;
  openedAtMillis: number;
  lastPlaceAtMillis: number | null;
  reason: string;
  updatedByUid: string;
  updatedAtMillis: number;
}

export interface FoundingOffers {
  offers: FoundingOffer[];
  /** The number of places suggested for a city that is not open yet. */
  defaultCap: number;
  trialDays: number;
}

export interface FoundingOfferReplacement {
  marketId: string;
  /** The revision reviewed; 0 opens the city. */
  expectedRevision: number;
  cap: number;
  endsAtMillis: number | null;
  reason: string;
}

type Payload = {action: "replace"} & FoundingOfferReplacement | {
  action: "read";
  marketId: string | null;
  expectedRevision: null;
  cap: null;
  endsAtMillis: null;
  reason: null;
};

async function call(payload: Payload): Promise<FoundingOffers> {
  if (dataMode() === "sample") {
    await new Promise((resolve) => window.setTimeout(resolve, 120));
    return sampleFoundingOffers(payload);
  }
  const {validateAdminCallableRequest, validateAdminCallableResponse} =
    await loadAdminCallableValidators("adminManageFoundingHostOffers");
  validateAdminCallableRequest("adminManageFoundingHostOffers", payload);
  const response = await httpsCallable<Payload, FoundingOffers>(
    functions, "adminManageFoundingHostOffers")(payload);
  validateAdminCallableResponse("adminManageFoundingHostOffers", response.data);
  return response.data;
}

/** Every city's founding offer. */
export function loadFoundingOffers(): Promise<FoundingOffers> {
  return call({action: "read", marketId: null, expectedRevision: null,
    cap: null, endsAtMillis: null, reason: null});
}

/** Opens or changes one city; the answer holds only that city. */
export function replaceFoundingOffer(replacement: FoundingOfferReplacement):
  Promise<FoundingOffers> {
  return call({action: "replace", ...replacement});
}

// Sample mode: one open city, kept in memory.
let sample: FoundingOffer[] = [{marketId: "in-mh-mumbai", citySlug: "mumbai",
  revision: 1, status: "open", cap: 50, takenCount: 12, placesLeft: 38,
  trialDays: 90, endsAtMillis: null, openedAtMillis: 1_794_800_000_000,
  lastPlaceAtMillis: null, reason: "Owner decision", updatedByUid: "sample-owner",
  updatedAtMillis: 1_794_800_000_000}];

function sampleFoundingOffers(payload: Payload): FoundingOffers {
  if (payload.action === "replace") {
    const {marketId, expectedRevision, cap, endsAtMillis, reason} = payload;
    const before = sample.find((offer) => offer.marketId === marketId);
    if ((before?.revision ?? 0) !== expectedRevision) {
      throw new Error("This city's founding offer changed. Review it again.");
    }
    const now = Date.now();
    const takenCount = before?.takenCount ?? 0;
    const next: FoundingOffer = {marketId, citySlug: before?.citySlug ?? marketId,
      revision: expectedRevision + 1,
      status: endsAtMillis !== null && now >= endsAtMillis ? "closed" :
        takenCount >= cap ? "soldOut" : "open",
      cap, takenCount, placesLeft: Math.max(0, cap - takenCount), trialDays: 90,
      endsAtMillis, openedAtMillis: before?.openedAtMillis ?? now,
      lastPlaceAtMillis: before?.lastPlaceAtMillis ?? null, reason,
      updatedByUid: "sample-owner", updatedAtMillis: now};
    sample = [...sample.filter((offer) => offer.marketId !== marketId), next];
    return {offers: [next], defaultCap: 50, trialDays: 90};
  }
  return {offers: sample, defaultCap: 50, trialDays: 90};
}
