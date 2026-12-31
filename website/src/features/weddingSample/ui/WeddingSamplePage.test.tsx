import {cleanup, fireEvent, render, screen, within} from "@testing-library/react";
import {afterEach, beforeEach, describe, expect, it, vi} from "vitest";
import {weddingSampleCopy as copy, weddingSampleWorld as world} from "@content/weddingsSample";
import {familyView, giveRoom, hotelHandover, nextMoment, plannerBoard, vendorRunSheet, weddingSampleStart} from "../model/weddingSampleModel";
import {WeddingSamplePage} from "./WeddingSamplePage";

const tab = (name: string) => fireEvent.click(screen.getByRole("tab", {name}));
const press = (name: string) => fireEvent.click(screen.getByRole("button", {name}));

beforeEach(() => window.history.replaceState(null, "", "/weddings/sample/"));
afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

describe("the sample's Friday", () => {
  it("counts the same people in every view, at every moment", () => {
    let state = weddingSampleStart();
    for (const _moment of copy.moments) {
      const board = plannerBoard(state);
      const hotel = hotelHandover(state);
      expect(board.counts.landing).toBe(hotel.counts.guests);
      const coming = (hotel.incomingCars ?? []).reduce((sum, car) => sum + car.passengerCount, 0);
      expect(board.counts.onTheWay).toBe(coming);
      expect(vendorRunSheet(state).trips.filter((trip) => trip.status === "enRoute").reduce((sum, trip) => sum + trip.passengerCount, 0)).toBe(coming);
      state = nextMoment(state);
    }
    expect(plannerBoard(state).counts).toMatchObject({inTheAir: 0, onTheWay: 0, atHotel: 10});
  });

  it("gives a room once, for the hotel and the family alike", () => {
    const start = weddingSampleStart();
    const placed = giveRoom(start, "shah");
    expect(hotelHandover(start).rooms.at(-1)?.roomLabel).toBeNull();
    expect(hotelHandover(placed).rooms.map((room) => room.roomLabel)).toContain(world.spareRoom);
    expect(familyView(placed).rooms?.assigned).toBe((familyView(start).rooms?.assigned ?? 0) + 1);
  });
});

describe("the sample wedding page", {timeout: 30_000}, () => {
  it("opens on the planner, or on the part a link names", () => {
    render(<WeddingSamplePage />);
    expect(screen.getByRole("heading", {name: copy.planner.title})).toBeTruthy();
    cleanup();
    window.history.replaceState(null, "", "/weddings/sample/#hotel");
    render(<WeddingSamplePage />);
    expect(screen.getByRole("heading", {name: copy.views.hotel.title})).toBeTruthy();
    expect(screen.getAllByRole("main")).toHaveLength(1);
  });

  it("carries a guest's reply to the planner and the family, and sends nothing anywhere", () => {
    const fetching = vi.fn();
    vi.stubGlobal("fetch", fetching);
    const stored = vi.spyOn(Storage.prototype, "setItem");
    render(<WeddingSamplePage />);
    tab(copy.roles.family.label);
    const haldi = world.functions[1];
    expect(screen.getAllByText(String(haldi.coming))[0]).toBeTruthy();
    tab(copy.roles.guest.label);
    tab("Their reply");
    const neel = screen.getAllByRole("radiogroup", {name: "Neel Kapoor"})[1];
    fireEvent.click(within(neel).getByRole("radio", {name: "Coming"}));
    press("Send our reply");
    expect(screen.getByText(copy.replySaved)).toBeTruthy();
    tab(copy.roles.family.label);
    expect(screen.getAllByText(String(haldi.coming + 1))[0]).toBeTruthy();
    tab(copy.roles.planner.label);
    expect(screen.getByText(copy.planner.repliedHaldi(true))).toBeTruthy();
    expect(fetching).not.toHaveBeenCalled();
    expect(stored).not.toHaveBeenCalled();
    stored.mockRestore();
  });

  it("moves the afternoon on for everyone, and starts again", () => {
    render(<WeddingSamplePage />);
    tab(copy.roles.hotel.label);
    expect(screen.getByText(/RJ 27 TA 4471/u)).toBeTruthy();
    press(copy.moments[0].next);
    expect(screen.queryByText(/RJ 27 TA 4471/u)).toBeNull();
    press(copy.moments[1].next);
    expect(screen.getByText(/RJ 27 TB 9012/u)).toBeTruthy();
    tab(copy.roles.driver.label);
    expect(screen.getByText(/Trip T-042/u)).toBeTruthy();
    press(copy.moments[2].next);
    press(copy.startAgain);
    expect(screen.getByRole("heading", {name: copy.moments[0].title})).toBeTruthy();
  });

  it("adds an ID without taking a photo, for the planner to accept", () => {
    const {container} = render(<WeddingSamplePage />);
    tab(copy.roles.guest.label);
    tab("IDs for the hotel");
    expect(container.querySelector("input[type=file]")).toBeNull();
    press("Add");
    expect(screen.getByText(copy.idSaved("Neel Kapoor"))).toBeTruthy();
    tab(copy.roles.planner.label);
    expect(screen.getByText(copy.planner.checkId("Neel Kapoor"))).toBeTruthy();
    for (const button of screen.getAllByRole("button", {name: copy.planner.accept})) fireEvent.click(button);
    expect(screen.queryByText(copy.planner.checkId("Neel Kapoor"))).toBeNull();
  });

  it.each(Object.keys(copy.roles) as (keyof typeof copy.roles)[])("ends the %s view with Set this up for your wedding", (role) => {
    render(<WeddingSamplePage />);
    tab(copy.roles[role].label);
    expect(screen.getByRole("link", {name: copy.setUp.action}).getAttribute("href")).toBe("/weddings/#apply");
  });
});
