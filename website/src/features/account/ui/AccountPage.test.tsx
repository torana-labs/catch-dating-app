import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, fireEvent, render, screen, within} from "@testing-library/react";
import {afterEach, expect, it, vi} from "vitest";
vi.mock("../../../shared/firebase/firebase", () => ({}));
import {accountPageCopy as copy} from "../../../content/account";
import type {AccountTab} from "../model/accountPageModel";
import {AccountPageView, type AccountPageViewProps} from "./AccountPage";

afterEach(cleanup);
const noop = () => undefined;
const done = async () => undefined;
const plan = {eventId: "event-1", eventName: "Long table supper", organizerId: "o", organizerName: "Lantern Lane Social",
  startsAt: "2026-11-21T14:00:00.000Z", endsAt: null, venue: null, status: "signedUp" as const, timing: "upcoming" as const, passAvailable: true};
const review = {reviewId: "r1", organizerId: "o", organizerName: "Lantern Lane Social", eventId: "event-1", rating: 5, comment: "Lovely.",
  verified: true, moderationStatus: "published" as const, createdAt: null, ownerResponse: null};
const setBirth = vi.fn();
const openPass = vi.fn(done);
const unfollow = vi.fn(done);
const page = (tab: AccountTab): AccountPageViewProps => ({
  phase: "ready", tab, setTab: noop, notice: {message: "", tone: ""}, busy: null, refresh: noop, unfollow, stopWhatsapp: done,
  pass: null, openPass, closePass: noop, download: noop, signOut: done,
  account: {uid: "u", accountReady: true, displayName: "Asha Rao", phoneNumber: "+919876543210", dateOfBirth: "1994-03-12",
    profileRevision: 1, following: null, eventAge: null, messages: [], reviews: [review, {...review, reviewId: "r2", eventId: "older"}],
    plans: [plan, {...plan, eventId: "event-2", eventName: "Quiz night", status: "waitlisted", passAvailable: false}],
    follows: [{organizerId: "o", organizerName: "Lantern Lane Social", path: "/organizers/lantern-lane/", followedAt: null}]},
  details: {name: "Asha Rao", setName: noop, birth: "1994-03-12", setBirth, phone: "+919876543210", needsPhone: false,
    status: {message: "", tone: ""}, save: done},
});

it("shows a saved birthday in a date field, with why we ask", () => {
  render(<AccountPageView {...page("details")} />);
  const field = screen.getByLabelText<HTMLInputElement>(copy.details.birth);
  expect([field.type, field.value]).toEqual(["date", "1994-03-12"]);
  expect(screen.getByText(copy.details.birthHint)).toBeTruthy();
  fireEvent.change(field, {target: {value: "1994-03-13"}});
  // The server takes a date alone.
  expect(setBirth).toHaveBeenCalledWith("1994-03-13");
});

it("opens every plan's booking, and keeps the pass its own button", () => {
  render(<AccountPageView {...page("plans")} />);
  expect(screen.getByRole("link", {name: "Long table supper"}).getAttribute("href")).toBe("/booking/event-1/");
  expect(screen.getByRole("link", {name: /^Quiz night/u}).getAttribute("href")).toBe("/booking/event-2/");
  fireEvent.click(screen.getByRole("button", {name: copy.plans.pass}));
  expect(openPass).toHaveBeenCalledWith(plan);
});

it("links a followed organizer from its name", () => {
  render(<AccountPageView {...page("following")} />);
  expect(screen.getByRole("link", {name: "Lantern Lane Social"}).getAttribute("href")).toBe("/organizers/lantern-lane/");
  fireEvent.click(screen.getByRole("button", {name: copy.following.unfollow}));
  expect(unfollow).toHaveBeenCalledWith("o");
});

it("titles a review with its event when the guest's plans name it", () => {
  render(<AccountPageView {...page("reviews")} />);
  const list = within(screen.getByRole("heading", {name: new RegExp(copy.reviews.title, "u")}).closest("section") as HTMLElement);
  expect(list.getByText("Long table supper")).toBeTruthy();
  expect(list.getAllByText("Lantern Lane Social")).toHaveLength(2);
});

it("spaces the phone number and says what signing in means", () => {
  render(<AccountPageView {...page("plans")} />);
  expect(screen.getByText("+91 98765 43210")).toBeTruthy();
  cleanup();
  render(<QueryClientProvider client={new QueryClient()}>
    <AccountPageView {...page("plans")} account={undefined} phase="signedOut" />
  </QueryClientProvider>);
  expect(screen.getByText(copy.signedOut.note)).toBeTruthy();
});
