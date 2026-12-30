import assert from "node:assert/strict";
import test from "node:test";
import {CallableRequest} from "firebase-functions/v2/https";
import {
  adminCreateMarketingContentDraftHandler,
  adminGetMarketingOpsDashboardHandler,
  adminRecordMarketingReviewDecisionHandler,
  decisionIdForMarketingTarget,
} from "./marketingOps";
import {BRAND} from "../../platform/generated/brand";
import {type FakeData, FakeFirestore} from
  "../../platform/testing/fakeFirestore";
import {seededRecords} from
  "../../platform/testing/storedRecord";

import {publicPageItem} from "../../platform/testing/publicPageItem";

function harness(initialDocs: Record<string, FakeData | undefined> = {}) {
  const firestore = new FakeFirestore(initialDocs);
  return {
    firestore,
    deps: {
      firestore: () => firestore.asFirestore(),
      serverTimestamp: () =>
        "SERVER_TIMESTAMP" as unknown as FirebaseFirestore.FieldValue,
      now: () => new Date("2026-06-25T08:30:00.000Z"),
    },
  };
}

function callableRequest(
  uid: string | null,
  data: Record<string, unknown>,
  token: Record<string, unknown> = {}
): CallableRequest<unknown> {
  return {
    auth: uid ? {uid, token} as CallableRequest["auth"] : undefined,
    data,
    rawRequest: {headers: {}} as CallableRequest["rawRequest"],
  } as CallableRequest<unknown>;
}

function approvalPayload(overrides: FakeData = {}) {
  return {
    targetType: "event_candidate",
    targetId: "mumbai-2026-06-experimenter-colaba-photo",
    decision: "approve",
    runId: "mumbai-2026-06-22-weekly-event-guide",
    note: "Reviewed for marketing recommendation use.",
    edits: {
      title: "Photo Exhibition at Experimenter",
      sourceUrl: "https://www.instagram.com/p/DZK5ZZFjN_W/",
    },
    checklist: {
      sourceReviewed: true,
      dateReviewed: true,
      venueReviewed: true,
      copyReviewed: true,
      rightsReviewed: false,
      noCatchHostingImplied: true,
    },
    ...overrides,
  };
}

/** A public event page as the website reads it; only what Marketing uses. */
function page(eventId: string, overrides: {
  title?: string; startTime?: string; city?: string; activityKind?: string;
  photoUrl?: string | null; location?: string; summary?: string;
  state?: "open" | "full"; cancelled?: boolean;
} = {}): FakeData {
  return {
    schemaVersion: 1, eventId, organizerId: "organizer-1",
    path: `/events/${eventId}/`,
    ...(overrides.cancelled ? {cancelled: true} : {}),
    item: {...publicPageItem({
      id: eventId, title: overrides.title ?? "Harbour Photo Walk",
      activityKind: overrides.activityKind ?? "openActivity",
      startTime: overrides.startTime ?? "2026-06-26T14:00:00.000Z",
      endTime: null, timezone: "Asia/Kolkata",
      location: overrides.location ?? "Pier Gate",
      summary: overrides.summary ??
        "An evening walk with a camera. Bring any lens.",
      photoUrl: overrides.photoUrl === undefined ?
        "https://example.test/walk.jpg" : overrides.photoUrl,
      priceLabel: "Free",
    }), eventId, path: `/events/${eventId}/`},
    capacity: {state: overrides.state ?? "open"},
    organizer: {name: "Harbour Walks", verified: true,
      city: overrides.city ?? "Mumbai"},
  };
}

async function dashboard(h: ReturnType<typeof harness>) {
  const {bridge} = await adminGetMarketingOpsDashboardHandler(
    callableRequest("admin-1", {}, {support: true}), h.deps);
  return bridge as FakeData & {
    summary: FakeData; eventCandidates: FakeData[]; contentDrafts: FakeData[];
    recommendationSets: Array<FakeData & {items: FakeData[]}>;
  };
}

function assertHttpsCode(error: unknown, code: string): boolean {
  assert.equal((error as {code?: string}).code, code);
  return true;
}

test("Marketing says there is nothing to post in a week without events",
  async () => {
    const bridge = await dashboard(harness(seededRecords({
      "eventPublicPage/over": page("over",
        {startTime: "2026-06-20T14:00:00.000Z"}),
      "eventPublicPage/next-month": page("next-month",
        {startTime: "2026-07-20T14:00:00.000Z"}),
      "eventPublicPage/called-off": page("called-off", {cancelled: true}),
    })));

    assert.equal(bridge.weekStart, "2026-06-25");
    assert.equal(bridge.weekEnd, "2026-07-02");
    assert.equal(bridge.summary.status, "no_events");
    assert.deepEqual(bridge.eventCandidates, []);
    assert.deepEqual(bridge.recommendationSets, []);
  });

test("Marketing shows the week's public events, one shortlist per city",
  async () => {
    const bridge = await dashboard(harness(seededRecords({
      "eventPublicPage/walk": page("walk"),
      "eventPublicPage/quiz": page("quiz",
        {title: "Quiz Night", activityKind: "pubQuiz"}),
      "eventPublicPage/run": page("run",
        {title: "Lake Run", city: "Indore", activityKind: "socialRun"}),
    })));

    assert.equal(bridge.summary.status, "ready");
    assert.equal(bridge.summary.eventCandidates, 3);
    assert.equal(bridge.summary.reviewableCandidates, 3);
    assert.deepEqual(bridge.recommendationSets.map((set) => set.title),
      ["Mumbai plans this week", "Indore plans this week"]);
    const walk = bridge.eventCandidates.find(({id}) => id === "walk")!;
    assert.equal(walk.startDate, "Fri, Jun 26");
    assert.equal(walk.time, "7:30 PM");
    assert.equal(walk.sourceUrl, `${BRAND.web.origin}/events/walk/`);
  });

test("a review survives a reload, and a refused event is never posted",
  async () => {
    const h = harness(seededRecords({
      "eventPublicPage/walk": page("walk"),
      "eventPublicPage/quiz": page("quiz",
        {title: "Quiz Night", activityKind: "pubQuiz"}),
    }));
    const decide = (targetId: string, decision: string) =>
      adminRecordMarketingReviewDecisionHandler(callableRequest("admin-1",
        approvalPayload({targetType: "recommendation_item",
          targetId: `pick-${targetId}`, decision, edits: {}}),
        {support: true}),
      h.deps);
    await decide("quiz", "approve");
    await decide("walk", "reject");

    const bridge = await dashboard(h);
    assert.equal(bridge.summary.approvedCandidates, 1);
    assert.equal(bridge.summary.reviewableCandidates, 0);
    const quiz = bridge.eventCandidates.find(({id}) => id === "quiz")!;
    assert.equal(quiz.reviewState, "approved");
    assert.equal((quiz.latestDecision as FakeData).decision, "approve");
    assert.deepEqual(bridge.recommendationSets[0].items
      .map(({eventCandidateId, reviewState}) =>
        [eventCandidateId, reviewState]),
    [["quiz", "approved"], ["walk", "rejected"]]);
    const post = await adminCreateMarketingContentDraftHandler(
      callableRequest("admin-1", {draftType: "event_highlights"},
        {support: true}), h.deps);
    assert.deepEqual((post.draft.slides as FakeData[])
      .flatMap(({eventCandidateId}) => eventCandidateId ?? []), ["quiz"]);
  });

test("adminRecordMarketingReviewDecisionHandler records an approval decision",
  async () => {
    const h = harness();

    const result = await adminRecordMarketingReviewDecisionHandler(
      callableRequest("admin-1", approvalPayload(), {support: true}),
      h.deps
    );

    assert.deepEqual(result, {
      decisionId:
        "marketing-event-candidate-mumbai-2026-06-experimenter-colaba-photo",
      targetType: "event_candidate",
      targetId: "mumbai-2026-06-experimenter-colaba-photo",
      decision: "approve",
      decisionStatus: "approved",
      decisionPath:
        "marketingReviewDecisions/" +
        "marketing-event-candidate-mumbai-2026-06-experimenter-colaba-photo",
    });
    assert.equal(h.firestore.children("adminAuditLogs").length, 1);
    assert.equal(
      h.firestore.get(
        "marketingReviewDecisions/" +
          "marketing-event-candidate-mumbai-2026-06-experimenter-colaba-photo"
      )?.effect,
      "decision_only_no_publish"
    );
  });

test("an events post is built from the chosen city and keeps later edits",
  async () => {
    const h = harness(seededRecords({
      "eventPublicPage/walk": page("walk"),
      "eventPublicPage/quiz": page("quiz",
        {title: "Quiz Night", activityKind: "pubQuiz"}),
      "eventPublicPage/run": page("run", {title: "Lake Run", city: "Indore"}),
    }));
    const created = await adminCreateMarketingContentDraftHandler(
      callableRequest("admin-1", {
        draftType: "event_highlights", cityId: "indore",
        weekStart: "2026-06-25", sourceRecommendationSetId: "indore-2026-06-25",
      }, {support: true}), h.deps);

    assert.match(created.draft.id as string,
      /^indore-2026-06-25-event-highlights-[a-f0-9]{8}$/);
    const slides = created.draft.slides as FakeData[];
    assert.deepEqual(slides.map(({headline}) => headline),
      ["Indore plans this week", "Lake Run", "Hosting something?"]);
    assert.match(String(slides[1].body), /An evening walk with a camera\.$/);
    assert.doesNotMatch(JSON.stringify([slides, created.draft.caption]),
      /review|source-backed|organizer intake/iu);
    assert.equal(h.firestore.children("adminAuditLogs").length, 1);

    // Only the posts are stored; the week is always read live.
    const stored = h.firestore.get("marketingOpsDashboards/current")!;
    assert.deepEqual(Object.keys(stored.bridge as FakeData).sort(),
      ["auditTrail", "contentDrafts"]);

    await adminRecordMarketingReviewDecisionHandler(callableRequest("admin-1",
      approvalPayload({
        targetType: "content_draft", targetId: created.draft.id,
        decision: "export_ready",
        edits: {...created.draft, caption: "Out this week in Indore"},
        checklist: {copyReviewed: true, rightsReviewed: true,
          noCatchHostingImplied: true},
      }), {support: true}), h.deps);
    const reloaded = await dashboard(h);
    assert.equal(reloaded.contentDrafts[0].caption, "Out this week in Indore");
    assert.equal(reloaded.contentDrafts[0].reviewState, "approved");
    assert.equal(reloaded.summary.exportReadyDrafts, 1);
  });

test("a second post is added beside the first", async () => {
  const h = harness(seededRecords({"eventPublicPage/walk": page("walk")}));
  const make = (draftType: string) => adminCreateMarketingContentDraftHandler(
    callableRequest("admin-1", {draftType}, {support: true}), h.deps);
  await make("event_highlights");
  const second = await make("feature_explainer");

  assert.equal(second.draft.recommendationSetId, "app-feature-media");
  assert.equal((second.draft.slides as FakeData[])
    .filter((slide) => slide.role === "feature").length, 3);
  assert.equal((await dashboard(h)).contentDrafts.length, 2);
});

test("adminCreateMarketingContentDraftHandler rejects unknown draft types",
  async () => {
    const h = harness();

    await assert.rejects(
      () => adminCreateMarketingContentDraftHandler(
        callableRequest(
          "admin-1",
          {draftType: "organizer_spotlight"},
          {support: true}
        ),
        h.deps
      ),
      (error) => assertHttpsCode(error, "invalid-argument")
    );
  });

test("adminRecordMarketingReviewDecisionHandler rejects unsafe approvals",
  async () => {
    const h = harness();

    await assert.rejects(
      () => adminRecordMarketingReviewDecisionHandler(
        callableRequest(
          "admin-1",
          approvalPayload({
            checklist: {
              sourceReviewed: true,
              dateReviewed: true,
              venueReviewed: true,
              copyReviewed: true,
              rightsReviewed: false,
              noCatchHostingImplied: false,
            },
          }),
          {support: true}
        ),
        h.deps
      ),
      (error) => assertHttpsCode(error, "failed-precondition")
    );
  });

test("adminRecordMarketingReviewDecisionHandler requires review notes",
  async () => {
    const h = harness();

    await assert.rejects(
      () => adminRecordMarketingReviewDecisionHandler(
        callableRequest(
          "admin-1",
          approvalPayload({note: null}),
          {support: true}
        ),
        h.deps
      ),
      (error) => assertHttpsCode(error, "invalid-argument")
    );
  });

test("adminRecordMarketingReviewDecisionHandler requires content rights review",
  async () => {
    const h = harness();

    await assert.rejects(
      () => adminRecordMarketingReviewDecisionHandler(
        callableRequest(
          "admin-1",
          approvalPayload({
            targetType: "content_draft",
            targetId: "mumbai-2026-06-22-instagram-carousel",
            decision: "export_ready",
            checklist: {
              copyReviewed: true,
              rightsReviewed: false,
              noCatchHostingImplied: true,
            },
          }),
          {support: true}
        ),
        h.deps
      ),
      (error) => assertHttpsCode(error, "failed-precondition")
    );
  });

test("decisionIdForMarketingTarget truncates long ids with a hash suffix",
  () => {
    const id = decisionIdForMarketingTarget(
      "content_draft",
      "x".repeat(240)
    );

    assert.ok(id.length <= 150);
    assert.match(id, /^marketing-content-draft-x+-[a-f0-9]{12}$/);
  });
