import assert from "node:assert/strict";
import test from "node:test";
import {contractValidator} from "../../platform/testing/contractTestValidators";
import {baseSeed, deps, request} from "../../platform/testing/programFixtures";
import {FakeFirestore} from "../../platform/testing/programFirestore";
import {listProgramGuestDifferencesHandler} from "./programGuestDifferences";
import {upsertProgramGuestHandler} from "./programGuests";
import {importProgramManifestHandler} from "./programManifestImport";

const validateResponse =
  contractValidator("ListProgramGuestDifferencesCallableResponse");

const seed = () => Object.fromEntries(Object.entries(baseSeed())
  .filter(([path]) => !path.startsWith("programGuests/")));
const save = (db: FakeFirestore, extra: Record<string, unknown>) =>
  upsertProgramGuestHandler(request({programId: "program-1",
    displayName: "Asha Example", ...extra}, "manager-1"), deps(db));
const list = async (db: FakeFirestore, uid = "manager-1") => {
  const response = await listProgramGuestDifferencesHandler(
    request({programId: "program-1"}, uid), deps(db));
  assert.ok(validateResponse(response),
    JSON.stringify(validateResponse.errors));
  return response;
};
const importRow = (db: FakeFirestore, id: string,
  row: Record<string, unknown>) =>
  importProgramManifestHandler(request({programId: "program-1",
    mode: "commit", clientOperationId: id, rows: [{
      displayName: "Asha Example", externalReference: "row-1", ...row}],
  }, "manager-1"), deps(db));

test("a later list's phone and name wait for a planner's answer", async () => {
  const db = new FakeFirestore(seed());
  await save(db, {externalReference: "row-1", phoneE164: "+919900000001"});
  await save(db, {displayName: "Bela Example"});
  assert.deepEqual((await list(db)).guests, []);
  await importRow(db, "list-two",
    {displayName: "Asha E.", phoneE164: "+919900000002"});

  const {guests, truncated} = await list(db);
  assert.equal(truncated, false);
  assert.equal(guests.length, 1);
  assert.equal(guests[0].displayName, "Asha Example");
  assert.deepEqual(guests[0].fields.map(({fieldKey, options}) =>
    [fieldKey, options.map(({value, source, current}) =>
      [value, source, current])]), [
    ["displayName", [["Asha Example", "manualEntry", true],
      ["Asha E.", "manifestRow", false]]],
    ["phoneE164", [["+919900000001", "manualEntry", true],
      ["+919900000002", "manifestRow", false]]],
  ]);
});

test("the answers settle every field at once and keep what was in use",
  async () => {
    const db = new FakeFirestore(seed());
    await save(db, {externalReference: "row-1", phoneE164: "+919900000001"});
    await importRow(db, "list-two",
      {displayName: "Asha E.", phoneE164: "+919900000002"});
    const [guest] = (await list(db)).guests;
    const [name, phone] = guest.fields;
    await save(db, {guestId: guest.guestId, expectedRevision: guest.revision,
      displayName: name.options[0].value, fieldChoices: {
        displayName: name.options[0].assertionId,
        phoneE164: phone.options[1].assertionId}});
    const saved = db.getDoc(`programGuests/${guest.guestId}`)!;
    assert.equal(saved.displayName, "Asha Example");
    assert.equal(saved.phoneE164, "+919900000002");
    assert.deepEqual((await list(db)).guests, []);
  });

test("two lists that agree with each other count once", async () => {
  const db = new FakeFirestore(seed());
  await save(db, {externalReference: "row-1", phoneE164: "+919900000001"});
  await importRow(db, "list-two", {phoneE164: "+919900000002"});
  await importRow(db, "list-three", {phoneE164: "+919900000002"});
  const [guest] = (await list(db)).guests;
  assert.deepEqual(guest.fields.map(({options}) =>
    options.map(({value}) => value)),
  [["+919900000001", "+919900000002"]]);
});

test("only a coordinator may see the differences", async () => {
  const db = new FakeFirestore(seed());
  await assert.rejects(list(db, "dispatcher-1"), /permission|duty|access/iu);
  await assert.rejects(list(db, "stranger-1"));
});
