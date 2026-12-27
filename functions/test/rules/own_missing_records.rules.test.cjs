// A record nobody has written yet reads as missing, not denied, so a screen
// can say "not booked" or "not saved". One missing case hid every event page
// from a signed-in guest who had not both saved and booked the event.
// Shared fixtures and the emulator lifecycle live in rulesHarness.cjs.
const {
  assert,
  assertFails,
  assertSucceeds,
  authedDb,
  describe,
  doc,
  event,
  getDoc,
  it,
  organizer,
  seed,
  useRulesEnvironment,
} = require("./rulesHarness.cjs");

let testEnv;

/** Rows whose id names the person they belong to. */
const OWN_ROWS = {
  savedEvents: (uid) => `${uid}_event-1`,
  eventBookings: (uid) => `event-1_${uid}`,
  organizerFollows: (uid) => `club-1_${uid}`,
  eventSuccessArrivalMissions: (uid) => `event-1_${uid}`,
  eventSuccessAssignments: (uid) => `event-1_micro_pods_${uid}`,
  eventSuccessCompatibilityResponses: (uid) => `event-1_${uid}`,
  eventSuccessFeedback: (uid) => `event-1_${uid}`,
  eventSuccessPreferences: (uid) => `event-1_${uid}`,
  eventSuccessLateArrivals: (uid) => `event-1_${uid}`,
  eventSuccessWingmanRequests: (uid) => `event-1_${uid}`,
  hostOrganizerJourneyViews: (uid) => `club-1_${uid}`,
  programAccessViews: (uid) => `program-1__${uid}`,
  eventStaffGrants: (uid) => `event-1__${uid}`,
};

/**
 * Rows whose id does not name their owner. Some of these ids can be worked out
 * from the event and the guest, so a missing one stays denied: answering would
 * tell anyone whether someone else had paid or is a host's guest.
 */
const UNNAMED_ROWS = [
  "guestPayments",
  "organizerClaimVerifications",
  "hostContactSummaries",
];

describe("firestore.rules", () => {
  useRulesEnvironment((env) => {
    testEnv = env;
  });

  const nobody = () => testEnv.unauthenticatedContext().firestore();

  describe("records nobody has written", () => {
    for (const [collection, idOf] of Object.entries(OWN_ROWS)) {
      it(`reads the caller's own ${collection} row as missing`, async () => {
        const own = await assertSucceeds(getDoc(
          doc(authedDb("runner-1"), collection, idOf("runner-1"))));
        assert.equal(own.exists(), false);
        // Asking about someone else is denied whether or not a row exists.
        await assertFails(getDoc(
          doc(authedDb("runner-1"), collection, idOf("runner-2"))));
        await assertFails(getDoc(
          doc(nobody(), collection, idOf("runner-1"))));
      });
    }

    for (const collection of UNNAMED_ROWS) {
      it(`does not say whether a ${collection} row exists`, async () => {
        await assertFails(getDoc(
          doc(authedDb("runner-1"), collection, "not-written")));
      });
    }

    for (const collection of [
      "eventPrivateAccess", "eventSuccessStandings", "eventSuccessUnitOutcomes",
    ]) {
      it(`reads a missing ${collection} row as missing to the event's host only`,
        async () => {
          await seed(["organizers", "club-1"], organizer());
          await seed(["events", "event-1"], event());
          const row = await assertSucceeds(getDoc(
            doc(authedDb("host-1"), collection, "event-1")));
          assert.equal(row.exists(), false);
          await assertFails(getDoc(
            doc(authedDb("runner-1"), collection, "event-1")));
          await assertFails(getDoc(doc(nobody(), collection, "event-1")));
        });
    }
  });

  it("still denies another guest's written booking and saved event", async () => {
    await seed(["eventBookings", "event-1_runner-2"],
      {uid: "runner-2", eventId: "event-1"});
    await seed(["savedEvents", "runner-2_event-1"],
      {uid: "runner-2", eventId: "event-1"});
    const reader = authedDb("runner-1");
    await assertFails(getDoc(doc(reader, "eventBookings", "event-1_runner-2")));
    await assertFails(getDoc(doc(reader, "savedEvents", "runner-2_event-1")));
  });
});
