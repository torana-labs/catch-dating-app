import assert from "node:assert/strict";
import test from "node:test";
import {createFunctionsRequire} from "../lib/repo_paths.mjs";
import {main, steps} from "./apply_host_permissions.mjs";

const {FakeFirestore} = createFunctionsRequire()("./lib/platform/testing/programFirestore.js");
const {BEFORE_PERMISSIONS} = createFunctionsRequire()(
  "./lib/platform/generated/organizerPermissionMap.js");

const guest = {eventId: "e1", organizerId: "o1", displayName: "Ada", searchName: "ada",
  phoneE164: "+919876543210", email: null, revenueAmountMinor: 50000};
const grant = (uid, role, reach = {}) => ({scopeType: "organizer", scopeId: "o1",
  organizerId: "o1", uid, role, status: "active", reach});
const world = () => new FakeFirestore({
  "organizers/o1": {ownerUserId: "owner", hostUserIds: ["owner", "host"]},
  "eventAttendees/a1": guest,
  "accessGrants/organizer__o1__owner": grant("owner", "owner"),
  "accessGrants/organizer__o1__host": grant("host", "manager"),
  "accessGrants/organizer__o1__door": grant("door", "manager", {organizerPermissions: ["door"]}),
  "accessGrants/organizer__gone__host": {...grant("host", "manager"), scopeId: "gone"},
  "accessGrants/event__e1__helper": {scopeType: "event", scopeId: "e1", uid: "helper", reach: {}},
});

test("copies writes what is missing, and nothing the second time", async () => {
  const db = world();
  assert.deepEqual(await steps.copies(db, false), {records: 1, toWrite: 1});
  const path = "hostReducedCopies/namesOnly/eventAttendees/a1";
  assert.equal(db.getDoc(path), undefined, "a dry run writes nothing");
  await steps.copies(db, true);
  const {revenueAmountMinor, ...rest} = db.getDoc("eventAttendees/a1");
  assert.equal(revenueAmountMinor, 50000);
  assert.equal(rest.phoneE164, "+919876543210");
  assert.deepEqual(db.getDoc(path), {...rest, phoneE164: null, email: null});
  assert.deepEqual(await steps.copies(db, false), {records: 1, toWrite: 0});
});

test("grants names what each host may do, and leaves the owner's choices", async () => {
  const db = world();
  assert.deepEqual(await steps.grants(db, false), {grants: 4, toWrite: 2, organizerMissing: 1});
  await steps.grants(db, true);
  const permissions = (uid) =>
    db.getDoc(`accessGrants/organizer__o1__${uid}`).reach.organizerPermissions;
  assert.deepEqual(permissions("host"), [...BEFORE_PERMISSIONS]);
  assert.ok(permissions("owner").includes("money"));
  assert.deepEqual(permissions("door"), ["door"]);
  assert.deepEqual(await steps.grants(db, false), {grants: 4, toWrite: 0, organizerMissing: 1});
});

test("the command line reads the step and asks for a target", async () => {
  await assert.rejects(main(["--step", "copies"]), /Name the target explicitly/);
  await assert.rejects(main(["--step", "other", "--env", "dev"]), /Name one step/);
});
