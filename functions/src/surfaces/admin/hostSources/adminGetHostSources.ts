import * as admin from "firebase-admin";
import {HttpsError} from "firebase-functions/v2/https";
import {organizerBillsCollection} from
  "../../../domain/payments/money/organizerBills";
import {draftClaimed} from "../../../domain/organizers/tryItWorkspaceClaim";
import {billed} from "../../../domain/payments/growth/growthReadModel";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import type {
  OrganizerBillDocument,
  SalesInboundIntentsDocument,
  TryItWorkspaceDocument,
  WalkthroughBookingDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import type {AdminGetHostSourcesCallablePayload as Payload} from
  "../../../platform/generated/adminGetHostSourcesCallablePayload";
import type {AdminGetHostSourcesCallableResponse as Result} from
  "../../../platform/generated/adminGetHostSourcesCallableResponse";
import {validateAdminGetHostSourcesCallablePayload} from
  "../../../platform/generated/validators/adminGetHostSourcesInput";
import {validateAdminGetHostSourcesCallableResponse} from
  "../../../platform/generated/validators/adminGetHostSourcesOutput";
import {
  callableWithLimits,
  type CallableContext,
  type CallableSpec,
} from "../../../platform/callables/callable";
import {adminRoles} from "../../../platform/callables/policies";
import type {AdminContext} from "../../../platform/access/adminAuth";
import {timestampMillis} from "../../../platform/records/dates";
import {
  authAccountsByPhone,
  loadTestRecords,
  organizersOwnedBy,
  type AccountsByPhone,
} from "../../../platform/records/testRecords";
import {inboxItemId} from "../inbox/model";
import {
  buildHostSources,
  hostSourcesStart,
  leadFromBooking,
  leadFromDraft,
  leadFromIntent,
  type HostLead,
} from "./hostSources";

/** The most enquiries, bookings, drafts or bills one report reads. */
const readLimit = 5000;

export interface HostSourcesDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => Date;
  accountsByPhone: AccountsByPhone;
  checkRateLimit: typeof checkRateLimit;
}

const defaultDeps: HostSourcesDeps = {
  firestore: () => admin.firestore(),
  now: () => new Date(),
  accountsByPhone: authAccountsByPhone,
  checkRateLimit,
};

/**
 * The owner reads which pages and campaigns bring hosts.
 * @param {HostSourcesDeps} deps Dependencies.
 * @return {CallableSpec} The callable.
 */
export function adminGetHostSourcesSpec(deps: HostSourcesDeps = defaultDeps):
  CallableSpec<Payload, AdminContext, Result> {
  return {
    name: "adminGetHostSources",
    policy: adminRoles(["admin", "adminOwner"] as const),
    input: validateAdminGetHostSourcesCallablePayload,
    handle: (context) => adminGetHostSourcesWork(context, deps),
  };
}

async function adminGetHostSourcesWork(
  {data, actor}: CallableContext<Payload, AdminContext>,
  deps: HostSourcesDeps): Promise<Result> {
  const db = deps.firestore();
  await deps.checkRateLimit(db, actor.uid, "adminGetHostSources",
    {maxRequests: 30, windowMs: 60 * 1000});
  const nowMillis = deps.now().getTime();
  const start = hostSourcesStart(data.range, nowMillis);
  const startIso = new Date(start).toISOString();
  const since = (collection: string, from: unknown) =>
    db.collection(collection).where("createdAt", ">=", from)
      .orderBy("createdAt", "desc").limit(readLimit).get();
  const [tests, intents, bookings, drafts, bills] = await Promise.all([
    loadTestRecords(db, deps.accountsByPhone),
    since("salesInboundIntents",
      admin.firestore.Timestamp.fromMillis(start)),
    since("walkthroughBookings", startIso),
    since("tryItWorkspaces", startIso),
    db.collection(organizerBillsCollection).limit(readLimit).get(),
  ]);

  const leads: HostLead[] = [];
  let testLeads = 0;
  const keep = (lead: HostLead | null, itemId: string | null) => {
    if (!lead) return;
    const test = itemId !== null && tests.inboxItemIds.has(itemId) ||
      lead.phone !== null && tests.phones.has(lead.phone) ||
      lead.uid !== null && tests.uids.has(lead.uid) ||
      lead.organizerId !== null && tests.organizerIds.has(lead.organizerId);
    if (test) testLeads += 1;
    if (!test || data.includeTest) leads.push(lead);
  };
  for (const doc of intents.docs) {
    const intent = doc.data() as SalesInboundIntentsDocument;
    keep(leadFromIntent(intent, timestampMillis(intent.createdAt) ?? 0),
      inboxItemId("salesInboundIntent", doc.id));
  }
  for (const doc of bookings.docs) {
    keep(leadFromBooking(doc.data() as WalkthroughBookingDocument),
      inboxItemId("walkthroughBooking", doc.id));
  }
  for (const doc of drafts.docs) {
    keep(leadFromDraft(doc.data() as TryItWorkspaceDocument), null);
  }

  // A lead signed up when the phone they gave, or the account they used, now
  // owns an organizer, or staff linked them to one that has an owner.
  const phones = [...new Set(leads.flatMap((lead) =>
    lead.phone && !lead.uid ? [lead.phone] : []))];
  const uidByPhone = new Map(phones.length ?
    await deps.accountsByPhone(phones) : []);
  const uids = [...new Set([...uidByPhone.values(),
    ...leads.flatMap((lead) => lead.uid ? [lead.uid] : [])])];
  const linked = [...new Set(leads.flatMap((lead) =>
    lead.organizerId ? [lead.organizerId] : []))];
  const [owned, linkedOwners] = await Promise.all([
    organizersOwnedBy(db, uids), ownersOf(db, linked)]);
  const unfinished = await unfinishedDrafts(db,
    [...new Set([...owned, ...linkedOwners].map(([, uid]) => uid))]);
  const organizerIdsByOwner = new Map<string, string[]>();
  for (const [organizerId, uid] of owned) {
    organizerIdsByOwner.set(uid,
      [...(organizerIdsByOwner.get(uid) ?? []), organizerId]);
  }
  const result = buildHostSources({range: data.range, nowMillis, leads,
    testLeads: data.includeTest ? 0 : testLeads,
    complete: [intents, bookings, drafts, bills]
      .every((snapshot) => snapshot.docs.length < readLimit),
    uidByPhone, organizerIdsByOwner,
    ownedOrganizerIds: new Set([...owned, ...linkedOwners]
      .map(([organizerId]) => organizerId)
      .filter((organizerId) => !unfinished.has(organizerId))),
    payingOrganizerIds: new Set(bills.docs.map((doc) =>
      doc.data() as OrganizerBillDocument).filter(billed)
      .map((bill) => bill.organizerId))});
  if (!validateAdminGetHostSourcesCallableResponse(result)) {
    throw new HttpsError("internal",
      "Where hosts come from could not be read.");
  }
  return result;
}

async function documents(db: FirebaseFirestore.Firestore, collection: string,
  ids: string[]): Promise<FirebaseFirestore.DocumentSnapshot[]> {
  const found: FirebaseFirestore.DocumentSnapshot[] = [];
  for (let index = 0; index < ids.length; index += 100) {
    found.push(...await db.getAll(...ids.slice(index, index + 100)
      .map((id) => db.collection(collection).doc(id))));
  }
  return found.filter((snapshot) => snapshot.exists);
}

async function ownersOf(db: FirebaseFirestore.Firestore,
  organizerIds: string[]): Promise<Array<[string, string]>> {
  return (await documents(db, "organizers", organizerIds))
    .flatMap((snapshot) => {
      const owner = snapshot.data()?.ownerUserId;
      return typeof owner === "string" && owner ?
        [[snapshot.id, owner] as [string, string]] : [];
    });
}

/** Private organizers that are still only an unclaimed try-it draft. */
async function unfinishedDrafts(db: FirebaseFirestore.Firestore,
  uids: string[]): Promise<Set<string>> {
  const drafts = (await documents(db, "tryItWorkspaces", uids))
    .map((snapshot) => snapshot.data() as TryItWorkspaceDocument)
    .filter((draft) => draft.state === "active");
  const organizers = new Map((await documents(db, "organizers",
    drafts.map((draft) => draft.organizerId)))
    .map((snapshot) => [snapshot.id, snapshot.data()]));
  const unfinished = await Promise.all(drafts.map(async (draft) =>
    await draftClaimed(db, draft, organizers.get(draft.organizerId)) ?
      [] : [draft.organizerId]));
  return new Set(unfinished.flat());
}

export const adminGetHostSources = callableWithLimits(
  {timeoutSeconds: 60, maxInstances: 5, memory: "512MiB"},
  adminGetHostSourcesSpec());
