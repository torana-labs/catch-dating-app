import {expect, it, vi} from "vitest";

vi.mock("../../../shared/firebase/firebase", () => ({}));
import {eventReviewCopy as copy} from "../../../content/eventReview";
import {hackathonPlan, tournamentPlan} from "../../../stories/fixtures/eventPlanFixtures";
import {changedFields, contestsOf, formEditable, groupRows, messageRows, newQuestion, progressionAs, questionDrafts, questionRow, questionsChange,
  resultFor, ruleChoices, runRows, withRule} from "./eventPlanModel";

const zone = {timezone: "Asia/Kolkata", startTimeMillis: Date.UTC(2027, 0, 9, 3, 30)};
const values = (rows: ReadonlyArray<{title: string; value: string}>) => Object.fromEntries(rows.map(({title, value}) => [title, value]));

it("reads a tournament's plan in plain words, at the event's own time", () => {
  expect(values(groupRows(tournamentPlan))).toEqual({"Signs up as": "A pair", "People who come alone": "We find them a partner",
    "How often do you play?": "Balance"});
  expect(values(runRows(tournamentPlan, zone))).toMatchObject({Format: "Pools of 4, then a knockout", Courts: "4",
    "Each match": "15 minutes, then 3 minutes between", Pools: expect.stringMatching(/^24 matches, 9:00.*10:45\sAM$/u),
    Knockout: expect.stringMatching(/^7 matches, 10:48.*11:39\sAM$/u), "Time to spare": "66 minutes"});
});

it("reads a hackathon's plan the same way", () => {
  expect(values(groupRows(hackathonPlan))).toMatchObject({"Signs up as": "A team of 2 to 4", "Your college": "Spread out",
    "What do you do?": "One of each"});
  expect(values(runRows(hackathonPlan, zone))).toMatchObject({Format: "One at a time on stage", Result: "Judges' marks, 1 to 10",
    "On stage": expect.stringMatching(/^15 turns, 12:30/u)});
  // A stage on the event's second day says which day.
  expect(values(runRows(hackathonPlan, {...zone, startTimeMillis: zone.startTimeMillis - 86_400_000}))["On stage"]).toMatch(/Sat/u);
  expect(runRows(hackathonPlan, zone).map(({title}) => title)).not.toContain(copy.run.courts);
  expect(hackathonPlan.questions.slice(1).map(questionRow).map(({value}) => value))
    .toEqual(["Harbor College, Lantern Institute, Other", "Developer, Designer, Product", copy.form.typed]);
  expect(messageRows({...hackathonPlan, messages: ["results"], guestPhotos: false}).map(({value}) => value)).toEqual(["Off", "Off", "On", "Off"]);
});

it("keeps the numbers two formats share, and gives each a result that fits", () => {
  const before = contestsOf(tournamentPlan)!;
  expect(progressionAs("pools", before)).toEqual({kind: "pools", poolSize: 4, matchMinutes: 15, changeoverMinutes: 3});
  const back = progressionAs("poolsThenKnockout", {kind: "pools", poolSize: 3, matchMinutes: 20, changeoverMinutes: 0});
  expect(back).toMatchObject({poolSize: 3, advancePerPool: 2, matchMinutes: 20});
  expect(resultFor("knockout", {kind: "match", allowDraw: true})).toEqual({kind: "match", allowDraw: false});
  expect(resultFor("turns", {kind: "match", allowDraw: false}).kind).toBe("judged");
  expect(contestsOf({...tournamentPlan, progression: {kind: "continuous"}})).toBeNull();
});

it("offers the form's choices and the activity's facts, and changes one rule at a time", () => {
  const choices = ruleChoices(hackathonPlan);
  expect(choices.map(({label}) => label)).toEqual(["Your college", "What do you do?", "Skill", "Pace", "Role"]);
  expect(choices[2].modes).not.toContain("split");
  const college = choices[0].fact;
  expect(withRule(hackathonPlan.rules, college, "together")[0]).toEqual({fact: college, mode: "together", strength: "strong"});
  expect(withRule(hackathonPlan.rules, college, null)).toHaveLength(1);
  expect(withRule([], choices[2].fact, "balance")).toEqual([{fact: choices[2].fact, mode: "balance", strength: "medium"}]);
});

it("writes back only its own questions, and drops a rule whose question lost its answers", () => {
  const drafts = questionDrafts(hackathonPlan.questions);
  expect(drafts.map(({key}) => key)).toEqual(["college", "role", "idea"]);
  expect(questionsChange(hackathonPlan, drafts)).toEqual({questions: [
    {key: "college", label: "Your college", required: true, kind: "singleChoice", options: ["Harbor College", "Lantern Institute"], allowsOther: true},
    {key: "role", label: "What do you do?", required: true, kind: "singleChoice", options: ["Developer", "Designer", "Product"]},
    {key: "idea", label: "What would you like to build?", required: false, kind: "shortText"},
  ]});
  const typed = questionsChange(hackathonPlan, drafts.map((draft) => draft.key === "role" ? {...draft, answers: " \n"} : draft));
  expect(typed.rules).toEqual([hackathonPlan.rules[0]]);
  expect(newQuestion(["question1"]).key).toBe("question2");
  const other = {...hackathonPlan.questions[1], kind: "rating"};
  expect(formEditable({...hackathonPlan, questions: [other]})).toBe(false);
  expect(formEditable({...hackathonPlan, questions: [{...other, fromPlan: false}]})).toBe(true);
});

it("sends only the fields that changed", () => {
  expect(changedFields({name: "Harbor Open", priceMinor: 0, capacity: 32}, {name: "Harbor Open", priceMinor: 80000, capacity: 32})).toEqual({priceMinor: 0});
});
