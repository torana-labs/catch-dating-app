import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {resolve} from "node:path";
import {test} from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {
  EventDocument, EventFormatSnapshot, OrganizerDocument,
} from "../../platform/generated/firestoreAdminTypes";
import {
  buildEventSuccessPlanDoc, eventSuccessDefaultsFromGuide,
  type EventSuccessPlanDefaults,
} from "./eventSuccessPlan";

type HostDefaults = OrganizerDocument["hostDefaults"];

const fixture = JSON.parse(readFileSync(resolve(__dirname,
  "../../../../contracts/fixtures/valid/event_doc.json"), "utf8"));
const format = (activityKind: string, interactionModel: string) =>
  ({...fixture.eventFormat, activityKind, interactionModel,
    defaultPlaybookId: undefined}) as EventFormatSnapshot;
const dinner = format("dinner", "seatedTable");
const pickleball = format("pickleball", "pairedRotations");
const run = format("socialRun", "pacePods");

/** The plan an event of this format and size gets from a saved guide. */
function planFor(eventFormat: EventFormatSnapshot, capacityLimit: number,
  hostDefaults?: HostDefaults) {
  return buildEventSuccessPlanDoc({eventId: "event1", organizerId: "org1",
    event: {...fixture, eventFormat, capacityLimit,
      startTime: Timestamp.fromMillis(1_900_000_000_000),
      endTime: Timestamp.fromMillis(1_900_003_600_000)} as EventDocument,
    defaults: eventSuccessDefaultsFromGuide(hostDefaults, eventFormat,
      capacityLimit),
    serverTimestamp: () => 0 as unknown as FirebaseFirestore.FieldValue});
}

/** The guide as the app saves it: every field, sized for a typical event. */
const dinnerGuide: EventSuccessPlanDefaults = {
  enabled: true, playbookId: "dinner_table_mixer",
  selectedModuleIds: ["host_script", "micro_pods"],
  moduleSelectionConfigured: true, hostGoal: "Everyone tries a new table.",
  attendeePrompt: "Bring one story.",
  structureConfig: {unitKind: "tables", unitSize: 4, unitCount: null,
    rotationIntervalMinutes: 30, topology: "adjacency",
    resourceCapacity: {concurrentUnits: 8, resourceLabelId: "table",
      seatsPerUnit: 4},
    revealCountdownSeconds: 20, rotationRepeatStrategy: "avoid",
    maxPairMeetings: 1},
};
const saved = (eventSuccess: EventSuccessPlanDefaults): HostDefaults =>
  ({primaryActivityKind: "dinner", eventSuccess,
    eventSuccessByActivityKind: {dinner: eventSuccess}}) as HostDefaults;

test("an event starts with the tools and words of the saved guide", () => {
  const plan = planFor(dinner, 30, saved(dinnerGuide));
  assert.deepEqual(plan.selectedModuleIds, ["host_script", "micro_pods"]);
  assert.equal(plan.hostGoal, "Everyone tries a new table.");
  assert.equal(plan.attendeePrompt, "Bring one story.");
  const structure = plan.structureConfig as Record<string, unknown>;
  assert.equal(structure.revealCountdownSeconds, 20);
  assert.equal(structure.maxPairMeetings, 1);
});

test("recommended table numbers follow the event, chosen ones stay", () => {
  const units = (concurrentUnits: number) => {
    const guide = {...dinnerGuide, structureConfig: {
      ...dinnerGuide.structureConfig!, resourceCapacity: {
        concurrentUnits, resourceLabelId: "table" as const,
        seatsPerUnit: 4}}};
    const plan = planFor(dinner, 48, saved(guide));
    return (plan.structureConfig as {resourceCapacity:
      {concurrentUnits: number}}).resourceCapacity.concurrentUnits;
  };
  // Eight tables is what the app fills in for a typical dinner of 30.
  assert.equal(units(8), 12);
  assert.equal(units(5), 5);
});

test("a guide for everyone together covers this event's guests", () => {
  const plan = planFor(run, 60, {primaryActivityKind: "socialRun",
    eventSuccess: {enabled: true, playbookId: "social_run_light",
      structureConfig: {unitKind: "wholeGroup", unitSize: 22, unitCount: 1,
        rotationIntervalMinutes: null, topology: "set",
        revealCountdownSeconds: 10}}} as HostDefaults);
  assert.equal((plan.structureConfig as {unitSize: number}).unitSize, 60);
});

test("a guide for another kind of event lends its words, not its groups",
  () => {
    const plan = planFor(pickleball, 16, saved(dinnerGuide));
    assert.equal(plan.playbookId, "pickleball_rotations");
    assert.equal(plan.hostGoal, "Everyone tries a new table.");
    assert.deepEqual(plan.structureConfig,
      planFor(pickleball, 16).structureConfig);
    assert.deepEqual(plan.selectedModuleIds,
      planFor(pickleball, 16).selectedModuleIds);
  });

test("a guide that is off or missing gives the format's own plan", () => {
  const plain = planFor(dinner, 30);
  assert.deepEqual(planFor(dinner, 30,
    saved({...dinnerGuide, enabled: false})), plain);
  assert.equal(plain.playbookId, "dinner_table_mixer");
});

test("a plan keeps the format's courts and tables without a guide", () => {
  const courts = planFor(pickleball, 16).structureConfig as
    Record<string, unknown>;
  assert.equal(courts.topology, "sequence");
  assert.deepEqual(courts.resourceCapacity, {concurrentUnits: null,
    resourceLabelId: "court", seatsPerUnit: null});
  const tables = planFor(dinner, 30).structureConfig as
    Record<string, unknown>;
  assert.equal(tables.topology, "adjacency");
  assert.deepEqual(tables.resourceCapacity, {concurrentUnits: 8,
    resourceLabelId: "table", seatsPerUnit: 4});
});
