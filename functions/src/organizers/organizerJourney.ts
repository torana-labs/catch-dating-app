import {journeyOf} from "../domain/organizers/organizerJourneySteps";
import type {
  EventDocument,
  OrganizerClaimRequestDocument,
  OrganizerDocument,
  OrganizerGrowthFactsDocument,
  SupplyIntakeRequestsDocument,
} from "../shared/generated/firestoreAdminTypes";
import type {ListMyOrganizerJourneysCallableResponse as Result} from
  "../shared/generated/listMyOrganizerJourneysCallableResponse";

type Db = FirebaseFirestore.Firestore;
export type Journey = Result["journeys"][number];
type Step = Journey["steps"][number];
export type Claim = Partial<OrganizerClaimRequestDocument>;

const visibleKinds: ReadonlySet<string> = new Set<Step["kind"]>(["nominated",
  "listed", "claimRequested", "claimRejected", "claimed", "firstEvent",
  "firstPaidBooking"]);

/**
 * Someone else's request or rejection stays with Catch's staff.
 * @param {Claim[]} claims The organizer's claim requests.
 * @param {string} uid The reader.
 * @return {Claim[]} The ones the reader may see.
 */
export function visibleClaims(claims: Claim[], uid: string): Claim[] {
  return claims.filter((claim) => claim.requesterUid === uid);
}

/**
 * The staff journey as the organizer sees it: no names, no reasons, and only
 * the steps that mean something to them.
 * @param {object} input The records the journey is read from.
 * @return {Journey} The organizer's journey.
 */
export function organizerJourneyView(input: {
  organizerId: string;
  organizer: Partial<OrganizerDocument>;
  nomination: Partial<SupplyIntakeRequestsDocument> | null;
  claims: Claim[];
  firstEvent: Partial<EventDocument> | undefined;
  firstPaidBookingAt: unknown;
  uid: string;
}): Journey {
  const claims = visibleClaims(input.claims, input.uid);
  const steps = journeyOf({...input, claims, names: new Map()})
    .filter((step) => visibleKinds.has(step.kind))
    .map((step): Step => ({
      kind: step.kind as Step["kind"],
      atMillis: step.at ? Date.parse(step.at) : null,
      detail: step.kind === "nominated" || step.kind === "firstEvent" ?
        step.detail : null,
    }));
  const waitingClaim = claims.some((claim) => claim.status === "pending");
  return {
    organizerId: input.organizerId,
    organizerName: input.organizer.name?.trim() ?? "",
    waitingClaim,
    steps,
    next: input.firstEvent ? null : waitingClaim ||
      !input.organizer.ownership?.claimedAt ? "runYourPage" : "firstEvent",
  };
}

/** The records one organizer's journey is read from, for every reader. */
export interface OrganizerJourneySources {
  claims: Claim[];
  intake: Array<Partial<SupplyIntakeRequestsDocument>>;
  firstEvent: Partial<EventDocument> | undefined;
  growth: Partial<OrganizerGrowthFactsDocument> | undefined;
}

/** The most claims and intake requests one journey reads. */
export const organizerJourneyClaimCap = 20;
export const organizerJourneyIntakeCap = 10;

/**
 * The source queries of one organizer's journey, read inside the view
 * trigger's transaction.
 * @param {Db} db Firestore.
 * @param {string} organizerId The organizer.
 * @return {object} The four reads.
 */
export function organizerJourneySourceRefs(db: Db, organizerId: string) {
  return {
    claims: db.collection("organizerClaimRequests")
      .where("organizerId", "==", organizerId).limit(organizerJourneyClaimCap),
    intake: db.collection("supplyIntakeRequests")
      .where("approval.organizerId", "==", organizerId)
      .limit(organizerJourneyIntakeCap),
    firstEvent: db.collection("events").where("organizerId", "==", organizerId)
      .where("publicationState", "in", ["private", "published"])
      .orderBy("startTime", "asc").limit(1),
    growth: db.collection("organizerGrowthFacts").doc(organizerId),
  };
}

/**
 * The journey one reader sees from already-read sources.
 * @param {string} organizerId The organizer.
 * @param {Partial<OrganizerDocument>} organizer The organizer document.
 * @param {OrganizerJourneySources} sources The other records.
 * @param {string} uid The reader.
 * @return {Journey} The reader's journey.
 */
export function organizerJourneyFromSources(organizerId: string,
  organizer: Partial<OrganizerDocument>, sources: OrganizerJourneySources,
  uid: string): Journey {
  return organizerJourneyView({
    organizerId, organizer, claims: sources.claims,
    firstEvent: sources.firstEvent, uid,
    nomination: sources.intake.find((item) =>
      item.request?.kind !== "event_refresh") ?? null,
    firstPaidBookingAt: sources.growth?.milestones?.firstPaidBookingAt ?? null,
  });
}
