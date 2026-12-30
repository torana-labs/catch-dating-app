// Firestore rules: pending programme staff invites.
const fs = require("node:fs");
const path = require("node:path");
const {after, before, beforeEach, describe, it} = require("node:test");
const {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} = require("@firebase/rules-unit-testing");
const {collection, doc, getDoc, getDocs, query, setDoc, where} =
  require("firebase/firestore");
const {accessGrantFromView, accessGrantPath} =
  require("./programAccessGrantFixture.cjs");

const rules = fs.readFileSync(path.resolve(__dirname, "..", "..", "..",
  "firestore.rules"), "utf8");
let testEnv;
const hour = 3_600_000;
const future = (hours) => Date.now() + hours * hour;

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: "demo-catch-program-staff-invites",
    firestore: {
      rules,
      host: process.env.FIRESTORE_EMULATOR_HOST?.split(":")[0] ?? "127.0.0.1",
      port: Number(process.env.FIRESTORE_EMULATOR_HOST?.split(":")[1] ?? 8080),
    },
  });
});
beforeEach(() => testEnv.clearFirestore());
after(() => testEnv.cleanup());

const authed = (uid, phone = "+919999999999") =>
  testEnv.authenticatedContext(uid, phone ? {phone_number: phone} : {})
    .firestore();
const seedRaw = (segments, data) => testEnv.withSecurityRulesDisabled(
  (ctx) => setDoc(doc(ctx.firestore(), ...segments), data));

function view(uid, overrides = {}) {
  return {programId: "program-1", organizerId: "org-1", uid,
    ownerUid: "owner-1", role: "staff", status: "active",
    activeFromMillis: 0, expiresAtMillis: future(2), duties: {},
    pickupAll: {}, pickupScoped: {}, hotelAll: {}, hotelScoped: {},
    functionAll: {}, functionScoped: {}, workPickup: {}, workHotel: {},
    workFunction: {}, arrivalRoutes: {}, tripRoutes: {}, assignments: [],
    grantExpiresAtMillis: future(2), revision: 1, version: 1, ...overrides};
}
// Rules authorise from the access grant (#2474); fixtures keep the view's
// shape and become the document the transactional writers store.
const seedView = (uid, overrides) => seedRaw(
  accessGrantPath("program-1", uid),
  accessGrantFromView(view(uid, overrides)));

const invited = "+919900001111";
const invite = (overrides = {}) => ({programId: "program-1",
  organizerId: "org-1", programTitle: "Wedding weekend",
  organizerName: "Lakeside Weddings", phoneE164: invited,
  displayName: "Priya", duties: [], status: "pending",
  expiresAt: new Date(future(24)), revision: 1, ...overrides});
const seedInvite = (id, overrides) =>
  seedRaw(["programStaffInvites", id], invite(overrides));
const read = (db, id = "inv-1") => getDoc(doc(db, "programStaffInvites", id));
const mine = (db, phone = invited) => getDocs(query(
  collection(db, "programStaffInvites"), where("phoneE164", "==", phone),
  where("status", "==", "pending")));
const team = (db, programId = "program-1") => getDocs(query(
  collection(db, "programStaffInvites"), where("programId", "==", programId),
  where("status", "==", "pending")));

describe("programme staff invite rules", () => {
  it("lets only the invited number read its own pending invite", async () => {
    await seedInvite("inv-1");
    await seedInvite("inv-used", {status: "claimed"});
    await seedInvite("inv-canceled", {status: "revoked"});
    const priya = authed("priya", invited);
    await assertSucceeds(read(priya));
    await assertSucceeds(mine(priya));
    await assertFails(read(priya, "inv-used"));
    await assertFails(read(priya, "inv-canceled"));
    await assertFails(getDocs(query(collection(priya, "programStaffInvites"),
      where("phoneE164", "==", invited))));
    await assertFails(read(authed("stranger")));
    await assertFails(mine(authed("stranger")));
    await assertFails(read(authed("no-phone", null)));
    await assertFails(read(testEnv.unauthenticatedContext().firestore()));
    await seedRaw(["deletedUsers", "priya"], {deletedAt: new Date()});
    await assertFails(read(priya));
  });

  it("lets administrators list a programme's pending invites, and denies " +
    "writes", async () => {
    await seedInvite("inv-1");
    await seedView("admin-1", {duties: {programAdmin: future(2)}});
    await seedView("owner-1", {role: "manager", expiresAtMillis: null});
    // A coordinator holds every duty but programAdmin.
    await seedView("coord-1", {duties: {programCoordinator: future(2),
      guestRelations: future(2), functionLead: future(2)}});
    await assertSucceeds(team(authed("admin-1")));
    await assertSucceeds(team(authed("owner-1")));
    await assertFails(team(authed("coord-1")));
    await assertFails(team(authed("stranger")));
    await assertFails(team(authed("admin-1"), "program-2"));
    for (const db of [authed("owner-1"), authed("priya", invited)]) {
      await assertFails(setDoc(doc(db, "programStaffInvites", "inv-2"),
        invite()));
      await assertFails(setDoc(doc(db, "programStaffInvites", "inv-1"),
        invite({status: "claimed"})));
    }
  });
});
