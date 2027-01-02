import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {baseSeed, deps, now, request} from
  "../../platform/testing/programFixtures";
import {FakeFirestore} from "../../platform/testing/programFirestore";
import {programWhatsappPermission} from
  "../messaging/programWhatsappPermission";
import {createOrganizerProgramHandler} from "./programs";
import {askExistingProgramsToConfirm, unconfirmedProgram} from
  "./programWhatsappAsking";

const day = 24 * 60 * 60 * 1000;

test("a new program's messages wait until its host confirms", async () => {
  const db = new FakeFirestore(baseSeed());
  const {entityId} = await createOrganizerProgramHandler(request({
    organizerId: "org-1", kind: "wedding", title: "Wedding weekend",
    timezone: "Asia/Kolkata", startsAtMillis: now.toMillis() + 90 * day,
    endsAtMillis: now.toMillis() + 92 * day,
    capabilities: ["arrivalsTransport"]}, "manager-1"), deps(db));
  const program = db.getDoc(`organizerPrograms/${entityId}`)! as never;
  assert.equal(programWhatsappPermission(null, program), "unconfirmed");
  assert.equal(programWhatsappPermission({granted: true}, program), "granted");
  assert.equal(programWhatsappPermission({granted: false}, program),
    "stopped");
});

test("earlier programs start asking, except ones about to begin", async () => {
  const confirmed = {required: false, confirmedAt: now,
    confirmedByUid: "manager-1", termsVersion: "wedding-whatsapp-v1",
    copyHash: "a".repeat(64)};
  const program = (status: string, startsInDays: number, more: object = {}) =>
    ({organizerId: "org-1", status, revision: 4,
      startsAt: Timestamp.fromMillis(now.toMillis() + startsInDays * day),
      ...more});
  const db = new FakeFirestore({
    "organizerPrograms/planned": program("active", 30),
    "organizerPrograms/draft": program("draft", 8),
    "organizerPrograms/confirmed": program("active", 30,
      {whatsappConfirmation: confirmed}),
    "organizerPrograms/soon": program("active", 6),
    "organizerPrograms/running": program("active", -1),
    "organizerPrograms/over": program("completed", 30),
    "organizerPrograms/archived": program("archived", 30),
  });
  const before = new Map(db.docs);
  const run = () => askExistingProgramsToConfirm(db as never, () => now);
  const stored = (id: string) =>
    db.getDoc(`organizerPrograms/${id}`)!;
  assert.equal(await run(), 3);
  for (const id of ["planned", "draft"]) {
    assert.deepEqual(stored(id).whatsappConfirmation, unconfirmedProgram, id);
    assert.equal(stored(id).revision, 4);
  }
  // A host who already confirmed isn't asked again.
  assert.deepEqual(stored("confirmed").whatsappConfirmation,
    {...confirmed, required: true});
  for (const id of ["soon", "running", "over", "archived"]) {
    assert.deepEqual(stored(id), before.get(`organizerPrograms/${id}`), id);
  }
  // The night after, there is nothing left to do.
  assert.equal(await run(), 0);
});
