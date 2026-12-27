/* eslint-disable max-len */
import {createHash} from "node:crypto";
import {Timestamp} from "firebase-admin/firestore";
import {organizerSupplyCapabilitiesFor} from "../../platform/access/organizerSupplyCapabilities";
import {marketForIdOrAlias, type CanonicalMarket} from "../../platform/locations/marketConfig";
import {checkListingSuppression, suppressionModule, type SuppressionCheck, type SuppressionReader} from "../../platform/listingSuppressions/registry";
import {identityKeys, MAIL_PROVIDERS} from "../organizers/phoneLeads/identityKeys";
import type {OrganizerDocument} from "../../platform/generated/firestoreAdminTypes";
import {normalizeInstagram} from "./contactEndpoints";
import {identityValues, type ImportIdentityHints} from "./importIdentity";

// An import row that matches no organizer can create one, when the batch asks
// for it. The organizer it creates is private Sales supply, not a listing:
//   - no public page (no `publicPage` at all), so nothing renders, indexes or
//     reserves a route; a page is a separate, reviewed step;
//   - hidden in the app, unclaimed and programmatic, with no owner or hosts;
//   - provenance `import`, unverified, low confidence;
//   - only the identity a later match needs: name, market, Instagram handle
//     and site links. Phones and emails stay in the row's private lineage.
// A row needs a known city (an organizer has a market) and at least one
// identity key; a name alone never creates an organizer. Rows of one batch
// that share a key become one organizer. The do-not-list is checked first.

export interface NewOrganizerPlan {
  organizerId: string;
  name: string;
  market: CanonicalMarket;
  instagramHandle: string | null;
  links: string[];
  identityKeys: string[];
  /** Source rows that describe this organizer, first row first. */
  sourceRowIds: string[];
}

export type PlanRefusal = "new_organizer_needs_city" | "new_organizer_needs_identity";

const MAX_LINKS = 8;

/** A deterministic id, so a preview and its apply plan the same organizer. */
export function importedOrganizerId(sourceId: string, sourceRowId: string): string {
  return `import-${createHash("sha256").update(`${sourceId}\u0000${sourceRowId}`).digest("hex").slice(0, 24)}`;
}

function webLink(value: string): string | null {
  const text = value.trim();
  if (!text || /\s/u.test(text)) return null;
  const absolute = /^https?:\/\//iu.test(text) ? text : /^[a-z0-9-]+(\.[a-z0-9-]+)+(\/|$)/iu.test(text) ? `https://${text}` : null;
  if (!absolute) return null;
  try {
    const url = new URL(absolute);
    return url.hostname.includes(".") && !url.username ? url.toString() : null;
  } catch {
    return null;
  }
}

/**
 * Plans one new organizer for each group of unmatched rows that share an
 * identity key. Returns the plans and, for rows that cannot be planned, why.
 */
export async function planNewOrganizers(sourceId: string, rows: Array<{sourceRowId: string; name: string;
  identity?: ImportIdentityHints | null}>): Promise<{plans: Map<string, NewOrganizerPlan>; refusals: Map<string, PlanRefusal>}> {
  const plans = new Map<string, NewOrganizerPlan>();
  const refusals = new Map<string, PlanRefusal>();
  const byKey = new Map<string, NewOrganizerPlan>();
  for (const row of rows) {
    const values = identityValues(row.identity);
    const market = marketForIdOrAlias(typeof row.identity?.city === "string" ? row.identity.city.trim() : null);
    const keys = await identityKeys(values, market ? {dialCode: market.dialCode} : {});
    if (!keys.length) {
      refusals.set(row.sourceRowId, "new_organizer_needs_identity");
      continue;
    }
    if (!market) {
      refusals.set(row.sourceRowId, "new_organizer_needs_city");
      continue;
    }
    const handles = keys.filter((key) => key.startsWith("instagram:"));
    // One person may run several hosts from one phone or email, so a shared one
    // doesn't join two Instagram accounts.
    const existing = keys.map((key) => {
      const plan = byKey.get(key);
      const contact = key.startsWith("phone:") || key.startsWith("email:");
      return contact && plan?.instagramHandle && handles.length &&
        !handles.includes(`instagram:${plan.instagramHandle}`) ? undefined : plan;
    }).find((plan) => plan && plan.market.marketId === market.marketId);
    if (existing) {
      existing.sourceRowIds.push(row.sourceRowId);
      for (const key of keys) if (!byKey.has(key)) byKey.set(key, existing);
      plans.set(row.sourceRowId, existing);
      continue;
    }
    // The row's own first handle: keys are sorted, so their order says nothing.
    const handle = values.instagramHandles.map((value) => normalizeInstagram(value))
      .find((value) => value !== null && handles.includes(`instagram:${value}`)) ?? null;
    const links = [...new Set(values.links.map(webLink).filter((link): link is string => link !== null &&
      !/(^|\.)instagram\.com$/iu.test(new URL(link).hostname) &&
      !MAIL_PROVIDERS.has(new URL(link).hostname)))].slice(0, MAX_LINKS);
    const plan: NewOrganizerPlan = {organizerId: importedOrganizerId(sourceId, row.sourceRowId),
      name: row.name.trim().slice(0, 160), market, instagramHandle: handle, links, identityKeys: keys,
      sourceRowIds: [row.sourceRowId]};
    for (const key of keys) byKey.set(key, plan);
    plans.set(row.sourceRowId, plan);
  }
  return {plans, refusals};
}

/** Checks a planned organizer against the do-not-list, by name, handle and links. */
export type SuppressionChecker = (reader: SuppressionReader, db: FirebaseFirestore.Firestore,
  plan: NewOrganizerPlan) => Promise<SuppressionCheck>;

export const checkPlanSuppression: SuppressionChecker = async (reader, db, plan) => {
  const module = await suppressionModule();
  const keys = [...new Set([
    ...module.suppressionKeysForIdentity({names: plan.name, handles: plan.instagramHandle ? [plan.instagramHandle] : [],
      urls: plan.links}),
    ...plan.identityKeys.filter((key) => !key.startsWith("phone:") && !key.startsWith("email:")),
  ])];
  return checkListingSuppression(reader, db, keys);
};

/** The organizer document a plan creates. */
export function buildImportedOrganizer(plan: NewOrganizerPlan, {actorUid, timestamp, now}: {
  actorUid: string; timestamp: FirebaseFirestore.FieldValue; now: Date;
}): OrganizerDocument {
  const {market} = plan;
  const checkedAt = Timestamp.fromDate(now);
  return {
    name: plan.name, description: "", location: market.marketId, locationCityId: market.cityId,
    locationMarketId: market.marketId, area: "",
    hostUserId: null, hostName: null, hostAvatarUrl: null, ownerUserId: null, hostUserIds: [], hostProfiles: [],
    createdAt: timestamp as never,
    imageUrl: null, profileImageUrl: null, logoPhoto: null,
    tags: [], organizerPhotos: [], followerCount: 0, organizerType: "community",
    organizerTypeUpdatedAt: timestamp as never, organizerTypeUpdatedByUid: actorUid,
    publicCategoryLabel: null,
    rating: 0, reviewCount: 0, nextEventAt: null, nextEventLabel: null, instagramHandle: plan.instagramHandle,
    phoneNumber: null, email: null, status: "active", archived: false, archivedAt: null, archiveReason: null,
    cityName: market.cityLabel, regionName: market.regionName, countryCode: market.countryIsoCode,
    countryName: market.countryName, appVisibility: "hidden",
    supplyCapabilities: organizerSupplyCapabilitiesFor({ownershipState: "programmatic", claimState: "unclaimed"}),
    ownership: {state: "programmatic", ownerUserId: null, primaryHostUserId: null, hostUserIds: [],
      claimedAt: null, claimedByUid: null},
    claim: {state: "unclaimed", claimHref: null, lastClaimRequestId: null},
    provenance: {origin: "import", sourceConfidence: "low", verificationStatus: "unverified", lastVerifiedAt: null},
    publicSources: plan.links.map((href) => ({type: "website", label: "Website",
      detail: `A link a Sales import gave for ${plan.name}.`, href, confidence: "low", lastCheckedAt: checkedAt as never})),
  };
}
