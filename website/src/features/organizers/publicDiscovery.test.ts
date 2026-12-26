import {describe, expect, it} from "vitest";
import {hostListings} from "./data";
import {activityForKind, activityForListing} from "./publicDiscovery";

describe("activity of a kind or a listing", () => {
  it("normalizes the spelling of an activity kind", () => {
    expect(activityForKind("social-run").token).toContain("social-run");
    expect(activityForKind("social-run")).toBe(activityForKind("socialRun"));
  });

  it("reads a listing's category and formats when it has no events", () => {
    const base = {...hostListings[0], category: "Community", formats: [], catchEvents: [], externalEvents: []};
    expect(activityForListing({...base, category: "Progressive techno run club"})).toBe(activityForKind("socialRun"));
    expect(activityForListing({...base, formats: ["Pickleball mornings"]})).toBe(activityForKind("pickleball"));
    expect(activityForListing(base)).toBe(activityForKind("openActivity"));
  });
});
