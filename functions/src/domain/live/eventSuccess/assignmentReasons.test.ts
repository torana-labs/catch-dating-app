import assert from "node:assert/strict";
import {test} from "node:test";
import {changingReason, groupReason, partnerReason, sitOutReason} from
  "./assignmentReasons";

const kinds = ["wholeGroup", "pods", "pairs", "teams", "tables"] as const;
const compatibilities = ["mutual_interest", "questionnaire_match",
  "one_way_interest", "social"];

const everyReason = [
  ...kinds.flatMap((unitKind) => ["generated_v1", "host_override_v1"].flatMap(
    (source) => [1, 5].flatMap((groupSize) => [0, 3].map((mutualDyadCount) =>
      groupReason({unitKind, source, groupSize, mutualDyadCount}))))),
  ...compatibilities.flatMap((compatibility) =>
    ["generated_v1", "host_override_v1"].flatMap((source) =>
      [true, false].map((repeatedPeer) =>
        partnerReason({compatibility, source, repeatedPeer})))),
  ...[1, 3].flatMap((rounds) => [...kinds, "partners" as const]
    .map((kind) => changingReason(rounds, kind))),
  sitOutReason(true), sitOutReason(false),
];

test("a guest reads why they are at their table in plain words", () => {
  const table = {unitKind: "tables" as const, source: "generated_v1",
    groupSize: 4, mutualDyadCount: 0};
  assert.equal(groupReason(table), "A mix of people for you to meet.");
  assert.equal(groupReason({...table, source: "host_override_v1"}),
    "Your host chose this table for you.");
  assert.equal(groupReason({...table, groupSize: 1}), "This is your table.");
  assert.equal(changingReason(3, "tables"),
    "You change tables so you meet more people.");
  assert.equal(changingReason(1, "partners"), "This is your partner.");
  for (const reason of everyReason) {
    assert.match(reason, /\.$/u);
    assert.doesNotMatch(reason,
      /dyad|peer|override|fallback|assign|compatib|rotation/iu);
  }
});

test("no reason tells a guest who is interested in whom", () => {
  // The same words whether the interest is mutual, one-way or none.
  const reasons = ["mutual_interest", "one_way_interest", "social"]
    .map((compatibility) => partnerReason({compatibility,
      source: "generated_v1", repeatedPeer: false}));
  assert.equal(new Set(reasons).size, 1);
  assert.doesNotMatch(everyReason.join(" "), /interest/iu);
});
