import assert from "node:assert/strict";
import test from "node:test";
import {storedRecord} from "../testing/storedRecord";
import {validateStoredUser} from "./storedUser";

test("a whole profile and a deleted account's marker are both people", () => {
  assert.ok(validateStoredUser(storedRecord("UserProfileDocument", {})));
  assert.ok(validateStoredUser({deleted: true, deletedAt: "any time"}));
});

test("half a profile is neither, and nor is an undeleted marker", () => {
  assert.equal(validateStoredUser({firstName: "Asha"}), false);
  assert.equal(validateStoredUser({deleted: false}), false);
  assert.equal(validateStoredUser({}), false);
});
