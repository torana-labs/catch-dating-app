import assert from "node:assert/strict";
import test from "node:test";
import type {
  EventFormatSnapshot,
} from "../../platform/generated/firestoreAdminTypes";
import {
  EventRunSettings,
  eventRunSettingsFor,
  eventRunSettingsProblems,
} from "./eventRunSettings";

const format = (
  interactionModel: EventFormatSnapshot["interactionModel"]
): EventFormatSnapshot =>
  ({version: 1, activityKind: "openActivity", interactionModel});
const structureConfig = {balanceActivityAttributes: [] as string[]};
const formRule = (featureId: string, weight: number) => ({featureId,
  formId: "form-1", versionId: "version-1", questionId: "question-1",
  transformVersion: 1, kind: "category" as const,
  mode: "preferDifferent" as const, weight, optionIds: ["a", "b"]});

const person = {kind: "person", minMembers: 1, maxMembers: 1,
  placeSolo: true} as const;
const tournament: EventRunSettings = {version: 1,
  entry: {kind: "pair", minMembers: 1, maxMembers: 2, placeSolo: true},
  rules: [{fact: {source: "activity", key: "skillBand"}, mode: "balance",
    strength: "strong"}],
  progression: {kind: "poolsThenKnockout", poolSize: 4, advancePerPool: 2,
    thirdPlace: false,
    matchMinutes: 20, changeoverMinutes: 5},
  result: {kind: "match", allowDraw: false}, messages: [], guestPhotos: false};
const hackathon: EventRunSettings = {version: 1,
  entry: {kind: "team", minMembers: 1, maxMembers: 4, placeSolo: true},
  rules: [
    {fact: {source: "form", key: "college"}, mode: "split",
      strength: "strong"},
    {fact: {source: "form", key: "role"}, mode: "oneOfEach",
      strength: "strong"}],
  progression: {kind: "turns", turnMinutes: 5, changeoverMinutes: 1},
  result: {kind: "judged", minimumMark: 0, maximumMark: 10},
  messages: [], guestPhotos: false};

test("an event from before run settings reads as what it already does", () => {
  const expected = {
    pacePods: ["rounds", "completion"],
    pairedRotations: ["rounds", "points"],
    teamRotations: ["rounds", "points"],
    seatedTable: ["rounds", "none"],
    freeFormMixer: ["rounds", "none"],
    routeStops: ["rounds", "none"],
    hostLedProgram: ["continuous", "none"],
    openFormat: ["continuous", "none"],
  } as const;
  for (const [model, [progression, result]] of Object.entries(expected)) {
    const settings = eventRunSettingsFor({structureConfig},
      format(model as EventFormatSnapshot["interactionModel"]));
    assert.deepEqual(settings, {version: 1, entry: person, rules: [],
      progression: {kind: progression}, result: {kind: result},
      messages: [], guestPhotos: false}, model);
    assert.deepEqual(eventRunSettingsProblems(settings), [], model);
  }
});

test("the three attribute lists and form rules read as one rule list", () => {
  const {rules} = eventRunSettingsFor({
    structureConfig: {...structureConfig,
      balanceActivityAttributes: ["skillBand"],
      // Named twice: the engine keeps the first, balance.
      clusterActivityAttributes: ["skillBand", "paceBand"],
      coverActivityAttributes: ["gender"]},
    assignmentFeatureRules: [formRule("college", 1), formRule("major", 2),
      formRule("role", 3), formRule("unused", 0)],
  }, format("teamRotations"));
  assert.deepEqual(rules.map(({fact, mode, strength}) =>
    [fact.source, fact.key, mode, strength]), [
    ["activity", "skillBand", "balance", "medium"],
    ["activity", "paceBand", "together", "medium"],
    ["profile", "gender", "oneOfEach", "medium"],
    ["form", "college", "split", "light"],
    ["form", "major", "split", "medium"],
    ["form", "role", "split", "strong"],
  ]);
});

test("saved run settings win over older fields", () => {
  assert.deepEqual(eventRunSettingsFor({structureConfig,
    runSettings: tournament}, format("pairedRotations")), tournament);
  // Settings saved before these choices existed read as nothing chosen.
  const {messages, guestPhotos, ...older} = tournament;
  assert.deepEqual(eventRunSettingsFor({structureConfig, runSettings: older},
    format("pairedRotations")), {...older, messages, guestPhotos});
});

test("a tournament and a hackathon are both settings of one shape", () => {
  assert.deepEqual(eventRunSettingsProblems(tournament), []);
  assert.deepEqual(eventRunSettingsProblems(hackathon,
    new Set(["college", "role"])), []);
});

test("settings that cannot run are refused with a reason", () => {
  const refused = (change: Partial<EventRunSettings>, reason: RegExp,
    base = tournament) => {
    const problems = eventRunSettingsProblems({...base, ...change});
    assert.ok(problems.some((problem) => reason.test(problem)),
      JSON.stringify(problems));
  };
  refused({result: {kind: "points"}}, /need a match result/u);
  refused({progression: {kind: "rounds"}}, /needs pools or a knockout/u);
  refused({result: {kind: "match", allowDraw: true}}, /cannot be drawn/u);
  refused({progression: {kind: "poolsThenKnockout", poolSize: 4,
    advancePerPool: 4, thirdPlace: false,
    matchMinutes: 20, changeoverMinutes: 5}}, /Fewer entries/u);
  refused({result: {kind: "points"}}, /marked by judges, or not/u, hackathon);
  refused({entry: {...tournament.entry, minMembers: 3}}, /smallest entry/u);
  refused({entry: {...tournament.entry, maxMembers: 3}}, /pair has two/u);
  refused({entry: {...person, maxMembers: 2}}, /enters alone/u);
  refused({entry: {...hackathon.entry, maxMembers: 1}}, /at least two/u);
  refused({rules: [...tournament.rules, ...tournament.rules]}, /same fact/u);
  refused({}, /No form question is mapped for college/u, hackathon);
  refused({progression: {kind: "rounds"}}, /give entries turns/u, hackathon);
  refused({...eventRunSettingsFor({structureConfig}, format("openFormat")),
    messages: ["upNext"]}, /next/u);
  refused({...eventRunSettingsFor({structureConfig}, format("openFormat")),
    messages: ["results"]}, /result/u);
  refused({result: {kind: "judged", minimumMark: 10, maximumMark: 10}},
    /lowest mark/u, hackathon);
});
