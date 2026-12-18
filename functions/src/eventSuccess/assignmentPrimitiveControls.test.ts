import assert from "node:assert/strict";
import test from "node:test";
import {
  activityAttributesForProfile,
  activityAttributesForRosterEntry,
  activityAttributesForRuntimeProfile,
  assignmentConstraintsForStructureConfig,
  engineInputsForStructureConfig,
  paceBandForRange,
  rotationPolicyForStructureConfig,
} from "./assignmentPrimitiveControls";

test("builds every structure engine input from one saved config", () => {
  const inputs = engineInputsForStructureConfig({
    rotationRepeatStrategy: "allowWhenExhausted",
    maxPairMeetings: 3,
    balanceActivityAttributes: ["paceBand"],
    clusterActivityAttributes: ["gender"],
    coverActivityAttributes: ["skillBand", "paceBand"],
    arrivalGroupPolicy: "spread",
  });
  assert.deepEqual(inputs.constraints, {
    activity: {balanceAttributes: ["paceBand"], clusterAttributes: ["gender"]},
  });
  assert.deepEqual(inputs.rotationPolicy, {
    repeatStrategy: "allowWhenExhausted",
    maxPairMeetings: 3,
  });
  assert.deepEqual(inputs.attributeObjectives,
    [{attribute: "skillBand", mode: "cover", weight: 40}]);
  assert.equal(inputs.arrivalGroupPolicy, "spread");
  assert.deepEqual([...inputs.optInProfileAttributes], ["gender"]);

  const empty = engineInputsForStructureConfig(undefined);
  assert.deepEqual(empty.constraints, {});
  assert.deepEqual(empty.attributeObjectives, []);
  assert.equal(empty.arrivalGroupPolicy, undefined);
  assert.equal(empty.optInProfileAttributes.size, 0);
});

test("roster attributes gain gender or age band only on opt-in", () => {
  const entry = {
    activityAttributes: {skillBand: "beginner"},
    gender: "woman",
    profile: {dateOfBirth: {toDate: () => new Date(Date.UTC(1994, 5, 1))}},
  };
  const atMillis = Date.UTC(2026, 4, 21);
  const none = activityAttributesForRosterEntry(entry,
    engineInputsForStructureConfig({
      clusterActivityAttributes: ["skillBand"],
    }), atMillis);
  assert.equal(none, entry.activityAttributes,
    "no opt-in returns the bag untouched");
  assert.deepEqual(none, {skillBand: "beginner"});
  assert.deepEqual(activityAttributesForRosterEntry(entry,
    engineInputsForStructureConfig({
      coverActivityAttributes: ["gender"],
    }), atMillis), {skillBand: "beginner", gender: "woman"});
  assert.deepEqual(activityAttributesForRosterEntry(entry,
    engineInputsForStructureConfig({
      balanceActivityAttributes: ["ageBand"],
    }), atMillis), {skillBand: "beginner", ageBand: "30-34"});
});

test("sanitizes saved rotation repeat policy controls", () => {
  assert.deepEqual(
    rotationPolicyForStructureConfig({
      rotationRepeatStrategy: "allowWhenExhausted",
      maxPairMeetings: 4.8,
    }),
    {
      repeatStrategy: "allowWhenExhausted",
      maxPairMeetings: 4,
    }
  );
  assert.deepEqual(
    rotationPolicyForStructureConfig({
      rotationRepeatStrategy: "unknown",
      maxPairMeetings: 0,
    }),
    {
      repeatStrategy: "avoid",
      maxPairMeetings: 1,
    }
  );
});

test("sanitizes saved activity assignment controls", () => {
  assert.deepEqual(
    assignmentConstraintsForStructureConfig({
      balanceActivityAttributes: [
        "skillBand",
        "bad",
        "paceBand",
        "skillBand",
      ],
      clusterActivityAttributes: ["paceBand", "roleBand", "roleBand"],
    }),
    {
      activity: {
        balanceAttributes: ["skillBand", "paceBand"],
        clusterAttributes: ["roleBand"],
      },
    }
  );
});

test("extracts pace bands only from real run preference signal", () => {
  assert.deepEqual(
    activityAttributesForProfile({
      activityPreferences: {
        running: {
          paceMinSecsPerKm: 300,
          paceMaxSecsPerKm: 420,
          preferredDistances: [],
          runningReasons: [],
          preferredRunTimes: [],
          version: 0,
        },
      },
    }),
    {}
  );
  assert.deepEqual(
    activityAttributesForProfile({
      activityPreferences: {
        running: {
          paceMinSecsPerKm: 420,
          paceMaxSecsPerKm: 480,
          preferredDistances: [],
          runningReasons: [],
          preferredRunTimes: [],
          version: 0,
        },
      },
    }),
    {paceBand: "easy"}
  );
});

test("preserves runtime pace and skill bands for assignment constraints",
  () => {
    assert.deepEqual(activityAttributesForRuntimeProfile({
      paceBand: "moderate",
      skillBand: "intermediate",
    }), {paceBand: "moderate", skillBand: "intermediate"});
    assert.deepEqual(activityAttributesForRuntimeProfile({
      paceBand: null,
      skillBand: null,
    }), {});
  });

test("buckets pace ranges for assignment clustering", () => {
  assert.equal(paceBandForRange(280, 300), "competitive");
  assert.equal(paceBandForRange(320, 360), "fast");
  assert.equal(paceBandForRange(390, 420), "moderate");
  assert.equal(paceBandForRange(450, 510), "easy");
  assert.equal(paceBandForRange(0, 420), undefined);
});
