import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import type {AdminGetListingEventReviewCallablePayload} from "../../platform/generated/adminGetListingEventReviewCallablePayload";
import type {AdminGetListingEventReviewCallableResponse} from "../../platform/generated/adminGetListingEventReviewCallableResponse";
import type {AdminPublishListingEventsCallablePayload} from "../../platform/generated/adminPublishListingEventsCallablePayload";
import type {AdminPublishListingEventsCallableResponse} from "../../platform/generated/adminPublishListingEventsCallableResponse";
import {validateAdminGetListingEventReviewCallablePayload} from "../../platform/generated/validators/adminGetListingEventReviewInput";
import {validateAdminPublishListingEventsCallablePayload} from "../../platform/generated/validators/adminPublishListingEventsInput";
import {checkRateLimit as defaultCheckRateLimit} from "../../platform/callables/rateLimit";
import {supplyIntakeCollections} from "../../domain/supply/supplyIntake/worker";
import {
  approvedOrganizer,
  defaultListingEventPublicationDeps,
  listingEventFromWorkItem,
  packagedEventPublication,
  publishListingEvents,
  type ListingEventPublicationDeps,
  type ListingEventReview,
  type StaffEventLocation,
} from "../../domain/supply/supplyIntake/eventPublication";
import {
  callable,
  callableWithSecrets,
  type CallableContext,
  type CallableSpec,
  runCallable,
} from "../../platform/callables/callable";
import {listingSuppressionHmacKey} from "../../platform/listingSuppressions/registry";
import {adminRoles} from "../../platform/callables/policies";
import type {AdminContext} from "../../platform/access/adminAuth";
import {BRAND} from "../../platform/generated/brand";

// Reviewing and publishing imported events share the external-event roles.
const listingEventRoles = ["admin", "adminOwner", "support"] as const;

type Review = AdminGetListingEventReviewCallableResponse;
type EventRow = Review["event"];
/** One approved listing and its imported events. */
interface ListRow {
  intakeRequestId: string;
  listingId: string;
  approvedAt: string;
  organizer: Review["organizer"];
  events: EventRow[];
}

interface ListingEventImportDeps extends ListingEventPublicationDeps {
  checkRateLimit?: typeof defaultCheckRateLimit;
}

const defaultDeps: ListingEventImportDeps = {
  ...defaultListingEventPublicationDeps,
  checkRateLimit: defaultCheckRateLimit,
};

/** One approved request's events and where each stands, or null when its organizer is gone. */
export async function listingEventImportRow(
  db: FirebaseFirestore.Firestore,
  runtime: Awaited<ReturnType<typeof packagedEventPublication>>,
  intakeRequestId: string,
  stored: FirebaseFirestore.DocumentData,
  reviewerUid: string,
  now: string
): Promise<{row: ListRow; citySlug: string | null} | null> {
  const approval = recordValue(stored.approval);
  const result = recordValue(stored.result);
  const organizerId = typeof approval?.organizerId === "string" ? approval.organizerId : null;
  if (!organizerId || typeof result?.listingId !== "string" || typeof approval?.approvedAt !== "string") return null;
  const listingId = result.listingId;
  const organizerSnap = await db.collection("organizers").doc(organizerId).get();
  if (!organizerSnap.exists) return null;
  const organizer = organizerSnap.data() ?? {};
  const owner = approvedOrganizer(organizerId, organizer);
  const page = recordValue(organizer.publicPage);
  const eventWorkItemIds = (Array.isArray(result.eventWorkItemIds) ? result.eventWorkItemIds : [])
    .filter((id): id is string => typeof id === "string").slice(0, 60);
  const workItems = await Promise.all(eventWorkItemIds.map((id) => db.collection("operationWorkItems").doc(id).get()));
  // What a staff member who ticks the checklist would get: the remaining
  // blockers are the ones they must resolve, waive, or cannot clear.
  const staffReview: ListingEventReview = {reviewerUid, decidedAt: now, note: null, ownerSafeCopyReviewed: true,
    importPolicyAcknowledged: true, blockerResolutions: []};
  const capabilities = recordValue(organizer.supplyCapabilities);
  const planned = workItems.flatMap((snap) => {
    let event;
    try {
      event = listingEventFromWorkItem(snap.data(), snap.id, listingId);
    } catch {
      return [];
    }
    const plan = runtime.planListingEventImport({event, workItemId: snap.id, citySlug: owner.citySlug, now,
      review: staffReview, duplicates: [], organizer: {organizerId, claimable: capabilities?.claimable !== false,
        appVisibility: organizer.appVisibility === "discoverable" ? "discoverable" : "hidden"}});
    const automated = runtime.automatedEventReview({event, organizer: owner.attribution,
      policy: {mode: runtime.AUTO_PUBLISH_MODE}, now});
    return [{event, plan, findings: automated.findings}];
  });
  const published = await Promise.all(planned.map(({plan}) => db.collection("externalEvents").doc(plan.eventId).get()));
  const events: EventRow[] = planned.map(({event, plan, findings}, index) => {
    const live = published[index];
    const blockers = [...new Set([...owner.blockers, ...plan.blockers])].sort();
    const resolvable = blockers.filter((code) => runtime.GOVERNED_BLOCKERS.includes(code));
    const hard = blockers.filter((code) => !runtime.GOVERNED_BLOCKERS.includes(code));
    let state: EventRow["state"] = hard.length > 0 ? "blocked" : resolvable.length > 0 ? "needs_resolution" : "ready";
    let publishedBy: EventRow["publishedBy"] = null;
    const liveData = live?.exists ? live.data() ?? {} : null;
    if (liveData) {
      state = liveData.publicationStatus === "public" ? "published" : "withdrawn";
      publishedBy = recordValue(liveData.review)?.reviewer === runtime.AUTO_PUBLISH_ACTOR ? "policy" : "staff";
    }
    return {
      eventWorkItemId: plan.workItemId,
      eventId: plan.eventId,
      title: event.title,
      startAt: event.startAt,
      endAt: event.endAt,
      venue: event.venue,
      address: event.address,
      platform: event.platform,
      sourceUrl: event.sourceUrl,
      priceLabel: plan.document?.price.displayText ?? null,
      state,
      publishedBy,
      blockers: live?.exists ? [] : blockers.slice(0, 20),
      resolvableBlockers: live?.exists ? [] : resolvable as EventRow["resolvableBlockers"],
      automatedFindings: live?.exists ? [] : findings.slice(0, 20)
        .map((finding) => ({...finding, match: finding.match.slice(0, 500)})),
    };
  }).sort((left, right) => left.startAt.localeCompare(right.startAt));
  return {citySlug: owner.citySlug, row: {
    intakeRequestId,
    listingId,
    approvedAt: approval.approvedAt,
    organizer: {organizerId, name: typeof organizer.name === "string" ? organizer.name.slice(0, 240) : null,
      canonicalPath: typeof page?.canonicalPath === "string" ? page.canonicalPath : null,
      appVisibility: organizer.appVisibility === "discoverable" ? "discoverable" : "hidden",
      pagePublished: !owner.blockers.includes("organizer_page_unpublished")},
    events,
  }};
}

/** One imported event, by its request, for the inbox's publish sheet. */
/**
 * adminGetListingEventReview: listingEventRoles only (STR-10 policy).
 * @param {ListingEventImportDeps} deps Dependencies.
 * @return {CallableSpec} The callable.
 */
export function adminGetListingEventReviewSpec(
  deps: ListingEventImportDeps = defaultDeps):
  CallableSpec<
    AdminGetListingEventReviewCallablePayload,
    AdminContext,
    AdminGetListingEventReviewCallableResponse> {
  return {
    name: "adminGetListingEventReview",
    policy: adminRoles(listingEventRoles),
    input: validateAdminGetListingEventReviewCallablePayload,
    handle: (context) => adminGetListingEventReviewWork(context, deps),
  };
}

/** The deployed path of adminGetListingEventReview, for tests. */
export function adminGetListingEventReviewHandler(
  request: CallableRequest<unknown>,
  deps: ListingEventImportDeps = defaultDeps):
  Promise<AdminGetListingEventReviewCallableResponse> {
  return runCallable(adminGetListingEventReviewSpec(deps), request);
}

async function adminGetListingEventReviewWork(
  {data, actor: adminContext}:
    CallableContext<AdminGetListingEventReviewCallablePayload, AdminContext>,
  deps: ListingEventImportDeps):
  Promise<AdminGetListingEventReviewCallableResponse> {
  const db = deps.firestore();
  await deps.checkRateLimit?.(
    db,
    adminContext.uid,
    "adminGetListingEventReview",
    {maxRequests: 60, windowMs: 60 * 1000}
  );
  const snapshot = await db.collection(supplyIntakeCollections.requests).doc(data.intakeRequestId).get();
  const runtime = await packagedEventPublication();
  const policy = await (deps.loadEventPublicationPolicy ?? runtime.loadEventPublicationPolicy)();
  const imported = snapshot.exists ? await listingEventImportRow(db, runtime, snapshot.id, snapshot.data() ?? {},
    adminContext.uid, deps.now().toISOString()) : null;
  const event = imported?.row.events.find((entry) => entry.eventWorkItemId === data.eventWorkItemId);
  if (!imported || !event) throw new HttpsError("not-found", "This event is no longer part of an approved listing.");
  return {policy: {mode: policy.mode, policyVersion: policy.policyVersion}, organizer: imported.row.organizer, event};
}

export const adminGetListingEventReview = callable(
  adminGetListingEventReviewSpec());

/**
 * A staff member publishes (or dry-runs) chosen events of one approved
 * listing. Every checklist gate must be confirmed; resolutions name the event
 * they belong to. Each event is planned and written on its own, so the
 * response reports blocked events beside published ones.
 * Policy: listingEventRoles (STR-10).
 * @param {ListingEventImportDeps} deps Dependencies.
 * @return {CallableSpec} The callable.
 */
export function adminPublishListingEventsSpec(
  deps: ListingEventImportDeps = defaultDeps):
  CallableSpec<
    AdminPublishListingEventsCallablePayload,
    AdminContext,
    AdminPublishListingEventsCallableResponse> {
  return {
    name: "adminPublishListingEvents",
    policy: adminRoles(listingEventRoles),
    input: validateAdminPublishListingEventsCallablePayload,
    normalize: normalizePublishPayload,
    handle: (context) => adminPublishListingEventsWork(context, deps),
  };
}

/** The deployed path of adminPublishListingEvents, for tests. */
export function adminPublishListingEventsHandler(
  request: CallableRequest<unknown>,
  deps: ListingEventImportDeps = defaultDeps):
  Promise<AdminPublishListingEventsCallableResponse> {
  return runCallable(adminPublishListingEventsSpec(deps), request);
}

async function adminPublishListingEventsWork(
  {request, data, actor: adminContext}:
    CallableContext<AdminPublishListingEventsCallablePayload, AdminContext>,
  deps: ListingEventImportDeps):
  Promise<AdminPublishListingEventsCallableResponse> {
  const {checklist} = data;
  if (!checklist.outboundLinksReviewed || !checklist.noCatchBookingPaymentsWaitlist ||
      !checklist.ownerSafeCopyReviewed) {
    throw new HttpsError("failed-precondition",
      `Confirm the outbound links, that ${BRAND.name} takes no booking, payment or waitlist, and the copy before publishing.`);
  }
  const chosen = new Set(data.eventWorkItemIds);
  const resolutions = new Map<string, ListingEventReview["blockerResolutions"]>();
  for (const {eventWorkItemId, ...resolution} of data.blockerResolutions) {
    if (!chosen.has(eventWorkItemId)) {
      throw new HttpsError("invalid-argument", `A resolution names ${eventWorkItemId}, which is not being published.`);
    }
    resolutions.set(eventWorkItemId, [...resolutions.get(eventWorkItemId) ?? [], resolution]);
  }
  const eventLocations = new Map<string, StaffEventLocation>();
  for (const {eventWorkItemId, ...location} of data.eventLocations ?? []) {
    if (!chosen.has(eventWorkItemId)) {
      throw new HttpsError("invalid-argument", `A location names ${eventWorkItemId}, which is not being published.`);
    }
    if (eventLocations.has(eventWorkItemId)) {
      throw new HttpsError("invalid-argument", `${eventWorkItemId} has more than one location.`);
    }
    eventLocations.set(eventWorkItemId, location);
  }
  const db = deps.firestore();
  await deps.checkRateLimit?.(
    db,
    adminContext.uid,
    "adminPublishListingEvents",
    {maxRequests: 10, windowMs: 60 * 1000}
  );
  const {organizerId, results} = await publishListingEvents({
    intakeRequestId: data.intakeRequestId,
    eventWorkItemIds: data.eventWorkItemIds,
    actor: {kind: "staff", adminContext, checklist, note: data.reviewNote, blockerResolutions: resolutions,
      eventLocations, request},
    executionMode: data.executionMode,
    idempotencyKey: data.idempotencyKey,
  }, deps);
  const count = (outcome: string) => results.filter((entry) => entry.outcome === outcome).length;
  return {
    intakeRequestId: data.intakeRequestId,
    organizerId,
    executionMode: data.executionMode,
    results,
    counts: {published: count("published"), wouldPublish: count("would_publish"),
      alreadyPublished: count("already_published"), withdrawn: count("withdrawn"), blocked: count("blocked")},
  };
}

export const adminPublishListingEvents = callableWithSecrets(
  [listingSuppressionHmacKey], {}, adminPublishListingEventsSpec());

function normalizePublishPayload(value: unknown): unknown {
  if (!value || typeof value !== "object" || Array.isArray(value)) return value;
  const data = value as Record<string, unknown>;
  const trimmed = (entry: unknown) => typeof entry === "string" ? entry.trim() : entry;
  return {...data, intakeRequestId: trimmed(data.intakeRequestId), idempotencyKey: trimmed(data.idempotencyKey),
    reviewNote: trimmed(data.reviewNote)};
}

function recordValue(value: unknown): Record<string, unknown> | null {
  return value && typeof value === "object" && !Array.isArray(value) ? value as Record<string, unknown> : null;
}
