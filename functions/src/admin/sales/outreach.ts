import {createHash} from "node:crypto";
import {HttpsError} from "firebase-functions/v2/https";
import {
  checkListingSuppression,
  suppressionModule,
  type SuppressionCheck,
  type SuppressionReader,
} from "../../listingSuppressions/registry";
import {appendOpportunityStageHistory} from "../salesCommercial/service";
import {foundingPlacesOpen} from "./foundingOffer";
import {draftTrackedLink, linkMatches, trackedOutreachMessage} from
  "./outreachLinks";
import {PRIVACY_RESTRICTIONS} from "../salesPrivacy/model";
import {evaluateQualification} from "./qualificationPolicy";
import {salesRelationshipId} from "./records";
import {hasCurrentDraftContact} from "./suppression";
import type {SalesActivity, SalesOpportunity, SalesPrincipal,
  SalesTask} from "./types";

/**
 * The outreach queue: one entry per approved outreach draft. An agent asks
 * for the next messages (`outreach.next`), which leases each one to it, sends
 * them outside the console, and reports each one (`outreach.confirm`).
 *
 * The daily cap on new conversations is private runtime configuration in
 * salesSettings/outreachPolicy, like the qualification policy; no number
 * lives in source. Without a policy, nothing is handed out.
 */
export const OUTREACH_QUEUE = "salesOutreachQueue";
/**
 * The outreach queue spans organizers, so a delegated client holding only
 * these actions may cover the whole queue. Each message is still one an
 * employee approved.
 */
export const OUTREACH_QUEUE_ACTIONS: readonly string[] =
  ["outreach.status", "outreach.next", "outreach.confirm"];
/**
 * What a queue-wide client may hold: the queue, and the activity log for
 * replies to messages that client sent, which logActivity checks.
 */
export const QUEUE_WIDE_ACTIONS: readonly string[] =
  [...OUTREACH_QUEUE_ACTIONS, "activities.log"];
export const OUTREACH_POLICY = {collection: "salesSettings",
  id: "outreachPolicy"} as const;
/**
 * Owner-approved copy any organizer's clauses may reuse: a clause saved from
 * a template is approved by the Owner's template decision. The text lives
 * here in private settings, never in source.
 */
export const OUTREACH_TEMPLATES = {collection: "salesSettings",
  id: "outreachTemplates"} as const;
export const MAX_OUTREACH_TEMPLATES = 40;
const LEASE_MINUTES = 30;
const SCAN_LIMIT = 100;
const DAY_MS = 86_400_000;

export type OutreachDraftChannel = "email" | "message";
export type OutreachSendChannel = "instagram_dm" | "email";
export type OutreachRecipientType = "organizer_account" | "person";

export interface OutreachTemplate {
  templateId: string;
  kind: "capability" | "cta";
  text: string;
  /** Copy that names the founding offer, used only while places are left. */
  offer: "founding_place" | null;
}

export interface OutreachPolicy {
  timeZone: string;
  rampStartsOn: string;
  startingDailyCap: number;
  weeklyIncrease: number;
  maximumDailyCap: number;
  followUpDays: number;
}

export interface OutreachLease {
  holderUid: string;
  /** The assistant client that took the lease, or null for an employee. */
  holderClientId: string | null;
  requestId: string;
  leasedAt: string;
  expiresAt: string;
  channel: OutreachSendChannel;
  recipientType: OutreachRecipientType;
  newThread: boolean;
}

export interface OutreachQueueEntry {
  schemaVersion: 1;
  classification: "sales_private";
  draftId: string;
  organizerId: string;
  contactId: string;
  opportunityId: string;
  draftChannel: OutreachDraftChannel;
  contentHash: string;
  /** The draft uses a clause that names the founding offer. */
  foundingOffer: boolean;
  state: "ready" | "leased" | "sent" | "not_sent";
  revision: number;
  readyAt: string;
  lease: OutreachLease | null;
  /** Local date a new conversation counts against; null once given back. */
  newThreadDate: string | null;
  sentAt: string | null;
  activityId: string | null;
  followUpTaskId: string | null;
  notSentReason: string | null;
  closedAt: string | null;
  closedBy: string | null;
  updatedAt: string;
  /** The tracked link approved beside the text; absent for older drafts. */
  trackedLink?: {linkId: string; url: string};
}

export type OutreachSuppressionCheck = (reader: SuppressionReader,
  db: FirebaseFirestore.Firestore,
  organizer: {name: string; instagramHandle: string | null}) =>
  Promise<SuppressionCheck>;

/** The do-not-list, checked again each time a message is handed out. */
export const checkOrganizerSuppression: OutreachSuppressionCheck = async (
  reader, db, organizer) => {
  const module = await suppressionModule();
  const keys = module.suppressionKeysForIdentity({names: organizer.name,
    handles: organizer.instagramHandle ? [organizer.instagramHandle] : [],
    urls: []});
  return checkListingSuppression(reader, db, keys);
};

const sha = (value: string) =>
  createHash("sha256").update(value).digest("hex");

/** New conversations allowed on a local date: the ramp, capped. */
export function dailyNewThreadCap(policy: OutreachPolicy,
  date: string): number {
  const start = Date.parse(`${policy.rampStartsOn}T00:00:00.000Z`);
  const day = Date.parse(`${date}T00:00:00.000Z`);
  if (!Number.isFinite(start) || !Number.isFinite(day) || day < start) {
    return 0;
  }
  const weeks = Math.floor((day - start) / (7 * DAY_MS));
  return Math.min(policy.maximumDailyCap,
    policy.startingDailyCap + weeks * policy.weeklyIncrease);
}

/** The calendar date at an instant in the policy's time zone. */
export function localDate(at: Date, timeZone: string): string {
  return new Intl.DateTimeFormat("en-CA", {timeZone, year: "numeric",
    month: "2-digit", day: "2-digit"}).format(at);
}

/** The entry an approved draft enters the queue with. */
export function queueEntryForApprovedDraft(draft: {
  draftId: string; organizerId: string; contactId: string;
  opportunityId: string; channel: OutreachDraftChannel; contentHash: string;
}, now: string, foundingOffer = false,
trackedLink: {linkId: string; url: string} | null = null): OutreachQueueEntry {
  return {schemaVersion: 1, classification: "sales_private",
    draftId: draft.draftId, organizerId: draft.organizerId,
    contactId: draft.contactId, opportunityId: draft.opportunityId,
    draftChannel: draft.channel, contentHash: draft.contentHash,
    foundingOffer, state: "ready", revision: 1, readyAt: now, lease: null,
    newThreadDate: null, sentAt: null, activityId: null,
    followUpTaskId: null, notSentReason: null, closedAt: null,
    closedBy: null, updatedAt: now,
    // contentHash covers the text; this pins the link approved beside it.
    ...(trackedLink ? {trackedLink: {linkId: trackedLink.linkId,
      url: trackedLink.url}} : {})};
}

async function readPolicy(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore): Promise<OutreachPolicy> {
  const snap = await tx.get(db.collection(OUTREACH_POLICY.collection)
    .doc(OUTREACH_POLICY.id));
  const policy = snap.data()?.outreach as OutreachPolicy | undefined;
  if (!snap.exists || snap.data()?.classification !== "sales_private" ||
      !policy) {
    throw new HttpsError("failed-precondition",
      "The outreach policy isn't set, so no messages are handed out.");
  }
  return policy;
}

const liveLease = (entry: OutreachQueueEntry, now: string) =>
  entry.state === "leased" && !!entry.lease && entry.lease.expiresAt > now;

/**
 * Handed out, and the lease ended without a report. It may have been sent,
 * so it is never handed out again by itself: its holder reports it late, or
 * an employee looks at the conversation and decides.
 */
const unconfirmed = (entry: OutreachQueueEntry, now: string) =>
  entry.state === "leased" && !liveLease(entry, now);

/** A new conversation's place stays taken until someone says it wasn't sent. */
const takesPlace = (entry: OutreachQueueEntry) =>
  entry.state === "sent" || entry.state === "leased";

const inScope = (principal: SalesPrincipal, organizerId: string) =>
  principal.queueWide === true || !Array.isArray(principal.organizerIds) ||
  principal.organizerIds.includes(organizerId);

export interface OutreachNextInput {
  requestId: string;
  limit: number;
  channel?: OutreachDraftChannel;
}

interface Candidate {
  entry: OutreachQueueEntry;
  held?: string;
  newThread?: boolean;
  item?: Record<string, unknown>;
}

/** Leases the next approved messages, under the daily new-thread cap. */
export async function nextOutreach(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore, principal: SalesPrincipal,
  input: OutreachNextInput, now: string,
  suppression: OutreachSuppressionCheck = checkOrganizerSuppression,
): Promise<Record<string, unknown>> {
  const policy = await readPolicy(tx, db);
  const today = localDate(new Date(now), policy.timeZone);
  const cap = dailyNewThreadCap(policy, today);
  const queue = db.collection(OUTREACH_QUEUE);
  const [ready, leased, counted] = await Promise.all([
    tx.get(queue.where("state", "==", "ready").limit(SCAN_LIMIT)),
    tx.get(queue.where("state", "==", "leased").limit(1000)),
    tx.get(queue.where("newThreadDate", "==", today).limit(1000)),
  ]);
  const entries = ready.docs.map((doc) => doc.data() as OutreachQueueEntry);
  let used = counted.docs.map((doc) => doc.data() as OutreachQueueEntry)
    .filter(takesPlace).length;
  // One message per organizer at a time; an unreported one still counts.
  const busy = new Set(leased.docs.map((doc) =>
    (doc.data() as OutreachQueueEntry).organizerId));
  const seen = new Set<string>();
  const candidates: Candidate[] = entries
    .filter((entry) => inScope(principal, entry.organizerId) &&
      (!input.channel || entry.draftChannel === input.channel))
    .sort((a, b) => a.readyAt.localeCompare(b.readyAt) ||
      a.draftId.localeCompare(b.draftId))
    .filter((entry) => {
      if (busy.has(entry.organizerId) || seen.has(entry.organizerId)) {
        return false;
      }
      seen.add(entry.organizerId);
      return true;
    })
    .slice(0, Math.min(input.limit * 4, 40))
    .map((entry) => ({entry}));

  // Every read happens before any write.
  const reader = tx as unknown as SuppressionReader;
  const qualificationPolicy = candidates.length ? (await tx.get(db
    .collection("salesSettings").doc("qualificationPolicy"))).data() : null;
  for (const candidate of candidates) {
    const {entry} = candidate;
    const [account, draft, organizer, relationship, privacy, priorQueue,
      priorActivity, evidence] = await Promise.all([
      tx.get(db.collection("organizerSalesAccounts").doc(entry.organizerId)),
      tx.get(db.collection("salesOutreachDrafts").doc(entry.draftId)),
      tx.get(db.collection("organizers").doc(entry.organizerId)),
      tx.get(db.collection("salesContactRelationships")
        .doc(salesRelationshipId(entry.organizerId, entry.contactId))),
      tx.get(db.collection(PRIVACY_RESTRICTIONS).doc(entry.organizerId)),
      tx.get(queue.where("organizerId", "==", entry.organizerId)
        .where("state", "==", "sent").limit(1)),
      tx.get(db.collection("salesActivities")
        .where("organizerId", "==", entry.organizerId)
        .where("type", "==", "outreach_sent_manual").limit(1)),
      tx.get(db.collection("salesEvidence")
        .where("organizerId", "==", entry.organizerId).limit(51)),
    ]);
    const accountData = account.data();
    const stored = draft.data();
    if (privacy.exists) candidate.held = "privacy_restricted";
    else if (!account.exists || accountData?.researchStatus === "archived") {
      candidate.held = "account_unavailable";
    } else if (accountData?.suppressionStatus !== "clear") {
      candidate.held = "account_suppressed";
    } else if (accountData?.duplicateReviewRequired) {
      candidate.held = "identity_review";
    } else if (stored?.status !== "approved" ||
        stored.organizerId !== entry.organizerId ||
        stored.draft?.contentHash !== entry.contentHash ||
        !linkMatches(draftTrackedLink(stored), entry.trackedLink) ||
        (entry.trackedLink &&
          draftTrackedLink(stored)?.url !== entry.trackedLink.url)) {
      candidate.held = "draft_changed";
    } else if (!qualifiedNow(qualificationPolicy, accountData,
      entry.organizerId, evidence.docs.map((doc) => doc.data()), now)) {
      candidate.held = "qualification_expired";
    } else if (entry.foundingOffer &&
        !await foundingPlacesOpen(tx, db, organizer.data(), now)) {
      candidate.held = "founding_places_gone";
    } else if (!await hasCurrentDraftContact(db, entry.organizerId,
      entry.contactId, now, tx)) {
      candidate.held = "contact_not_reviewed";
    }
    if (candidate.held) continue;
    const name = String(organizer.data()?.name ?? "");
    const handle = typeof organizer.data()?.instagramHandle === "string" &&
      organizer.data()?.instagramHandle ?
      String(organizer.data()?.instagramHandle) : null;
    let recipient: Record<string, unknown> | null = null;
    if (entry.draftChannel === "message" && handle) {
      recipient = {channel: "instagram_dm", recipientType: "organizer_account",
        instagramHandle: handle};
    } else if (entry.draftChannel === "email") {
      if (principal.readEndpoints === false) {
        candidate.held = "endpoint_hidden";
        continue;
      }
      const email = (relationship.data()?.endpoints as Array<{
        kind: string; value: string;
      }> | undefined)?.find((endpoint) => endpoint.kind === "email");
      if (email) {
        recipient = {channel: "email", recipientType: "person",
          email: email.value};
      }
    }
    if (!recipient) {
      candidate.held = "no_recipient";
      continue;
    }
    const check = await suppression(reader, db,
      {name, instagramHandle: handle});
    if (check.state !== "clear") {
      candidate.held = check.state === "suppressed" ?
        "listing_suppressed" : "suppression_check_unavailable";
      continue;
    }
    candidate.newThread = priorQueue.docs.length === 0 &&
      priorActivity.docs.length === 0;
    const link = draftTrackedLink(stored);
    // `text` is what to send, link included; contentHash covers
    // `approvedText`, and the queue entry pins the link approved with it.
    candidate.item = {draftId: entry.draftId, organizerId: entry.organizerId,
      organizerName: name, opportunityId: entry.opportunityId, ...recipient,
      subject: stored?.draft.subject ?? null,
      text: trackedOutreachMessage(String(stored?.draft.text ?? ""), link),
      approvedText: stored?.draft.text, link: link?.url ?? null,
      contentHash: entry.contentHash, newThread: candidate.newThread};
  }

  const expiresAt = new Date(Date.parse(now) + LEASE_MINUTES * 60_000)
    .toISOString();
  const items: Record<string, unknown>[] = [];
  const held: Array<{draftId: string; organizerId: string; reason: string}> =
    [];
  for (const candidate of candidates) {
    const {entry} = candidate;
    if (candidate.held) {
      held.push({draftId: entry.draftId, organizerId: entry.organizerId,
        reason: candidate.held});
      continue;
    }
    if (items.length >= input.limit || !candidate.item) continue;
    if (candidate.newThread && used >= cap) {
      held.push({draftId: entry.draftId, organizerId: entry.organizerId,
        reason: "daily_cap_reached"});
      continue;
    }
    if (candidate.newThread) used++;
    const lease: OutreachLease = {holderUid: principal.uid,
      holderClientId: principal.clientId ?? null,
      requestId: input.requestId, leasedAt: now, expiresAt,
      channel: candidate.item.channel as OutreachSendChannel,
      recipientType: candidate.item.recipientType as OutreachRecipientType,
      newThread: candidate.newThread === true};
    tx.update(queue.doc(entry.draftId), {state: "leased", lease,
      newThreadDate: lease.newThread ? today : null,
      revision: entry.revision + 1, updatedAt: now});
    items.push({...candidate.item, leaseExpiresAt: expiresAt});
  }
  return {items, held, quota: {date: today, timeZone: policy.timeZone, cap,
    used, left: Math.max(0, cap - used)}, sendAuthority: false};
}

/**
 * The account was qualified under the current policy, and its evidence still
 * meets it now: activity seen too long ago no longer counts.
 */
function qualifiedNow(policy: FirebaseFirestore.DocumentData | null | undefined,
  account: FirebaseFirestore.DocumentData | undefined, organizerId: string,
  evidence: FirebaseFirestore.DocumentData[], now: string): boolean {
  if (!policy || !account?.qualificationPolicy ||
      account.qualificationPolicy.policyHash !== policy.policyHash) {
    return false;
  }
  try {
    return evaluateQualification(policy, organizerId, evidence, now).qualified;
  } catch {
    return false;
  }
}

export interface OutreachConfirmInput {
  requestId: string;
  organizerId: string;
  draftId: string;
  outcome: "sent" | "not_sent" | "send_again";
  occurredAt: string;
  reason?: "recipient_unavailable" | "already_in_conversation" |
    "account_restricted" | "wording_rejected" | "other";
  note?: string;
}

/**
 * Records what the lease holder did with one message. Once the lease ends
 * without a report, an employee may record it instead, or put the message
 * back in the queue after checking it wasn't sent.
 */
export async function confirmOutreach(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore, principal: SalesPrincipal,
  input: OutreachConfirmInput, now: string,
): Promise<Record<string, unknown>> {
  if ((input.outcome === "not_sent") !== (input.reason !== undefined)) {
    throw new HttpsError("invalid-argument",
      "A reason goes with not_sent, and only with not_sent.");
  }
  if (Date.parse(input.occurredAt) > Date.parse(now) + 5 * 60_000) {
    throw new HttpsError("invalid-argument",
      "A send can't be dated in the future.");
  }
  const ref = db.collection(OUTREACH_QUEUE).doc(input.draftId);
  const snap = await tx.get(ref);
  const entry = snap.data() as OutreachQueueEntry | undefined;
  if (!entry || entry.organizerId !== input.organizerId) {
    throw new HttpsError("not-found", "Outreach message not found.");
  }
  const holder = entry.state === "leased" &&
    entry.lease?.holderUid === principal.uid &&
    (entry.lease.holderClientId ?? null) === (principal.clientId ?? null);
  const employeeDecides = !principal.clientId && unconfirmed(entry, now);
  if (!entry.lease || !(holder || employeeDecides)) {
    throw new HttpsError("failed-precondition",
      "This message isn't leased to you. Ask for the next messages again.");
  }
  if (input.outcome === "send_again") {
    if (!employeeDecides) {
      throw new HttpsError("failed-precondition",
        "Only an employee can send a message again, once its sender's time " +
        "to report has run out.");
    }
    tx.update(ref, {state: "ready", lease: null, newThreadDate: null,
      revision: entry.revision + 1, updatedAt: now});
    return {message: {draftId: entry.draftId, organizerId: entry.organizerId,
      state: "ready", revision: entry.revision + 1}};
  }
  if (input.outcome === "not_sent") {
    tx.update(ref, {state: "not_sent", notSentReason: input.reason,
      newThreadDate: null, closedAt: now, closedBy: principal.uid,
      revision: entry.revision + 1, updatedAt: now});
    return {message: {draftId: entry.draftId, organizerId: entry.organizerId,
      state: "not_sent", revision: entry.revision + 1}};
  }
  const policy = await readPolicy(tx, db);
  const opportunityRef = db.collection("salesOpportunities")
    .doc(entry.opportunityId);
  const opportunitySnap = await tx.get(opportunityRef);
  const lease = entry.lease;
  const activityId =
    `activity-${sha(`${principal.uid}\u0000${input.requestId}`).slice(0, 24)}`;
  const followUpTaskId =
    `task-${sha(`outreach\u0000${entry.draftId}`).slice(0, 24)}`;
  const dueAt = new Date(Date.parse(input.occurredAt) +
    policy.followUpDays * DAY_MS).toISOString();
  const activity: SalesActivity = {schemaVersion: 1,
    classification: "sales_private", activityId,
    organizerId: entry.organizerId, opportunityId: entry.opportunityId,
    type: "outreach_sent_manual", channel: lease.channel,
    outcome: "actor_attested_sent", providerConfirmed: false,
    occurredAt: input.occurredAt, recordedAt: now,
    note: input.note ?? (holder ? "Sent from the outreach queue." :
      "Sent from the outreach queue. Its sender didn't report back, so an " +
      "employee checked and recorded it."),
    actorUid: principal.uid, draftId: entry.draftId,
    recipientType: lease.recipientType};
  const task: SalesTask = {schemaVersion: 1, classification: "sales_private",
    taskId: followUpTaskId, organizerId: entry.organizerId,
    contactId: entry.contactId, revision: 1, kind: "follow_up",
    title: "Follow up on outreach", dueAt, ownerUid: principal.uid,
    status: "open", createdAt: now, updatedAt: now, updatedBy: principal.uid};
  // Writes start here.
  tx.create(db.collection("salesActivities").doc(activityId), activity);
  tx.create(db.collection("salesTasks").doc(followUpTaskId), task);
  const current = opportunitySnap.data() as SalesOpportunity | undefined;
  let stage = current?.stage ?? null;
  if (current && current.organizerId === entry.organizerId &&
      (current.stage === "new_enquiry" ||
        current.stage === "ready_to_contact")) {
    const next: SalesOpportunity = {...current, stage: "contacted",
      nextStep: "Follow up on outreach", nextStepAt: dueAt,
      stageEnteredAt: now, revision: current.revision + 1, updatedAt: now,
      updatedBy: principal.uid};
    appendOpportunityStageHistory(tx, db, principal, current, next,
      input.requestId, null);
    tx.set(opportunityRef, next);
    stage = next.stage;
  }
  tx.update(ref, {state: "sent", sentAt: input.occurredAt, activityId,
    followUpTaskId, closedAt: now, closedBy: principal.uid,
    revision: entry.revision + 1, updatedAt: now});
  return {message: {draftId: entry.draftId, organizerId: entry.organizerId,
    state: "sent", revision: entry.revision + 1, activityId, followUpTaskId,
    followUpDueAt: dueAt, opportunityStage: stage}};
}

export interface OutreachPolicyInput {
  requestId: string;
  expectedRevision: number;
  policy: OutreachPolicy;
}

/** Owner-set private policy: the ramp and the follow-up delay. */
export async function saveOutreachPolicy(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore, principal: SalesPrincipal,
  input: OutreachPolicyInput, now: string,
): Promise<Record<string, unknown>> {
  const {policy} = input;
  try {
    localDate(new Date(now), policy.timeZone);
  } catch {
    throw new HttpsError("invalid-argument", "Unknown time zone.");
  }
  if (policy.startingDailyCap > policy.maximumDailyCap) {
    throw new HttpsError("invalid-argument",
      "The starting cap can't be above the maximum.");
  }
  const ref = db.collection(OUTREACH_POLICY.collection).doc(OUTREACH_POLICY.id);
  const snap = await tx.get(ref);
  const revision = Number(snap.data()?.revision ?? 0);
  if (revision !== input.expectedRevision) {
    throw new HttpsError("aborted",
      "The outreach policy changed since review.");
  }
  const document = {schemaVersion: 1, classification: "sales_private",
    outreach: policy, revision: revision + 1, updatedAt: now,
    updatedBy: principal.uid};
  tx.set(ref, document);
  return {policy: {...policy, revision: revision + 1, updatedAt: now}};
}

export interface OutreachTemplatesInput {
  requestId: string;
  expectedRevision: number;
  templates: OutreachTemplate[];
}

/** Owner-set template library. Changing or removing a template stops every
 * clause saved from it from counting as approved. */
export async function saveOutreachTemplates(
  tx: FirebaseFirestore.Transaction, db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal, input: OutreachTemplatesInput, now: string,
): Promise<Record<string, unknown>> {
  const ids = input.templates.map((template) => template.templateId);
  if (new Set(ids).size !== ids.length) {
    throw new HttpsError("invalid-argument",
      "Each template needs its own id.");
  }
  if (input.templates.some((template) => template.offer !== null &&
      template.kind !== "capability")) {
    throw new HttpsError("invalid-argument",
      "Only a capability template can name an offer.");
  }
  const ref = db.collection(OUTREACH_TEMPLATES.collection)
    .doc(OUTREACH_TEMPLATES.id);
  const snap = await tx.get(ref);
  const revision = Number(snap.data()?.revision ?? 0);
  if (revision !== input.expectedRevision) {
    throw new HttpsError("aborted", "The templates changed since review.");
  }
  const templates = input.templates.map((template) => ({
    templateId: template.templateId, kind: template.kind,
    text: template.text.trim(), offer: template.offer}));
  tx.set(ref, {schemaVersion: 1, classification: "sales_private", templates,
    revision: revision + 1, updatedAt: now, updatedBy: principal.uid});
  return {templates, revision: revision + 1, updatedAt: now};
}

/** The template library as stored, or none. */
export function readTemplates(data: FirebaseFirestore.DocumentData |
  undefined): {revision: number; updatedBy: string | null;
    templates: OutreachTemplate[]} | null {
  if (!data || data.classification !== "sales_private" ||
      !Array.isArray(data.templates)) {
    return null;
  }
  return {revision: Number(data.revision ?? 0),
    updatedBy: typeof data.updatedBy === "string" ? data.updatedBy : null,
    templates: data.templates as OutreachTemplate[]};
}

/** How many unreported messages the status lists for an employee. */
const UNCONFIRMED_LIST_LIMIT = 20;

/** Today's cap and usage, how many messages wait, and which went
 * unreported. */
export async function outreachStatus(db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal, now: string): Promise<Record<string, unknown>> {
  const snap = await db.collection(OUTREACH_POLICY.collection)
    .doc(OUTREACH_POLICY.id).get();
  const policy = snap.data()?.outreach as OutreachPolicy | undefined;
  const queue = db.collection(OUTREACH_QUEUE);
  const inState = async (state: "ready" | "leased", limit: number) =>
    (await queue.where("state", "==", state).limit(limit).get()).docs
      .map((doc) => doc.data() as OutreachQueueEntry)
      .filter((entry) => inScope(principal, entry.organizerId));
  const [ready, handedOut] = await Promise.all([
    inState("ready", SCAN_LIMIT), inState("leased", 1000)]);
  const waiting = ready.length;
  const unreported = handedOut.filter((entry) => unconfirmed(entry, now))
    .sort((a, b) => String(a.lease?.leasedAt)
      .localeCompare(String(b.lease?.leasedAt)));
  const leased = handedOut.length - unreported.length;
  // Employees decide these, so only they get the list; agents get the count.
  const unconfirmedMessages = {count: unreported.length,
    items: principal.clientId ? [] : await Promise.all(unreported
      .slice(0, UNCONFIRMED_LIST_LIMIT).map(async (entry) => {
        const organizer = (await db.collection("organizers")
          .doc(entry.organizerId).get()).data();
        return {draftId: entry.draftId, organizerId: entry.organizerId,
          organizerName: String(organizer?.name ?? ""),
          instagramHandle: entry.lease?.channel === "instagram_dm" &&
            typeof organizer?.instagramHandle === "string" ?
            organizer.instagramHandle : null,
          channel: entry.lease?.channel ?? null,
          leasedAt: entry.lease?.leasedAt ?? null};
      }))};
  // Which qualification policy is active, never its rules: enough to tell
  // whether one is set and which revision a save replaces.
  const rawQualification = (await db.collection("salesSettings")
    .doc("qualificationPolicy").get()).data();
  const qualification = rawQualification ? {
    policyId: rawQualification.policyId ?? null,
    version: rawQualification.version ?? null,
    policyHash: rawQualification.policyHash ?? null,
    revision: rawQualification.revision ?? 0,
    rules: Array.isArray(rawQualification.rules) ?
      rawQualification.rules.length : 0,
    holds: Array.isArray(rawQualification.holds) ?
      rawQualification.holds.length : 0,
  } : null;
  // Agents draft from these, so they read the text too.
  const library = readTemplates((await db.collection(
    OUTREACH_TEMPLATES.collection).doc(OUTREACH_TEMPLATES.id).get()).data());
  const templates = library ?
    {revision: library.revision, items: library.templates} : null;
  if (!policy) {
    return {policy: null, quota: null, waiting, leased,
      unconfirmed: unconfirmedMessages, qualification, templates};
  }
  const today = localDate(new Date(now), policy.timeZone);
  const cap = dailyNewThreadCap(policy, today);
  const used = (await queue.where("newThreadDate", "==", today).limit(1000)
    .get()).docs.map((doc) => doc.data() as OutreachQueueEntry)
    .filter(takesPlace).length;
  return {policy: {...policy, revision: snap.data()?.revision ?? 0},
    quota: {date: today, timeZone: policy.timeZone, cap, used,
      left: Math.max(0, cap - used)}, waiting, leased,
    unconfirmed: unconfirmedMessages, qualification, templates};
}
