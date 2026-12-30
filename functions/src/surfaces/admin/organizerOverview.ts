import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import {Timestamp} from "firebase-admin/firestore";
import type {OrganizerDocument, OrganizerPaymentConnectionDocument} from "../../platform/generated/firestoreAdminTypes";
import type {AdminGetOrganizerOverviewCallablePayload} from
  "../../platform/generated/adminGetOrganizerOverviewCallablePayload";
import type {AdminGetOrganizerOverviewCallableResponse} from
  "../../platform/generated/adminGetOrganizerOverviewCallableResponse";
import {
  validateAdminGetOrganizerOverviewCallablePayload,
} from "../../platform/generated/validators/adminGetOrganizerOverviewInput";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {requireAdminRole} from "../../platform/access/adminAuth";
import {checkRateLimit as defaultCheckRateLimit} from "../../platform/callables/rateLimit";
import {journeyOf} from "../../domain/organizers/organizerJourneySteps";
import {
  CommercialTermsUnavailableError,
  effectiveCommercialTerms,
  readCommercialTerms,
} from "../../domain/payments/commercialTerms/resolver";
import {
  authStaffNames,
  catchEventStatus,
  cityOf,
  importedEventStatus,
  organizerClaimedByName,
  organizerClaimState,
  organizerKindLabel,
  organizerPageState,
  recordsReaderRoles,
  type StaffNames,
} from "./recordsDirectory";
import {timestampIso, timestampMillis} from "../../platform/records/dates";
import {catchEventTitle} from "../../platform/profiles/eventLabels";
import {adminRoles} from "../../platform/callables/policies";
import {callable} from "../../platform/callables/callable";
import {readRecord, readRecordIfAny, readRecords} from
  "../../platform/records/checkedReads";
import {validateSalesTaskDocument} from
  "../../platform/generated/validators/salesTaskDocument";
import {validateEventDocument} from
  "../../platform/generated/validators/eventDocument";
import {validateExternalEventDocument} from
  "../../platform/generated/validators/externalEventDocument";
import {validateOrganizerClaimRequestDocument} from
  "../../platform/generated/validators/organizerClaimRequestDocument";
import {validateOrganizerDocument} from
  "../../platform/generated/validators/organizerDocument";
import {validateOrganizerGrowthFactsDocument} from
  "../../platform/generated/validators/organizerGrowthFactsDocument";
import {validateOrganizerPaymentConnectionDocument} from
  "../../platform/generated/validators/organizerPaymentConnectionDocument";
import {validateOrganizerSalesAccountDocument} from
  "../../platform/generated/validators/organizerSalesAccountDocument";
import {validateSupplyIntakeRequestsDocument} from
  "../../platform/generated/validators/supplyIntakeRequestsDocument";

type Response = AdminGetOrganizerOverviewCallableResponse;
type UpcomingEvent = Response["upcomingEvents"][number];

const upcomingShown = 10;

interface OrganizerOverviewDeps {
  firestore: () => FirebaseFirestore.Firestore;
  staffNames: StaffNames;
  /** Exact count of a query; tests count the fake's documents. */
  count: (query: FirebaseFirestore.Query) => Promise<number>;
  now?: () => Date;
  checkRateLimit?: typeof defaultCheckRateLimit;
}

const defaultDeps: OrganizerOverviewDeps = {
  firestore: () => admin.firestore(),
  staffNames: authStaffNames,
  count: async (query) => (await query.count().get()).data().count,
  now: () => new Date(),
  checkRateLimit: defaultCheckRateLimit,
};

/**
 * Loads the Overview tab of an Admin organizer page. The journey is read
 * from the records each step already leaves, so it needs no event log.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {OrganizerOverviewDeps} deps Injectable dependencies.
 * @return {Promise<AdminGetOrganizerOverviewCallableResponse>} Overview.
 */
export async function adminGetOrganizerOverviewHandler(
  request: CallableRequest<unknown>,
  deps: OrganizerOverviewDeps = defaultDeps
): Promise<Response> {
  const adminContext = requireAdminRole(request, recordsReaderRoles);
  const {organizerId} =
    validateCallableWithAjv<AdminGetOrganizerOverviewCallablePayload>(
      request,
      validateAdminGetOrganizerOverviewCallablePayload
    );
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, adminContext.uid,
    "adminGetOrganizerOverview", {maxRequests: 60, windowMs: 60 * 1000});
  const now = deps.now?.() ?? new Date();

  const organizerSnap = await db.collection("organizers").doc(organizerId)
    .get();
  if (!organizerSnap.exists) {
    throw new HttpsError("not-found", "Organizer not found.");
  }
  const organizer = readRecord(organizerSnap, validateOrganizerDocument);
  const events = db.collection("events");
  const at = Timestamp.fromDate(now);

  const [account, tasks, terms, connections, claims, intake, firstEvent,
    upcomingCatch, upcomingCatchCount, imported, growth] = await Promise.all([
    db.collection("organizerSalesAccounts").doc(organizerId).get()
      .then((snap) => readRecordIfAny(snap,
        validateOrganizerSalesAccountDocument)),
    db.collection("salesTasks").where("organizerId", "==", organizerId)
      .orderBy("dueAt", "asc").limit(20).get()
      .then((snap) => readRecords(snap.docs,
        validateSalesTaskDocument).map(({data: record}) => record)),
    readTermsSummary(db, organizerId),
    db.collection("organizerPaymentConnections")
      .where("organizerId", "==", organizerId).limit(10).get()
      .then((snap) => snap.docs.map((doc) =>
        readRecord(doc, validateOrganizerPaymentConnectionDocument))),
    db.collection("organizerClaimRequests")
      .where("organizerId", "==", organizerId).limit(20).get()
      .then((snap) => readRecords(snap.docs,
        validateOrganizerClaimRequestDocument).map(({snap: doc, data}) => ({id: doc.id,
        claim: data}))),
    db.collection("supplyIntakeRequests")
      .where("approval.organizerId", "==", organizerId).limit(10).get()
      .then((snap) => readRecords(snap.docs,
        validateSupplyIntakeRequestsDocument).map(({data}) => data)),
    events.where("organizerId", "==", organizerId)
      .where("publicationState", "in", ["private", "published"])
      .orderBy("startTime", "asc").limit(1).get()
      .then((snap) => readRecordIfAny(snap.docs[0], validateEventDocument)),
    events.where("organizerId", "==", organizerId)
      .where("publicationState", "in", ["private", "published"])
      .where("startTime", ">=", at).orderBy("startTime", "asc")
      .limit(upcomingShown).get()
      .then((snap) => readRecords(snap.docs, validateEventDocument).map(({snap: doc, data}) => ({id: doc.id,
        event: data}))),
    deps.count(events.where("organizerId", "==", organizerId)
      .where("publicationState", "in", ["private", "published"])
      .where("startTime", ">=", at)),
    // An organizer has few imported events; read them and keep the upcoming.
    db.collection("externalEvents")
      .where("canonicalHostId", "==", organizerId).limit(200).get()
      .then((snap) => readRecords(snap.docs, validateExternalEventDocument).map(({snap: doc, data}) => ({id: doc.id,
        event: data}))),
    db.collection("organizerGrowthFacts").doc(organizerId).get()
      .then((snap) => readRecordIfAny(snap,
        validateOrganizerGrowthFactsDocument)),
  ]);

  const nomination = intake.find((item) => item.request?.kind !==
    "event_refresh") ?? null;
  const openTask = tasks.find((task) => task.status === "open") ?? null;
  const ownerUid = account?.assignedOwnerUid ?? null;
  const names = await deps.staffNames([ownerUid, openTask?.ownerUid,
    nomination?.request?.submittedBy?.uid, nomination?.approval?.approvedByUid,
    growth?.nominator?.uid]
    .filter((uid): uid is string => typeof uid === "string" && uid.length > 0));

  const claimState = organizerClaimState(organizer);
  const pending = claims
    .filter(({claim}) => claim.status === "pending")
    .sort((a, b) => (timestampMillis(b.claim.createdAt) ?? 0) -
      (timestampMillis(a.claim.createdAt) ?? 0))[0] ?? null;

  const nowMillis = now.getTime();
  const upcomingImported = imported
    .filter(({event}) => (timestampMillis(event.startTime) ?? 0) >= nowMillis)
    .map(({id, event}): UpcomingEvent => ({
      key: `imported:${event.eventId || id}`,
      eventId: event.eventId || id,
      source: "imported",
      platform: event.externalSource?.platform ?? null,
      title: event.title?.trim() || "Event",
      startTime: timestampIso(event.startTime),
      status: importedEventStatus(event),
    }))
    .filter((event) => event.status !== "cancelled" &&
      event.status !== "removed");
  const upcomingFromCatch = upcomingCatch
    .map(({id, event}): UpcomingEvent => ({
      key: `catch:${id}`,
      eventId: id,
      source: "catch",
      platform: null,
      title: catchEventTitle(event),
      startTime: timestampIso(event.startTime),
      status: catchEventStatus(event),
    }));
  const cancelledCatch = upcomingFromCatch
    .filter((event) => event.status === "cancelled").length;
  const upcomingEvents = [...upcomingFromCatch, ...upcomingImported]
    .filter((event) => event.status !== "cancelled")
    .sort((a, b) => (a.startTime ?? "").localeCompare(b.startTime ?? ""))
    .slice(0, upcomingShown);

  const city = cityOf(organizer.locationMarketId ?? organizer.cityName);
  const hasRun = firstEvent !== undefined &&
    (timestampMillis(firstEvent.startTime) ?? Infinity) < nowMillis;
  return {
    generatedAt: now.toISOString(),
    organizer: {
      organizerId,
      name: organizer.name?.trim() || organizerId,
      kindLabel: organizerKindLabel(organizer),
      citySlug: city.slug,
      cityLabel: city.label,
      area: organizer.area?.trim() || null,
      pageState: organizerPageState(organizer),
      publishStatus: organizer.publicPage?.publishStatus ?? null,
      indexStatus: organizer.publicPage?.indexStatus ?? null,
      canonicalPath: organizer.publicPage?.canonicalPath ?? null,
      appVisibility: organizer.appVisibility ?? null,
      claimState,
      claimedByName: organizerClaimedByName(organizer),
      listedAt: timestampIso(organizer.createdAt),
      hasImage: Boolean(organizer.imageUrl || organizer.profileImageUrl),
      origin: organizer.provenance?.origin ?? null,
    },
    salesOwner: ownerUid ? {uid: ownerUid, name: names.get(ownerUid) ?? null} :
      null,
    nextAction: account?.nextAction?.trim() || null,
    nextTask: openTask ? {
      taskId: openTask.taskId,
      title: openTask.title,
      dueAt: timestampIso(openTask.dueAt),
      ownerName: names.get(openTask.ownerUid) ?? null,
    } : null,
    terms,
    payments: paymentsSummary(connections),
    pendingClaim: pending ? {
      requestId: pending.id,
      requesterName: pending.claim.requesterName?.trim() || null,
      requesterRole: pending.claim.requesterRole ?? null,
      createdAt: timestampIso(pending.claim.createdAt),
    } : null,
    growth: growth?.channel ? {
      channel: growth.channel,
      nominator: growth.nominator ? {uid: growth.nominator.uid,
        name: names.get(growth.nominator.uid) ?? null,
        role: growth.nominator.role} : null,
      firstPaidBookingAt: timestampIso(growth.milestones?.firstPaidBookingAt),
    } : null,
    signupSource: signupSourceOf(organizer),
    journey: journeyOf({organizer, nomination, claims: claims.map((c) =>
      c.claim), firstEvent, firstPaidBookingAt:
      growth?.milestones?.firstPaidBookingAt ?? null, names}),
    nextStep: claimState === "claimPending" || pending ? "decideClaim" :
      claimState === "unclaimed" ? "claim" :
        hasRun ? null : "firstEvent",
    upcomingEvents,
    upcomingEventCount: upcomingCatchCount - cancelledCatch +
      upcomingImported.length,
  };
}

/**
 * What the owner said in Catch Host setup about how they heard of Catch.
 * Self-reported, so it is shown beside the derived channel, never in it.
 * @param {Partial<OrganizerDocument>} organizer Organizer document.
 * @return {Response["signupSource"]} The answer, or null when skipped.
 */
function signupSourceOf(
  organizer: Partial<OrganizerDocument>
): Response["signupSource"] {
  const answer = organizer.signupSource;
  if (!answer?.source) return null;
  return {source: answer.source, answeredAt: timestampIso(answer.answeredAt)};
}

/**
 * The organizer's commission in brief: whose terms apply, the rate and cap.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {string} organizerId Organizer id.
 * @return {Promise<Response["terms"]>} Terms summary.
 */
async function readTermsSummary(
  db: FirebaseFirestore.Firestore,
  organizerId: string
): Promise<Response["terms"]> {
  try {
    const stored = await readCommercialTerms({db, organizerId});
    const terms = effectiveCommercialTerms(stored);
    if (!terms) return {source: "unset", rateBasisPoints: null, capMinor: null};
    return {
      source: stored.organizer ? "organizer" : "platform",
      rateBasisPoints: terms.commission.rateBasisPoints,
      capMinor: terms.commission.capMinor,
    };
  } catch (error) {
    if (error instanceof CommercialTermsUnavailableError) {
      return {source: "unset", rateBasisPoints: null, capMinor: null};
    }
    throw error;
  }
}

/**
 * Whether guests can pay the organizer: a live connection is preferred to a
 * test one, and an errored or expiring connection needs attention.
 * @param {Array<Partial<OrganizerPaymentConnectionDocument>>} connections
 *   The organizer's payment connections.
 * @return {Response["payments"]} Payments summary.
 */
function paymentsSummary(
  connections: Array<Partial<OrganizerPaymentConnectionDocument>>
): Response["payments"] {
  const active = connections
    .filter((connection) => connection.status !== "disconnected")
    .sort((a, b) => (a.mode === "live" ? 0 : 1) - (b.mode === "live" ? 0 : 1));
  const connection = active[0];
  if (!connection) return {state: "notConnected", webhookVerified: false};
  const healthy = connection.status === "ready" && !connection.lastErrorCode;
  return {
    state: healthy ? "connected" : "needsAttention",
    webhookVerified: Boolean(connection.webhookVerifiedAt),
  };
}

export const adminGetOrganizerOverview = callable({
  name: "adminGetOrganizerOverview",
  policy: adminRoles(recordsReaderRoles),
  input: validateAdminGetOrganizerOverviewCallablePayload,
  handler: (request) => adminGetOrganizerOverviewHandler(request),
});
