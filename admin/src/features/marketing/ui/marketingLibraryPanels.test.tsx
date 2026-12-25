import {cleanup, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it} from "vitest";
import {sampleMarketingOpsBridge as bridge} from "../../../shared/api/sampleOperationalData";
import {marketingLibraryPanels} from "./marketingLibraryPanels";

afterEach(cleanup);

// No view shows the guide yet, so this test is what keeps it working.
describe("MarketingGuide", () => {
  it("shows what is produced, where the week stands, the shortlist and the preview", () => {
    render(<marketingLibraryPanels.MarketingGuide bridge={bridge} />);
    for (const title of ["What this produces", "Current state", "What is being shortlisted", "Post preview"]) {
      expect(screen.getByRole("heading", {name: new RegExp(title)})).toBeTruthy();
    }
    expect(screen.getByText("Next action")).toBeTruthy();
    expect(screen.getByText("Dedupe groups")).toBeTruthy();
  });

  it("says so when there is no shortlist, and leaves out the preview without a draft", () => {
    render(<marketingLibraryPanels.MarketingGuide bridge={{...bridge, contentDrafts: [], recommendationSets: []}} />);
    expect(screen.getByText("No sourced events are eligible for this shortlist yet.")).toBeTruthy();
    expect(screen.queryByRole("heading", {name: /Post preview/})).toBeNull();
  });
});
