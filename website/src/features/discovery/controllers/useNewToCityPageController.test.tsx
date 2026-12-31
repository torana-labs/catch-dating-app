import {brand} from "@content/brand";
import {renderHook} from "@testing-library/react";
import {describe, expect, it, vi} from "vitest";
import {mumbaiAreasCatalog, mumbaiDiscoveryCatalog, mumbaiQuietCatalog} from "../../../stories/fixtures/discoveryCatalogFixtures";
import {useNewToCityPageController} from "./useNewToCityPageController";

describe("useNewToCityPageController", () => {
  it("leads with this week's newcomer plans and a real one on the card, with no came-alone line", () => {
    const {result} = renderHook(() => useNewToCityPageController(mumbaiDiscoveryCatalog, vi.fn()));
    expect(result.current.hero.kicker).toBe("New to Mumbai");
    expect(result.current.plans.title).toBe("This week, for newcomers");
    expect(result.current.plans.cards.map((plan) => plan.key)).toEqual(
      ["thursday-pub-quiz", "strangers-supper", "carter-road-run", "saturday-game-night", "run-and-rave"]);
    expect(result.current.hero.card).toEqual({
      label: "New to Mumbai", title: "Strangers’ Supper", subtitle: "Khar Table · Khar West · Thu 29 Oct, 8:30 PM",
      photo: "/assets/marketing/home-dinner.jpg", poster: {label: "Supper club", ground: "pink"}, price: "₹1,800",
    });
    expect(JSON.stringify(result.current)).not.toMatch(/came alone/iu);
  });

  it("puts the first plan's poster on the card when no plan has a photo", () => {
    const plans = mumbaiDiscoveryCatalog.plans.plans.map((plan) => ({...plan, photoUrl: null}));
    const {result} = renderHook(() => useNewToCityPageController({...mumbaiDiscoveryCatalog, plans: {...mumbaiDiscoveryCatalog.plans, plans}}, vi.fn()));
    expect(result.current.hero.card).toMatchObject({title: "Thursday Evening Pub Quiz", photo: null, poster: {label: "Game night", ground: "yellow"}});
  });

  it("links the areas plans are in, once there are three, to a search that finds one", () => {
    const {result} = renderHook(() => useNewToCityPageController(mumbaiAreasCatalog, vi.fn()));
    expect(result.current.areas?.links).toEqual(expect.arrayContaining([
      {label: "Khar", href: "/mumbai/?q=Khar"}, {label: "Andheri West", href: "/mumbai/?q=Andheri%20West"}, {label: "Worli", href: "/mumbai/?q=Worli"}]));
    // Most of these venues name no area, and two areas are not a choice.
    expect(renderHook(() => useNewToCityPageController(mumbaiDiscoveryCatalog, vi.fn())).result.current.areas).toBeNull();
  });

  it("sends a question about safety to the Safety page", () => {
    const {result} = renderHook(() => useNewToCityPageController(mumbaiDiscoveryCatalog, vi.fn()));
    expect(result.current.trust.actionHref).toBe("/safety/");
    expect(JSON.stringify(result.current.trust)).not.toMatch(/Only people who booked can review|reviews from people who booked/u);
  });

  it("shows the next two weeks when this week is quiet", () => {
    const {result} = renderHook(() => useNewToCityPageController(mumbaiQuietCatalog, vi.fn()));
    expect(result.current.plans.title).toBe("Coming up, for newcomers");
    expect(result.current.plans.cards.map((plan) => plan.key)).toEqual(["long-table-supper"]);
  });

  it("asks for newcomer plans on WhatsApp and keeps the page when the city changes", () => {
    const navigate = vi.fn();
    const {result} = renderHook(() => useNewToCityPageController(mumbaiDiscoveryCatalog, navigate));
    expect(result.current.notify.interests).toEqual(["runs", "dinners", "quizzes"]);
    expect(result.current.notify.place.sourcePage).toBe("/new-to-mumbai/");
    expect(result.current.notify.message).toBe(`Hi ${brand.name}, I’m new to Mumbai. Please send me plans that are good for coming on my own.`);
    result.current.chooseCity("indore");
    expect(navigate).toHaveBeenCalledWith("/new-to-indore/");
  });
});
