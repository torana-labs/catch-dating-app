import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, expect, it, vi} from "vitest";

vi.mock("../../../shared/firebase/firebase", () => ({}));
vi.mock("../../../shared/firebase/firebaseReadModels", () => ({}));
vi.mock("../../account/ui/SignInSheet", async () => {
  const {CatchButton} = await import("@catch/web-ui");
  return {SignInButton: ({label}: {label: string}) => <CatchButton label={label} onPressed={() => undefined} />};
});
import {eventReviewCopy as copy} from "../../../content/eventReview";
import {hackathonPlan, tournamentPlan} from "../../../stories/fixtures/eventPlanFixtures";
import {EventReviewView} from "./EventReviewPage";
import type {ReviewedEvent, ReviewedOrganizer} from "../model/eventReviewModel";
import type {EventPlanController} from "../controllers/useEventPlanController";
import type {EventReviewController} from "../controllers/useEventReviewController";

const place = {name: "Harbor Gate", address: "1 Harbor Lane", notes: null};
const event: ReviewedEvent = {eventId: "event-one", organizerId: "harbor", revision: 3, name: "Harbor Lane Run", marketId: "in-mh-mumbai",
  localDate: "2027-01-10", localStartTime: "07:00", timezone: "Asia/Kolkata", startTimeMillis: Date.UTC(2027, 0, 10, 1, 30),
  durationMinutes: 90, activity: "socialRun", description: "An easy 5K.", venueName: "Harbor Gate", place,
  terms: {capacity: 30, priceMinor: 0, currency: "INR", policy: "notApplicable"}, distanceKm: 5, pace: "easy", linkOnly: false,
  soldElsewhere: false, published: false, canceled: false, missing: []};
const organizer: ReviewedOrganizer = {organizerId: "harbor", name: "Harbor Lane Runners", description: "", area: "", isOwner: true,
  isPublic: true, unverified: false};

const approval: EventPlanController["approval"] = {status: "ready", plan: null, problems: [], missing: [], booking: "free"};
const withPlan = {...approval, plan: tournamentPlan, booking: "form"} as const;
const planOf = (next: Partial<EventPlanController> = {}): EventPlanController => ({approval, editing: null, edit: vi.fn(), save: vi.fn(),
  takeFix: vi.fn(), saving: false, saveProblems: [], saveFailed: null, ...next});

function open(props: Partial<EventReviewController> = {}) {
  const calls = {searchPlace: vi.fn(), choosePlace: vi.fn(), makePublic: vi.fn(), publish: vi.fn(), openBooking: vi.fn(), refresh: vi.fn()};
  const view = (next: Partial<EventReviewController> = {}) => <EventReviewView phase="draft" event={event} organizer={organizer} plan={planOf()}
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
  expect(screen.getByText("A private draft for Harbor Lane Runners. Check it, change what you like, then approve it.")).toBeTruthy();
  expect(screen.getByText(`${copy.publish.listed} ${copy.publish.free}`)).toBeTruthy();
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

it("lists what still has to be added, from the event until its plan has loaded", () => {
  const {update} = open({event: {...event, missing: ["duration", "admissionTerms", "venue"]}, canPublish: false,
    plan: planOf({approval: {...approval, status: "loading", missing: null}})});
  expect(screen.getByText(copy.needs.duration)).toBeTruthy();
  expect(screen.getByText(copy.needs.admissionTerms)).toBeTruthy();
  update({plan: planOf({approval: {...approval, missing: ["payments"]}})});
  expect(screen.getByText(copy.needs.payments)).toBeTruthy();
  expect(screen.queryByText(copy.needs.duration)).toBeNull();
});

it("links to the public page after publishing and opens booking on request", () => {
  const {openBooking, update} = open({phase: "published", event: {...event, published: true}, booking: {open: false, byForm: false}});
  expect(screen.getByRole("link", {name: copy.published.view}).getAttribute("href")).toBe("/events/event-one/");
  expect(screen.queryByRole("button", {name: copy.publish.action})).toBeNull();
  fireEvent.click(button(copy.published.action));
  expect(openBooking).toHaveBeenCalledTimes(1);
  update({booking: {open: false, byForm: true}});
  expect(screen.getByText(copy.published.form)).toBeTruthy();
  expect(screen.queryByRole("button", {name: copy.published.action})).toBeNull();
  update({booking: {open: true, byForm: false}});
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

it("shows the whole plan above the one approval, and what approving does", () => {
  open({plan: planOf({approval: withPlan})});
  for (const {title} of [copy.groups, copy.run, copy.form, copy.messages]) expect(screen.getByRole("heading", {name: title})).toBeTruthy();
  expect(screen.getByText(copy.messages.notYet)).toBeTruthy();
  expect(screen.getByText(copy.form.grouping)).toBeTruthy();
  expect(screen.getByText(`${copy.publish.listed} ${copy.publish.form} ${copy.publish.messages}`)).toBeTruthy();
});

it("offers one part to edit at a time, and none once it is public", () => {
  const plan = planOf({approval: withPlan});
  const {update} = open({plan});
  fireEvent.click(button(copy.run.edit));
  expect(plan.edit).toHaveBeenCalledExactlyOnceWith("run");
  update({plan: {...plan, editing: "run"}});
  expect(screen.getByRole("form", {name: copy.run.title})).toBeTruthy();
  expect(screen.queryByRole("button", {name: copy.messages.edit})).toBeNull();
  update({phase: "published", event: {...event, published: true}});
  expect(screen.queryByRole("button", {name: copy.details.edit})).toBeNull();
});

it("saves only what was changed about the event, with a price as it is typed", () => {
  const plan = planOf({editing: "event"});
  open({plan});
  const type = (name: string, value: string) => fireEvent.change(screen.getByLabelText(new RegExp(`^${name}`, "u")), {target: {value}});
  type(copy.details.places, "0");
  fireEvent.click(button(copy.edit.save));
  expect(screen.getByText(copy.details.invalid)).toBeTruthy();
  expect(plan.save).not.toHaveBeenCalled();
  type(copy.details.places, "32");
  type(copy.details.priceEach, "499.50");
  fireEvent.click(button(copy.edit.save));
  expect(plan.save).toHaveBeenCalledExactlyOnceWith({capacity: 32, priceMinor: 49950});
});

it("changes how the event runs, and says what stands in the way with fixes to take", () => {
  const plan = planOf({approval: withPlan, editing: "run"});
  const {update} = open({plan});
  fireEvent.click(button("Fewer: Courts"));
  fireEvent.click(screen.getByRole("switch", {name: copy.run.thirdPlace}));
  fireEvent.click(button(copy.edit.save));
  expect(plan.save).toHaveBeenCalledExactlyOnceWith({courts: 3, result: tournamentPlan.result,
    progression: {...tournamentPlan.progression, thirdPlace: true}});
  const fix = {label: "Play 10-minute matches.", input: {durationMinutes: 300}};
  update({plan: {...plan, saveProblems: [{reason: "too_long", message: "It runs 20 minutes over.", fixes: [fix]}]}});
  expect(screen.getByText("It runs 20 minutes over.")).toBeTruthy();
  fireEvent.click(button("Play 10-minute matches"));
  expect(plan.takeFix).toHaveBeenCalledExactlyOnceWith(fix.input);
});

it("edits the form's questions, and asks for the words that are missing", () => {
  const plan = planOf({approval: {...withPlan, plan: hackathonPlan}, editing: "form"});
  open({plan});
  expect(screen.getByText(copy.form.kept)).toBeTruthy();
  fireEvent.click(button("Remove question 3"));
  fireEvent.click(button(copy.form.add));
  fireEvent.click(button(copy.edit.save));
  expect(screen.getByText(copy.form.blank)).toBeTruthy();
  expect(plan.save).not.toHaveBeenCalled();
  fireEvent.change(screen.getByRole("textbox", {name: /^Question 3/u}), {target: {value: "Which laptop do you bring?"}});
  fireEvent.click(button(copy.edit.save));
  expect(vi.mocked(plan.save).mock.calls[0][0].questions?.map(({key, kind}) => [key, kind])).toEqual(
    [["college", "singleChoice"], ["role", "singleChoice"], ["question1", "shortText"]]);
});

it("turns messages and photos on and off, and closes without saving", () => {
  const plan = planOf({approval: withPlan, editing: "messages"});
  open({plan});
  fireEvent.click(screen.getByRole("switch", {name: copy.messages.kinds.upNext}));
  fireEvent.click(screen.getByRole("switch", {name: copy.messages.photos}));
  fireEvent.click(button(copy.edit.save));
  expect(plan.save).toHaveBeenCalledExactlyOnceWith({messages: ["start", "results"], guestPhotos: false});
  fireEvent.click(button(copy.edit.cancel));
  expect(plan.edit).toHaveBeenCalledExactlyOnceWith(null);
});

it("says when the plan can't load or be saved", () => {
  const {refresh, update} = open({canPublish: false, plan: planOf({approval: {...approval, status: "failed", missing: null, booking: null}})});
  expect(screen.getByText(copy.planFailed)).toBeTruthy();
  fireEvent.click(button(copy.retry));
  expect(refresh).toHaveBeenCalledTimes(1);
  update({plan: planOf({approval: withPlan, editing: "groups", saveFailed: "changed"})});
  expect(screen.getByRole("alert").textContent).toBe(copy.edit.changed);
});
