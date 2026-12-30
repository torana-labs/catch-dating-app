import type {SupplyIntakeRequestsDocument} from "../../../platform/generated/firestoreAdminTypes";

/** The parts of an intake listing the approval tests read and fill in. */
export interface BuiltListing {
  listingId: string;
  contentHash: string;
  organizer: {
    name: string | null;
    description: string | null;
    links: Array<{platform: string; surfaceKind: string; url: string; normalizedKey: string; evidenceUrl: string}>;
  };
}

/** The listing inside a work item, by reference, so a test can edit it. */
export function builtListing(workItem: {normalizedPayload: Record<string, unknown>}): BuiltListing {
  return (workItem.normalizedPayload.intake as {listing: BuiltListing}).listing;
}

/** Every intake request in a store's `[path, record]` entries. */
export function storedIntakeRequests(entries: Iterable<[string, unknown]>): SupplyIntakeRequestsDocument[] {
  return [...entries].filter(([key]) => key.startsWith("supplyIntakeRequests/"))
    .map(([, value]) => value as SupplyIntakeRequestsDocument);
}
