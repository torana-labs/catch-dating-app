// Firestore rules: demoSelfServiceAccess, the backend-owned allowlist of
// seeded beta users who may ask Suvbot for demo refreshes. Each user reads
// only their own entry; demo tooling writes it. Shared fixtures and the
// emulator lifecycle live in rulesHarness.cjs.
const {
  assertFails,
  assertSucceeds,
  authedDb,
  deleteDoc,
  describe,
  doc,
  getDoc,
  it,
  seed,
  setDoc,
  updateDoc,
  useRulesEnvironment,
} = require("./rulesHarness.cjs");

let testEnv;

describe("firestore.rules", () => {
  useRulesEnvironment((env) => {
    testEnv = env;
  });

  describe("demo self-service access", () => {
    it("lets a user read only their own entry and never write it", async () => {
      const entry = {enabled: true};
      await seed(["demoSelfServiceAccess", "runner-1"], entry);
      const entryIn = (db, uid = "runner-1") =>
        doc(db, "demoSelfServiceAccess", uid);

      await assertSucceeds(getDoc(entryIn(authedDb("runner-1"))));
      await assertFails(getDoc(entryIn(authedDb("runner-2"))));
      await assertFails(getDoc(entryIn(testEnv.unauthenticatedContext().firestore())));
      await assertFails(setDoc(entryIn(authedDb("runner-2"), "runner-2"), entry));
      await assertFails(updateDoc(entryIn(authedDb("runner-1")), {enabled: false}));
      await assertFails(deleteDoc(entryIn(authedDb("runner-1"))));
    });
  });
});
