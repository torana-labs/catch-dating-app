import {act, cleanup, render, screen, within} from "@testing-library/react";
import {afterEach, beforeEach, describe, expect, it, vi} from "vitest";
import {loadPlaybookPage, resolvePlaybookPage} from "../model/playbookPages";
import {FoundingPlacesProvider} from "../../marketing/controllers/useFoundingPlaces";
import {rememberCityChoice} from "../../marketing/model/cityChoice";
import type {FoundingPlaces} from "../../marketing/model/foundingPlaces";
import {PlaybookPage} from "./PlaybookPage";

const page = (await loadPlaybookPage(resolvePlaybookPage("/host/run-clubs/")!))!;
const city = (slug: string, label: string, placesLeft: number, trialDays = 90) => ({slug, label, cap: 50, placesLeft, trialDays, open: placesLeft > 0});
const places = (guess: string | null): FoundingPlaces => ({guess, cities: [city("mumbai", "Mumbai", 12), city("pune", "Pune", 0), city("goa", "Goa", 3, 60)]});
const show = (given?: FoundingPlaces) => render(given ?
  <FoundingPlacesProvider value={given}><PlaybookPage captures={{}} page={page} /></FoundingPlacesProvider> : <PlaybookPage captures={{}} page={page} />);
const bar = () => screen.getByRole("group", {name: "Quick actions"});
const startLabel = () => within(bar()).getAllByRole("link")[0].textContent;

let see: (target: Element, isIntersecting: boolean) => void;
let observed: Element[];
beforeEach(() => {
  localStorage.clear();
  observed = [];
  vi.stubGlobal("IntersectionObserver", class {
    constructor(callback: (entries: {isIntersecting: boolean; target: Element}[]) => void) {
      see = (target, isIntersecting) => act(() => callback([{isIntersecting, target}]));
    }
    observe(target: Element) { observed.push(target); }
    disconnect() { observed = []; }
  });
});
afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
  window.history.replaceState(null, "", "/");
});

describe("playbook phone bar", () => {
  it("says the founding days only for the visitor's own city while it has places, and the standard 30 otherwise", () => {
    for (const [given, label] of [
      [places("mumbai"), "Start free for 90 days"],
      [places("goa"), "Start free for 60 days"],
      // Full, unknown, or no counter read: another city's places are not this visitor's.
      [places("pune"), "Start free for 30 days"],
      [places(null), "Start free for 30 days"],
      [undefined, "Start free for 30 days"],
    ] as const) {
      show(given);
      expect(startLabel()).toBe(label);
      expect(within(bar()).getAllByRole("link")[0].getAttribute("href")).toBe("/host/start/");
      cleanup();
    }
  });

  it("follows a city chosen anywhere on the page", () => {
    show(places("mumbai"));
    act(() => rememberCityChoice("pune", "picked"));
    expect(startLabel()).toBe("Start free for 30 days");
    act(() => rememberCityChoice("goa", "picked"));
    expect(startLabel()).toBe("Start free for 60 days");
  });

  it("stays out of sight while any of the page's own start buttons is on screen", () => {
    show();
    expect(bar().dataset.concealed).toBe("true");
    expect(observed.length).toBeGreaterThan(2);
    expect(observed.every((link) => !link.closest("footer") && !bar().contains(link))).toBe(true);
    const [first, second] = observed;
    see(first, true);
    see(second, true);
    see(first, false);
    expect(bar().dataset.concealed).toBe("true");
    see(second, false);
    expect(bar().dataset.concealed).toBeUndefined();
    see(second, true);
    expect(bar().dataset.concealed).toBe("true");
  });

  it("types the page's topic on WhatsApp", () => {
    window.history.replaceState(null, "", "/host/run-clubs/");
    show();
    const chat = within(bar()).getByRole("link", {name: "Talk to us on WhatsApp"});
    expect(decodeURIComponent(chat.getAttribute("href")!)).toContain("I have a question about hosting run and walk clubs on");
  });

  it("gives a page whose header asks for a walkthrough that step, and hides while the page's own button for it shows", async () => {
    const programmes = (await loadPlaybookPage(resolvePlaybookPage("/programmes/")!))!;
    render(<PlaybookPage captures={{}} page={programmes} />);
    const [first] = within(bar()).getAllByRole("link");
    expect([first.textContent, first.getAttribute("href")]).toEqual([programmes.header.action!.label, "/host/walkthrough/"]);
    expect(within(bar()).queryByText(/Start free/u)).toBeNull();
    expect(observed.length).toBeGreaterThan(0);
    expect(observed.every((link) => link.getAttribute("href") === "/host/walkthrough/")).toBe(true);
  });

  it("gives a guest page the way to the plans, out of sight while its own button shows, and a person on WhatsApp", async () => {
    const safety = (await loadPlaybookPage(resolvePlaybookPage("/safety/")!))!;
    render(<PlaybookPage captures={{}} page={safety} />);
    const [plans, chat] = within(bar()).getAllByRole("link");
    expect([plans.textContent, plans.getAttribute("href")]).toEqual(["See plans", "/explore/"]);
    expect(decodeURIComponent(chat.getAttribute("href")!)).toContain("I have a question.");
    expect(bar().dataset.concealed).toBe("true");
    expect(new Set(observed.map((link) => link.getAttribute("href")))).toEqual(new Set(["/explore/"]));
    observed.forEach((link) => see(link, false));
    see(observed[0], true);
    see(observed[0], false);
    expect(bar().dataset.concealed).toBeUndefined();
  });

  it("is on for the product, organizer-type and pricing pages, and off for the one-job trial page", async () => {
    for (const path of ["/pricing/", "/how-it-works/", "/product/guest-records/", "/host/supper-clubs/", "/host/venues/", "/host/brands/"]) {
      expect((await loadPlaybookPage(resolvePlaybookPage(path)!))!.footer.phoneBar, path).toBe(true);
    }
    expect((await loadPlaybookPage(resolvePlaybookPage("/host/start/")!))!.footer.phoneBar).toBeUndefined();
  });
});
