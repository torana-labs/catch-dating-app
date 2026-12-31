import assert from "node:assert/strict";
import test from "node:test";
import {
  activityAttributesForProfile,
  activityAttributesForRosterEntry,
  activityAttributesForRuntimeProfile,
  engineInputsForPlan,
  paceBandForRange,
  rotationPolicyForStructureConfig,
} from "./assignmentPrimitiveControls";
import type {EventRunSettings} from
  "../../formats/eventRunSettings";

test("builds every structure engine input from one saved config", () => {
  const inputs = engineInputsForPlan({structureConfig: {
    rotationRepeatStrategy: "allowWhenExhausted",
    maxPairMeetings: 3,
    balanceActivityAttributes: ["paceBand"],
    clusterActivityAttributes: ["gender"],
    coverActivityAttributes: ["skillBand", "paceBand"],
    arrivalGroupPolicy: "spread",
  }});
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

  const empty = engineInputsForPlan({});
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
    engineInputsForPlan({structureConfig: {
      clusterActivityAttributes: ["skillBand"],
    }}), atMillis);
  assert.equal(none, entry.activityAttributes,
    "no opt-in returns the bag untouched");
  assert.deepEqual(none, {skillBand: "beginner"});
  assert.deepEqual(activityAttributesForRosterEntry(entry,
    engineInputsForPlan({structureConfig: {
      coverActivityAttributes: ["gender"],
    }}), atMillis), {skillBand: "beginner", gender: "woman"});
  assert.deepEqual(activityAttributesForRosterEntry(entry,
    engineInputsForPlan({structureConfig: {
      balanceActivityAttributes: ["ageBand"],
    }}), atMillis), {skillBand: "beginner", ageBand: "30-34"});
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
    engineInputsForPlan({structureConfig: {
      balanceActivityAttributes: [
        "skillBand",
        "bad",
        "paceBand",
        "skillBand",
      ],
      clusterActivityAttributes: ["paceBand", "roleBand", "roleBand"],
    }}).constraints,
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

test("saved run settings drive the engine, or are refused with a reason",
  () => {
    const rule = {fact: {source: "activity" as const, key: "skillBand"},
      mode: "balance" as const, strength: "medium" as const};
    const runSettings: EventRunSettings = {version: 1,
      entry: {kind: "person", minMembers: 1, maxMembers: 1, placeSolo: true},
      rules: [rule], progression: {kind: "rounds"}, result: {kind: "points"},
      messages: [], guestPhotos: false};
    assert.deepEqual(engineInputsForPlan({runSettings,
      structureConfig: {clusterActivityAttributes: ["paceBand"]},
    }).constraints, {activity: {balanceAttributes: ["skillBand"],
      clusterAttributes: []}});
    // The activity lists know one strength and no split, so a rule they
    // can't carry is left for the engine to score as a fact.
    const strong = {...rule, strength: "strong" as const};
    const scored = engineInputsForPlan({
      runSettings: {...runSettings, rules: [strong]}});
    assert.deepEqual(scored.constraints, {});
    assert.deepEqual(scored.rules, [strong]);
    const refused = (change: Partial<EventRunSettings>, reason: RegExp) =>
      assert.throws(() => engineInputsForPlan({
        runSettings: {...runSettings, ...change}}), reason);
    const pair = {kind: "pair" as const, minMembers: 1, maxMembers: 2,
      placeSolo: true};
    assert.deepEqual(engineInputsForPlan({runSettings:
      {...runSettings, entry: pair}, structureConfig: {unitSize: 2}}).entry,
    pair);
    refused({entry: {...pair, placeSolo: false}}, /People who come alone/u);
    const knockout = {progression: {kind: "knockout" as const,
      thirdPlace: false, matchMinutes: 20, changeoverMinutes: 5},
    result: {kind: "match" as const, allowDraw: false}};
    assert.throws(() => engineInputsForPlan({...knockout,
      structureConfig: {rotationIntervalMinutes: 15}}), /Turn off rounds/u);
    assert.doesNotThrow(() => engineInputsForPlan(knockout));
    // Chosen on their own, the older formats' own settings can't be swapped.
    assert.throws(() => engineInputsForPlan({result: {kind: "rank"}}),
      /format decides/u);
    refused({rules: [{...rule, fact: {source: "attendance",
      key: "favourite"}}]}, /Groups can't use favourite yet/u);
    refused({result: {kind: "match", allowDraw: false}}, /needs pools/u);
  });
