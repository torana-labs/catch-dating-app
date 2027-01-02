import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {sampleMarketingOpsBridge as bridge} from "../../../shared/api/sampleOperationalData";
import {appScreenshotPreviewUrl} from "../model/marketingAppScreenshotAssets";
import {appScreenshotLibrary} from "../model/marketingAppScreenshotLibrary";
import {marketingLibraryPanels} from "./marketingLibraryPanels";

afterEach(cleanup);

const [sampleSet] = bridge.recommendationSets;
const [samplePick] = sampleSet.items;

describe("MarketingWeek", () => {
  it("shows where the week stands, what to do next, each city's events and the latest post", () => {
    render(<marketingLibraryPanels.MarketingWeek bridge={bridge} />);
    for (const title of ["Where the week stands", sampleSet.title, "Latest post"]) {
      expect(screen.getAllByRole("heading", {name: new RegExp(title)}).length).toBeGreaterThan(0);
    }
    expect(screen.getByText("Next action")).toBeTruthy();
    expect(screen.getByText(samplePick.title)).toBeTruthy();
  });

  it("says why the week is empty", () => {
    render(<marketingLibraryPanels.MarketingWeek bridge={{
      ...bridge, contentDrafts: [], recommendationSets: [], eventCandidates: [],
      summary: {...bridge.summary, eventCandidates: 0},
    }} />);
    expect(screen.getByText(/No public events in the next 7 days/)).toBeTruthy();
    expect(screen.queryByRole("heading", {name: /Latest post/})).toBeNull();
  });
});

describe("MarketingNewPost", () => {
  const show = (sets: typeof bridge.recommendationSets, onCreateDraft = vi.fn()) => {
    render(<marketingLibraryPanels.MarketingNewPost
      bridge={{...bridge, recommendationSets: sets}} inFlight={{}} onCreateDraft={onCreateDraft} />);
    return onCreateDraft;
  };

  it("offers one post per city and says which events it will use", () => {
    const onCreateDraft = show([
      {...sampleSet, id: "one", title: "Mumbai plans this week", items: [{...samplePick, reviewState: "approved"}]},
      {...sampleSet, id: "two", title: "Indore plans this week"},
    ]);
    expect(screen.getByText(/Uses the 1 approved\./u)).toBeTruthy();
    expect(screen.getByText(/Uses the first three until you approve some\./u)).toBeTruthy();
    fireEvent.click(screen.getAllByRole("button", {name: /Create post/})[1]);
    expect(onCreateDraft).toHaveBeenCalledWith("event_highlights", "two");
  });

  it("offers no post for a city whose events were all refused", () => {
    show([{...sampleSet, items: [{...samplePick, reviewState: "rejected"}]}]);
    expect(screen.getAllByRole("button", {name: /Create post/})).toHaveLength(1);
  });
});

describe("the app screenshot library", () => {
  it("has a picture Admin can show for every screenshot", () => {
    expect(appScreenshotLibrary.captures.length).toBeGreaterThan(50);
    expect(appScreenshotLibrary.captures.filter((capture) => !appScreenshotPreviewUrl(capture)).map(({id}) => id))
      .toEqual([]);
  });
});
