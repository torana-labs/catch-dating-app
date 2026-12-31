import {cleanup, render, screen, within} from "@testing-library/react";
import {MemoryRouter} from "react-router";
import {afterEach, describe, expect, it, vi} from "vitest";
import type {CaptureSlots} from "../../../shared/media/captureSlot";
import {mumbaiDiscoveryCatalog, mumbaiEmptyMonthCatalog, mumbaiQuietCatalog} from "../../../stories/fixtures/discoveryCatalogFixtures";
import {NewToCityPage} from "./NewToCityPage";

vi.mock("../../../shared/analytics/analytics", async (original) => ({...await original<typeof import("../../../shared/analytics/analytics")>(), trackMarketingEvent: vi.fn()}));
afterEach(cleanup);

const captures: CaptureSlots = Object.fromEntries(["guest-checked-in", "guest-web-whats-on"].map((id) => [id, {
  id, device: "generic-phone", webPath: `/captures/${id}.png`, width: 804, height: 1748, alt: `Screen ${id}`, caption: `Caption ${id}`, walkthroughStep: "Find a plan", pages: [],
}]));

describe("New to the city page", {timeout: 20_000}, () => {
  it("leads with the board's hero, then this week's plans for newcomers and the capture", () => {
    render(<MemoryRouter initialEntries={["/new-to-mumbai/"]}><NewToCityPage catalog={mumbaiDiscoveryCatalog} /></MemoryRouter>);
    expect(screen.getByRole("heading", {level: 1, name: "Just moved? Your first friends here are at a table this week."})).toBeTruthy();
    expect(screen.getByRole("link", {name: "See this week’s plans"}).getAttribute("href")).toBe("#solo");
    expect(screen.getByRole("link", {name: "Get new plans on WhatsApp"}).getAttribute("href")).toBe("#notify");
    const plans = screen.getByRole("region", {name: "This week, for newcomers"});
    expect(within(plans).getByRole("link", {name: /Strangers’ Supper/u}).getAttribute("href")).toBe("/events/strangers-supper/");
    expect(within(plans).queryByRole("link", {name: /Pickleball Social/u})).toBeNull();
    expect(screen.getByRole("heading", {name: "Four plans, then you’re a regular."})).toBeTruthy();
    expect(screen.getByRole("heading", {name: "Get newcomer-friendly plans on WhatsApp."})).toBeTruthy();
    expect(screen.getByText("Week 1")).toBeTruthy();
    expect(screen.queryByText(/came alone/iu)).toBeNull();
  });

  it("promises no table in a city with nothing on: the sign-up takes the plans' place", () => {
    render(<MemoryRouter initialEntries={["/new-to-mumbai/"]}><NewToCityPage captures={captures} catalog={mumbaiEmptyMonthCatalog} /></MemoryRouter>);
    expect(screen.getByRole("heading", {level: 1, name: "Just moved? Be first to hear when Mumbai’s next plans go up."})).toBeTruthy();
    expect(within(screen.getByRole("main")).queryByText(/this week/iu)).toBeNull();
    expect(screen.queryByRole("link", {name: "See everything in Mumbai"})).toBeNull();
    expect(screen.queryByRole("link", {name: "What’s on"})).toBeNull();
    expect(screen.getAllByRole("region", {name: "Get newcomer-friendly plans on WhatsApp."})).toHaveLength(1);
    const dock = within(screen.getByRole("group", {name: "Quick actions"}));
    expect(dock.getByRole("link", {name: "Get notified"}).getAttribute("href")).toBe("#notify");
  });

  it("says this week only when a newcomer plan is on this week", () => {
    render(<MemoryRouter initialEntries={["/new-to-mumbai/"]}><NewToCityPage catalog={mumbaiQuietCatalog} /></MemoryRouter>);
    expect(screen.getByRole("heading", {level: 1, name: "Just moved? Your first friends here are a plan away."})).toBeTruthy();
    expect(screen.getByRole("link", {name: "See what’s coming up"}).getAttribute("href")).toBe("#solo");
  });

  it("says who the guest pays, as the terms do", () => {
    render(<MemoryRouter initialEntries={["/new-to-mumbai/"]}><NewToCityPage catalog={mumbaiDiscoveryCatalog} /></MemoryRouter>);
    expect(screen.getByText(/You pay the host directly, and you can see the cancellation policy before you book\./u)).toBeTruthy();
    expect(screen.queryByText(/Payments go through/u)).toBeNull();
  });

  it("shows the city's What's on page in Safari beside the WhatsApp form", () => {
    render(<MemoryRouter initialEntries={["/new-to-mumbai/"]}><NewToCityPage captures={captures} catalog={mumbaiDiscoveryCatalog} /></MemoryRouter>);
    const notify = screen.getByRole("region", {name: "Get newcomer-friendly plans on WhatsApp."});
    expect(within(notify).getByRole("img", {name: "Screen guest-web-whats-on"})).toBeTruthy();
    expect(within(notify).queryByRole("img", {name: "Screen guest-checked-in"})).toBeNull();
  });
});
