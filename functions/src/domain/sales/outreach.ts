import {createHash} from "node:crypto";
import {HttpsError} from "firebase-functions/v2/https";
import {
  checkListingSuppression,
  suppressionModule,
  type SuppressionCheck,
  type SuppressionReader,
} from "../../platform/listingSuppressions/registry";
import {serverVersion} from "../../platform/agentAccess/mcp";
import {foundingPlacesByCity, foundingPlacesOpen} from "./foundingOffer";
import {draftTrackedLink, linkMatches, trackedOutreachMessage} from
  "./outreachLinks";
import {PRIVACY_RESTRICTIONS} from "./salesPrivacy/model";
import {evaluateQualification, evidenceRules} from "./qualificationPolicy";
import {salesError} from "./errors";
import {outreachWording, sameHandle} from "./outreachApprovals";
import {salesRelationshipId} from "./records";
import {opensNewConversation, prepareSentMessage, readMessageHistory} from
  "./sentMessages";
import {hasCurrentDraftContact} from "./suppression";
import type {SalesActivity, SalesPrincipal} from "./types";
import {readRecord, readRecordIfAny, readRecords} from
  "../../platform/records/checkedReads";
import {validateOrganizerSalesAccountDocument} from
  "../../platform/generated/validators/organizerSalesAccountDocument";
import {validateSalesOutreachQueueEntryDocument} from
  "../../platform/generated/validators/salesOutreachQueueEntryDocument";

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
  /**
   * The organizer's Instagram handle the approver saw, for a direct message.
   * Absent for other channels and for messages approved before it was kept.
   */
  recipientHandle?: string | null;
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
  const keys = module.suppressionKeysForCheck({names: organizer.name,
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
trackedLink: {linkId: string; url: string} | null = null,
recipientHandle: string | null = null): OutreachQueueEntry {
  return {schemaVersion: 1, classification: "sales_private",
    draftId: draft.draftId, organizerId: draft.organizerId,
    contactId: draft.contactId, opportunityId: draft.opportunityId,
    draftChannel: draft.channel, contentHash: draft.contentHash,
    foundingOffer, state: "ready", revision: 1, readyAt: now, lease: null,
    newThreadDate: null, sentAt: null, activityId: null,
    followUpTaskId: null, notSentReason: null, closedAt: null,
    closedBy: null, updatedAt: now,
    ...(draft.channel === "message" ? {recipientHandle} : {}),
    // contentHash covers the text; this pins the link approved beside it.
    ...(trackedLink ? {trackedLink: {linkId: trackedLink.linkId,
      url: trackedLink.url}} : {})};
}

/** The private outreach policy, or null before the Owner sets one. */
export async function outreachPolicy(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore): Promise<OutreachPolicy | null> {
  const snap = await tx.get(db.collection(OUTREACH_POLICY.collection)
    .doc(OUTREACH_POLICY.id));
  const policy = snap.data()?.outreach as OutreachPolicy | undefined;
  return snap.exists && snap.data()?.classification === "sales_private" &&
    policy ? policy : null;
}

async function readPolicy(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore): Promise<OutreachPolicy> {
  const policy = await outreachPolicy(tx, db);
  if (!policy) {
    throw salesError("failed-precondition", "policy_not_set",
      "The outreach policy isn't set, so no messages are handed out.",
      EMPTY_REMEDIES.policy_not_set);
  }
  return policy;
}

/** New conversations a day already has: queue messages and logged ones. */
async function conversationsOn(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore, date: string): Promise<number> {
  const [queued, logged] = await Promise.all([
    tx.get(db.collection(OUTREACH_QUEUE).where("newThreadDate", "==", date)
      .limit(1000)),
    tx.get(db.collection("salesActivities")
      .where("newConversationDate", "==", date).limit(1000)),
  ]);
  return queued.docs.map((doc) => readRecord(doc,
    validateSalesOutreachQueueEntryDocument))
    .filter(takesPlace).length + logged.docs.length;
}

/** Why a waiting message is held back, and who can clear it. */
export const HELD_REMEDIES: Record<string, string> = {
  privacy_restricted: "This organizer asked us not to use their data. " +
    "Don't contact them.",
  account_unavailable: "The host is archived. An employee reopens it in " +
    "Sales, or rejects the message.",
  account_suppressed: "The host is on hold or marked do not contact. Only " +
    "an employee can lift that.",
  identity_review: "The host may be a duplicate. An employee settles which " +
    "one it is.",
  draft_changed: "The text no longer matches what was approved. Draft it " +
    "again and have it approved.",
  recipient_changed: "The organizer's Instagram handle changed after " +
    "approval. Draft it again, so the new recipient is approved.",
  qualification_expired: "The evidence is out of date. Propose newer " +
    "evidence, and an employee qualifies the host again.",
  founding_places_gone: "The founding offer is used up in this market. " +
    "Draft a message without it.",
  contact_not_reviewed: "The person on the draft needs a current review by " +
    "an employee.",
  no_recipient: "The host has no public address for this channel. Propose " +
    "their Instagram handle as identity evidence.",
  endpoint_hidden: "Email messages go out from Admin, because an assistant " +
    "can't read the address.",
  listing_suppressed: "This organizer is on the do-not-contact list. Don't " +
    "contact them.",
  suppression_check_unavailable: "The do-not-contact list couldn't be " +
    "checked. Try again in a few minutes.",
  daily_cap_reached: "Today's new conversations are used up. More open " +
    "tomorrow; follow-ups can still go out.",
};

/** Why there is nothing to hand out, and what to do about it. */
export const EMPTY_REMEDIES = {
  policy_not_set: "The Owner sets the daily limit in Admin, at Settings " +
    "→ Sales.",
  report_in_hand: "Report each message you have in hand with " +
    "outreach.confirm, then ask for more.",
  waiting_held: "Every approved message is held back. The counts by reason " +
    "say what clears each one.",
  awaiting_approval: "Drafts are waiting for approval in Admin, at Sales → " +
    "Messages.",
  drafts_rejected: "Read why with drafting.drafts, then draft again.",
  nothing_drafted: "Find a host with hosts.search and prepare its first " +
    "message with outreach.propose. It says what is missing.",
} as const;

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
  principal.queueWide === true || principal.allHosts === true ||
  !Array.isArray(principal.organizerIds) ||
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

/** One queue message as its sender gets it. */
function messageItem(entry: OutreachQueueEntry,
  stored: FirebaseFirestore.DocumentData | undefined, name: string,
  recipient: Record<string, unknown>, newThread: boolean):
  Record<string, unknown> {
  const wording = outreachWording(stored);
  const link = draftTrackedLink(stored);
  // `text` is what to send, link included; contentHash covers
  // `approvedText`, and the queue entry pins the link approved with it.
  return {draftId: entry.draftId, organizerId: entry.organizerId,
    organizerName: name, opportunityId: entry.opportunityId, ...recipient,
    subject: wording?.subject ?? null,
    text: trackedOutreachMessage(wording?.text ?? "", link),
    approvedText: wording?.text ?? "", link: link?.url ?? null,
    contentHash: entry.contentHash, newThread};
}

/** The queue still holds exactly what was approved. */
function approvalHolds(entry: OutreachQueueEntry,
  stored: FirebaseFirestore.DocumentData | undefined): boolean {
  return stored?.status === "approved" &&
    stored.organizerId === entry.organizerId &&
    outreachWording(stored)?.contentHash === entry.contentHash &&
    linkMatches(draftTrackedLink(stored), entry.trackedLink) &&
    (!entry.trackedLink ||
      draftTrackedLink(stored)?.url === entry.trackedLink.url);
}

/**
 * Whether each approved message may go out now, and to whom. Reads only, so
 * outreach.next can decide before it writes and outreach.status can say why
 * nothing is ready.
 */
async function assessCandidates(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore, principal: SalesPrincipal,
  candidates: Candidate[], today: string, now: string,
  suppression: OutreachSuppressionCheck | null): Promise<void> {
  const reader = tx as unknown as SuppressionReader;
  const qualificationPolicy = candidates.length ? (await tx.get(db
    .collection("salesSettings").doc("qualificationPolicy"))).data() : null;
  for (const candidate of candidates) {
    const {entry} = candidate;
    const [account, draft, organizer, relationship, privacy, history,
      evidence] = await Promise.all([
      tx.get(db.collection("organizerSalesAccounts").doc(entry.organizerId)),
      tx.get(db.collection("salesOutreachDrafts").doc(entry.draftId)),
      tx.get(db.collection("organizers").doc(entry.organizerId)),
      tx.get(db.collection("salesContactRelationships")
        .doc(salesRelationshipId(entry.organizerId, entry.contactId))),
      tx.get(db.collection(PRIVACY_RESTRICTIONS).doc(entry.organizerId)),
      readMessageHistory(tx, db, entry.organizerId),
      tx.get(db.collection("salesEvidence")
        .where("organizerId", "==", entry.organizerId).limit(51)),
    ]);
    const accountData = account.data();
    const stored = draft.data();
    const name = String(organizer.data()?.name ?? "");
    const handle = typeof organizer.data()?.instagramHandle === "string" &&
      organizer.data()?.instagramHandle ?
      String(organizer.data()?.instagramHandle) : null;
    if (privacy.exists) candidate.held = "privacy_restricted";
    else if (!account.exists || accountData?.researchStatus === "archived") {
      candidate.held = "account_unavailable";
    } else if (accountData?.suppressionStatus !== "clear") {
      candidate.held = "account_suppressed";
    } else if (accountData?.duplicateReviewRequired) {
      candidate.held = "identity_review";
    } else if (!approvalHolds(entry, stored)) {
      candidate.held = "draft_changed";
    } else if (handle && entry.recipientHandle !== undefined &&
        !sameHandle(entry.recipientHandle, handle)) {
      candidate.held = "recipient_changed";
    } else if (!qualifiedNow(qualificationPolicy, accountData,
      entry.organizerId, evidence.docs.map((doc) => doc.data()), now)) {
      candidate.held = "qualification_expired";
    } else if (entry.foundingOffer &&
        !await foundingPlacesOpen(tx, db, organizer.data(), now)) {
      candidate.held = "founding_places_gone";
    } else if (!await hasCurrentDraftContact(db, entry.organizerId,
      entry.contactId, now, tx,
      entry.draftChannel === "message" ? handle : null)) {
      candidate.held = "contact_not_reviewed";
    }
    if (candidate.held) continue;
    let recipient: Record<string, unknown> | null = null;
    if (entry.draftChannel === "message" && handle) {
      recipient = {channel: "instagram_dm", recipientType: "organizer_account",
        instagramHandle: handle};
    } else if (entry.draftChannel === "email") {
      if (principal.readEndpoints === false) {
        candidate.held = "endpoint_hidden";
        continue;
      }
      const email = emailOf(relationship.data());
      if (email) recipient = {channel: "email", recipientType: "person", email};
    }
    if (!recipient) {
      candidate.held = "no_recipient";
      continue;
    }
    const check = suppression ? await suppression(reader, db,
      {name, instagramHandle: handle}) : null;
    if (check && check.state !== "clear") {
      candidate.held = check.state === "suppressed" ?
        "listing_suppressed" : "suppression_check_unavailable";
      continue;
    }
    candidate.newThread = opensNewConversation(history, today);
    candidate.item = messageItem(entry, stored, name, recipient,
      candidate.newThread);
  }
}

function emailOf(relationship: FirebaseFirestore.DocumentData | undefined):
  string | null {
  return (relationship?.endpoints as Array<{kind: string; value: string}> |
    undefined)?.find((endpoint) => endpoint.kind === "email")?.value ?? null;
}

/** The oldest waiting message of each host with none in hand. */
function firstPerHost(entries: OutreachQueueEntry[],
  busy: ReadonlySet<string>): Candidate[] {
  const seen = new Set<string>();
  return [...entries].sort((a, b) => a.readyAt.localeCompare(b.readyAt) ||
      a.draftId.localeCompare(b.draftId))
    .filter((entry) => {
      if (busy.has(entry.organizerId) || seen.has(entry.organizerId)) {
        return false;
      }
      seen.add(entry.organizerId);
      return true;
    }).map((entry) => ({entry}));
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
    conversationsOn(tx, db, today),
  ]);
  let used = counted;
  // One message per organizer at a time; an unreported one still counts.
  const candidates = firstPerHost(readRecords(ready.docs,
    validateSalesOutreachQueueEntryDocument).map(({data}) => data)
    .filter((entry) => inScope(principal, entry.organizerId) &&
      (!input.channel || entry.draftChannel === input.channel)),
  new Set(leased.docs.map((doc) =>
    readRecord(doc, validateSalesOutreachQueueEntryDocument).organizerId)))
    .slice(0, Math.min(input.limit * 4, 40));
  // Every read happens before any write.
  await assessCandidates(tx, db, principal, candidates, today, now,
    suppression);

  const expiresAt = new Date(Date.parse(now) + LEASE_MINUTES * 60_000)
    .toISOString();
  const items: Record<string, unknown>[] = [];
  const held: Array<{draftId: string; organizerId: string; reason: string;
    remedy: string}> = [];
  const hold = (entry: OutreachQueueEntry, reason: string) => held.push({
    draftId: entry.draftId, organizerId: entry.organizerId, reason,
    remedy: HELD_REMEDIES[reason] ?? ""});
  for (const candidate of candidates) {
    const {entry} = candidate;
    if (candidate.held) {
      hold(entry, candidate.held);
      continue;
    }
    if (items.length >= input.limit || !candidate.item) continue;
    if (candidate.newThread && used >= cap) {
      hold(entry, "daily_cap_reached");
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
  const entry = readRecordIfAny(snap, validateSalesOutreachQueueEntryDocument);
  if (!entry || entry.organizerId !== input.organizerId) {
    throw new HttpsError("not-found", "Outreach message not found.");
  }
  const holder = entry.state === "leased" &&
    entry.lease?.holderUid === principal.uid &&
    (entry.lease.holderClientId ?? null) === (principal.clientId ?? null);
  const employeeDecides = !principal.clientId && unconfirmed(entry, now);
  if (!entry.lease || !(holder || employeeDecides)) {
    throw salesError("failed-precondition", "message_not_in_hand",
      "This message isn't leased to you. Ask for the next messages again.",
      "Call outreach.status to see the messages you have in hand.");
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
  const [accountSnap, history] = await Promise.all([
    tx.get(db.collection("organizerSalesAccounts").doc(entry.organizerId)),
    readMessageHistory(tx, db, entry.organizerId)]);
  const account = readRecordIfAny(accountSnap,
    validateOrganizerSalesAccountDocument);
  if (!account) throw new HttpsError("not-found", "Sales account not found.");
  const lease = entry.lease;
  const activityId =
    `activity-${sha(`${principal.uid}\u0000${input.requestId}`).slice(0, 24)}`;
  const effects = await prepareSentMessage(tx, db, principal, {account,
    history, activityId, requestId: input.requestId,
    occurredAt: input.occurredAt, now, opportunityId: entry.opportunityId,
    contactId: entry.contactId, followUpDays: policy.followUpDays,
    followUpTaskId:
      `task-${sha(`outreach\u0000${entry.draftId}`).slice(0, 24)}`});
  const {followUpTaskId} = effects;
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
    recipientType: lease.recipientType,
    ...(followUpTaskId ? {followUpTaskId} : {})};
  // Writes start here.
  tx.create(db.collection("salesActivities").doc(activityId), activity);
  effects.apply();
  tx.update(ref, {state: "sent", sentAt: input.occurredAt, activityId,
    followUpTaskId, closedAt: now, closedBy: principal.uid,
    revision: entry.revision + 1, updatedAt: now});
  return {message: {draftId: entry.draftId, organizerId: entry.organizerId,
    state: "sent", revision: entry.revision + 1, activityId, followUpTaskId,
    followUpDueAt: effects.followUpDueAt,
    opportunityStage: effects.opportunityStage}};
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
  if (input.templates.some((template) =>
    /[{}]/u.test(template.text.replaceAll(CITY, "")))) {
    throw new HttpsError("invalid-argument",
      `A template can only fill in ${CITY}. Remove the other braces.`);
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

/** Where a template names the host's own city. */
const CITY = "{city}";

/**
 * A template's words for one host, or null when it names a city and the host
 * has none. Every check that a clause repeats its template compares these.
 */
export function templateWords(words: string,
  organizer: Record<string, unknown> | undefined): string | null {
  if (!words.includes(CITY)) return words;
  const city = typeof organizer?.cityName === "string" ?
    organizer.cityName.trim() : "";
  return city ? words.replaceAll(CITY, city) : null;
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

/** How many waiting messages the status checks for a reason to hold them. */
const ASSESS_LIMIT = 20;

export interface OutreachBlocker {
  reason: string;
  count: number;
  remedy: string;
}

/**
 * The messages the caller took and hasn't reported. While the lease lives
 * they come with their exact text, so a refreshed page or a restarted
 * assistant picks up where it left off. After it ends the text is gone: the
 * message may already be sent, so it is reported, never sent again.
 */
async function messagesInHand(db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal, handedOut: OutreachQueueEntry[], now: string):
  Promise<Record<string, unknown>[]> {
  const own = handedOut.filter((entry) =>
    entry.lease?.holderUid === principal.uid &&
    (entry.lease.holderClientId ?? null) === (principal.clientId ?? null));
  // Status also comes with the permission to draft. Whoever may no longer send
  // gets no message to send, nor its link.
  const maySend = principal.allowedActions?.includes("outreach.next") ?? true;
  const items = await Promise.all(own.map(async (entry) => {
    const [draft, organizer, relationship] = await Promise.all([
      db.collection("salesOutreachDrafts").doc(entry.draftId).get(),
      db.collection("organizers").doc(entry.organizerId).get(),
      db.collection("salesContactRelationships")
        .doc(salesRelationshipId(entry.organizerId, entry.contactId)).get(),
    ]);
    const name = String(organizer.data()?.name ?? "");
    const {lease} = entry;
    if (!lease) return null;
    const reportable = {draftId: entry.draftId,
      organizerId: entry.organizerId, organizerName: name,
      channel: lease.channel, leasedAt: lease.leasedAt,
      leaseExpiresAt: lease.expiresAt};
    if (!maySend || !liveLease(entry, now) ||
        !approvalHolds(entry, draft.data())) {
      return {...reportable, leaseExpired: true};
    }
    const recipient = lease.channel === "instagram_dm" ?
      {instagramHandle: entry.recipientHandle ??
        organizer.data()?.instagramHandle ?? null} :
      principal.readEndpoints === false ? {} :
        {email: emailOf(relationship.data())};
    return {...messageItem(entry, draft.data(), name, {...recipient,
      channel: lease.channel, recipientType: lease.recipientType},
    lease.newThread), ...reportable, leaseExpired: false};
  }));
  return items.filter((item) => item !== null);
}

/** How many drafts wait for approval, and how many came back rejected. */
/** First messages waiting whole (salesIntelligence/outreachProposals.ts). */
async function waitingProposals(db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal): Promise<number> {
  const found = await db.collection("salesOutreachProposals")
    .where("status", "in", ["pending", "approving"]).limit(SCAN_LIMIT).get();
  return found.docs.filter((doc) =>
    inScope(principal, String(doc.data().organizerId))).length;
}

async function draftCounts(db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal): Promise<{pending: number; rejected: number}> {
  const count = async (status: string) => (await db
    .collection("salesOutreachDrafts").where("status", "==", status)
    .limit(SCAN_LIMIT).get()).docs.map((doc) => doc.data())
    .filter((draft) => !draft.participantScope &&
      inScope(principal, String(draft.organizerId))).length;
  const [pending, rejected, proposed] = await Promise.all([
    count("pending_review"), count("rejected"),
    waitingProposals(db, principal)]);
  return {pending: pending + proposed, rejected};
}

/**
 * Today's cap and usage, how many messages wait, what the caller has in
 * hand, which messages went unreported, and, when nothing can go out, why
 * and what to do next.
 */
export async function outreachStatus(db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal, now: string,
  suppression: OutreachSuppressionCheck = checkOrganizerSuppression,
): Promise<Record<string, unknown>> {
  const snap = await db.collection(OUTREACH_POLICY.collection)
    .doc(OUTREACH_POLICY.id).get();
  const policy = snap.data()?.outreach as OutreachPolicy | undefined;
  const queue = db.collection(OUTREACH_QUEUE);
  const inState = async (state: "ready" | "leased", limit: number) =>
    readRecords((await queue.where("state", "==", state).limit(limit).get()).docs,
      validateSalesOutreachQueueEntryDocument)
      .map(({data}) => data)
      .filter((entry) => inScope(principal, entry.organizerId));
  const [ready, handedOut, drafts] = await Promise.all([
    inState("ready", SCAN_LIMIT), inState("leased", 1000),
    draftCounts(db, principal)]);
  const waiting = ready.length;
  const unreported = handedOut.filter((entry) => unconfirmed(entry, now))
    .sort((a, b) => String(a.lease?.leasedAt)
      .localeCompare(String(b.lease?.leasedAt)));
  const leased = handedOut.length - unreported.length;
  const inHand = await messagesInHand(db, principal, handedOut, now);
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
  // Which qualification policy is active: enough to tell whether one is set
  // and which revision a save replaces. Whoever prepares messages also reads
  // what evidence it asks for (evidenceRules).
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
  const prepares = !principal.clientId || !!principal.allowedActions
    ?.some((action) => ["outreach.propose", "evidence.propose"]
      .includes(action));
  const shared = {waiting, leased, inHand, drafts,
    unconfirmed: unconfirmedMessages, qualification, templates,
    evidenceRules: prepares ? evidenceRules(rawQualification) : null,
    foundingPlaces: await foundingPlacesByCity(db, now),
    // Cloud Run names each deploy, so a report can say which one answered.
    server: {version: serverVersion()},
    ...(principal.clientId ? {connection: {clientId: principal.clientId,
      actions: principal.allowedActions ?? [],
      hosts: principal.allHosts ? "all" : principal.organizerIds ?? []}} :
      {})};
  if (!policy) {
    return {policy: null, quota: null, ...shared, sendable: 0, blockers: [],
      next: nextStep("policy_not_set")};
  }
  const today = localDate(new Date(now), policy.timeZone);
  const cap = dailyNewThreadCap(policy, today);
  // The Admin callable has no do-not-contact key, so only the assistant door
  // checks that list here. outreach.next checks it for everyone.
  const {used, sendable, blockers} = await db.runTransaction(async (tx) => {
    const counted = await conversationsOn(tx, db, today);
    const busy = new Set(handedOut.map((entry) => entry.organizerId));
    const candidates = firstPerHost(ready, busy).slice(0, ASSESS_LIMIT);
    await assessCandidates(tx, db, principal, candidates, today, now,
      principal.clientId ? suppression : null);
    let left = Math.max(0, cap - counted);
    let free = 0;
    const reasons = new Map<string, number>();
    for (const candidate of candidates) {
      const reason = candidate.held ??
        (candidate.newThread && left-- <= 0 ? "daily_cap_reached" : null);
      if (reason) reasons.set(reason, (reasons.get(reason) ?? 0) + 1);
      else free++;
    }
    return {used: counted, sendable: free,
      blockers: [...reasons].map(([reason, count]): OutreachBlocker =>
        ({reason, count, remedy: HELD_REMEDIES[reason] ?? ""}))
        .sort((a, b) => b.count - a.count)};
  });
  return {policy: {...policy, revision: snap.data()?.revision ?? 0},
    quota: {date: today, timeZone: policy.timeZone, cap, used,
      left: Math.max(0, cap - used)}, ...shared, sendable, blockers,
    next: sendable ? null : nextStep(
      inHand.length ? "report_in_hand" :
        drafts.pending ? "awaiting_approval" :
          blockers.length ? "waiting_held" :
            drafts.rejected ? "drafts_rejected" : "nothing_drafted")};
}

function nextStep(reason: keyof typeof EMPTY_REMEDIES) {
  return {reason, remedy: EMPTY_REMEDIES[reason]};
}
