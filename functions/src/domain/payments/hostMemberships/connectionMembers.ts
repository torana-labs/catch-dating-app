import {FieldPath, FieldValue} from "firebase-admin/firestore";
import type {HostMembershipDocument, OrganizerDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {validateHostMembershipDocument} from
  "../../../platform/generated/validators/hostMembershipDocument";
import {logHiddenCause} from "../../../platform/callables/hiddenCause";
import {notificationCopy} from "../../../platform/push/notificationCopy";
import {sendMessage, type SendToDevice} from
  "../../../platform/messaging/sendMessage";
import {createActivityForActiveUserIfAbsent} from
  "../../../platform/push/notifications";
import {HostMembershipProviderError,
  type HostMembershipBillingProvider} from "./billingProvider";
import {applySubscriptionSnapshot, collections, subscriptionIdOf} from
  "./membershipStore";
import {renewalTimeZoneFor} from "./renewals";
import {defaultHostMembershipRuntime, providerFor,
  type HostMembershipRuntime, type MembershipPaymentBinding} from "./runtime";

/**
 * These are charged until someone ends them: Razorpay renews them by itself,
 * or the member, or the host, can resume a pause at any time.
 */
const charged = ["active", "trialing", "past_due", "paused"];

/** One organizer's memberships that renew on one connected account. */
export interface ConnectionMembers {
  organizerId: string;
  connectionId: string;
}

function renewing(db: FirebaseFirestore.Firestore, of: ConnectionMembers,
  statuses: string[]): FirebaseFirestore.Query {
  return db.collection(collections.memberships)
    .where("organizerId", "==", of.organizerId)
    .where("payment.bindingId", "==", of.connectionId)
    .where("cancelAtPeriodEnd", "==", false)
    .where("status", "in", statuses);
}

/**
 * How many members are charged on a connection, now or once their pause ends.
 * Those already ending are not.
 */
export async function countChargedMembers(db: FirebaseFirestore.Firestore,
  of: ConnectionMembers): Promise<number> {
  return (await renewing(db, of, charged).count().get()).data().count;
}

/** The same question inside the transaction that disconnects the account. */
export async function hasChargedMembers(db: FirebaseFirestore.Firestore,
  tx: FirebaseFirestore.Transaction, of: ConnectionMembers):
  Promise<boolean> {
  return !(await tx.get(renewing(db, of, charged).limit(1))).empty;
}

const pageSize = 40;
const workers = 4;
/** Leaves the callable time to answer within its two minutes. */
const budgetMillis = 80_000;

/**
 * Ends every membership that renews on a connection, for a host who is about
 * to disconnect it. A member keeps what they have paid for: billing stops at
 * the end of the current period. Anyone else (a trial, a failed payment or a
 * pause) stops now, since Razorpay ends only a running period later. Someone
 * the host paused mid-period still keeps their benefits to its end.
 *
 * Each member is told once. A membership that could not be ended is left as
 * it is, and calling again tries only those.
 * @return {Promise<number>} How many could not be ended.
 */
export async function endConnectionMemberships(of: ConnectionMembers,
  runtime: HostMembershipRuntime = defaultHostMembershipRuntime,
  sendToDevice?: SendToDevice): Promise<number> {
  const db = runtime.db();
  const all = renewing(db, of, charged);
  const deadline = runtime.nowMillis() + budgetMillis;
  let provider: Promise<HostMembershipBillingProvider> | null = null;
  let cursor: string | null = null;
  while (runtime.nowMillis() < deadline) {
    const ordered: FirebaseFirestore.Query =
      all.orderBy(FieldPath.documentId()).limit(pageSize);
    const page: FirebaseFirestore.QuerySnapshot =
      await (cursor ? ordered.startAfter(cursor) : ordered).get();
    const queue = [...page.docs];
    await Promise.all(Array.from({length: workers}, async () => {
      for (let doc = queue.shift(); doc && runtime.nowMillis() < deadline;
        doc = queue.shift()) {
        try {
          const membership = doc.data();
          if (!validateHostMembershipDocument(membership)) {
            throw new Error("The membership record does not match.");
          }
          const payment = membership.payment!;
          const binding: MembershipPaymentBinding = {...payment};
          provider ??= providerFor(runtime, of.organizerId, binding);
          const ended = await endOne({db, runtime, binding, membership,
            membershipId: doc.id, provider: await provider});
          await tellMember(db, doc.id, subscriptionIdOf(membership), ended,
            sendToDevice);
        } catch (error) {
          logHiddenCause("ending a membership before disconnecting Razorpay",
            error);
        }
      }
    }));
    if (page.docs.length < pageSize) break;
    cursor = page.docs.at(-1)!.id;
  }
  const left = (await all.count().get()).data().count;
  if (left === 0) await closePaymentPages(of, runtime, deadline);
  return left;
}

/**
 * Nobody should start paying on an account that is being disconnected, so
 * open membership payment pages are cancelled too. A page that cannot be
 * cancelled does not hold the host up.
 */
async function closePaymentPages(of: ConnectionMembers,
  runtime: HostMembershipRuntime, deadline: number): Promise<void> {
  const db = runtime.db();
  const pages = await db.collection(collections.checkouts)
    .where("organizerId", "==", of.organizerId)
    .where("payment.bindingId", "==", of.connectionId)
    .where("state", "==", "open").limit(pageSize).get();
  for (const doc of pages.docs) {
    const {payment, providerSubscriptionId: id} = doc.data();
    if (typeof id !== "string") continue;
    if (runtime.nowMillis() >= deadline) break;
    try {
      const provider = await providerFor(runtime, of.organizerId, payment);
      // Someone who has just paid is a member, not an open page.
      if ((await provider.fetchSubscription(id)).status !== "created") continue;
      await provider.cancelImmediately(id);
      await db.runTransaction(async (tx) => {
        if ((await tx.get(doc.ref)).data()?.state !== "open") return;
        tx.update(doc.ref, {state: "failed",
          updatedAtMillis: runtime.nowMillis()});
      });
    } catch (error) {
      logHiddenCause("closing a membership payment page", error);
    }
  }
}

async function endOne(input: {
  db: FirebaseFirestore.Firestore;
  runtime: HostMembershipRuntime;
  binding: MembershipPaymentBinding;
  membership: HostMembershipDocument;
  membershipId: string;
  provider: HostMembershipBillingProvider;
}): Promise<HostMembershipDocument> {
  const {db, runtime, binding, membership, membershipId, provider} = input;
  const id = subscriptionIdOf(membership);
  const paidPeriod = membership.status === "active";
  let snapshot;
  try {
    snapshot = paidPeriod ? await provider.cancelAtPeriodEnd(id) :
      await provider.cancelImmediately(id);
  } catch (error) {
    // An earlier try may have ended it and lost the answer. Razorpay then
    // refuses to end it again, and says so when asked.
    if (!(error instanceof HostMembershipProviderError) ||
        error.disposition === "requestNotSent") throw error;
    snapshot = await provider.fetchSubscription(id);
    if (!["cancelled", "completed", "expired"].includes(snapshot.status)) {
      throw error;
    }
  }
  const nowMillis = runtime.nowMillis();
  const applied = await applySubscriptionSnapshot({db, snapshot,
    observedAtMillis: nowMillis, nowMillis, intent: "hostCancel",
    catchProject: runtime.catchProject(), expectedMembershipId: membershipId,
    deliveredBy: binding});
  const next = applied.membership;
  if (!next || next.status !== "expired" && !next.cancelAtPeriodEnd) {
    throw new Error("The ended membership was not saved.");
  }
  return next;
}

/** Once per membership and purchase, in Activity and on the phone. */
async function tellMember(db: FirebaseFirestore.Firestore,
  membershipId: string, subscriptionId: string,
  membership: HostMembershipDocument, sendToDevice?: SendToDevice): Promise<void> {
  const {uid, organizerId, planName} = membership;
  const organizer = (await db.collection("organizers").doc(organizerId).get())
    .data() as Partial<OrganizerDocument> | undefined;
  const organizerName = organizer?.name?.trim() || "your organizer";
  const end = membership.currentPeriodEndMillis;
  const copy = membership.status === "expired" || end === null ?
    notificationCopy("membershipEnded", {planName, organizerName}) :
    notificationCopy("membershipEnding", {planName, organizerName,
      endDate: new Intl.DateTimeFormat("en-GB", {day: "numeric",
        month: "long", year: "numeric",
        timeZone: renewalTimeZoneFor(membership.currency)})
        .format(new Date(end))});
  try {
    // Shown as news of the organizer, which every app version can open.
    const created = await createActivityForActiveUserIfAbsent(db, {
      id: `membershipEnding_${membershipId}_${subscriptionId}`,
      uid, type: "organizerUpdate", ...copy, organizerId,
      createdAt: FieldValue.serverTimestamp()});
    if (created !== "created") return;
    await sendMessage(db, {type: "membershipEnding", uid,
      content: {...copy, type: "organizerUpdate", organizerId}},
    sendToDevice);
  } catch (error) {
    // The membership has ended either way.
    logHiddenCause("telling a member that their membership ends", error);
  }
}
