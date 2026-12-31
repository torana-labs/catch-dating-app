import * as admin from "firebase-admin";
import {isDeepStrictEqual} from "node:util";
import {authAccountOrNull} from "../../platform/access/authAccount";
import {defineProjections, type DispatchChange} from
  "../../platform/dispatch/runtime";
import {prepareLinkedLeadChannel} from "../payments/growth/organizerGrowthFacts";
import {invalidateFitQueueInTransaction} from "./salesFitQueue/service";
import {newSalesAccount, salesAccountIdentity} from "./account";
import type {SalesActivity, SalesOpportunity, SalesTask} from "./types";

/**
 * Sales follows the organizer (prospect chain, owner decisions of
 * 18 Dec 2026). Three projections on organizers/{organizerId}, each
 * convergent: it re-reads its sources and writes only what is missing.
 *
 * - salesAccountIdentity: the Sales account's copy of the name, city and
 *   market, and its search tokens, follow the organizer.
 * - salesLeadsAtSignup: an organizer someone set up themselves links the
 *   open enquiries made with their verified sign-in phone, so Sales stops
 *   chasing them and the enquiry's partner, referrer or ad is credited.
 * - salesCohortClaim: a cohort listing opens no Sales work at approval; it
 *   opens once the organizer claims (owner decision 9, 19 Nov 2026).
 *
 * Writes here are Sales records; growth facts go through the growth module.
 */

/** Actor recorded on Sales writes no person made. */
export const ORGANIZER_SYNC_ACTOR = "system:organizerSync";
/** The most enquiries one sign-up links; a number is rarely in more. */
const MAX_LEADS_PER_PHONE = 20;

type Raw = Record<string, unknown> | undefined;

export interface OrganizerSyncDeps {
  /** The verified phone of a Firebase Auth account, or null. */
  phoneOf: (uid: string) => Promise<string | null>;
}

export const salesLeadDeps: OrganizerSyncDeps = {
  // A failed lookup is thrown, so the dispatcher runs this again.
  phoneOf: async (uid) => (await authAccountOrNull(uid))?.phoneNumber ?? null,
};

const text = (value: unknown) =>
  typeof value === "string" && value.length > 0 ? value : null;
const owned = (data: Raw) => ["claimed", "transferred"]
  .includes(String((data?.ownership as Raw)?.state));
const selfCreated = (data: Raw) =>
  (data?.provenance as Raw)?.origin === "userCreated";
const cohortOf = (data: Raw) =>
  text((data?.listingProgram as Raw)?.cohortId);
const identityChanged = (before: Raw, after: Raw) =>
  ["name", "cityName", "locationMarketId"]
    .some((field) => before?.[field] !== after?.[field]);

/**
 * Keeps the Sales account's copy of the organizer's identity current.
 * @param {Firestore} db Firestore.
 * @param {string} organizerId Organizer id.
 * @param {Date} at Event time.
 */
export async function syncSalesAccountIdentity(
  db: FirebaseFirestore.Firestore, organizerId: string, at: Date):
  Promise<void> {
  await db.runTransaction(async (tx) => {
    const accountRef = db.collection("organizerSalesAccounts")
      .doc(organizerId);
    const [organizerSnap, accountSnap] = await Promise.all([
      tx.get(db.collection("organizers").doc(organizerId)),
      tx.get(accountRef),
    ]);
    const organizer = organizerSnap.data();
    const account = accountSnap.data();
    if (!organizer || account?.classification !== "sales_private") return;
    const identity = salesAccountIdentity(organizerId, organizer);
    const stored = {name: account.name, city: account.city,
      market: account.market, searchTokens: account.searchTokens};
    if (isDeepStrictEqual(identity, stored)) return;
    tx.update(accountRef, identity);
    // The fit queue copies the name and city from the account.
    invalidateFitQueueInTransaction(tx, db, organizerId, at.toISOString());
  });
}

/**
 * Links the open enquiries made with the verified phone of the person who
 * set this organizer up, earliest first, so the first one decides the
 * organizer's channel.
 * @param {Firestore} db Firestore.
 * @param {string} organizerId Organizer id.
 * @param {Date} at Event time.
 * @param {OrganizerSyncDeps} deps Auth lookup.
 * @return {Promise<string[]>} The enquiries linked now.
 */
export async function linkLeadsAtSignup(db: FirebaseFirestore.Firestore,
  organizerId: string, at: Date, deps: OrganizerSyncDeps = salesLeadDeps):
  Promise<string[]> {
  const organizer = (await db.collection("organizers").doc(organizerId)
    .get()).data();
  const ownerUid = text(organizer?.ownerUserId);
  if (!organizer || !selfCreated(organizer) || !ownerUid) return [];
  const phone = await deps.phoneOf(ownerUid);
  if (!phone) return [];
  const found = await db.collection("salesInboundIntents")
    .where("phone", "==", phone).limit(MAX_LEADS_PER_PHONE).get();
  const open = found.docs.filter((doc) => openLead(doc.data()))
    .sort((a, b) => millis(a.data().createdAt) - millis(b.data().createdAt));
  const linked: string[] = [];
  for (const lead of open) {
    const done = await db.runTransaction(async (tx) => {
      const [leadSnap, organizerSnap] = await Promise.all([
        tx.get(lead.ref), tx.get(db.collection("organizers").doc(organizerId)),
      ]);
      const intent = leadSnap.data();
      const current = organizerSnap.data();
      if (!intent || !current || !openLead(intent) || intent.phone !== phone) {
        return false;
      }
      const stageChannel = await prepareLinkedLeadChannel(tx, db, {
        intentId: lead.id, intent, organizerId, organizer: current, now: at});
      const timestamp = admin.firestore.Timestamp.fromDate(at);
      tx.update(lead.ref, {revision: Number(intent.revision) + 1,
        status: "linked", organizerId, linkedAt: timestamp,
        linkedBy: ownerUid, linkRequestId: `signup:${organizerId}`,
        updatedAt: timestamp});
      stageChannel();
      return true;
    });
    if (done) linked.push(lead.id);
  }
  return linked;
}

function openLead(intent: Record<string, unknown>): boolean {
  return intent.classification === "sales_private" &&
    intent.status === "needs_identity_review" && intent.organizerId === null;
}

function millis(value: unknown): number {
  const toMillis = (value as {toMillis?: unknown} | null)?.toMillis;
  return typeof toMillis === "function" ?
    (toMillis as () => number).call(value) : Number.MAX_SAFE_INTEGER;
}

/**
 * Opens a claimed cohort organizer's Sales work: the account, an
 * opportunity, a welcome task and a note, owned by the staff member who
 * approved its listing, never by the claimant.
 * @param {Firestore} db Firestore.
 * @param {string} organizerId Organizer id.
 * @param {Date} at Event time.
 * @return {Promise<boolean>} Whether Sales work was opened now.
 */
export async function openCohortSales(db: FirebaseFirestore.Firestore,
  organizerId: string, at: Date): Promise<boolean> {
  return db.runTransaction(async (tx) => {
    const accountRef = db.collection("organizerSalesAccounts")
      .doc(organizerId);
    const [organizerSnap, accountSnap, restriction, receipts] =
      await Promise.all([
        tx.get(db.collection("organizers").doc(organizerId)),
        tx.get(accountRef),
        tx.get(db.collection("salesPrivacyRestrictions").doc(organizerId)),
        tx.get(db.collection("organizerIntakeCurationDecisions")
          .where("entityId", "==", organizerId).limit(1)),
      ]);
    const organizer = organizerSnap.data();
    const cohortId = cohortOf(organizer);
    const ownerUid = text(receipts.docs[0]?.data().reviewedByUid);
    if (!organizer || !owned(organizer) || !cohortId || accountSnap.exists ||
        restriction.exists || !ownerUid) return false;
    const now = at.toISOString();
    const name = text(organizer.name) ?? "the organizer";
    const opportunityId = `cohort_${organizerId}_opportunity`;
    tx.create(accountRef, {...newSalesAccount(organizerId, organizer,
      ownerUid, now), updatedBy: ORGANIZER_SYNC_ACTOR});
    invalidateFitQueueInTransaction(tx, db, organizerId, now);
    const opportunity: SalesOpportunity = {schemaVersion: 1,
      classification: "sales_private", opportunityId, organizerId,
      revision: 1, motion: "first_workflow_pilot", stage: "new_enquiry",
      ownerUid, nextStep: `Welcome ${name} and help with their first event`,
      nextStepAt: null, stageEnteredAt: now, createdAt: now, updatedAt: now,
      updatedBy: ORGANIZER_SYNC_ACTOR};
    tx.create(db.collection("salesOpportunities").doc(opportunityId),
      opportunity);
    const taskId = `cohort_${organizerId}_welcome`;
    const task: SalesTask = {schemaVersion: 1,
      classification: "sales_private", taskId, organizerId, contactId: null,
      revision: 1, kind: "follow_up",
      title: `Welcome ${name}, who claimed their page`, dueAt: null,
      ownerUid, status: "open", createdAt: now, updatedAt: now,
      updatedBy: ORGANIZER_SYNC_ACTOR};
    tx.create(db.collection("salesTasks").doc(taskId), task);
    const activityId = `cohort_${organizerId}_opened`;
    const activity: SalesActivity = {schemaVersion: 1,
      classification: "sales_private", activityId, organizerId,
      opportunityId, type: "note", channel: null, outcome: null,
      providerConfirmed: false, occurredAt: now, recordedAt: now,
      note: `Claimed from the ${cohortId} cohort, which opens its Sales work.`,
      actorUid: ORGANIZER_SYNC_ACTOR};
    tx.create(db.collection("salesActivities").doc(activityId), activity);
    return true;
  });
}

export const salesOrganizerProjections = defineProjections("organizers", [{
  id: "salesAccountIdentity", kind: "projection",
  when: (change: DispatchChange) => change.operation === "update" &&
    identityChanged(change.before, change.after),
  run: (change, ctx) =>
    syncSalesAccountIdentity(ctx.db, change.documentId, ctx.eventTime),
}, {
  id: "salesLeadsAtSignup", kind: "projection",
  when: (change: DispatchChange) => change.operation === "create" &&
    selfCreated(change.after),
  run: async (change, ctx) => {
    await linkLeadsAtSignup(ctx.db, change.documentId, ctx.eventTime);
  },
}, {
  id: "salesCohortClaim", kind: "projection",
  when: (change: DispatchChange) => change.operation === "update" &&
    owned(change.after) && !owned(change.before) &&
    cohortOf(change.after) !== null,
  run: async (change, ctx) => {
    await openCohortSales(ctx.db, change.documentId, ctx.eventTime);
  },
}]);
