import {describe, expect, it} from "vitest";
import {sampleMarketingOpsBridge as bridge} from "../api/sampleOperationalData";
import {
  applyDecision,
  checklistForDecision,
  reviewStateFor,
} from "./marketingReviewDecisionHelpers";

describe("marketing review decision helpers", () => {
  it("requires content and rights review for export-ready drafts", () => {
    expect(checklistForDecision("content_draft", "export_ready", {
      rightsReviewed: true,
    })).toEqual({
      sourceReviewed: false,
      dateReviewed: true,
      venueReviewed: true,
      copyReviewed: true,
      rightsReviewed: true,
      noCatchHostingImplied: true,
    });
    expect(
      checklistForDecision("content_draft", "export_ready")?.rightsReviewed
    ).toBe(false);
  });

  it("keeps non-approval decisions from claiming completed review", () => {
    expect(checklistForDecision("event_candidate", "hold")).toEqual({
      sourceReviewed: false,
      dateReviewed: false,
      venueReviewed: false,
      copyReviewed: false,
      rightsReviewed: false,
      noCatchHostingImplied: false,
    });
    expect(reviewStateFor("hold")).toBe("held");
    expect(reviewStateFor("needs_changes")).toBe("needs_changes");
  });

  it("shows a review at once, with the edits sent with it", () => {
    const [set] = bridge.recommendationSets;
    const pick = set.items[0];
    const reviewed = applyDecision(bridge, {
      decisionId: "d", decisionPath: "marketingReviewDecisions/d", decisionStatus: "approved",
      decision: "approve", targetType: "recommendation_item", targetId: pick.id,
    }, "Fine to post", {title: "A better title", score: 99});
    expect(reviewed.recommendationSets[0].items[0]).toMatchObject({
      title: "A better title", reviewState: "approved", score: pick.score,
    });
    expect(reviewed.eventCandidates[0].reviewState).toBe("approved");
    expect(reviewed.summary).toMatchObject({approvedCandidates: 1, reviewableCandidates: 0});

    const [draft] = bridge.contentDrafts;
    const ready = applyDecision(bridge, {
      decisionId: "d", decisionPath: "marketingReviewDecisions/d", decisionStatus: "export_ready",
      decision: "export_ready", targetType: "content_draft", targetId: draft.id,
    }, "Ready", {caption: "New caption"});
    expect(ready.contentDrafts[0]).toMatchObject({caption: "New caption", slides: draft.slides, reviewState: "approved"});
    expect(ready.summary.exportReadyDrafts).toBe(1);
  });
});
