import {cleanup, fireEvent, render, screen, within} from "@testing-library/react";
import {afterEach, expect, it, vi} from "vitest";
vi.mock("../../../shared/firebase/firebase", () => ({}));
vi.mock("../../eventMessaging/ui/EventSmsPreferencePanel", () => ({EventSmsPreferencePanel: () => null}));
vi.mock("../../eventMessaging/ui/EventRcsPreferencesPanel", () => ({EventRcsPreferencesPanel: () => null}));
vi.mock("../../eventMessaging/ui/EventWhatsappPreferencesPanel", () => ({EventWhatsappPreferencesPanel: () => null}));
import {PublicPaidRegistrationView} from "./PublicPaidEventRegistration";
import type {usePublicCheckoutController} from "../controllers/usePublicCheckoutController";
import {publicCheckoutCopy} from "../../../content/events";

afterEach(cleanup);

const empty = () => undefined;
const startMillis = Date.UTC(2026, 11, 5, 14, 0);
const checkout: ReturnType<typeof usePublicCheckoutController> = {
  allowNewBookings: true, phase: "ready", phone: "+91 98765 43210", setPhone: empty, code: "", setCode: empty,
  nameLocked: false, name: "Fixture Guest", setName: empty, email: "", emailKnown: false, setEmail: empty, user: null,
  places: 1, placesLeft: null, changePlaces: async () => undefined, guestNames: [], setGuestName: empty, requoted: false,
  quote: {eventId: "event-1", eventName: "Fixture quiz night", registrationRevision: 1,
    cancellationPolicy: {refundDeadlineMillis: startMillis - 86_400_000, eventStartsAtMillis: startMillis},
    startTimeMillis: startMillis, amountPaise: 85000, currency: "INR"},
  payment: null, previousPayment: null, admission: null, eventDetails: null, pending: false, status: {message: "", tone: ""}, recaptchaId: "test-public-otp",
  sendCode: async () => undefined, verifyCode: async () => undefined, resendIn: 28, resendCode: async () => undefined, changePhone: empty,
  cancellationReview: null, reviewCancellation: async () => undefined,
  cancelAdmission: async () => undefined, dismissCancellation: empty,
  startAgain: async () => undefined, pay: async () => undefined, check: async () => undefined, load: async () => undefined,
};

it("writes the event's times as its own page does, wherever the guest is", () => {
  render(<PublicPaidRegistrationView {...checkout} event={{eventId: "event-1", title: "Fixture quiz night", startMillis,
    endMillis: null, location: null, timeZone: "Asia/Kolkata"}} />);
  // 2 PM UTC is 7:30 in the evening at the event, and so is the last moment for a refund the day before.
  expect(screen.getByText(/(?:Dec 5|5 Dec)\b.*7:30/u)).toBeTruthy();
  expect(screen.getByText(/(?:Dec 4|4 Dec)\b.*7:30/u)).toBeTruthy();
});

it("shows no ad notice under the pay button", () => {
  render(<PublicPaidRegistrationView {...checkout} />);
  expect(screen.getByRole("button", {name: /pay/iu})).toBeTruthy();
  expect(screen.queryByText(/Google and Meta/u)).toBeNull();
});

const payment: NonNullable<typeof checkout.payment> = {paymentId: `pp_${"a".repeat(32)}`, status: "admitted",
  eventId: "event-1", eventName: "Fixture quiz night", startTimeMillis: startMillis, amountPaise: 85000, currency: "INR", mode: "live",
  refundedAmountPaise: 0, cancellationReason: null, cancellationPolicy: checkout.quote!.cancellationPolicy,
  cancellationQuote: {refundAmountPaise: 85000}, expiresAtMillis: startMillis, checkout: null};
const admission = {eventId: "event-1", attendeeId: "guest-1", status: "registered" as const};
const booked = {...checkout, quote: null, payment, admission};
const summary = () => within(screen.getByRole("heading", {name: "Your booking"}).closest("section") as HTMLElement);

it("names the event and its day before the guest pays", () => {
  render(<PublicPaidRegistrationView {...checkout} />);
  expect(summary().getByText("Fixture quiz night")).toBeTruthy();
  expect(summary().getByText(/Sat/u)).toBeTruthy();
});

it("tells a booked guest what comes next, the refund and the calendar", () => {
  const createObjectURL = vi.fn((_file: Blob) => "blob:calendar");
  vi.stubGlobal("URL", Object.assign(URL, {createObjectURL, revokeObjectURL: vi.fn()}));
  const click = vi.spyOn(HTMLAnchorElement.prototype, "click").mockImplementation(() => undefined);
  render(<PublicPaidRegistrationView {...booked}
    eventDetails={{organizerName: "Lantern Lane Social", locationName: "The Courtyard", endTimeMillis: null}} />);
  expect(summary().getByText("Lantern Lane Social · The Courtyard")).toBeTruthy();
  expect(summary().getByText("Refund if you cancel now")).toBeTruthy();
  expect(screen.getByRole("link", {name: /Show your pass at the door/u}).getAttribute("href")).toBe("/account/?pass=event-1#plans");
  // The policy is said once, beside what to do about it.
  expect(screen.getAllByText(/Full cash refund if you cancel by/u)).toHaveLength(1);
  expect(screen.queryByRole("button", {name: "Refresh payment status"})).toBeNull();
  fireEvent.click(screen.getByRole("button", {name: "Add to calendar"}));
  expect(createObjectURL.mock.calls[0][0].type).toContain("text/calendar");
  expect(click).toHaveBeenCalledOnce();
  click.mockRestore();
});

it("offers a refresh while a payment is pending, or after a request fails", () => {
  const {rerender} = render(<PublicPaidRegistrationView {...checkout} payment={{...payment, status: "verifying", cancellationQuote: null}} quote={null} />);
  expect(screen.getByRole("button", {name: "Refresh payment status"})).toBeTruthy();
  rerender(<PublicPaidRegistrationView {...booked} status={{message: "Refresh your status.", tone: "is-error"}} />);
  expect(screen.getByRole("button", {name: "Refresh payment status"})).toBeTruthy();
});

it.each(["refunded", "refundPending", "cancelled", "expired"] as const)("shows no current step once a booking is %s", (status) => {
  render(<PublicPaidRegistrationView {...checkout} payment={{...payment, status, cancellationQuote: null}} quote={null} />);
  expect(screen.queryByRole("list", {name: "Booking steps"})).toBeNull();
  expect(screen.queryByText("Pay")).toBeNull();
});

it("links a receipt to the event page while there is one, and never to itself", () => {
  const {rerender} = render(<PublicPaidRegistrationView {...booked} eventHref="/events/event-1/" receipt />);
  expect(screen.getByRole("link", {name: /Fixture quiz night/u}).getAttribute("href")).toBe("/events/event-1/");
  expect(screen.queryByRole("link", {name: "Open your booking page"})).toBeNull();
  rerender(<PublicPaidRegistrationView {...booked} receipt />);
  expect(screen.queryByRole("link", {name: /Fixture quiz night/u})).toBeNull();
});
it("offers the current terms after a refusal, but not once the new price is already shown", () => {
  const status = {message: publicCheckoutCopy.priceChanged("₹950"), tone: "is-error" as const};
  const {rerender} = render(<PublicPaidRegistrationView {...checkout} status={status} />);
  expect(screen.getByRole("button", {name: publicCheckoutCopy.reviewCurrentTerms})).toBeTruthy();
  rerender(<PublicPaidRegistrationView {...checkout} requoted status={status} />);
  expect(screen.getByRole("status").textContent).toBe("The price is now ₹950. Check it and book again. You haven’t been charged.");
  expect(screen.queryByRole("button", {name: publicCheckoutCopy.reviewCurrentTerms})).toBeNull();
});
