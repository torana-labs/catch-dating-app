import {cleanup, fireEvent, render, screen, within} from "@testing-library/react";
import {afterEach, beforeAll, beforeEach, describe, expect, it, vi} from "vitest";
import {brand} from "@content/brand";
import {foundingPlacesCopy} from "@content/foundingPlaces";
import {hostPricingFacts} from "@content/pricing";
import {foundingPlacesFixture} from "../../../stories/fixtures/foundingPlaces";
import {readCityChoice, rememberCityChoice} from "../model/cityChoice";
import {FoundingPlacesProvider} from "../controllers/useFoundingPlaces";
import type {FoundingPlaces} from "../model/foundingPlaces";
import {FoundingPlacesBand} from "./FoundingPlacesBand";
import {FoundingPlacesStrip} from "./FoundingPlacesStrip";

const track = vi.hoisted(() => vi.fn());
vi.mock("../../../shared/site/siteTracking", () => ({trackSiteCtaClick: track}));

// jsdom has no modal dialog; these stand in for the browser's open state.
beforeAll(() => {
  HTMLDialogElement.prototype.showModal = function showModal(this: HTMLDialogElement) {this.setAttribute("open", "");};
  HTMLDialogElement.prototype.close = function close(this: HTMLDialogElement) {this.removeAttribute("open");};
});
beforeEach(() => {window.localStorage.clear(); track.mockClear();});
afterEach(cleanup);

const show = (places: FoundingPlaces | null, href?: string) => render(places ?
  <FoundingPlacesProvider value={places}><FoundingPlacesStrip href={href} page="host" /></FoundingPlacesProvider> :
  <FoundingPlacesStrip href={href} page="host" />);
const {strip} = foundingPlacesCopy;

describe("FoundingPlacesStrip", () => {
  const text = () => screen.getByRole("complementary", {name: strip.label}).textContent?.replace(/\u00a0/gu, " ");

  it("names the free days, the live count and the way to a place", () => {
    show(foundingPlacesFixture, "#start");
    expect(text()).toContain(`Founding hosts in Mumbai get 90 days without ${brand.name} fees instead of ${hostPricingFacts.trialDays}.`);
    expect(text()).toContain("38 of 50 places left");
    const claim = screen.getByRole("link", {name: strip.action});
    expect(claim.getAttribute("href")).toBe("#start");
    fireEvent.click(claim);
    expect(track).toHaveBeenCalledWith("host_founding_places", "#start");
  });

  it("shows another city's places, remembers it, and won't pick a full one", () => {
    show(foundingPlacesFixture, "#start");
    fireEvent.click(screen.getByRole("button", {name: "Mumbai, change city"}));
    const list = within(screen.getByRole("listbox"));
    expect(list.getByRole("option", {name: /Goa.*All taken/u}).hasAttribute("disabled")).toBe(true);
    fireEvent.click(list.getByRole("option", {name: /Pune/u}));
    expect(text()).toContain("Founding hosts in Pune");
    expect(text()).toContain("1 of 25 places left");
    expect(readCityChoice()?.slug).toBe("pune");
  });

  it("opens on the city the visitor chose before", () => {
    rememberCityChoice("indore", "picked");
    show(foundingPlacesFixture, "#start");
    expect(text()).toContain("Founding hosts in Indore");
    expect(text()).toContain("7 of 10 places left");
  });

  it("compares with the usual trial only when the city gives more, and names one city without a picker", () => {
    const [mumbai] = foundingPlacesFixture.cities;
    show({guess: null, cities: [{...mumbai, trialDays: hostPricingFacts.trialDays}]}, "#start");
    expect(text()).toContain(`Founding hosts in Mumbai get ${hostPricingFacts.trialDays} days without ${brand.name} fees.`);
    expect(screen.queryByRole("button")).toBeNull();
  });

  it("draws nothing without counts or once every place is taken, and no claim link on the trial page itself", () => {
    expect(show(null, "#start").container.innerHTML).toBe("");
    cleanup();
    const full = {...foundingPlacesFixture, cities: foundingPlacesFixture.cities.map((city) => ({...city, placesLeft: 0, open: false}))};
    expect(show(full, "#start").container.innerHTML).toBe("");
    cleanup();
    show(foundingPlacesFixture);
    expect(screen.queryByRole("link")).toBeNull();
  });
});

describe("FoundingPlacesBand", () => {
  it("lists every city's places on the pricing page, and nothing without counts", () => {
    const band = <FoundingPlacesBand id="founding-places" title="Founding places, city by city." />;
    render(<FoundingPlacesProvider value={foundingPlacesFixture}>{band}</FoundingPlacesProvider>);
    const table = within(screen.getByRole("table", {name: foundingPlacesCopy.table.label}));
    expect(table.getAllByRole("row")).toHaveLength(11);
    expect(table.getByText("38 of 50")).toBeTruthy();
    expect(table.getByText("All taken")).toBeTruthy();
    cleanup();
    expect(render(band).container.innerHTML).toBe("");
  });
});
