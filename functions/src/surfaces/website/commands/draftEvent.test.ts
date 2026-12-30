/* eslint-disable max-len */
import {seededRecord} from
  "../../../platform/testing/storedRecord";
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import path from "node:path";
import {test} from "node:test";
import {FieldValue, Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {contractValidator} from "../../../platform/testing/contractTestValidators";
import {BRAND} from "../../../platform/generated/brand";
import {validateEventDocument} from "../../../platform/generated/validators/eventDocument";
import {asAgentOf} from "../../../platform/access/agentActor";
import {schemaErrorMessages} from "../../../platform/generated/schemaValidationRuntime";
import {FakeFirestore, type FakeData} from "../../../platform/testing/fakeFirestore";
import {ACTIVITY_FORMATS, draftEventHandler} from "./draftEvent";

// event.draft end to end through the real event setup services, on the shared
// in-memory Firestore: what an agent's preview promises is what gets saved.

const UID = "member-uid";
const NOW = new Date("2026-12-23T08:00:00.000Z");
const validate = contractValidator("DraftEventCallableResponse");
const NEW = {name: "Harbor Lane Run", localDate: "2027-01-10", localStartTime: "07:00"};
const FULL = {...NEW, durationMinutes: 90, activity: "socialRun", description: "An easy 5K by the water.",
  venueName: "Harbor Gate", capacity: 30, priceMinor: 50000, cancellationPolicy: "standard", distanceKm: 5, pace: "easy"};

function harness(permissions = ["events", "money"]) {
  const db = new FakeFirestore({"organizers/org-one": {name: "Harbor Lane Runners", hostUserId: "owner-uid",
    ownerUserId: "owner-uid", hostUserIds: ["owner-uid", UID], hostPermissions: {[UID]: permissions}, hostProfiles: [], status: "active", archived: false,
    appVisibility: "hidden", location: "in-mh-mumbai", locationCityId: "in-mh-mumbai", locationMarketId: "in-mh-mumbai"}});
  const deps = {firestore: () => db as unknown as FirebaseFirestore.Firestore, now: () => NOW,
    serverTimestamp: () => FieldValue.serverTimestamp(), timestampFromMillis: (millis: number) => Timestamp.fromMillis(millis),
    checkRateLimit: (async () => undefined) as never};
  let keys = 0;
  const send = async (mode: "preview" | "apply", input: FakeData, extra: FakeData = {}, uid = UID) => {
    const request = {data: {mode, idempotencyKey: `draft-request-${String(keys += 1).padStart(6, "0")}`, surface: "agent",
      input: {organizerId: "org-one", ...input}, ...extra},
    auth: {uid, token: {phone_number: "+919800000001"}}, rawRequest: {headers: {}}} as unknown as CallableRequest<unknown>;
    const response = await draftEventHandler(request, deps);
    assert.equal(validate(response), true, schemaErrorMessages(validate as never).join("; "));
    return response;
  };
  /** Preview, then apply exactly what was previewed. */
  const save = async (input: FakeData) => {
    const preview = await send("preview", input);
    assert.equal(preview.status, "previewed", JSON.stringify(preview.summary));
    const applied = await send("apply", input, {confirm: {commandId: "event.draft", previewHash: preview.previewHash}});
    assert.equal(applied.status, "applied");
    assert.deepEqual(applied.result.draft, preview.result.draft);
    return {preview, applied, eventId: applied.result.eventId as string};
  };
  const event = (id: string) => db.get(`events/${id}`) as FakeData;
  const events = () => db.children("events").length;
  return {db, deps, send, save, event, events};
}

test("a preview writes nothing, and its apply saves the same private draft", async () => {
  const h = harness();
  const {preview, applied, eventId} = await h.save(FULL);
  assert.equal(preview.result.eventId, null);
  assert.equal(preview.result.reviewUrl, null);
  const saved = h.event(eventId);
  assert.ok(validateEventDocument(saved), JSON.stringify(validateEventDocument.errors));
  assert.equal(saved.publicationState, "private");
  assert.equal(saved.publicRegistrationEnabled, false);
  assert.equal(saved.organizerId, "org-one");
  assert.equal(saved.meetingPoint, "Harbor Gate");
  assert.equal(saved.meetingLocation, undefined);
  assert.equal(saved.priceInPaise, 50000);
  assert.equal(saved.capacityLimit, 30);
  assert.deepEqual(saved.eventFormat, {version: 1, activityKind: "socialRun", interactionModel: "pacePods",
    defaultPlaybookId: "social_run_light"});
  assert.equal(applied.result.reviewUrl, `${BRAND.web.origin}/host/events/review/?eventId=${eventId}`);
  // A person still picks the place and makes the page public.
  assert.deepEqual(applied.result.missing, ["organizerVisibility", "venue"]);
  assert.equal(h.events(), 1);
});

test("an agent sets a price only when its host may, and drafts a free event without", async () => {
  const h = harness(["events"]);
  await h.save({...FULL, priceMinor: 0, cancellationPolicy: undefined});
  await assert.rejects(h.save(FULL), /owner to turn this on for you/u);
  assert.equal(h.events(), 1);
});

test("an agent can't set a price its host can, when the owner keeps that from agents", async () => {
  const h = harness();
  h.db.put("organizers/org-one", {...h.db.get("organizers/org-one") as FakeData,
    hostAgentPermissions: {[UID]: ["events"]}});
  await assert.rejects(asAgentOf(UID, () => h.save(FULL)), /owner to turn this on for you/u);
  assert.equal(h.events(), 0);
  await h.save(FULL);
  assert.equal(h.events(), 1);
});

test("a retried create replays its receipt, and one that stopped halfway makes no second event", async () => {
  const h = harness();
  const preview = await h.send("preview", FULL);
  assert.equal(h.events(), 0);
  const request = {idempotencyKey: "draft-retry-key-0001", confirm: {commandId: "event.draft", previewHash: preview.previewHash}};
  const applied = await h.send("apply", FULL, request);
  const replayed = await h.send("apply", FULL, request);
  assert.equal(replayed.status, "replayed");
  assert.equal(replayed.result.eventId, applied.result.eventId);
  // As if the last write never landed: the setup services replay their own.
  const [receipt] = h.db.children("commandReceipts").filter(([, data]) => JSON.stringify(data).includes("event.draft"));
  await h.db.collection("commandReceipts").doc(receipt[0]).delete();
  const again = await h.send("apply", FULL, request);
  assert.equal(again.status, "applied");
  assert.equal(again.result.eventId, applied.result.eventId);
  assert.equal(h.events(), 1);
});

test("an edit changes only what it names, and an earlier value can come back", async () => {
  const h = harness();
  const {eventId} = await h.save(FULL);
  await h.save({eventId, capacity: 40});
  assert.equal(h.event(eventId).capacityLimit, 40);
  assert.equal(h.event(eventId).priceInPaise, 50000);
  await h.save({eventId, name: "Harbor Lane Long Run", localStartTime: "06:30"});
  assert.equal(h.event(eventId).name, "Harbor Lane Long Run");
  assert.equal(h.event(eventId).description, FULL.description);
  const {applied} = await h.save({eventId, capacity: 30});
  assert.equal(h.event(eventId).capacityLimit, 30);
  assert.equal(applied.result.draft?.durationMinutes, 90);
  const same = await h.send("preview", {eventId, capacity: 30});
  assert.equal(same.status, "refused");
  assert.deepEqual(same.result.reasons, ["nothing_to_change"]);
});

test("a draft that changed after its preview is previewed again", async () => {
  const h = harness();
  const {eventId} = await h.save(FULL);
  const preview = await h.send("preview", {eventId, capacity: 40});
  await h.save({eventId, name: "Harbor Lane Long Run"});
  await assert.rejects(h.send("apply", {eventId, capacity: 40},
    {confirm: {commandId: "event.draft", previewHash: preview.previewHash}}), /changed/iu);
  assert.equal(h.event(eventId).capacityLimit, 30);
});

test("naming a new venue drops the chosen place, and the preview says so", async () => {
  const h = harness();
  const {eventId} = await h.save(FULL);
  h.db.put(`events/${eventId}`, {...h.event(eventId), meetingLocation: {name: "Harbor Gate", address: "1 Harbor Lane",
    placeId: "place-one", latitude: 18.9, longitude: 72.8, notes: null}, startingPointLat: 18.9, startingPointLng: 72.8});
  assert.equal((await h.send("preview", {eventId, capacity: 40})).result.draft?.placeChosen, true);
  const {preview} = await h.save({eventId, venueName: "Lantern Steps"});
  assert.equal(preview.result.draft?.placeChosen, false);
  assert.match(preview.summary.lines.join(" "), /picks the exact place/u);
  assert.equal(h.event(eventId).meetingLocation, undefined);
});

test("free events carry no refund policy; paid ones ask for one", async () => {
  const h = harness();
  const {eventId, preview} = await h.save({...NEW, capacity: 12, priceMinor: 0, cancellationPolicy: "strict"});
  assert.equal(preview.result.draft?.cancellationPolicy, "notApplicable");
  const paid = await h.send("preview", {eventId, priceMinor: 30000});
  assert.equal(paid.status, "needs_input");
  assert.deepEqual(paid.result.reasons, ["cancellation_policy_needed"]);
  const alone = await h.send("preview", {...NEW, priceMinor: 30000});
  assert.deepEqual(alone.result.reasons, ["capacity_needed", "cancellation_policy_needed"]);
  await h.save({eventId, priceMinor: 30000, cancellationPolicy: "flexible"});
  assert.equal(h.event(eventId).priceInPaise, 30000);
});

test("it asks for what a new event needs and refuses what can't be saved", async () => {
  const h = harness();
  const reasons = async (input: FakeData) => (await h.send("preview", input)).result.reasons;
  assert.deepEqual(await reasons({name: "Harbor Lane Run"}), ["name_and_time_needed"]);
  assert.deepEqual(await reasons({...NEW, name: "   "}), ["name_and_time_needed"]);
  assert.deepEqual(await reasons({...NEW, localDate: "2026-12-01"}), ["start_in_past"]);
  assert.deepEqual(await reasons({...NEW, activity: "dinner", distanceKm: 5}), ["distance_not_used"]);
  assert.deepEqual(await reasons({eventId: "missing", capacity: 5}), ["event_not_found"]);
  h.db.put("events/theirs", seededRecord("events/theirs", {organizerId: "org-two", publicationState: "private", status: "active", setupRevision: 1}));
  assert.deepEqual(await reasons({eventId: "theirs", capacity: 5}), ["event_not_found"]);
  const {eventId} = await h.save(FULL);
  const stored = h.event(eventId);
  h.db.put(`events/${eventId}`, seededRecord(`events/${eventId}`, {...stored, publicationState: "published", firstPublishedAt: Timestamp.fromDate(NOW)}));
  assert.deepEqual(await reasons({eventId, capacity: 5}), ["event_published"]);
  h.db.put(`events/${eventId}`, seededRecord(`events/${eventId}`, {...stored, status: "cancelled"}));
  assert.deepEqual(await reasons({eventId, capacity: 5}), ["event_cancelled"]);
  await assert.rejects(h.send("preview", {...NEW, localDate: "2027-02-30"}));
  // Refused applies write nothing either.
  await h.send("apply", {...NEW, localDate: "2026-12-01"});
  assert.equal(h.events(), 2);
});

test("only a manager with a verified phone can draft", async () => {
  const h = harness();
  await assert.rejects(h.send("preview", NEW, {}, "stranger-uid"), /owners and managers/u);
  await assert.rejects(draftEventHandler({data: {}, auth: {uid: UID, token: {}}} as unknown as CallableRequest<unknown>, h.deps),
    /phone/iu);
});

test("a dinner has no distance, and changing to a run asks for one before publishing", async () => {
  const h = harness();
  const {eventId, preview} = await h.save({...NEW, activity: "dinner"});
  assert.equal(preview.result.draft?.distanceKm, null);
  const {applied} = await h.save({eventId, activity: "running"});
  assert.equal(applied.result.draft?.distanceKm, null);
  assert.ok(applied.result.missing?.includes("distancePace"));
});

test("every activity's format is the one the Host app saves", () => {
  const source = readFileSync(path.join(__dirname, "../../../../../packages/kernel/lib/activity_taxonomy.dart"), "utf8");
  const switched = (getter: string): Record<string, string> => {
    const body = source.slice(source.indexOf(`get ${getter} => switch (this) {`)).split("};")[0].split("{")[1];
    return Object.fromEntries(body.split(",\n").flatMap((arm) => {
      const [kinds, value] = arm.split("=>");
      return value ? kinds.split("||").map((kind) => [kind.trim(), value.trim().replace(/^EventInteractionModel\.|'/gu, "")]) : [];
    }));
  };
  const models = switched("defaultInteractionModel");
  const playbooks = switched("defaultPlaybookId");
  assert.deepEqual(Object.keys(ACTIVITY_FORMATS).sort(), Object.keys(models).sort());
  for (const [kind, format] of Object.entries(ACTIVITY_FORMATS)) {
    assert.deepEqual(format, {interactionModel: models[kind], defaultPlaybookId: playbooks[kind]}, kind);
  }
});
