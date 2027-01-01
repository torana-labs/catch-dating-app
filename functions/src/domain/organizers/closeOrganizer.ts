import {Timestamp} from "firebase-admin/firestore";
import {HttpsError, type CallableRequest} from
  "firebase-functions/v2/https";
import {requireAuth} from "../../platform/access/auth";
import {isOrganizerOwner, organizerManagerUserIds} from
  "../../platform/access/organizerHosts";
import {organizerIsClosed} from "../../platform/access/organizerClosed";
import {logHiddenCause} from "../../platform/callables/hiddenCause";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {requireDoc, validateCallableWithAjv} from
  "../../platform/callables/validation";
import {BRAND} from "../../platform/generated/brand";
import type {CloseOrganizerCallablePayload} from
  "../../platform/generated/closeOrganizerCallablePayload";
import type {OrganizerDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {validateCloseOrganizerCallablePayload} from
  "../../platform/generated/validators/closeOrganizerInput";
import {organizerPublicationPatch} from "./mutateOrganizer";

type Db = FirebaseFirestore.Firestore;
type Tx = FirebaseFirestore.Transaction;

/** Parts of closing that the payments context owns; the entry passes them. */
export interface CloseOrganizerSteps {
  /** How many members a payment account keeps charging. */
  countChargedMembers: (db: Db, organizerId: string) => Promise<number>;
  /** Reads, then gives the write that stops new and renewed memberships. */
  prepareStopMemberships: (db: Db, tx: Tx, organizerId: string,
    nowMillis: number) => Promise<() => void>;
  /** Ends the plan the organizer pays us for, when it has one. */
  endBillingPlan: (organizerId: string, ownerUid: string) => Promise<void>;
}

/** What keeps an organizer open: people who are still owed something. */
interface OpenBusiness {
  events: number;
  members: number;
}

const counted = (count: number, one: string) =>
  `${count} ${one}${count === 1 ? "" : "s"}`;

/** Published events that have not ended. A private draft has no guests. */
function openEvents(db: Db, organizerId: string, nowMillis: number) {
  return db.collection("events").where("organizerId", "==", organizerId)
    .where("publicationState", "==", "published")
    .where("status", "==", "active")
    .where("endTime", ">", Timestamp.fromMillis(nowMillis));
}

async function openBusiness(db: Db, organizerId: string, nowMillis: number,
  steps: CloseOrganizerSteps): Promise<OpenBusiness> {
  const [events, members] = await Promise.all([
    openEvents(db, organizerId, nowMillis).count().get(),
    steps.countChargedMembers(db, organizerId),
  ]);
  return {events: events.data().count, members};
}

/** What to do first, or null when nothing is open. */
function firstStep({events, members}: OpenBusiness): string | null {
  if (events > 0) {
    return `Cancel ${events === 1 ? "its upcoming event" :
      `its ${events} upcoming events`} first`;
  }
  return members > 0 ?
    `End the memberships of its ${counted(members, "member")} first` : null;
}

/**
 * Closes an organizer: its page goes offline and it takes no new bookings,
 * form answers, members or money. Nobody is cancelled by closing. Upcoming
 * events and memberships that keep charging must be ended first, in the ways
 * that tell and refund people. Every record stays, refunds still work, a
 * bill to us stays due, and the team can still read it. Closing a closed
 * organizer changes nothing.
 */
export async function closeOrganizer(input: {
  db: Db; organizerId: string; ownerUid: string; nowMillis: number;
}, steps: CloseOrganizerSteps): Promise<void> {
  const {db, organizerId, ownerUid, nowMillis} = input;
  const ref = db.collection("organizers").doc(organizerId);
  const before = requireDoc<OrganizerDocument>(await ref.get(),
    "OrganizerDocument");
  assertOwner(before, ownerUid);
  if (organizerIsClosed(before)) return;
  const first = firstStep(await openBusiness(db, organizerId, nowMillis,
    steps));
  if (first) {
    throw new HttpsError("failed-precondition",
      `${first}, then you can close ${before.name}.`,
      {reason: "organizerHasOpenBusiness"});
  }
  await steps.endBillingPlan(organizerId, ownerUid);
  await db.runTransaction(async (tx) => {
    const [snap, event] = await Promise.all([tx.get(ref),
      tx.get(openEvents(db, organizerId, nowMillis).limit(1))]);
    const organizer = requireDoc<OrganizerDocument>(snap,
      "OrganizerDocument");
    assertOwner(organizer, ownerUid);
    if (organizerIsClosed(organizer)) return;
    if (!event.empty) {
      throw new HttpsError("aborted",
        "An event was published just now. Try again.");
    }
    const stopMemberships = await steps.prepareStopMemberships(db, tx,
      organizerId, nowMillis);
    stopMemberships();
    const publication = organizerPublicationPatch(false);
    tx.update(ref, {status: "archived", archived: true,
      archivedAt: Timestamp.fromMillis(nowMillis),
      archiveReason: "closedByOwner",
      // An organizer without a page has nothing to take offline.
      ...(organizer.publicPage ? publication :
        {appVisibility: publication.appVisibility})});
  });
}

function assertOwner(organizer: OrganizerDocument, uid: string): void {
  if (!isOrganizerOwner(organizer, uid)) {
    throw new HttpsError("permission-denied",
      "Only the organizer's owner can close it.");
  }
}

interface CloseOrganizerDeps {
  db: () => Db;
  now: () => number;
  checkRateLimit: typeof checkRateLimit;
  steps: CloseOrganizerSteps;
}

export async function closeOrganizerHandler(
  request: CallableRequest<unknown>, deps: CloseOrganizerDeps):
  Promise<{closed: true}> {
  const uid = requireAuth(request);
  const {organizerId} = validateCallableWithAjv<
    CloseOrganizerCallablePayload>(request,
      validateCloseOrganizerCallablePayload);
  const db = deps.db();
  await deps.checkRateLimit(db, uid, "closeOrganizer", {
    maxRequests: 10, windowMs: 60 * 1000});
  if ((await db.collection("deletedUsers").doc(uid).get()).exists) {
    throw new HttpsError("failed-precondition",
      "This account cannot manage organizers.");
  }
  await closeOrganizer({db, organizerId, ownerUid: uid,
    nowMillis: deps.now()}, deps.steps);
  return {closed: true};
}

/** The open organizers an account owns, in id order. */
async function ownedOpenOrganizers(db: Db, uid: string):
  Promise<Array<{id: string; organizer: OrganizerDocument}>> {
  const organizers = db.collection("organizers");
  const groups = await Promise.all([
    organizers.where("ownerUserId", "==", uid).get(),
    organizers.where("hostUserId", "==", uid).get(),
  ]);
  const byId = new Map(groups.flatMap((group) => group.docs.map((doc) =>
    [doc.id, doc.data() as OrganizerDocument] as const)));
  return [...byId].filter(([, organizer]) =>
    isOrganizerOwner(organizer, uid) && !organizerIsClosed(organizer))
    .sort(([a], [b]) => a < b ? -1 : 1)
    .map(([id, organizer]) => ({id, organizer}));
}

/** What deleting this account means for the organizers it owns. */
export interface OwnedOrganizersReview {
  /** Why the deletion has to wait, or null. */
  refusal: {message: string; organizerId: string} | null;
  /** Organizers that deleting closes, by name. */
  closes: string[];
}

/**
 * With a team there is someone to hand an organizer to. Alone, its owner has
 * to act only while guests or members are owed something; otherwise deleting
 * closes the organizer itself (closeOwnedOrganizers).
 *
 * A deletion under way passes: that account can no longer hand anything over.
 */
export async function reviewOwnedOrganizers(input: {
  db: Db; uid: string; nowMillis: number;
}, steps: CloseOrganizerSteps): Promise<OwnedOrganizersReview> {
  const {db, uid, nowMillis} = input;
  const closes: string[] = [];
  if ((await db.collection("deletedUsers").doc(uid).get()).exists) {
    return {refusal: null, closes};
  }
  for (const {id, organizer} of await ownedOpenOrganizers(db, uid)) {
    const {events, members} = await openBusiness(db, id, nowMillis, steps);
    const open = [
      ...(events > 0 ? [counted(events, "upcoming event")] : []),
      ...(members > 0 ?
        [`${counted(members, "member")} still being charged`] : []),
    ].join(" and ");
    if (!open && !organizerManagerUserIds(organizer)
      .some((host) => host !== uid)) {
      closes.push(organizer.name);
      continue;
    }
    return {closes, refusal: {organizerId: id, message:
      `You own ${organizer.name}${open ? `, which has ${open}` : ""}. In ` +
      `${BRAND.stores.hostAppName}, hand it to someone on your team or ` +
      "close it. Then you can delete your account."}};
  }
  return {refusal: null, closes};
}

/**
 * Asks an owner to settle their organizers before they delete their account.
 *
 * Only the person's own request asks this. Deletion itself never stops for
 * it, so staff can still delete an account for a privacy request.
 */
export async function assertOwnerMayDeleteAccount(input: {
  db: Db; uid: string; nowMillis: number;
}, steps: CloseOrganizerSteps): Promise<void> {
  const {refusal} = await reviewOwnedOrganizers(input, steps);
  if (refusal) {
    throw new HttpsError("failed-precondition", refusal.message,
      {reason: "ownsOrganizer", organizerId: refusal.organizerId});
  }
}

/** What an app shows before it asks someone to confirm their deletion. */
export interface AccountDeletionPreview {
  refusal: string | null;
  closesOrganizers: string[];
}

/**
 * Tells the app, before it asks, whether deleting would be refused and which
 * organizers it would close. It changes nothing, and the deletion checks
 * again. It is a call of its own, so a server without it can only answer
 * that it does not exist.
 */
export async function previewAccountDeletionHandler(
  request: CallableRequest<unknown>, deps: CloseOrganizerDeps):
  Promise<AccountDeletionPreview> {
  const uid = requireAuth(request);
  const db = deps.db();
  await deps.checkRateLimit(db, uid, "previewAccountDeletion", {
    maxRequests: 30, windowMs: 60 * 60 * 1000});
  const {refusal, closes} = await reviewOwnedOrganizers({db, uid,
    nowMillis: deps.now()}, deps.steps);
  return {refusal: refusal?.message ?? null,
    closesOrganizers: refusal ? [] : closes};
}

/**
 * Closes the organizers that lose their last person with this account. One
 * with a team, or with guests or members still to settle, stays open as it
 * is: only a deletion by staff meets those.
 */
export async function closeOwnedOrganizers(input: {
  db: Db; uid: string; nowMillis: number;
}, steps: CloseOrganizerSteps): Promise<void> {
  const {db, uid, nowMillis} = input;
  for (const {id, organizer} of await ownedOpenOrganizers(db, uid)) {
    if (organizerManagerUserIds(organizer).some((host) => host !== uid)) {
      continue;
    }
    try {
      await closeOrganizer({db, organizerId: id, ownerUid: uid, nowMillis},
        steps);
    } catch (error) {
      logHiddenCause("closing an organizer whose owner deletes their account",
        error);
    }
  }
}
