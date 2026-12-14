// Firestore rules: event documents only the event's organizer hosts read
// (eventWaitlistOffers also lets the offered attendee read their own offer).
// Callables and triggers write all three. Shared fixtures and the emulator
// lifecycle live in rulesHarness.cjs.
const {
  assertFails,
  assertSucceeds,
  authedDb,
  deleteDoc,
  describe,
  doc,
  event,
  getDoc,
  it,
  organizer,
  seed,
  setDoc,
  updateDoc,
  useRulesEnvironment,
} = require("./rulesHarness.cjs");

let testEnv;

// host-1 manages club-1, which runs event-1. host-2 manages a different
// organizer, so it is signed in with organizer authority but not over event-1.
async function seedHostedEvent() {
  await seed(["organizers", "club-1"], organizer({hostUserId: "host-1"}));
  await seed(["organizers", "club-2"], organizer({hostUserId: "host-2"}));
  await seed(["events", "event-1"], event({organizerId: "club-1"}));
}

async function assertNoClientWrites(collectionName, docId, data) {
  for (const uid of ["host-1", "runner-1"]) {
    const db = authedDb(uid);
    await assertFails(setDoc(doc(db, collectionName, `${docId}-new`), data));
    await assertFails(updateDoc(doc(db, collectionName, docId), {eventId: "event-2"}));
    await assertFails(deleteDoc(doc(db, collectionName, docId)));
  }
}

describe("firestore.rules", () => {
  useRulesEnvironment((env) => {
    testEnv = env;
  });

  describe("event host reads", () => {
    it("lets the offered attendee and the event's hosts read a waitlist offer", async () => {
      await seedHostedEvent();
      const offer = {eventId: "event-1", organizerId: "club-1", uid: "runner-1", status: "active"};
      await seed(["eventWaitlistOffers", "offer-1"], offer);
      const read = (db) => getDoc(doc(db, "eventWaitlistOffers", "offer-1"));

      await assertSucceeds(read(authedDb("runner-1")));
      await assertSucceeds(read(authedDb("host-1")));
      await assertFails(read(authedDb("runner-2")));
      await assertFails(read(authedDb("host-2")));
      await assertFails(read(testEnv.unauthenticatedContext().firestore()));
      await assertNoClientWrites("eventWaitlistOffers", "offer-1", offer);
    });

    it("lets only the event's hosts read an invite link", async () => {
      await seedHostedEvent();
      const link = {eventId: "event-1", organizerId: "club-1", hostUid: "host-1", label: "Host link", tokenHash: "hash-1"};
      await seed(["eventInviteLinks", "link-1"], link);
      const read = (db) => getDoc(doc(db, "eventInviteLinks", "link-1"));

      await assertSucceeds(read(authedDb("host-1")));
      await assertFails(read(authedDb("runner-1")));
      await assertFails(read(authedDb("host-2")));
      await assertFails(read(testEnv.unauthenticatedContext().firestore()));
      await assertNoClientWrites("eventInviteLinks", "link-1", link);
    });

    it("lets only the event's hosts read its private access record", async () => {
      await seedHostedEvent();
      const access = {eventId: "event-1", organizerId: "club-1", inviteCode: "invite-code-1"};
      await seed(["eventPrivateAccess", "event-1"], access);
      // A record filed under another event id proves nothing about event-1.
      await seed(["eventPrivateAccess", "event-2"], access);
      const read = (db, id = "event-1") =>
        getDoc(doc(db, "eventPrivateAccess", id));

      await assertSucceeds(read(authedDb("host-1")));
      await assertFails(read(authedDb("host-1"), "event-2"));
      await assertFails(read(authedDb("runner-1")));
      await assertFails(read(authedDb("host-2")));
      await assertFails(read(testEnv.unauthenticatedContext().firestore()));
      await assertNoClientWrites("eventPrivateAccess", "event-1", access);
    });
  });
});
