import {describe, expect, it} from "vitest";
import {ownerViewFixture} from "../../../stories/fixtures/ownerView";
import {ownerInsightLines} from "./ownerInsights";
import type {OwnerViewData} from "./ownerViewTypes";

const view = ownerViewFixture("owner");
const withVisits = (visits: (index: number) => number, updated = 29): OwnerViewData => ({...view, insights: {...view.insights,
  days: view.insights.days.map((day, index) => ({...day, visits: visits(index)})), updatedThrough: view.insights.days[updated].date}});

describe("ownerInsightLines", () => {
  it("names the largest source, the most clicked link and the click rate", () => {
    const lines = ownerInsightLines(view);
    expect(lines.summary).toBe("Instagram brings most of your link clicks. Your most clicked link is “Lantern Night · Sat 14 Nov”, with 212 clicks.");
    expect(lines.clickRate).toBe("40 for every 100 visits");
  });

  it("says most only of more than half, and never names a link that is gone", () => {
    const sources = [{source: "instagram" as const, clicks: 100}, {source: "whatsapp" as const, clicks: 90}];
    expect(ownerInsightLines({...view, links: [], insights: {...view.insights, sources}}).summary).toBeNull();
  });

  it("says nothing about sources, links or a rate on a handful of clicks", () => {
    const totals = {...view.insights.totals, linkClicks: 9};
    expect(ownerInsightLines({...view, insights: {...view.insights, totals}})).toMatchObject({summary: null, clickRate: null});
  });

  it("compares the last 14 days with the 14 before", () => {
    const up = ownerInsightLines(withVisits((index) => index < 16 ? 10 : 15)).trend;
    expect([up?.title, up?.body]).toEqual(["Visits are up 50% over the last 14 days.", "210, against 140 in the 14 days before."]);
    expect(ownerInsightLines(withVisits((index) => index < 16 ? 20 : 10)).trend?.title).toBe("Visits are down 50% over the last 14 days.");
    expect(ownerInsightLines(withVisits(() => 10)).trend?.title).toBe("Visits held steady over the last 14 days.");
  });

  it("does not read a late roll-up as a fall, or a new page as a rise", () => {
    expect(ownerInsightLines(withVisits((index) => index > 27 ? 0 : 10, 27)).trend?.title).toBe("Visits held steady over the last 14 days.");
    expect(ownerInsightLines(withVisits(() => 10, 20)).trend).toBeNull();
    expect(ownerInsightLines(withVisits((index) => index < 10 ? 0 : 30)).trend).toBeNull();
    expect(ownerInsightLines(ownerViewFixture("owner", {waiting: true})).trend).toBeNull();
  });
});
