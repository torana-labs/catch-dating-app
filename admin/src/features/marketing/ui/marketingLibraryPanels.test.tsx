import {cleanup, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it} from "vitest";
import {sampleMarketingOpsBridge as bridge} from "../../../shared/api/sampleOperationalData";
import {marketingLibraryPanels} from "./marketingLibraryPanels";

afterEach(cleanup);

describe("MarketingWeek", () => {
  it("shows where the week stands, what to do next, the picks and the preview", () => {
    render(<marketingLibraryPanels.MarketingWeek bridge={bridge} />);
    for (const title of ["Where the week stands", "Picked for the post", "Post preview"]) {
      expect(screen.getByRole("heading", {name: new RegExp(title)})).toBeTruthy();
    }
    expect(screen.getByText("Next action")).toBeTruthy();
    expect(screen.getByText("Possible duplicates")).toBeTruthy();
  });

  it("says so when there is no shortlist, and leaves out the preview without a draft", () => {
    render(<marketingLibraryPanels.MarketingWeek bridge={{...bridge, contentDrafts: [], recommendationSets: []}} />);
    expect(screen.getByText("No events with a source link are picked yet.")).toBeTruthy();
    expect(screen.queryByRole("heading", {name: /Post preview/})).toBeNull();
  });
});
