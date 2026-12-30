import type {
  AdminRecordMarketingReviewDecisionPayload,
  AdminRecordMarketingReviewDecisionResponse,
  MarketingOpsBridge,
  MarketingOpsDecision,
  MarketingOpsReviewState,
  MarketingOpsTargetType,
} from "../types/adminTypes";

export type DecisionHandler = (input: {
  targetType: MarketingOpsTargetType;
  targetId: string;
  decision: MarketingOpsDecision;
  edits?: Record<string, unknown>;
  defaultNote: string;
}) => Promise<void>;

export function checklistForDecision(
  targetType: MarketingOpsTargetType,
  decision: MarketingOpsDecision,
  evidence: {rightsReviewed?: boolean} = {}
): AdminRecordMarketingReviewDecisionPayload["checklist"] {
  if (decision !== "approve" && decision !== "export_ready") {
    return {
      sourceReviewed: false,
      dateReviewed: false,
      venueReviewed: false,
      copyReviewed: false,
      rightsReviewed: false,
      noCatchHostingImplied: false,
    };
  }
  return {
    sourceReviewed: targetType !== "content_draft",
    dateReviewed: [
      "event_candidate",
      "recommendation_item",
      "content_draft",
    ].includes(targetType),
    venueReviewed: [
      "event_candidate",
      "recommendation_item",
      "content_draft",
    ].includes(targetType),
    copyReviewed:
      targetType !== "source_profile" && targetType !== "query_template",
    rightsReviewed: targetType === "content_draft" ?
      evidence.rightsReviewed === true :
      false,
    noCatchHostingImplied: true,
  };
}

/** The bridge as the server will return it next time: the review, and the edits sent with it. */
export function applyDecision(
  bridge: MarketingOpsBridge,
  response: AdminRecordMarketingReviewDecisionResponse,
  note: string,
  edits: Record<string, unknown> = {}
): MarketingOpsBridge {
  const reviewState = reviewStateFor(response.decision);
  const latestDecision = {
    decision: response.decision,
    note,
    reviewer: "local-admin",
    reviewedAt: new Date().toISOString(),
  };
  if (response.targetType === "recommendation_item") {
    const reviewed = bridge.recommendationSets.flatMap((set) => set.items)
      .find((item) => item.id === response.targetId);
    const eventCandidates = bridge.eventCandidates.map((event) =>
      event.id === reviewed?.eventCandidateId ? {...event, reviewState, latestDecision} : event);
    const approved = eventCandidates.filter((event) => event.reviewState === "approved").length;
    const settled = eventCandidates.filter((event) =>
      ["approved", "held", "rejected"].includes(event.reviewState)).length;
    return {
      ...bridge,
      eventCandidates,
      recommendationSets: bridge.recommendationSets.map((set) => ({
        ...set,
        items: set.items.map((item) => item.id === response.targetId ? {
          ...item,
          ...textEdits(edits, ["title", "inclusionReason"]),
          reviewState,
        } : item),
      })),
      summary: {
        ...bridge.summary,
        approvedCandidates: approved,
        reviewableCandidates: eventCandidates.length - settled,
        candidatesNeedingReview: eventCandidates.length - settled,
      },
    };
  }
  if (response.targetType === "content_draft") {
    const contentDrafts = bridge.contentDrafts.map((draft) =>
      draft.id === response.targetId ? {
        ...draft,
        ...textEdits(edits, ["caption"]),
        ...(Array.isArray(edits.slides) ? {slides: edits.slides as typeof draft.slides} : {}),
        ...(response.decision === "export_ready" ? {status: "export_ready"} : {}),
        reviewState,
        latestDecision,
      } : draft);
    return {
      ...bridge,
      contentDrafts,
      summary: {
        ...bridge.summary,
        exportReadyDrafts: contentDrafts.filter((draft) =>
          draft.latestDecision?.decision === "export_ready").length,
      },
    };
  }
  return bridge;
}

function textEdits(edits: Record<string, unknown>, fields: readonly string[]): Record<string, string> {
  return Object.fromEntries(fields.flatMap((field) => {
    const value = edits[field];
    return typeof value === "string" ? [[field, value]] : [];
  }));
}

export function reviewStateFor(
  decision: MarketingOpsDecision
): MarketingOpsReviewState {
  if (decision === "approve" || decision === "export_ready") return "approved";
  if (decision === "hold") return "held";
  if (decision === "reject") return "rejected";
  return "needs_changes";
}
