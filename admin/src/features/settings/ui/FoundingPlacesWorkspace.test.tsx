import {cleanup, fireEvent, render, screen, waitFor, within} from "@testing-library/react";
import {afterEach, beforeAll, beforeEach, describe, expect, it, vi} from "vitest";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import type {FoundingOffer} from "../api/foundingPlacesRepository";
import {useFoundingPlacesController} from "../controllers/useFoundingPlacesController";
import {renderFoundingPlaces} from "./FoundingPlacesWorkspace";

const repository = vi.hoisted(() => ({
  loadFoundingOffers: vi.fn(),
  replaceFoundingOffer: vi.fn(),
}));
vi.mock("../api/foundingPlacesRepository", () => repository);

const mumbai: FoundingOffer = {marketId: "in-mh-mumbai", citySlug: "mumbai",
  revision: 4, status: "open", cap: 50, takenCount: 12, placesLeft: 38,
  trialDays: 90, endsAtMillis: null, openedAtMillis: 1, lastPlaceAtMillis: null,
  reason: "Owner decision", updatedByUid: "owner", updatedAtMillis: 1};
const list = (...offers: FoundingOffer[]) => ({offers, defaultCap: 50, trialDays: 90});

function Harness({canManage}: {canManage: boolean}) {
  return renderFoundingPlaces(useFoundingPlacesController({canManage, onNotice: vi.fn()}));
}

function draw(canManage = true) {
  const {wrapper} = createQueryHarness();
  return render(<Harness canManage={canManage} />, {wrapper});
}

const press = (name: string) => fireEvent.click(screen.getByRole("button", {name}));
const type = (name: RegExp, value: string) => fireEvent.change(screen.getByLabelText(name), {target: {value}});

beforeAll(() => {
  HTMLDialogElement.prototype.showModal = function showModal() { this.open = true; };
  HTMLDialogElement.prototype.close = function close() { this.open = false; };
});

describe("Settings → Payments, founding places", () => {
  afterEach(cleanup);
  beforeEach(() => {
    Object.values(repository).forEach((mock) => mock.mockReset());
    repository.loadFoundingOffers.mockResolvedValue(list(mumbai));
    repository.replaceFoundingOffer.mockResolvedValue(list(mumbai));
  });

  it("says how many places each city has, by city name", async () => {
    const endsAtMillis = Date.parse("2027-01-31T23:59:59.999+05:30");
    repository.loadFoundingOffers.mockResolvedValue(list(
      {...mumbai, endsAtMillis},
      {...mumbai, marketId: "in-mp-indore", status: "soldOut", takenCount: 50, placesLeft: 0},
      {...mumbai, marketId: "in-ga-goa", status: "closed", endsAtMillis},
    ));
    draw();
    expect(await screen.findByText("38 of 50 left · Ends 31 Jan 2027")).toBeTruthy();
    expect(screen.getByText("Sold out · 50 of 50 taken")).toBeTruthy();
    expect(screen.getByText("Closed · 12 of 50 taken · Ended 31 Jan 2027")).toBeTruthy();
    expect(screen.getAllByRole("button", {name: /^Change /u}).map((button) => button.getAttribute("aria-label")))
      .toEqual(["Change Goa", "Change Indore", "Change Mumbai"]);
  });

  it("opens a city that is not open yet", async () => {
    draw();
    fireEvent.click(await screen.findByRole("button", {name: "Open a city"}));
    const sheet = within(screen.getByRole("dialog"));
    expect(sheet.getByText(/a new host who signs up in this city, or whose claim we approve, takes a place and gets 90 free days/u)).toBeTruthy();
    expect(sheet.queryByRole("option", {name: "Mumbai"})).toBeNull();
    press("Open city");
    expect(sheet.getByText("Choose a city.")).toBeTruthy();
    fireEvent.change(sheet.getByRole("combobox", {name: "City"}), {target: {value: "in-mh-pune"}});
    type(/^Reason/u, "Opening Pune");
    press("Open city");
    await waitFor(() => expect(repository.replaceFoundingOffer.mock.calls[0]?.[0]).toEqual({
      marketId: "in-mh-pune", expectedRevision: 0, cap: 50, endsAtMillis: null, reason: "Opening Pune"}));
    await waitFor(() => expect(screen.queryByRole("dialog")).toBeNull());
  });

  it("names the city as text when changing it, and refuses fewer places than are taken", async () => {
    draw();
    fireEvent.click(await screen.findByRole("button", {name: "Change Mumbai"}));
    expect(screen.getByRole("dialog", {name: "Founding places in Mumbai"})).toBeTruthy();
    expect(screen.queryByRole("combobox")).toBeNull();
    type(/^Number of places/u, "11");
    type(/^Reason/u, "Fewer");
    press("Save");
    expect(await screen.findByText("12 places are already taken, so this can't be lower.")).toBeTruthy();
    expect(repository.replaceFoundingOffer).not.toHaveBeenCalled();
  });

  it("shows the server's message in the sheet", async () => {
    const message = "20 founding places are already taken in this city; the cap cannot be lower.";
    repository.replaceFoundingOffer.mockRejectedValue(
      Object.assign(new Error(message), {code: "functions/failed-precondition"}));
    draw();
    fireEvent.click(await screen.findByRole("button", {name: "Change Mumbai"}));
    type(/^Number of places/u, "15");
    type(/^Reason/u, "Fewer");
    press("Save");
    expect((await screen.findByText(message)).getAttribute("role")).toBe("alert");
    expect(repository.loadFoundingOffers).toHaveBeenCalledTimes(2);
  });

  it("offers another try when the list does not load, and says when no city is open", async () => {
    repository.loadFoundingOffers.mockRejectedValueOnce(new Error("The service is busy.")).mockResolvedValue(list());
    draw();
    expect(await screen.findByText("The service is busy.")).toBeTruthy();
    press("Try again");
    expect(await screen.findByText("No city is open")).toBeTruthy();
  });

  it("is not there for anyone but the Admin Owner", () => {
    draw(false);
    expect(screen.queryByText("Founding places")).toBeNull();
    expect(repository.loadFoundingOffers).not.toHaveBeenCalled();
  });
});
