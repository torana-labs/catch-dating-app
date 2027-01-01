import assert from "node:assert/strict";
import test, {after, before, beforeEach} from "node:test";
import {deleteApp, initializeApp, type App} from "firebase-admin/app";
import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {accountDeletionContextSteps} from
  "../../entries/safety/wiring/accountDeletion";
import {getEmulatorFirestore} from
  "../../platform/testing/emulatorFirestore";
import {BRAND} from "../../platform/generated/brand";
import {prepareCollectionRouting} from "../payments/collectionRouting";
import {countOrganizerChargedMembers, prepareStopMembershipSales} from
  "../payments/hostMemberships/organizerClosing";
import {program} from "../payments/hostMemberships/testFixture";
import {requestAccountDeletionHandler, type AccountDeletionDeps} from
  "../safety/accountDeletion";
import {assertOwnerMayDeleteAccount, closeOrganizerHandler,
  closeOwnedOrganizers, previewAccountDeletionHandler,
  type CloseOrganizerSteps} from "./closeOrganizer";
import {updateOrganizerHandler} from "./mutateOrganizer";

// An owner closes an organizer, or deletes the account that owns it, on a
// real Firestore.

const emulator = process.env.FIRESTORE_EMULATOR_HOST;
const projectId = "demo-catch-close-organizer";
const now = 1_800_000_000_000;
const hour = 3_600_000;
const organizerId = "harbor-club";
let app: App;
let db: FirebaseFirestore.Firestore;
let plansEnded: string[] = [];

before(() => {
  if (!emulator) return;
  app = initializeApp({projectId}, `close-organizer-${Date.now()}`);
  db = getEmulatorFirestore(app);
});
after(async () => {
  if (app) await deleteApp(app);
});
beforeEach(async () => {
  if (!emulator) return;
  plansEnded = [];
  await fetch(`http://${emulator}/emulator/v1/projects/${projectId}` +
    "/databases/(default)/documents", {method: "DELETE"});
  await db.doc(`organizers/${organizerId}`).set({name: "Driftwood Bay Runners",
    ownerUserId: "owner", hostUserId: "owner", hostUserIds: ["owner"],
    hostProfiles: [{uid: "owner", displayName: "Ana", role: "owner"}],
    status: "active", archived: false, archivedAt: null, archiveReason: null,
    appVisibility: "discoverable", publicPage: {publishStatus: "published",
      indexStatus: "indexReady", robots: "index, follow",
      canonicalPath: "/organizers/driftwood-bay/"}});
  await db.doc(`hostMembershipPrograms/${organizerId}`).set(
    program({organizerId}));
  await db.doc("users/owner").set({name: "Ana"});
});

const steps: CloseOrganizerSteps = {
  countChargedMembers: countOrganizerChargedMembers,
  prepareStopMemberships: prepareStopMembershipSales,
  endBillingPlan: async (id) => {
    plansEnded.push(id);
  },
};
const organizer = async () =>
  (await db.doc(`organizers/${organizerId}`).get()).data()!;
const close = (uid = "owner", patch: Partial<CloseOrganizerSteps> = {}) =>
  closeOrganizerHandler({auth: {uid}, data: {organizerId}} as
    CallableRequest<unknown>, {db: () => db, now: () => now,
    checkRateLimit: async () => undefined, steps: {...steps, ...patch}});
const event = (id: string, patch: Record<string, unknown> = {}) =>
  db.doc(`events/${id}`).set({organizerId, status: "active",
    publicationState: "published", startTime: Timestamp.fromMillis(now + hour),
    endTime: Timestamp.fromMillis(now + 2 * hour), ...patch});
const member = (id: string, patch: Record<string, unknown> = {}) =>
  db.doc(`hostMemberships/${id}`).set({organizerId, uid: id,
    billing: "subscription", status: "active", cancelAtPeriodEnd: false,
    ...patch});
const preview = (uid = "owner") => previewAccountDeletionHandler(
  {...(uid ? {auth: {uid}} : {}), data: null} as CallableRequest<unknown>,
  {db: () => db, now: () => now, checkRateLimit: async () => undefined,
    steps});
const mayDelete = () =>
  assertOwnerMayDeleteAccount({db, uid: "owner", nowMillis: now}, steps);

/** The deployed deletion, with this test's clock and no outside services. */
function deletion({byStaff = false} = {}) {
  const none = async () => undefined;
  const deps = {
    auth: () => ({deleteUser: none}),
    firestore: () => db,
    storageBucket: () => ({file: () => ({delete: none})}),
    serverTimestamp: () => Timestamp.fromMillis(now),
    contextSteps: {...accountDeletionContextSteps, endHostMemberships: none,
      closeOwnedOrganizers: (params: {db: typeof db; uid: string}) =>
        closeOwnedOrganizers({...params, nowMillis: now}, steps)},
    ...(byStaff ? {} : {assertMayAsk: mayDelete}),
  } as unknown as AccountDeletionDeps;
  return requestAccountDeletionHandler(
    {auth: {uid: "owner"}} as CallableRequest<null>, deps);
}

const emulated = (name: string, run: () => Promise<void>) =>
  test(name, {skip: !emulator}, run);

emulated("closing takes an organizer offline and keeps its records",
  async () => {
    await event("past", {endTime: Timestamp.fromMillis(now - hour)});
    await event("cancelled", {status: "cancelled"});
    await event("draft", {publicationState: "private"});
    await member("leaving", {status: "canceling", cancelAtPeriodEnd: true});
    await member("prepaid", {billing: "prepaid"});
    assert.deepEqual(await close(), {closed: true});
    const closed = await organizer();
    assert.equal(closed.status, "archived");
    assert.equal(closed.archived, true);
    assert.equal(closed.archiveReason, "closedByOwner");
    assert.equal(closed.appVisibility, "hidden");
    assert.equal(closed.publicPage.publishStatus, "draft");
    assert.equal(closed.publicPage.canonicalPath,
      "/organizers/driftwood-bay/");
    assert.equal(closed.ownerUserId, "owner");
    assert.equal((await db.doc(`hostMembershipPrograms/${organizerId}`).get())
      .data()?.state, "disabled");
    assert.equal((await db.doc("events/past").get()).exists, true);
    assert.deepEqual(plansEnded, [organizerId]);

    // A second tap, after the answer got lost.
    assert.deepEqual(await close(), {closed: true});
    assert.deepEqual(await organizer(), closed);
    assert.deepEqual(plansEnded, [organizerId]);
  });

emulated("a closed organizer takes no money and stays offline", async () => {
  await close();
  await assert.rejects(prepareCollectionRouting({db, organizerId,
    purpose: "formFee", connectionId: null, amountMinor: 10000}),
  /This organizer has closed/u);
  await assert.rejects(updateOrganizerHandler({auth: {uid: "owner"},
    data: {organizerId, fields: {publicListingEnabled: true}}} as
    CallableRequest<unknown>, {firestore: () => db}),
  /This organizer has closed/u);
});

emulated("upcoming events and charged members must be settled first",
  async () => {
    await event("one");
    await assert.rejects(close(), {message: "Cancel its upcoming event " +
      "first, then you can close Driftwood Bay Runners."});
    await event("two", {startTime: Timestamp.fromMillis(now - hour)});
    await assert.rejects(close(), /Cancel its 2 upcoming events first/u);
    await event("one", {status: "cancelled"});
    await event("two", {status: "cancelled"});
    await member("paying");
    await assert.rejects(close(),
      /End the memberships of its 1 member first/u);
    assert.equal((await organizer()).status, "active");
    assert.deepEqual(plansEnded, []);
  });

emulated("an event published meanwhile keeps it open", async () => {
  await assert.rejects(close("owner", {endBillingPlan: async () => {
    await event("late");
  }}), /An event was published just now/u);
  assert.equal((await organizer()).status, "active");
});

emulated("only the owner closes it", async () => {
  await db.doc(`organizers/${organizerId}`)
    .update({hostUserIds: ["owner", "host"]});
  await assert.rejects(close("host"), /Only the organizer's owner/u);
  await db.doc("deletedUsers/owner").set({status: "processing"});
  await assert.rejects(close(), /cannot manage organizers/u);
});

emulated("an owner with a team hands over or closes before deleting",
  async () => {
    await db.doc(`organizers/${organizerId}`)
      .update({hostUserIds: ["owner", "host"]});
    const refusal = "You own Driftwood Bay Runners. In " +
      `${BRAND.stores.hostAppName}, hand it ` + "to someone on your team or close it. Then you can delete your account.";
    await assert.rejects(mayDelete(), {message: refusal});
    assert.deepEqual(await preview(), {refusal, closesOrganizers: []});
    await db.doc(`organizers/${organizerId}`).update({ownerUserId: "host"});
    await mayDelete();
    await db.doc(`organizers/${organizerId}`).update({ownerUserId: "owner"});
    await close();
    await mayDelete();
  });

emulated("an owner alone settles what is open; then deleting closes it",
  async () => {
    await event("one");
    await member("one");
    await member("two");
    const refusal = "You own Driftwood Bay Runners, which has 1 upcoming " +
      "event and 2 members still being charged. In " +
      `${BRAND.stores.hostAppName}, hand it to ` +
      "someone on your team or close it. Then you can delete your account.";
    await assert.rejects(deletion(), {message: refusal});
    assert.deepEqual(await preview(), {refusal, closesOrganizers: []});
    assert.equal((await db.doc("deletedUsers/owner").get()).exists, false);
    await event("one", {status: "cancelled"});
    await member("one", {status: "expired"});
    await member("two", {status: "expired"});
    // The app says it before asking, and looking changes nothing.
    assert.deepEqual(await preview(), {refusal: null,
      closesOrganizers: ["Driftwood Bay Runners"]});
    assert.equal((await organizer()).status, "active");
    assert.deepEqual(await preview("someone"), {refusal: null,
      closesOrganizers: []});
    await assert.rejects(preview(""), /signed in/u);
    assert.deepEqual(await deletion(), {deleted: true});
    const left = await organizer();
    assert.equal(left.status, "archived");
    assert.equal(left.ownerUserId, null);
    assert.equal(left.publicPage.publishStatus, "draft");
  });

emulated("a deletion by staff or already under way is never stopped",
  async () => {
    await db.doc(`organizers/${organizerId}`)
      .update({hostUserIds: ["owner", "host"]});
    await event("one");
    await db.doc("deletedUsers/owner").set({status: "processing"});
    await mayDelete();
    assert.deepEqual(await deletion(), {deleted: true});
    const left = await organizer();
    // The team keeps it open, as before.
    assert.equal(left.status, "active");
    assert.equal(left.ownerUserId, null);
    assert.deepEqual(left.hostUserIds, ["host"]);
  });

emulated("staff deleting an owner alone leaves guests their event",
  async () => {
    await event("one");
    assert.deepEqual(await deletion({byStaff: true}), {deleted: true});
    assert.equal((await organizer()).status, "active");
    assert.equal((await organizer()).ownerUserId, null);
    assert.equal((await db.doc("events/one").get()).data()?.status, "active");
  });
