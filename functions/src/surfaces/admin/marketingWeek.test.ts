import assert from "node:assert/strict";
import test from "node:test";
import type {EventPublicPageDocument} from
  "../../platform/generated/eventPublicPageDocument";
import {
  buildMarketingWeek,
  firstSentence,
  type MarketingDecision,
} from "./marketingWeek";

const now = new Date("2026-06-25T08:30:00.000Z");

function page(eventId: string, change: {
  title?: string; kind?: string; photoUrl?: string | null;
  state?: string; priceHidden?: true; external?: boolean;
} = {}): EventPublicPageDocument {
  const event = {
    id: eventId, title: change.title ?? eventId,
    activityKind: change.kind ?? "pubQuiz",
    startTime: "2026-06-26T14:00:00.000Z", endTime: null,
    timezone: "Asia/Kolkata", location: "The Yard",
    summary: "Six rounds of questions.", priceLabel: "₹300",
    ...(change.external ? {sourceHref: "https://tickets.example.test/quiz",
      sourceLabel: "Tickets"} : {photoUrl: change.photoUrl ?? null}),
    ...(change.priceHidden ? {priceHidden: true} : {}),
  };
  return {
    eventId, path: `/events/${eventId}/`,
    item: {source: change.external ? "external" : "catch", event},
    capacity: {state: change.state ?? "open"},
    organizer: {name: "Yard Quiz", verified: false, city: "Pune"},
  } as unknown as EventPublicPageDocument;
}

const week = (pages: EventPublicPageDocument[],
  decisions: Record<string, Partial<MarketingDecision>> = {}) =>
  buildMarketingWeek(pages, new Map(Object.entries(decisions)
    .map(([key, value]) => [key, {decision: "approve", note: null,
      reviewer: "admin-1", reviewedAt: null, edits: {}, ...value}])), now);
const picks = (result: ReturnType<typeof week>) =>
  (result.sets[0]?.items as Array<Record<string, unknown>> ?? []);

test("one activity does not fill the top of a post", () => {
  const result = week([page("quiz-1"), page("quiz-2"), page("quiz-3"),
    page("run", {kind: "socialRun"})]);
  assert.deepEqual(picks(result).map(({eventCandidateId}) => eventCandidateId),
    ["quiz-1", "run", "quiz-2", "quiz-3"]);
  assert.deepEqual(picks(result).map(({rank}) => rank), [1, 2, 3, 4]);
});

test("approved events come first, then ones that can be booked", () => {
  const result = week([page("full", {state: "full", kind: "dinner"}),
    page("open", {kind: "padel"}), page("approved", {kind: "tennis"})],
  {"event_candidate:approved": {}});
  assert.deepEqual(picks(result).map(({eventCandidateId}) => eventCandidateId),
    ["approved", "open", "full"]);
});

test("the same event listed twice is shown once, keeping the better one",
  () => {
    const result = week([page("a", {title: "Quiz Night"}),
      page("b", {title: "Quiz  night", photoUrl: "https://example.test/q"})]);
    assert.deepEqual(result.events.map(({id}) => id), ["b"]);
    assert.equal(result.duplicateGroups, 1);
    assert.deepEqual((result.events[0].dedupe as Record<string, unknown>)
      .duplicateCandidateIds, ["a"]);
  });

test("a hidden price stays hidden and what to check is named", () => {
  const [event] = week([page("quiz", {priceHidden: true, state: "full"})])
    .events;
  assert.equal(event.price, "");
  assert.deepEqual(event.warnings, ["Full", "Price not public yet",
    "No photo"]);
  const [elsewhere] = week([page("x", {external: true})]).events;
  assert.equal(elsewhere.sourceUrl, "https://tickets.example.test/quiz");
  assert.equal(elsewhere.requiresVerification, true);
});

test("a pick keeps its edited words; a refused one stays, last", () => {
  const pages = [page("quiz"), page("run", {kind: "socialRun"})];
  const result = week(pages, {
    "recommendation_item:pick-quiz": {edits: {title: "Pub quiz, new host"}},
    "recommendation_item:pick-run": {decision: "reject"},
  });
  assert.deepEqual(picks(result).map(({title}) => title),
    ["Pub quiz, new host", "run"]);
  assert.deepEqual(result.events.map(({reviewState}) => reviewState),
    ["approved", "rejected"]);
});

test("a long description is cut at a word", () => {
  assert.equal(firstSentence("Short one. And more."), "Short one.");
  const cut = firstSentence("word ".repeat(60));
  assert.ok(cut.length <= 140);
  assert.match(cut, /word…$/u);
});
