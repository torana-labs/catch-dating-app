import assert from "node:assert/strict";
import {createHash} from "node:crypto";
import test from "node:test";
import {baseSeed, deps, now, request} from
  "../../platform/testing/programFixtures";
import {FakeFirestore} from "../../platform/testing/programFirestore";
import {contractValidator} from "../../platform/testing/contractTestValidators";
import {getOrganizerProgramHandler, updateOrganizerProgramHandler} from
  "./programs";
import {archiveProgramHandler} from "./programRetention";
import {confirmProgramWhatsappHandler} from "./programWhatsappConfirmation";

const valid = contractValidator("OrganizerProgramCallableResponse");
const path = "organizerPrograms/program-1";
const confirm = (db: FakeFirestore, uid = "manager-1", data: object = {}) =>
  confirmProgramWhatsappHandler(request({programId: "program-1",
    termsVersion: "wedding-whatsapp-v1", ...data}, uid), deps(db));
const shown = async (db: FakeFirestore) => {
  const detail = await getOrganizerProgramHandler(
    request({programId: "program-1"}, "manager-1"), deps(db));
  assert.equal(valid(detail), true);
  return detail.program.whatsappConfirmation;
};

test("the first host to confirm is kept, with the words they saw", async () => {
  const db = new FakeFirestore(baseSeed());
  assert.deepEqual(await shown(db), {required: false, confirmedAtMillis: null});
  const before = db.getDoc(path)!;
  const first = await confirm(db);
  assert.deepEqual(first, {entityId: "program-1", revision: 3,
    alreadyApplied: false});
  const stored = db.getDoc(path)!;
  assert.deepEqual(stored.whatsappConfirmation, {required: false,
    confirmedAt: now, confirmedByUid: "manager-1",
    termsVersion: "wedding-whatsapp-v1",
    copyHash: createHash("sha256").update("wedding-whatsapp-v1|" +
      "Did these families agree to hear from you on WhatsApp?|" +
      "WhatsApp asks for a yes before a business writes to someone. " +
      "Confirm once for this wedding. Anyone can still say no, and then we " +
      "stop.|They agreed").digest("hex")});
  // Another host's open edit still saves: nothing they edit changed.
  assert.equal(stored.revision, before.revision);
  assert.deepEqual(await shown(db),
    {required: false, confirmedAtMillis: now.toMillis()});

  // Twice, after a lost answer, or by someone else: the first one stays.
  for (const [uid, data] of [["manager-1", {}],
    ["manager-1", {termsVersion: "company-whatsapp-v1"}]] as const) {
    assert.equal((await confirm(db, uid, data)).alreadyApplied, true);
  }
  assert.deepEqual(db.getDoc(path), stored);
  await updateOrganizerProgramHandler(request({programId: "program-1",
    expectedRevision: 3, title: "New title"}, "manager-1"), deps(db));
  assert.deepEqual(db.getDoc(path)!.whatsappConfirmation,
    stored.whatsappConfirmation);
});

test("confirming keeps whether the program waits", async () => {
  const db = new FakeFirestore(baseSeed());
  db.updateDoc(path, {whatsappConfirmation: {required: true, confirmedAt: null,
    confirmedByUid: null, termsVersion: null, copyHash: null}});
  assert.deepEqual(await shown(db), {required: true, confirmedAtMillis: null});
  await confirm(db);
  assert.deepEqual(await shown(db),
    {required: true, confirmedAtMillis: now.toMillis()});
});

test("only the program's hosts confirm, and not once it is archived",
  async () => {
    const db = new FakeFirestore(baseSeed());
    await assert.rejects(confirm(db, "stranger"), {code: "permission-denied"});
    await assert.rejects(confirm(db, "manager-1", {termsVersion: "other"}),
      {code: "invalid-argument"});
    await archiveProgramHandler(request({programId: "program-1",
      expectedRevision: 3}, "manager-1"), deps(db));
    await assert.rejects(confirm(db), {code: "failed-precondition"});
    assert.equal(db.getDoc(path)!.whatsappConfirmation, undefined);
  });
