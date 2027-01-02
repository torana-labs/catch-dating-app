import type {
  MarketingContentDraft,
  MarketingContentDraftType,
  MarketingEventCandidate,
  MarketingOpsBridge,
  MarketingOpsDecision,
  MarketingOpsReviewState,
  MarketingOpsTargetType,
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
    return "Check the preview, edit the caption and slides, then mark a post ready.";
  }
  return "Download the slides and post them on Instagram.";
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
    "What the app does" :
    "Events this week";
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
    return "Download the slides and post them yourself.";
  }
  if (draft.reviewState === "new") return "Edit the words, then check it.";
  if (draft.reviewState === "needs_changes") return "Make the changes someone asked for.";
  return "Read it, then mark it ready to post.";
}

export function exportBlockerForDraft(draft: MarketingContentDraft): string | undefined {
  if (draft.slides.length === 0) {
    return "This post has no slides yet.";
  }
  if (draftTypeForDraft(draft) === "event_highlights" &&
    !draft.slides.some((slide) => slide.role === "event")) {
    return "This post has no events yet.";
  }
  if (draftTypeForDraft(draft) === "feature_explainer" &&
    !draft.slides.some((slide) => slide.role === "feature")) {
    return "This post has no app screenshots yet.";
  }
  if (!draft.caption.trim()) return "Add a caption first.";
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
      title: "Needs events",
      emptyText: "No post is waiting for events.",
      drafts: [],
    },
    {
      id: "composing",
      title: "Being written",
      emptyText: "No post is being written.",
      drafts: [],
    },
    {
      id: "compliance",
      title: "To check",
      emptyText: "No post is waiting for a check.",
      drafts: [],
    },
    {
      id: "ready",
      title: "Ready to post",
      emptyText: "No post is ready yet.",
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

const reviewStateLabels: Record<MarketingOpsReviewState, string> = {
  new: "New", needs_review: "To check", needs_changes: "Needs changes", approved: "Approved", held: "On hold",
  rejected: "Rejected",
};

const decisionLabels: Record<MarketingOpsDecision, string> = {
  approve: "Approved", needs_changes: "Needs changes", hold: "On hold", reject: "Rejected", export_ready: "Ready to post",
};

/** What someone decided, in words; an older record keeps a state instead. */
export function decisionLabel(decision: MarketingOpsDecision | MarketingOpsReviewState): string {
  return {...reviewStateLabels, ...decisionLabels}[decision];
}

const targetLabels: Record<MarketingOpsTargetType, string> = {
  source_profile: "A source", query_template: "A search", run_plan: "The weekly plan", source_result: "A page we read",
  event_candidate: "An event", recommendation_item: "An event to post", recommendation_set: "A set of events",
  content_draft: "A post",
};

/** What a decision was about, by name when the page still has it. */
export function decisionTarget(bridge: MarketingOpsBridge, type: MarketingOpsTargetType, id: string): string {
  const draft = type === "content_draft" ? bridge.contentDrafts.find((item) => item.id === id) : undefined;
  const event = bridge.eventCandidates.find((item) => item.id === id) ??
    bridge.recommendationSets.flatMap((set) => set.items).find((item) => item.id === id);
  const name = draft ? draftTitle(draft) : event?.title;
  return name ? `${targetLabels[type]}: ${name}` : targetLabels[type];
}

/** Where a post or an event stands, in words. */
export function reviewStateLabel(state: MarketingOpsReviewState): string {
  return reviewStateLabels[state];
}
