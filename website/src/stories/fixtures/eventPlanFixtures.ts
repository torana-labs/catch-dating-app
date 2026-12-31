import type {EventRunPlan} from "../../shared/firebase/firebase";

// The two plans event.plan starts from, for a tournament and a hackathon.
// Every name and time is made up.
const at = (hour: number, minute = 0) => Date.UTC(2027, 0, 9, hour, minute);
const skill = ["New to it", "Play sometimes", "Play often"];

export const tournamentPlan: EventRunPlan = {
  entry: {kind: "pair", minMembers: 2, maxMembers: 2, placeSolo: true},
  rules: [{fact: {source: "form", key: "skill"}, mode: "balance", strength: "strong"}],
  progression: {kind: "poolsThenKnockout", poolSize: 4, advancePerPool: 2, thirdPlace: false, matchMinutes: 15, changeoverMinutes: 3},
  result: {kind: "match", allowDraw: false}, messages: ["start", "upNext", "results"], messagesOn: false, guestPhotos: true, courts: 4,
  questions: [
    {key: "displayName", label: "Your name", kind: "displayName", options: [], allowsOther: false, required: true, usedForGrouping: false,
      sensitive: false, fromPlan: false},
    {key: "skill", label: "How often do you play?", kind: "singleChoice", options: skill, allowsOther: false, required: true,
      usedForGrouping: true, sensitive: false, fromPlan: true},
  ],
  schedule: {entryCount: 16, contestCount: 31, startsAtMillis: at(3, 30), endsAtMillis: at(6, 24), spareMinutes: 66, stages: [
    {stage: "pool", roundIndex: 0, contestCount: 24, startsAtMillis: at(3, 30), endsAtMillis: at(5, 15)},
    {stage: "knockout", roundIndex: 0, contestCount: 4, startsAtMillis: at(5, 18), endsAtMillis: at(5, 33)},
    {stage: "knockout", roundIndex: 1, contestCount: 2, startsAtMillis: at(5, 36), endsAtMillis: at(5, 51)},
    {stage: "knockout", roundIndex: 2, contestCount: 1, startsAtMillis: at(5, 54), endsAtMillis: at(6, 9)},
  ]},
};

export const hackathonPlan: EventRunPlan = {
  ...tournamentPlan,
  entry: {kind: "team", minMembers: 2, maxMembers: 4, placeSolo: true},
  rules: [
    {fact: {source: "form", key: "college"}, mode: "split", strength: "strong"},
    {fact: {source: "form", key: "role"}, mode: "oneOfEach", strength: "strong"},
  ],
  progression: {kind: "turns", turnMinutes: 5, changeoverMinutes: 2}, result: {kind: "judged", minimumMark: 1, maximumMark: 10}, courts: null,
  questions: [
    tournamentPlan.questions[0],
    {...tournamentPlan.questions[1], key: "college", label: "Your college", options: ["Harbor College", "Lantern Institute"], allowsOther: true},
    {...tournamentPlan.questions[1], key: "role", label: "What do you do?", options: ["Developer", "Designer", "Product"]},
    {...tournamentPlan.questions[1], key: "idea", label: "What would you like to build?", kind: "shortText", options: [], usedForGrouping: false,
      required: false},
  ],
  schedule: {entryCount: 15, contestCount: 15, startsAtMillis: at(25, 47), endsAtMillis: at(27, 30), spareMinutes: 1337, stages: [
    {stage: "turn", roundIndex: 0, contestCount: 15, startsAtMillis: at(25, 47), endsAtMillis: at(27, 30)}]},
};
