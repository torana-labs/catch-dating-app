import {describe, expect, it} from "vitest";
import {sampleMarketingOpsBridge} from "../../../shared/api/sampleOperationalData";
import type {MarketingContentDraft} from "../../../shared/types/adminTypes";
import {boardColumns, exportBlockerForDraft, guideNextAction, nextActionForDraft} from "./marketingDraftHelpers";

const base = sampleMarketingOpsBridge.contentDrafts[0];
const slide = {...base.slides[0], role: "event"} as MarketingContentDraft["slides"][number];
const draft = (patch: Partial<MarketingContentDraft>): MarketingContentDraft => ({
  ...structuredClone(base), caption: "Plans for the week", latestDecision: null, slides: [slide], ...patch,
} as MarketingContentDraft);
const stageOf = (value: MarketingContentDraft) =>
  boardColumns([value]).find((column) => column.drafts.length === 1)?.id;

describe("the week's next action", () => {
  it("follows the week from finding events to exporting", () => {
    const summary = {
      ...sampleMarketingOpsBridge.summary,
      reviewableCandidates: 3, sourceMissingCandidates: 0, approvedCandidates: 1, exportReadyDrafts: 1,
    };
    const next = (patch: Partial<typeof summary>) => guideNextAction({summary: {...summary, ...patch}});
    expect(next({reviewableCandidates: 0})).toContain("Add events that have a source link");
    expect(next({sourceMissingCandidates: 2})).toContain("3 events are ready to review. Add a source link to 2 more");
    expect(next({approvedCandidates: 0})).toContain("approve the ones that are fine to post");
    expect(next({exportReadyDrafts: 0})).toContain("mark a draft ready to export");
    expect(next({})).toContain("Export the slides");
  });
});

describe("marketing draft stages", () => {
  it("puts each draft in exactly one column, by what it still needs", () => {
    expect(stageOf(draft({slides: []}))).toBe("sourcing");
    expect(stageOf(draft({reviewState: "new"}))).toBe("composing");
    expect(stageOf(draft({reviewState: "needs_changes"}))).toBe("composing");
    expect(stageOf(draft({reviewState: "approved"}))).toBe("ready");
    expect(stageOf(draft({reviewState: "in_review" as MarketingContentDraft["reviewState"]}))).toBe("compliance");
  });

  it("names the first thing that stops an export", () => {
    expect(exportBlockerForDraft(draft({slides: []}))).toBe("This draft has no slides yet.");
    expect(exportBlockerForDraft(draft({caption: "  "}))).toBe("Add a caption before export review.");
    expect(exportBlockerForDraft(draft({}))).toBeUndefined();
    expect(nextActionForDraft(draft({reviewState: "needs_changes"}))).toBe("Resolve requested changes.");
  });
});
