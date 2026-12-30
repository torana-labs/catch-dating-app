import assert from "node:assert/strict";
import test from "node:test";
import {FakeFirestore} from "../../platform/testing/fakeFirestore";
import {removeOrganizerHostIdentity} from "./hostIdentityErasure";

test("a deleted account leaves neither permissions nor agent limits behind", async () => {
  const db = new FakeFirestore({"organizers/club-1": {ownerUserId: "owner",
    hostUserId: "owner", hostUserIds: ["owner", "gone", "stays"],
    hostProfiles: [], hostPermissions: {gone: ["door"], stays: ["events"]},
    hostAgentPermissions: {gone: []}}});
  await removeOrganizerHostIdentity(db.asFirestore(), "gone");
  const after = db.get("organizers/club-1") as Record<string, unknown>;
  assert.deepEqual(after.hostUserIds, ["owner", "stays"]);
  assert.deepEqual(after.hostPermissions, {stays: ["events"]});
  assert.deepEqual(after.hostAgentPermissions, {});
});
