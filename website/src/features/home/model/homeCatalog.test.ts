import {activeMarket} from "@content/markets";
import {describe, expect, it} from "vitest";
import {homeStoryReadAt, mumbaiLiveCatalog, puneLaunchingSoonCatalog} from "../../../stories/fixtures/homeCatalogs";
import {homeCatalogFromPlans} from "./homeCatalog";

const withMumbai = (count: number) => {
  const plans = activeMarket.cities.map((city) => city.marketSlug === "mumbai" ?
    {...mumbaiLiveCatalog.plans, plans: mumbaiLiveCatalog.plans.plans.slice(0, count)} :
    {...puneLaunchingSoonCatalog.plans, citySlug: city.marketSlug, cityLabel: city.label, status: "live" as const, plans: []});
  return homeCatalogFromPlans(activeMarket.cities, plans, "pune", homeStoryReadAt);
};

describe("the city a launching page points to", () => {
  it("is one with plans to see, and none while no city has any", () => {
    expect(withMumbai(1).liveCity).toMatchObject({slug: "mumbai", upcomingPlanCount: 1});
    expect(withMumbai(0).liveCity).toBeNull();
  });

  it("brings its next three plans to a city not open yet, and none to an open one", () => {
    expect(puneLaunchingSoonCatalog.liveCityPlans?.map((plan) => plan.eventId)).toEqual(["thursday-pub-quiz", "strangers-supper", "carter-road-run"]);
    expect(mumbaiLiveCatalog.liveCityPlans).toEqual([]);
    expect(withMumbai(1).liveCityPlans).toEqual([]);
  });
});
