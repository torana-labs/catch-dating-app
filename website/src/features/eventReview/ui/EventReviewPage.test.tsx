import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, expect, it, vi} from "vitest";

vi.mock("../../../shared/firebase/firebase", () => ({}));
vi.mock("../../../shared/firebase/firebaseReadModels", () => ({}));
vi.mock("../../account/ui/SignInSheet", async () => {
  const {CatchButton} = await import("@catch/web-ui");
  return {SignInButton: ({label}: {label: string}) => <CatchButton label={label} onPressed={() => undefined} />};
});
import {eventReviewCopy as copy} from "../../../content/eventReview";
import {EventReviewView} from "./EventReviewPage";
import type {ReviewedEvent, ReviewedOrganizer} from "../model/eventReviewModel";
import type {EventReviewController} from "../controllers/useEventReviewController";

const place = {name: "Harbor Gate", address: "1 Harbor Lane", notes: null};
const event: ReviewedEvent = {eventId: "event-one", organizerId: "harbor", revision: 3, name: "Harbor Lane Run", marketId: "in-mh-mumbai",
  localDate: "2027-01-10", localStartTime: "07:00", timezone: "Asia/Kolkata", startTimeMillis: Date.UTC(2027, 0, 10, 1, 30),
  durationMinutes: 90, activity: "socialRun", description: "An easy 5K.", venueName: "Harbor Gate", place,
  terms: {capacity: 30, priceMinor: 0, currency: "INR", policy: "notApplicable"}, distanceKm: 5, pace: "easy", linkOnly: false,
  soldElsewhere: false, published: false, canceled: false, missing: []};
const organizer: ReviewedOrganizer = {organizerId: "harbor", name: "Harbor Lane Runners", description: "", area: "", isOwner: true,
  isPublic: true, unverified: false};

function open(props: Partial<EventReviewController> = {}) {
  const calls = {searchPlace: vi.fn(), choosePlace: vi.fn(), makePublic: vi.fn(), publish: vi.fn(), openBooking: vi.fn(), refresh: vi.fn()};
  const view = (next: Partial<EventReviewController> = {}) => <EventReviewView phase="draft" event={event} organizer={organizer}
    settling={false} search={{results: null, busy: false, failed: false}} choosing={null} placeFailed={false} makingPublic={false}
    publicFailed={null} canPublish publishing={false} publishFailed={null} booking={null} openingBooking={false} bookingFailed={null}
    {...calls} {...props} {...next} />;
  const {rerender} = render(view());
  return {...calls, update: (next: Partial<EventReviewController>) => rerender(view(next))};
}
const button = (name: string) => screen.getByRole<HTMLButtonElement>("button", {name});

afterEach(cleanup);

it("shows the draft and publishes it when the person presses the button", () => {
  const {publish} = open();
  expect(screen.getByRole("heading", {level: 1, name: "Harbor Lane Run"})).toBeTruthy();
  expect(screen.getByText("A private draft for Harbor Lane Runners. Check it, then publish it.")).toBeTruthy();
  expect(screen.getByText(copy.publish.listed)).toBeTruthy();
  expect(publish).not.toHaveBeenCalled();
  fireEvent.click(button(copy.publish.action));
  expect(publish).toHaveBeenCalledTimes(1);
});

it("starts the place search from the venue the agent named, and credits Google beside the results", () => {
  const results = [{placeId: "one", mainText: "Harbor Gate Café", secondaryText: "Mumbai", description: "Harbor Gate Café, Mumbai"}];
  const {searchPlace, choosePlace, update} = open({event: {...event, place: null, missing: ["venue"]}, canPublish: false});
  expect(button(copy.publish.action).disabled).toBe(true);
  expect(screen.getByText(copy.publish.blocked)).toBeTruthy();
  expect(screen.queryByText(copy.attribution)).toBeNull();
  // False: the page stopped the browser's own submit, which would reload it.
  expect(fireEvent.submit(screen.getByRole("form", {name: copy.place.field}))).toBe(false);
  expect(searchPlace).toHaveBeenCalledExactlyOnceWith("Harbor Gate");
  fireEvent.change(screen.getByRole("textbox", {name: copy.place.field}), {target: {value: "H"}});
  fireEvent.submit(screen.getByRole("form", {name: copy.place.field}));
  expect(screen.getByText(copy.place.required)).toBeTruthy();
  expect(searchPlace).toHaveBeenCalledTimes(1);
  update({event: {...event, place: null}, search: {results, busy: false, failed: false}});
  expect(screen.getByText(copy.attribution).getAttribute("translate")).toBe("no");
  fireEvent.click(screen.getByRole("button", {name: /^Harbor Gate Café/u}));
  expect(choosePlace).toHaveBeenCalledExactlyOnceWith(results[0]);
});

it("lets the person change a chosen place, and closes once another is saved", () => {
  const {update} = open();
  fireEvent.click(button(copy.place.change));
  expect(screen.getByRole("textbox", {name: copy.place.field})).toBeTruthy();
  update({event: {...event, revision: 4, place: {...place, name: "Lantern Steps"}}});
  expect(screen.queryByRole("textbox", {name: copy.place.field})).toBeNull();
  expect(screen.getByText("Lantern Steps")).toBeTruthy();
});

it("lets only the owner make a private organizer page public, with its words filled in", () => {
  const hidden = {...organizer, isPublic: false};
  const {makePublic, update} = open({organizer: hidden, canPublish: false});
  fireEvent.click(button(copy.organizer.action));
  expect(screen.getAllByText(copy.organizer.required)).toHaveLength(2);
  expect(makePublic).not.toHaveBeenCalled();
  fireEvent.change(screen.getByRole("textbox", {name: "About Harbor Lane Runners"}), {target: {value: " Sunday runs. "}});
  fireEvent.change(screen.getByRole("textbox", {name: copy.organizer.area}), {target: {value: "Harbor"}});
  expect(fireEvent.submit(screen.getByRole("form", {name: copy.organizer.title}))).toBe(false);
  expect(makePublic).toHaveBeenCalledExactlyOnceWith({description: "Sunday runs.", area: "Harbor"});
  update({organizer: {...hidden, isOwner: false}});
  expect(screen.getByText("The page for Harbor Lane Runners is private. Ask its owner to make it public, then come back.")).toBeTruthy();
  expect(screen.queryByRole("button", {name: copy.organizer.action})).toBeNull();
  update({organizer: {...hidden, unverified: true}});
  expect(screen.getByText(copy.organizer.verify)).toBeTruthy();
});

it("lists what the agent still has to add", () => {
  open({event: {...event, missing: ["duration", "admissionTerms", "venue"]}, canPublish: false});
  expect(screen.getByText(copy.needs.duration)).toBeTruthy();
  expect(screen.getByText(copy.needs.admissionTerms)).toBeTruthy();
});

it("links to the public page after publishing and opens booking on request", () => {
  const {openBooking, update} = open({phase: "published", event: {...event, published: true}, booking: {open: false}});
  expect(screen.getByRole("link", {name: copy.published.view}).getAttribute("href")).toBe("/events/event-one/");
  expect(screen.queryByRole("button", {name: copy.publish.action})).toBeNull();
  fireEvent.click(button(copy.published.action));
  expect(openBooking).toHaveBeenCalledTimes(1);
  update({booking: {open: true}});
  expect(screen.getByText(copy.published.open)).toBeTruthy();
  expect(screen.queryByRole("button", {name: copy.published.action})).toBeNull();
});

it("says plainly when there is nothing to review", () => {
  const nothing = {event: null, organizer: null, canPublish: false};
  open({...nothing, phase: "notFound"});
  expect(screen.getByRole("heading", {level: 1, name: copy.notFound.title})).toBeTruthy();
  cleanup();
  open({...nothing, phase: "signedOut"});
  expect(button(copy.signedOut.action)).toBeTruthy();
  cleanup();
  const {refresh} = open({...nothing, phase: "failed"});
  fireEvent.click(button(copy.retry));
  expect(refresh).toHaveBeenCalledTimes(1);
});
