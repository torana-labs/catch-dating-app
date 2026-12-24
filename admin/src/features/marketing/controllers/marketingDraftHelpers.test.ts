import {describe, expect, it} from "vitest";
import {sampleMarketingOpsBridge} from "../../../shared/api/sampleOperationalData";
import type {MarketingContentDraft} from "../../../shared/types/adminTypes";
import {boardColumns, exportBlockerForDraft, nextActionForDraft} from "./marketingDraftHelpers";

const base = sampleMarketingOpsBridge.contentDrafts[0];
const slide = {...base.slides[0], role: "event"} as MarketingContentDraft["slides"][number];
const draft = (patch: Partial<MarketingContentDraft>): MarketingContentDraft => ({
  ...structuredClone(base), caption: "Plans for the week", latestDecision: null, slides: [slide], ...patch,
} as MarketingContentDraft);
const stageOf = (value: MarketingContentDraft) =>
  boardColumns([value]).find((column) => column.drafts.length === 1)?.id;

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
