import type {
  MarketingContentDraft,
  MarketingContentDraftType,
  MarketingEventCandidate,
  MarketingOpsBridge,
} from "../../../shared/types/adminTypes";

/** What the week needs next, before any one draft. */
export function guideNextAction({summary}: Pick<MarketingOpsBridge, "summary">): string {
  if (summary.eventCandidates === 0) {
    return "No public events in the next 7 days. An event shows here once its page is public.";
  }
  if (summary.approvedCandidates === 0) {
    return "Review the events and approve the ones that are fine to post.";
  }
  if (summary.contentDrafts === 0) return "Make a post from the approved events.";
  if (summary.exportReadyDrafts === 0) {
    return "Check the preview, edit the caption and slides, then mark a draft ready to export.";
  }
  return "Export the slides and upload them to Instagram.";
}

export function draftTypeForDraft(
  draft: MarketingContentDraft
): MarketingContentDraftType {
  if (draft.tone === "feature_explainer" || draft.recommendationSetId === "app-feature-media") {
    return "feature_explainer";
  }
  return "event_highlights";
}

export function draftLabel(draftType: MarketingContentDraftType): string {
  return draftType === "feature_explainer" ?
    "Feature explainer" :
    "Event highlights";
}

export function draftTitle(draft: MarketingContentDraft): string {
  return draft.slides[0]?.headline || draft.id;
}

export function nextActionForDraft(draft: MarketingContentDraft): string {
  const blocker = exportBlockerForDraft(draft);
  if (blocker) return blocker;
  if (
    draft.latestDecision?.decision === "export_ready" ||
    draft.status === "export_ready"
  ) {
    return "Export PNG slides for manual upload.";
  }
  if (draft.reviewState === "new") return "Edit copy and run compliance checks.";
  if (draft.reviewState === "needs_changes") return "Resolve requested changes.";
  return "Review and mark export ready.";
}

export function exportBlockerForDraft(draft: MarketingContentDraft): string | undefined {
  if (draft.slides.length === 0) {
    return "This draft has no slides yet.";
  }
  if (draftTypeForDraft(draft) === "event_highlights" &&
    !draft.slides.some((slide) => slide.role === "event")) {
    return "This draft has no sourced event slides yet.";
  }
  if (draftTypeForDraft(draft) === "feature_explainer" &&
    !draft.slides.some((slide) => slide.role === "feature")) {
    return "This draft has no feature screenshot slides yet.";
  }
  if (!draft.caption.trim()) return "Add a caption before export review.";
  return undefined;
}

export interface MarketingBoardColumn {
  id: "sourcing" | "composing" | "compliance" | "ready";
  title: string;
  emptyText: string;
  drafts: MarketingContentDraft[];
}

export function boardColumns(drafts: MarketingContentDraft[]): MarketingBoardColumn[] {
  const columns: MarketingBoardColumn[] = [
    {
      id: "sourcing",
      title: "Sourcing",
      emptyText: "No drafts waiting on a source pool.",
      drafts: [],
    },
    {
      id: "composing",
      title: "Composing",
      emptyText: "No active copy work.",
      drafts: [],
    },
    {
      id: "compliance",
      title: "Brand & compliance",
      emptyText: "No drafts waiting on final checks.",
      drafts: [],
    },
    {
      id: "ready",
      title: "Ready to post",
      emptyText: "No export-ready posts yet.",
      drafts: [],
    },
  ];
  for (const draft of drafts) {
    const stage = boardStageForDraft(draft);
    columns.find((column) => column.id === stage)?.drafts.push(draft);
  }
  return columns;
}

function boardStageForDraft(
  draft: MarketingContentDraft
): MarketingBoardColumn["id"] {
  if (
    draft.latestDecision?.decision === "export_ready" ||
    draft.status === "export_ready"
  ) {
    return "ready";
  }
  if (
    draftTypeForDraft(draft) === "event_highlights" &&
    !draft.slides.some((slide) => slide.role === "event")
  ) {
    return "sourcing";
  }
  if (draft.reviewState === "new" || draft.reviewState === "needs_changes") {
    return "composing";
  }
  if (draft.reviewState === "approved") return "ready";
  return "compliance";
}

/** Events a post may use: public ones nobody has refused. */
export function verifiedEventCandidates(candidates: MarketingEventCandidate[]): MarketingEventCandidate[] {
  return candidates.filter((candidate) => !isLeftOut(candidate)).filter((candidate) =>
    candidate.reviewState === "approved" ||
    candidate.latestDecision?.decision === "approve" ||
    candidate.publishability === "publishable_after_approval"
  );
}

/** Refused or on hold: still listed, so it can be undone, but never posted. */
export function isLeftOut({reviewState}: Pick<MarketingEventCandidate, "reviewState">): boolean {
  return reviewState === "rejected" || reviewState === "held";
}

/** A stored state such as `needs_changes`, in words. */
export function plainWords(value: string): string {
  return value.replaceAll("_", " ");
}
