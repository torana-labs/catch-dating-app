import type {Meta, StoryObj} from "@storybook/react-vite";
import {expect, within} from "storybook/test";
import {eventReviewCopy} from "../content/eventReview";
import {EventReviewView} from "../features/eventReview/ui/EventReviewPage";
import type {ReviewedEvent, ReviewedOrganizer} from "../features/eventReview/model/eventReviewModel";
import type {EventReviewController} from "../features/eventReview/controllers/useEventReviewController";

// The event review page (/host/events/review/): drawn from the system (no
// board) and reviewed at the phone's 390 and a desktop's 1280. Every name
// and place is fictional.
const noop = () => undefined;
const place = {name: "Harbor Gate", address: "1 Harbor Lane, Mumbai", notes: null};
const ready: ReviewedEvent = {
  eventId: "synthetic-event", organizerId: "harbor", revision: 4, name: "Harbor Lane Sunday Run", marketId: "in-mh-mumbai",
  localDate: "2027-01-10", localStartTime: "07:00", timezone: "Asia/Kolkata", startTimeMillis: Date.UTC(2027, 0, 10, 1, 30),
  durationMinutes: 90, activity: "socialRun", description: "An easy 5K by the water, then coffee. New runners welcome.",
  venueName: place.name, place, terms: {capacity: 30, priceMinor: 50000, currency: "INR", policy: "standard"}, distanceKm: 5,
  pace: "easy", linkOnly: false, soldElsewhere: false, published: false, canceled: false, missing: [],
};
const needsPlace: ReviewedEvent = {...ready, place: null, missing: ["venue"]};
const organizer: ReviewedOrganizer = {organizerId: "harbor", name: "Harbor Lane Runners", description: "", area: "", isOwner: true,
  isPublic: true, unverified: false};
const review: EventReviewController = {
  phase: "draft", event: ready, organizer, settling: false, search: {results: null, busy: false, failed: false}, searchPlace: noop,
  choosePlace: noop, choosing: null, placeFailed: false, makePublic: noop, makingPublic: false, publicFailed: null, canPublish: true,
  publish: noop, publishing: false, publishFailed: null, booking: null, openBooking: noop, openingBooking: false,
  bookingFailed: null, refresh: noop,
};
const nothing = {event: null, organizer: null, canPublish: false} as const;

const viewports = {
  reviewPhone: {name: "Event review · phone 390", styles: {width: "390px", height: "900px"}, type: "mobile"},
  reviewDesktop: {name: "Event review · desktop 1280", styles: {width: "1280px", height: "900px"}, type: "desktop"},
} as const;
const desktop = {globals: {viewport: {value: "reviewDesktop", isRotated: false}}};
const states = ["signed-out", "loading", "needs-place", "place-results", "private-organizer", "still-needed", "ready", "past",
  "published", "booking-open", "canceled", "not-found", "failed"];

const meta = {
  title: "Marketing Website/Event Review",
  component: EventReviewView,
  parameters: {viewport: {options: viewports}},
  globals: {viewport: {value: "reviewPhone", isRotated: false}},
  args: review,
} satisfies Meta<typeof EventReviewView>;
export default meta;
type Story = StoryObj<typeof meta>;

/** Everything is set: the draft can go public. */
export const ReadyToPublish: Story = {
  parameters: {catchRoute: {id: "event_review", path: "/host/events/review/", reviewStates: states,
    stateCoverage: {storybook: states, manual: []}}},
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("heading", {level: 1, name: ready.name})).toBeVisible();
    await expect(canvas.getByRole("button", {name: eventReviewCopy.publish.action})).toBeEnabled();
  },
};
export const ReadyToPublishDesktop: Story = {...desktop};
export const NeedsPlace: Story = {args: {event: needsPlace, canPublish: false}};
export const NeedsPlaceDesktop: Story = {...desktop, args: NeedsPlace.args};
export const PlaceResults: Story = {args: {...NeedsPlace.args, search: {busy: false, failed: false, results: [
  {placeId: "one", mainText: "Harbor Gate", secondaryText: "Harbor Lane, Mumbai", description: "Harbor Gate, Harbor Lane, Mumbai"},
  {placeId: "two", mainText: "Harbor Gate Café", secondaryText: "Lantern Street, Mumbai", description: "Harbor Gate Café, Lantern Street, Mumbai"},
]}}};
export const PlaceNotFound: Story = {args: {...NeedsPlace.args, search: {busy: false, failed: false, results: []}}};
export const PrivateOrganizer: Story = {args: {organizer: {...organizer, isPublic: false}, canPublish: false}};
export const PrivateOrganizerForTeam: Story = {args: {organizer: {...organizer, isPublic: false, isOwner: false}, canPublish: false}};
export const FirstVisit: Story = {args: {event: {...needsPlace, durationMinutes: null, activity: null, terms: null, description: null,
  distanceKm: null, pace: null, missing: ["organizerVisibility", "duration", "venue", "format", "admissionTerms"]},
organizer: {...organizer, isPublic: false}, canPublish: false}};
export const FirstVisitDesktop: Story = {...desktop, args: FirstVisit.args};
export const PublishFailed: Story = {args: {publishFailed: "clash"}};
export const Past: Story = {args: {phase: "past", canPublish: false}};
export const Published: Story = {args: {phase: "published", event: {...ready, published: true}, canPublish: false, booking: {open: false}}};
export const PublishedDesktop: Story = {...desktop, args: Published.args};
export const PublishedNeedsPayments: Story = {args: {...Published.args, bookingFailed: "payments"}};
export const BookingOpen: Story = {args: {...Published.args, booking: {open: true}}};
export const Canceled: Story = {args: {phase: "canceled", event: {...ready, canceled: true}, canPublish: false}};
export const SignedOut: Story = {args: {...nothing, phase: "signedOut"}};
export const Loading: Story = {args: {...nothing, phase: "loading"}};
export const NotFound: Story = {args: {...nothing, phase: "notFound"}};
export const Failed: Story = {args: {...nothing, phase: "failed"}};
