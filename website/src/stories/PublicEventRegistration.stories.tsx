import {useState} from "react";
import type {Meta, StoryObj} from "@storybook/react-vite";
import {expect, within} from "storybook/test";
import {PublicPaidRegistrationView} from "../features/events/ui/PublicPaidEventRegistration";
import type {usePublicCheckoutController} from "../features/events/controllers/usePublicCheckoutController";
import {EventBookingFrame} from "../shared/site/EventBookingFrame";
import {demoEventId, demoEventName, eventTimesMillis, viewerGuest} from "./fixtures/demoWorld";
import {pinClock} from "./fixtures/pinClock";
import {publicCheckoutCopy} from "../content/events";
const {startMillis} = eventTimesMillis(demoEventId);
const refundDeadlineMillis = startMillis - 86_400_000;
// A date names its year only outside the reader's own, so the stories are read two days before the event.
const meta = {title: "Marketing Website/Public paid registration",
  beforeEach: pinClock(startMillis - 2 * 86_400_000)} satisfies Meta;
export default meta;
type Story = StoryObj<typeof meta>;
const empty = () => undefined;
const guestName = viewerGuest(demoEventId).displayName;
// The world's trivia night is free; the paid checkout adds a price.
const amountPaise = 85000;
const fixture: ReturnType<typeof usePublicCheckoutController> = {
  allowNewBookings: true, phase: "ready", phone: "+91 98765 43210", setPhone: empty, code: "", setCode: empty,
  nameLocked: false, name: guestName, setName: empty, email: "", emailKnown: false, setEmail: empty, user: null,
  places: 1, placesLeft: null, changePlaces: async () => undefined, guestNames: [], setGuestName: empty, requoted: false,
  quote: {eventId: demoEventId, eventName: demoEventName, registrationRevision: 1,
    cancellationPolicy: {refundDeadlineMillis, eventStartsAtMillis: startMillis},
    startTimeMillis: startMillis, amountPaise, currency: "INR"},
  payment: null, previousPayment: null, admission: null, eventDetails: null, pending: false, status: {message: "", tone: ""}, recaptchaId: "preview-public-otp",
  sendCode: async () => undefined, verifyCode: async () => undefined, resendIn: 28, resendCode: async () => undefined, changePhone: empty,
  cancellationReview: null, reviewCancellation: async () => undefined,
  cancelAdmission: async () => undefined, dismissCancellation: empty,
  startAgain: async () => undefined, pay: async () => undefined, check: async () => undefined, load: async () => undefined,
};
const payment = {paymentId: `pp_${"a".repeat(32)}`, status: "verifying" as const,
  eventId: demoEventId, eventName: demoEventName, startTimeMillis: startMillis,
  amountPaise, currency: "INR" as const, mode: "test" as const,
  refundedAmountPaise: 0, cancellationReason: null, cancellationPolicy: fixture.quote!.cancellationPolicy,
  cancellationQuote: null, expiresAtMillis: refundDeadlineMillis, checkout: null};
function Preview(props: Partial<Parameters<typeof PublicPaidRegistrationView>[0]>) {
  return <EventBookingFrame body="Book or manage your place with your verified phone number." kicker="Open registration" title="Your event registration">
    <PublicPaidRegistrationView {...fixture} {...props} />
  </EventBookingFrame>;
}
export const PublicCheckout: Story = {parameters: {catchComponent: {id: "public_paid_registration",
  routeIds: ["event_detail_canonical"], states: ["phone", "otp", "review", "pending", "cancel-review", "refunded"]}}, render: () => <Preview />};
export const Review: Story = {parameters: {catchComponent: {id: "public_paid_registration_view",
  routeIds: ["event_detail_canonical"], states: ["phone", "otp", "review", "pending", "cancel-review", "refunded"]}}, render: function ReviewPreview() {
  const [name, setName] = useState(guestName);
  return <Preview name={name} setName={setName} />;
}};
/** Three places: the member's own place at the member price, the two guests at the list price, each named. */
export const MultiPlace: Story = {render: function MultiPlacePreview() {
  const [guests, setGuests] = useState(["Arjun Mehta", ""]);
  return <Preview places={3} guestNames={guests}
    setGuestName={(index, value) => setGuests((names) => names.map((name, position) => position === index ? value : name))}
    quote={{...fixture.quote!, amountPaise: 70000 + 2 * amountPaise, placeCount: 3, unitAmountPaise: 70000,
      memberPlaceCount: 1, guestUnitAmountPaise: amountPaise}} />;
}};
/** Too few places left for the party: the refusal says how many remain and the stepper stops there. */
export const NotEnoughPlaces: Story = {render: () => <Preview places={2} guestNames={["Arjun Mehta"]} placesLeft={1}
  quote={{...fixture.quote!, amountPaise: 2 * amountPaise, placeCount: 2, unitAmountPaise: amountPaise}}
  status={{message: "Only 1 place is left. Choose fewer places.", tone: "is-error"}} />};
/** The price moved while the guest was booking: the new one is shown, and nothing was charged. */
export const PriceChanged: Story = {render: () => <Preview quote={{...fixture.quote!, amountPaise: 95000}} requoted
  status={{message: publicCheckoutCopy.priceChanged("₹950"), tone: "is-error"}} />};
export const Phone: Story = {render: () => <Preview phase="phone" />};
export const Otp: Story = {render: () => <Preview phase="otp" />};
export const Pending: Story = {render: () => <Preview quote={null} payment={payment} />};
const confirmed = {quote: null, admission: {eventId: demoEventId, attendeeId: viewerGuest(demoEventId).personId, status: "registered" as const},
  payment: {...payment, status: "admitted" as const, mode: "live" as const, cancellationQuote: {refundAmountPaise: amountPaise}},
  eventDetails: {organizerName: "Lantern Lane Social", locationName: "Lantern Lane Tavern", endTimeMillis: null}};
/** After paying: what comes next, the refund, the calendar file and the way into the event. */
export const Confirmed: Story = {render: () => <Preview {...confirmed} />,
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("button", {name: "Add to calendar"})).toBeVisible();
    await expect(canvas.queryByRole("button", {name: "Refresh payment status"})).toBeNull();
  }};
/** The receipt's own page, linked back to the event while its page exists. */
export const Receipt: Story = {render: () => <Preview {...confirmed} allowNewBookings={false} eventHref={`/events/${demoEventId}/`} receipt />};
export const Cancellation: Story = {render: () => <Preview quote={null}
  payment={{...payment, status: "admitted", cancellationQuote: {refundAmountPaise: 0}}}
  cancellationReview={{paymentId: payment.paymentId, refundAmountPaise: 0}} />};
export const Refunded: Story = {render: () => <Preview quote={null}
  payment={{...payment, status: "refunded", refundedAmountPaise: amountPaise, cancellationReason: "guestCancelled"}} />};

export const BookingManagement: Story = {parameters: {
  catchRoute: {id: "event_booking", path: "/booking/event1/", reviewStates: ["phone", "pending", "cancel-review", "refunded"], stateCoverage: {storybook: ["phone", "pending", "cancel-review", "refunded"], manual: []}},
  catchComponent: {id: "route_event_booking", routeIds: ["event_booking"], states: ["phone", "pending", "cancel-review", "refunded"]}},
  render: () => <Preview allowNewBookings={false} phase="phone" quote={null} />};
