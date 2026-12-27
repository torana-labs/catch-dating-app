const fs = require("node:fs");
const path = require("node:path");
const {before, after, describe, it} = require("node:test");
const {initializeTestEnvironment, assertFails} =
  require("@firebase/rules-unit-testing");
const {doc, collection, getDoc, getDocs, setDoc} = require("firebase/firestore");

// The organizer agent door's OAuth records (functions/src/surfaces/website/commands/agentDoor)
// are server-only: no browser, not even the team member the connection acts
// as, reads or writes them. The member sees and revokes connections through
// callables only.
const privatePaths = [
  "agentOAuthClients/client-one", "agentOAuthRequests/request-one",
  "agentOAuthGrants/grant-one", "agentDoorBudgets/budget-one",
  "agentDoorActivity/entry-one", "agentApprovals/approval-one",
  "agentAppBlocks/block-one", "agentFeatureRequests/request-one",
];
let env;

describe("organizer agent door records stay private behind server operations", () => {
  before(async () => {
    const address = (process.env.FIRESTORE_EMULATOR_HOST ?? "127.0.0.1:8080")
      .split(":");
    env = await initializeTestEnvironment({
      projectId: "demo-catch-agent-door",
      firestore: {host: address[0], port: Number(address[1]),
        rules: fs.readFileSync(path.resolve(__dirname, "../../firestore.rules"),
          "utf8")},
    });
    await env.withSecurityRulesDisabled(async (context) => {
      for (const recordPath of privatePaths) {
        await setDoc(doc(context.firestore(), recordPath), {
          classification: "organizer_private", memberUid: "member-uid",
          organizerId: "org-one", revision: 1,
        });
      }
    });
  });
  after(async () => { await env?.cleanup(); });

  for (const identity of ["anonymous", "member-uid", "adminOwner"]) {
    it(`denies direct reads, lists and writes for ${identity}`, async () => {
      const db = identity === "anonymous" ? env.unauthenticatedContext().firestore() :
        env.authenticatedContext(identity, identity === "adminOwner" ?
          {adminOwner: true, admin: true} : {}).firestore();
      for (const recordPath of privatePaths) {
        await assertFails(getDoc(doc(db, recordPath)));
        await assertFails(getDocs(collection(db,
          recordPath.split("/").slice(0, -1).join("/"))));
        await assertFails(setDoc(doc(db, recordPath), {revision: 999}));
      }
    });
  }
});
