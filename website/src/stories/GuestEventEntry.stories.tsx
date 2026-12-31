import {CatchStack, CatchSurface} from "@catch/web-ui";
import type {Meta, StoryObj} from "@storybook/react-vite";
import type {ReactNode} from "react";
import {expect, within} from "storybook/test";
import {publicCheckoutCopy} from "@content/events";
import {formatMinorAmount} from "@content/markets/money";
import {buildEventPageView} from "../features/events/model/eventPageModel";
import {EventEntryPanelView} from "../features/events/ui/EventEntryPanel";
import {GuestEventEntryView} from "../features/events/ui/GuestEventEntry";
import {PublicPaidRegistrationView} from "../features/events/ui/PublicPaidEventRegistration";
import {EventBookingCard} from "../features/events/ui/sections/EventPageSections";
import {demoEventId} from "./fixtures/demoWorld";
import {eventPageFixtureNow, fullEventPage} from "./fixtures/eventPages";
import {pinClock} from "./fixtures/pinClock";

type Controller = Parameters<typeof GuestEventEntryView>[0]["controller"];
type Checkout = Parameters<typeof PublicPaidRegistrationView>[0];
const noop = () => undefined;
const controller = {user: null, phone: "", setPhone: noop, code: "", setCode: noop,
  codeSent: false, submit: async () => undefined, resendIn: 28, resendCode: async () => undefined, message: "", pending: false,
  recaptchaId: "preview", viewer: null, loading: false, error: false,
  refresh: noop, changePhone: noop, changeAccount: async () => undefined,
} as unknown as Controller;
const signedIn = (action: string, extra = {}) => ({...controller, user: {uid: "preview", phoneNumber: "+919000000000"},
  viewer: {guest: {action, ...extra}}}) as unknown as Controller;

const meta = {title: "Events/Booking steps", component: GuestEventEntryView,
  parameters: {a11y: {test: "error"}},
  // A date names its year only outside the reader's own.
  beforeEach: pinClock(eventPageFixtureNow),
  args: {eventId: demoEventId, controller, startLabel: "Book now"},
} satisfies Meta<typeof GuestEventEntryView>;
export default meta;
type Story = StoryObj<typeof meta>;

// Each step in the event page's booking card, as the sticky aside or the phone sheet shows it.
const view = buildEventPageView(fullEventPage, eventPageFixtureNow);
function InCard({children}: {children: ReactNode}) {
  return <EventBookingCard catchEntry={children} onExternalClick={noop} view={view} />;
}
const start = Date.parse(fullEventPage.item.event.startTime);
const quote = {eventId: demoEventId, eventName: view.title, amountPaise: 29_900, currency: "INR", startTimeMillis: start,
  cancellationPolicy: {refundDeadlineMillis: start - 24 * 3_600_000}};
const checkout = {allowNewBookings: true, phase: "ready", phone: "+919000000000", setPhone: noop, code: "", setCode: noop,
  name: "Asha", nameLocked: false, setName: noop, email: "", emailKnown: false, setEmail: noop, previousPayment: null, payment: null, admission: null, eventDetails: null, pending: false,
  user: {uid: "preview", phoneNumber: "+919000000000"}, status: {message: "", tone: ""}, recaptchaId: "preview-paid",
  quote,
  sendCode: noop, verifyCode: noop, resendIn: 28, resendCode: noop, changePhone: noop, pay: noop, check: noop, load: noop, startAgain: noop,
  cancellationReview: null, reviewCancellation: noop, cancelAdmission: noop, dismissCancellation: noop,
} as unknown as Checkout;

/** Start, phone, code, then the paid checkout's review and its Razorpay payment. */
export const Steps: Story = {
  parameters: {catchComponent: {id: "event_guest_entry", routeIds: ["event_detail_canonical", "event_booking"],
    states: ["start", "phone", "code", "paid-review"]}},
  render: () => (
    <CatchSurface as="main" block="band" padding="page">
      <CatchStack columns={4}>
        <InCard><GuestEventEntryView controller={controller} eventId={demoEventId} startLabel="Book now" terms={view.terms ?? undefined} /></InCard>
        <InCard><GuestEventEntryView controller={{...controller, phone: "+91 98765 43210"}} eventId={demoEventId} /></InCard>
        <InCard><GuestEventEntryView controller={{...controller, codeSent: true, phone: "+91 98765 43210", code: "1234"}}
          eventId={demoEventId} /></InCard>
        <InCard><PublicPaidRegistrationView {...checkout} event={view.calendar ?? undefined} /></InCard>
      </CatchStack>
    </CatchSurface>
  ),
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    const book = canvas.getByRole("button", {name: "Book 1 · ₹299"});
    await expect(book).toBeVisible();
    // The card is as narrow here as on a 320px phone, and the places row still ends where the button does.
    await expect(canvas.getByRole("button", {name: "One more place"}).getBoundingClientRect().right)
      .toBeLessThanOrEqual(book.getBoundingClientRect().right + 0.5);
    await expect(canvas.getByRole("button", {name: "Verify phone"})).toBeVisible();
    await expect(canvas.getByRole("button", {name: publicCheckoutCopy.pay(formatMinorAmount(quote.amountPaise, quote.currency))})).toBeVisible();
    await expect(canvas.getByText("Secure payment by Razorpay.")).toBeVisible();
  },
};

/** The server's answer for a signed-in guest who cannot book here, and a booked guest's next step. */
export const GuestStates: Story = {
  parameters: {catchComponent: {id: "event_guest_entry_view", routeIds: ["event_detail_canonical", "event_booking"],
    states: ["status", "unavailable", "booked"]}},
  render: () => (
    <CatchSurface as="main" block="band" padding="page">
      <CatchStack columns={4}>
        {[signedIn("apply", {publicFormId: "preview-form"}), signedIn("applicationPending"),
          signedIn("awaitingOffer"), signedIn("offer", {offerGrantId: "preview-grant"}), signedIn("seatWaitlisted"),
          signedIn("recoverPayment", {publicPaymentId: "preview-payment"}), signedIn("closed"),
          {...signedIn("closed"), error: true} as Controller,
          signedIn("registered", {runtimeId: "preview-runtime"})].map((value, index) => (
          <InCard key={index}><GuestEventEntryView controller={value} eventId={demoEventId} startLabel="Book now" /></InCard>
        ))}
      </CatchStack>
    </CatchSurface>
  ),
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("link", {name: "Prepare for your event"})).toHaveAttribute("href", "/join/preview-runtime");
    await expect(canvas.queryByRole("button", {name: "Book now"})).toBeNull();
  },
};

type TeamPanel = Parameters<typeof EventEntryPanelView>[0]["controller"];
const teams = {view: {kind: "team", maxMembers: 4, holdsPlace: true, open: true, mine: null, invited: null},
  loading: false, failed: false, invited: false, name: "", setName: noop, message: "", pending: false,
  invite: async () => undefined, start: noop, join: noop, leave: noop, retry: noop} as unknown as TeamPanel;
const teamView = (view: Partial<NonNullable<TeamPanel["view"]>>, extra: Partial<TeamPanel> = {}) =>
  ({...teams, ...extra, view: {...teams.view, ...view}}) as TeamPanel;
const juniper = {entryId: "preview-team", name: "Juniper"};

/** Coming as a pair or team: start one, join from a link, share it, or be placed. */
export const Teams: Story = {
  parameters: {catchComponent: {id: "event_entry_panel_view", routeIds: ["event_detail_canonical", "event_booking"],
    states: ["choose", "invited", "gone", "mine", "closed", "failed"]}},
  render: () => (
    <CatchSurface as="main" block="band" padding="page">
      <CatchStack columns={3}>
        {[teams, teamView({invited: {...juniper, openPlaces: 1}}, {invited: true}), teamView({}, {invited: true}),
          teamView({mine: {...juniper, memberNames: ["Asha", "Dev"], openPlaces: 2}}, {message: "Invite link copied."}),
          teamView({open: false}), {...teams, view: null, failed: true, invited: true} as TeamPanel].map((value, index) => (
          <InCard key={index}><EventEntryPanelView controller={value} /></InCard>
        ))}
      </CatchStack>
    </CatchSurface>
  ),
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("button", {name: "Join Juniper"})).toBeVisible();
    await expect(canvas.getByRole("button", {name: "Share invite link"})).toBeVisible();
  },
};
