import {brand} from "@content/brand";
import {renderHook} from "@testing-library/react";
import {describe, expect, it, vi} from "vitest";
import {mumbaiLiveCatalog, puneLaunchingSoonCatalog} from "../../../stories/fixtures/homeCatalogs";
import {mumbaiQuietCatalog} from "../../../stories/fixtures/discoveryCatalogFixtures";
import {trackMarketingEvent} from "../../../shared/analytics/analytics";
import {trackOrganizerSearchAppearances} from "../../organizers/model/analytics";
import {useExplorePageController} from "./useExplorePageController";

vi.mock("../../organizers/model/analytics", () => ({trackOrganizerSearchAppearances: vi.fn()}));

vi.mock("../../../shared/analytics/analytics", async (original) => ({...await original<typeof import("../../../shared/analytics/analytics")>(), trackMarketingEvent: vi.fn()}));

describe("useExplorePageController", () => {
  it("reads its filters from the URL and writes changes back in place", () => {
    const navigate = vi.fn();
    const {result} = renderHook(() => useExplorePageController(mumbaiLiveCatalog,
      {pathname: "/mumbai/", search: "?utm_source=ig&format=games"}, navigate));
    expect(result.current.filters).toEqual({query: "", format: "games", when: "any", view: "plans"});
    expect(result.current.plans.map((plan) => plan.key)).toEqual(["thursday-pub-quiz", "saturday-game-night", "sunday-board-games"]);
    expect(result.current.summary).toBe("3 plans");
    result.current.update({when: "weekend"});
    expect(navigate).toHaveBeenLastCalledWith("/mumbai/?utm_source=ig&format=games&when=weekend", {replace: true});
    result.current.clear();
    expect(navigate).toHaveBeenLastCalledWith("/mumbai/?utm_source=ig", {replace: true});
  });

  it("keeps the filters when it loads another city's page", () => {
    const navigate = vi.fn();
    const {result} = renderHook(() => useExplorePageController(mumbaiLiveCatalog, {pathname: "/mumbai/", search: "?q=run"}, navigate));
    result.current.chooseCity("mumbai");
    expect(navigate).not.toHaveBeenCalled();
    result.current.chooseCity("pune");
    expect(navigate).toHaveBeenCalledWith("/pune/?q=run");
  });

  it("leads with this week, a quiet week's next two weeks, an empty window or launching soon", () => {
    const state = (catalog: typeof mumbaiLiveCatalog, search = "") =>
      renderHook(() => useExplorePageController(catalog, {pathname: "/mumbai/", search}, vi.fn())).result.current.state;
    expect(state(mumbaiLiveCatalog)).toBe("full");
    expect(state(mumbaiLiveCatalog, "?q=run")).toBe("filtered");
    expect(state(mumbaiQuietCatalog)).toBe("quiet");
    expect(state({...mumbaiLiveCatalog, plans: {...mumbaiLiveCatalog.plans, plans: []}})).toBe("empty");
    expect(state(puneLaunchingSoonCatalog)).toBe("soon");
    expect(state({...mumbaiLiveCatalog, phase: "unavailable"})).toBe("unavailable");
  });

  it("offers the organisers as a tab, and asks for the format filter's plans on WhatsApp", () => {
    const {result} = renderHook(() => useExplorePageController(mumbaiLiveCatalog, {pathname: "/mumbai/", search: "?format=courts"}, vi.fn()));
    expect(result.current.tabs).toEqual([
      {value: "plans", label: "Plans", href: "/mumbai/?format=courts"},
      {value: "organisers", label: "Organisers", href: "/mumbai/?format=courts&show=organisers"},
    ]);
    expect(result.current.notify).toEqual({place: {citySlug: "mumbai", cityLabel: "Mumbai", sourcePage: "/mumbai/", entry: "ex-wa"},
      interests: ["courts"]});
    expect(result.current.notifyMessage).toBe(`Hi ${brand.name}, please send me new plans in Mumbai.`);
  });

  it("measures whether a search matched anything, never its words", () => {
    vi.mocked(trackMarketingEvent).mockClear();
    const {result} = renderHook(() => useExplorePageController(mumbaiLiveCatalog, {pathname: "/mumbai/", search: ""}, vi.fn()));
    result.current.update({query: "underwater chess"});
    result.current.update({query: "quiz"});
    const sent = vi.mocked(trackMarketingEvent).mock.calls.map(([, params]) => params);
    expect(sent.map((params) => params?.has_results)).toEqual([false, true]);
    expect(JSON.stringify(sent)).not.toContain("chess");
  });

  it("counts who a search showed, never who the unfiltered page lists", () => {
    const counted = vi.mocked(trackOrganizerSearchAppearances);
    counted.mockClear();
    const open = (search: string) => renderHook(() =>
      useExplorePageController(mumbaiLiveCatalog, {pathname: "/mumbai/", search}, vi.fn())).result.current;
    open("");
    open("?show=organisers");
    expect(counted).not.toHaveBeenCalled();
    const byPlan = new Map(mumbaiLiveCatalog.plans.plans.map((plan) => [plan.eventId, plan.organizer.organizerId]));
    expect(open("?format=games").plans).toHaveLength(3);
    expect(counted).toHaveBeenCalledTimes(1);
    expect(counted.mock.calls[0][0]).toHaveLength(3);
    expect([...byPlan.values()]).toEqual(expect.arrayContaining([...counted.mock.calls[0][0]]));
    const listed = open("?format=games&show=organisers").organizers;
    expect(listed.length).toBeGreaterThan(0);
    expect(counted.mock.calls[1][0].length).toBeLessThanOrEqual(listed.length);
    expect(counted.mock.calls[1][0].length).toBeGreaterThan(0);
  });

  it("counts a host with several matching plans once, and only a long search's first results", () => {
    const counted = vi.mocked(trackOrganizerSearchAppearances);
    counted.mockClear();
    const [plan] = mumbaiLiveCatalog.plans.plans;
    const plans = Array.from({length: 60}, (_, index) => ({...plan, eventId: `plan-${index}`,
      organizer: {...plan.organizer, organizerId: `host-${Math.floor(index / 2)}`}}));
    renderHook(() => useExplorePageController({...mumbaiLiveCatalog, plans: {...mumbaiLiveCatalog.plans, plans}},
      {pathname: "/mumbai/", search: `?format=${plan.format}`}, vi.fn()));
    expect(counted.mock.calls[0][0]).toEqual(Array.from({length: 20}, (_, index) => `host-${index}`));
  });

  it("finds an organizer by the name of their next event", () => {
    const [organizer] = mumbaiLiveCatalog.plans.organizers.filter((item) => item.nextPlan);
    const search = `?show=organisers&q=${encodeURIComponent(organizer.nextPlan!.title)}`;
    const {result} = renderHook(() => useExplorePageController(mumbaiLiveCatalog, {pathname: "/mumbai/", search}, vi.fn()));
    expect(result.current.organizers.map((card) => card.name)).toContain(organizer.name);
  });
});
