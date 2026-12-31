import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, cleanup, renderHook, waitFor, render, screen, fireEvent} from "@testing-library/react";
import {StrictMode, type PropsWithChildren} from "react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";
import type {User} from "../../../shared/firebase/firebase";
const api = vi.hoisted(() => ({call: vi.fn(), watch: vi.fn(), otp: vi.fn(), open: vi.fn(), signOut: vi.fn(),
  checkoutOpened: vi.fn(), bookingConfirmed: vi.fn()}));
vi.mock("../../../shared/analytics/analytics", async (importOriginal) => ({...await importOriginal<typeof import("../../../shared/analytics/analytics")>(),
  trackCheckoutOpened: api.checkoutOpened, trackBookingConfirmed: api.bookingConfirmed}));
vi.mock("../../../shared/firebase/firebase", () => ({managePublicEventCheckout: api.call, watchPublicFormAuthState: api.watch, beginPublicEventPhoneVerification: api.otp, signOutGuestUser: api.signOut}));
vi.mock("../../../shared/payments/razorpayCheckout", () => ({openRazorpayCheckout: api.open}));
vi.mock("../../eventMessaging/ui/EventSmsPreferencePanel", () => ({EventSmsPreferencePanel: () => null}));
vi.mock("../../eventMessaging/ui/EventRcsPreferencesPanel", () => ({EventRcsPreferencesPanel: () => null}));
vi.mock("../../eventMessaging/ui/EventWhatsappPreferencesPanel", () => ({EventWhatsappPreferencesPanel: () => null}));
import {adBooking, adBookingCurrency, organizerPaymentsNotReady, usePublicCheckoutController} from "./usePublicCheckoutController";
import {activeMarket} from "@content/markets";
import {bookingEmailCopy} from "@content/bookingEmail";
import {eventOfferCopy} from "../../../content/eventOffer";
import {guestEventCopy, publicCheckoutCopy} from "../../../content/events";
import {PublicPaidEventRegistration} from "../ui/PublicPaidEventRegistration";
import {assertPublicCheckoutResponse} from "../model/publicCheckoutModel";
const quote = {eventId: "event1", eventName: "Morning run", registrationRevision: 1,
  startTimeMillis: 9e12, amountPaise: 10000, currency: "INR",
  cancellationPolicy: {refundDeadlineMillis: 8e12, eventStartsAtMillis: 9e12}};
const ready = {paymentId: `pp_${"b".repeat(32)}`, status: "checkoutReady", amountPaise: 10000,
  currency: "INR", mode: "test", refundedAmountPaise: 0, cancellationReason: null,
  cancellationPolicy: quote.cancellationPolicy, cancellationQuote: null, expiresAtMillis: 9e12,
  eventId: "event1", eventName: "Morning run", startTimeMillis: 9e12,
  checkout: {publicToken: "rzp_test_key", orderId: "order_one", amountPaise: 10000,
    currency: "INR", description: "Admission", expiresAtMillis: 9e12}};
const admitted = {...ready, status: "admitted", checkout: null, cancellationQuote: {refundAmountPaise: 10000}};
const admission = {eventId: "event1", attendeeId: "attendee1", status: "registered"};
const response = (payment: unknown = null, place: unknown = null) => ({quote: null, payment, admission: place, serverTimeMillis: 2000});
let auth: (user: User | null) => void;
let initial: User | null;
let client: QueryClient;
function wrapper({children}: PropsWithChildren) {
  return <StrictMode><QueryClientProvider client={client}>{children}</QueryClientProvider></StrictMode>;
}
beforeEach(() => {
  vi.resetAllMocks(); window.sessionStorage.clear();
  client = new QueryClient({defaultOptions: {mutations: {retry: false}}});
  initial = {uid: "person", phoneNumber: "+919999999999"} as User;
  api.watch.mockImplementation((callback) => {auth = callback; callback(initial); return vi.fn();});
  api.call.mockImplementation(async (input) => input.action === "find" ? response() :
    input.action === "quote" ? {...response(), quote} : input.action === "prepare" ? response(ready) : response(admitted, admission));
  api.signOut.mockImplementation(async () => auth(null));
  api.open.mockResolvedValue({paymentId: "pay_one", signature: "a".repeat(64)});
});
afterEach(() => {cleanup(); client.clear(); vi.restoreAllMocks();});
it("verifies phone before querying price or payment history", async () => {
  initial = null;
  const {result} = renderHook(() => usePublicCheckoutController("event1", null), {wrapper});
  await waitFor(() => expect(result.current.phase).toBe("phone"));
  expect(api.call).not.toHaveBeenCalled();
  act(() => auth({uid: "person", phoneNumber: "+919999999999"} as User));
  await waitFor(() => expect(result.current.quote).toEqual(quote));
});
it("fills in the name the page has when the person signs in, not the one it opened with", async () => {
  initial = null;
  const {result, rerender} = renderHook(({name}) => usePublicCheckoutController("event1", null, true, null, name),
    {wrapper, initialProps: {name: ""}});
  await waitFor(() => expect(result.current.phase).toBe("phone"));
  rerender({name: "Maya"});
  act(() => auth({uid: "person", phoneNumber: "+919999999999"} as User));
  expect(result.current.name).toBe("Maya");
});
it("reviews exact terms before a hold, then uses only server admission", async () => {
  const {result} = renderHook(() => usePublicCheckoutController("event1", null), {wrapper});
  await waitFor(() => expect(result.current.quote).toEqual(quote));
  expect(api.call.mock.calls.some(([input]) => input.action === "prepare")).toBe(false);
  act(() => result.current.setName("Maya"));
  await act(async () => {await result.current.pay();});
  expect(api.call).toHaveBeenCalledWith(expect.objectContaining({action: "prepare", displayName: "Maya", reviewedQuote: quote}));
  expect(api.open).toHaveBeenCalledOnce();
  expect(result.current.admission).toEqual(admission);
  expect(window.sessionStorage.length).toBe(0);
});
it("tells the ad tags when the paid checkout opens and when that booking is confirmed", async () => {
  const {result} = renderHook(() => usePublicCheckoutController("event1", null), {wrapper});
  await waitFor(() => expect(result.current.quote).toEqual(quote));
  expect(api.checkoutOpened).not.toHaveBeenCalled();
  act(() => result.current.setName("Maya"));
  await act(async () => {await result.current.pay();});
  const booking = {eventId: "event1", paymentId: ready.paymentId, amountPaise: 10000, currency: "INR", places: 1,
    mode: "test"};
  expect(api.checkoutOpened).toHaveBeenCalledExactlyOnceWith(booking);
  expect(api.checkoutOpened.mock.invocationCallOrder[0]).toBeLessThan(api.open.mock.invocationCallOrder[0]);
  await waitFor(() => expect(api.bookingConfirmed).toHaveBeenCalledWith(booking));
  expect(JSON.stringify(api.bookingConfirmed.mock.calls)).not.toMatch(/Maya|attendee1|9999999999/u);
});
// Both ad paths (checkout opened, booking confirmed) build their booking with
// adBooking, so its currency rule covers every conversion the website sends.
it("counts each ad conversion in the payment's own currency", () => {
  const warn = vi.spyOn(console, "warn").mockImplementation(() => undefined);
  for (const currency of ["INR", "NPR", "USD", "AUD"]) {
    expect(adBooking({...admitted, currency} as Parameters<typeof adBooking>[0]).currency).toBe(currency);
  }
  expect(warn).not.toHaveBeenCalled();
  warn.mockRestore();
});
it("never drops an ad conversion whose payment has no valid currency", () => {
  const warn = vi.spyOn(console, "warn").mockImplementation(() => undefined);
  for (const currency of [undefined, null, "", "usd", "DOLLARS"]) {
    expect(adBookingCurrency(currency)).toBe(activeMarket.currencyCode);
  }
  expect(activeMarket.currencyCode).toMatch(/^[A-Z]{3}$/u);
  expect(warn).toHaveBeenCalledTimes(5);
  expect(String(warn.mock.calls[0][0])).toContain(activeMarket.currencyCode);
  warn.mockRestore();
});
// Multi-place booking (PR #1887): a quote for N places, N - 1 guest names on prepare.
const partyQuote = (places: number, member = false) => member ?
  {...quote, amountPaise: 6000 + 10000 * (places - 1), placeCount: places, unitAmountPaise: 6000, memberPlaceCount: 1, guestUnitAmountPaise: 10000, listAmountPaise: 10000} :
  {...quote, amountPaise: 10000 * places, placeCount: places, unitAmountPaise: 10000};
it("books one place without place fields or guest names, as before multi-place booking", async () => {
  const {result} = renderHook(() => usePublicCheckoutController("event1", null), {wrapper});
  await waitFor(() => expect(result.current.quote).toEqual(quote));
  expect(api.call).toHaveBeenCalledWith({action: "quote", eventId: "event1"});
  expect(result.current.places).toBe(1);
  expect(result.current.guestNames).toEqual([]);
  act(() => result.current.setName("Maya"));
  await act(async () => {await result.current.pay();});
  const sent = api.call.mock.calls.find(([input]) => input.action === "prepare")![0];
  expect("guestNames" in sent).toBe(false);
  expect("email" in sent).toBe(false);
});
it("re-quotes for the party and sends a trimmed name for each guest", async () => {
  api.call.mockImplementation(async (input) => input.action === "find" ? response() :
    input.action === "quote" ? {...response(), quote: input.placeCount ? partyQuote(input.placeCount) : quote} :
      input.action === "prepare" ? response({...ready, amountPaise: 30000, placeCount: 3, unitAmountPaise: 10000, checkout: {...ready.checkout, amountPaise: 30000}}) :
        response({...admitted, amountPaise: 30000, placeCount: 3, unitAmountPaise: 10000, cancellationQuote: {refundAmountPaise: 30000}}, {...admission, placeCount: 3}));
  const {result} = renderHook(() => usePublicCheckoutController("event1", null), {wrapper});
  await waitFor(() => expect(result.current.quote).toEqual(quote));
  await act(async () => {await result.current.changePlaces(3);});
  expect(api.call).toHaveBeenLastCalledWith({action: "quote", eventId: "event1", placeCount: 3});
  expect(result.current.quote).toEqual(partyQuote(3));
  expect(result.current.places).toBe(3);
  expect(result.current.guestNames).toEqual(["", ""]);
  await act(async () => {await result.current.changePlaces(9);});
  expect(result.current.places).toBe(4);
  await act(async () => {await result.current.changePlaces(3);});
  act(() => result.current.setName("Maya"));
  act(() => result.current.setGuestName(0, "  Riya   Shah "));
  await act(async () => {await result.current.pay();});
  expect(api.call.mock.calls.some(([input]) => input.action === "prepare")).toBe(false);
  expect(result.current.status.message).toBe("Add a name for each guest, up to 80 characters.");
  act(() => result.current.setGuestName(1, "Arjun"));
  await act(async () => {await result.current.pay();});
  expect(api.call).toHaveBeenCalledWith(expect.objectContaining({action: "prepare", displayName: "Maya",
    guestNames: ["Riya Shah", "Arjun"], reviewedQuote: partyQuote(3)}));
  expect(result.current.admission).toEqual({...admission, placeCount: 3});
});
it("keeps the party and its names when the price is loaded again", async () => {
  api.call.mockImplementation(async (input) => input.action === "find" ? response() :
    {...response(), quote: input.placeCount ? partyQuote(input.placeCount) : quote});
  const {result} = renderHook(() => usePublicCheckoutController("event1", null), {wrapper});
  await waitFor(() => expect(result.current.quote).toEqual(quote));
  await act(async () => {await result.current.changePlaces(3);});
  act(() => result.current.setGuestName(0, "Riya"));
  await act(async () => {await result.current.load();});
  expect(result.current.places).toBe(3);
  expect(result.current.guestNames).toEqual(["Riya", ""]);
  expect(result.current.quote).toEqual(partyQuote(3));
});
it("refuses a party larger than the places left and lets the guest choose fewer", async () => {
  api.call.mockImplementation(async (input) => input.action === "find" ? response() :
    input.action === "quote" ? {...response(), quote: input.placeCount ? partyQuote(input.placeCount) : quote} :
      input.action === "prepare" ? Promise.reject(Object.assign(new Error("Only 1 place is left."), {details: {reason: "notEnoughPlaces", placesLeft: 1}})) :
        response(admitted, admission));
  const {result} = renderHook(() => usePublicCheckoutController("event1", null), {wrapper});
  await waitFor(() => expect(result.current.quote).toEqual(quote));
  await act(async () => {await result.current.changePlaces(2);});
  act(() => result.current.setName("Maya"));
  act(() => result.current.setGuestName(0, "Riya"));
  await act(async () => {await result.current.pay();});
  expect(result.current.status).toEqual({message: "Only 1 place is left. Choose fewer places.", tone: "is-error"});
  expect(result.current.placesLeft).toBe(1);
  expect(result.current.nameLocked).toBe(false);
  expect(window.sessionStorage.length).toBe(0);
  await act(async () => {await result.current.changePlaces(1);});
  expect(api.call).toHaveBeenLastCalledWith({action: "quote", eventId: "event1"});
  expect(result.current.places).toBe(1);
  expect(result.current.guestNames).toEqual([]);
});
const moved = Object.assign(new Error("Event terms changed. Review them before paying."), {details: {reason: "quoteChanged"}});
it("shows a price that rose while the guest was booking, and charges nothing until they book again", async () => {
  let price = 10000;
  api.call.mockImplementation(async (input) => input.action === "find" ? response() :
    input.action === "quote" ? {...response(), quote: input.placeCount ?
      {...partyQuote(input.placeCount), amountPaise: price * input.placeCount, unitAmountPaise: price} : {...quote, amountPaise: price}} :
      input.action === "prepare" && input.reviewedQuote.unitAmountPaise !== price ? Promise.reject(moved) :
        input.action === "prepare" ? response(ready) : response(admitted, admission));
  const {result} = renderHook(() => usePublicCheckoutController("event1", null), {wrapper});
  await waitFor(() => expect(result.current.quote?.amountPaise).toBe(10000));
  await act(async () => {await result.current.changePlaces(2);});
  act(() => {result.current.setName("Maya"); result.current.setGuestName(0, "Riya");});
  price = 12000;
  await act(async () => {await result.current.pay();});
  expect(result.current.status).toEqual({message: "The price is now ₹240. Check it and book again. You haven’t been charged.", tone: "is-error"});
  expect(result.current).toMatchObject({requoted: true, places: 2, guestNames: ["Riya"], name: "Maya", nameLocked: false});
  expect(result.current.quote?.amountPaise).toBe(24000);
  expect(api.open).not.toHaveBeenCalled();
  expect(window.sessionStorage.length).toBe(0);
  await act(async () => {await result.current.pay();});
  const attempts = api.call.mock.calls.filter(([input]) => input.action === "prepare").map(([input]) => input);
  expect(attempts.map((input) => input.reviewedQuote.amountPaise)).toEqual([20000, 24000]);
  expect(attempts[1].requestId).not.toBe(attempts[0].requestId);
  expect(api.open).toHaveBeenCalledOnce();
  expect(result.current.requoted).toBe(false);
});
it("says the event changed when its price did not, and keeps the refusal's words if the new terms can't be read", async () => {
  let reads = 0;
  api.call.mockImplementation(async (input) => input.action === "find" ? response() :
    input.action === "prepare" ? Promise.reject(moved) :
      ++reads < 3 ? {...response(), quote: {...quote, registrationRevision: reads}} : Promise.reject(new Error("offline")));
  const {result} = renderHook(() => usePublicCheckoutController("event1", null), {wrapper});
  await waitFor(() => expect(result.current.phase).toBe("ready"));
  const readBefore = reads;
  act(() => result.current.setName("Maya"));
  reads = 1;
  await act(async () => {await result.current.pay();});
  expect(readBefore).toBeGreaterThan(0);
  expect(result.current.status).toEqual({message: publicCheckoutCopy.eventChanged, tone: "is-error"});
  await act(async () => {await result.current.pay();});
  expect(result.current.requoted).toBe(false);
  expect(result.current.status.tone).toBe("is-error");
  expect(api.open).not.toHaveBeenCalled();
});
it("tells the guest why the server refused, until they reach the payment", async () => {
  const reason = "The host closed booking for this event.";
  const refused = Object.assign(new Error(reason), {code: "functions/failed-precondition"});
  let refuseReserving = true;
  api.call.mockImplementation(async (input) => input.action === "find" ? response() :
    input.action === "quote" ? {...response(), quote} :
      input.action === "prepare" && !refuseReserving ? response(ready) : Promise.reject(refused));
  const {result} = renderHook(() => usePublicCheckoutController("event1", null), {wrapper});
  await waitFor(() => expect(result.current.quote).toEqual(quote));
  act(() => result.current.setName("Maya"));
  await act(async () => {await result.current.pay();});
  expect(result.current.status).toEqual({message: reason, tone: "is-error"});
  refuseReserving = false;
  await act(async () => {await result.current.pay();});
  expect(result.current.status.message).toBe(eventOfferCopy.checkoutError);
});
it("replays a saved multi-place attempt with its own places and names after a reload", async () => {
  api.call.mockImplementation(async (input) => input.action === "find" ? response() :
    input.action === "quote" ? {...response(), quote: input.placeCount ? partyQuote(input.placeCount) : quote} : Promise.reject(new Error("Lost response")));
  const first = renderHook(() => usePublicCheckoutController("event1", null), {wrapper});
  await waitFor(() => expect(first.result.current.quote).toEqual(quote));
  await act(async () => {await first.result.current.changePlaces(2);});
  act(() => first.result.current.setName("Maya"));
  act(() => first.result.current.setGuestName(0, "Riya"));
  await act(async () => {await first.result.current.pay();});
  const sent = api.call.mock.calls.find(([input]) => input.action === "prepare")![0];
  first.unmount();
  const next = renderHook(() => usePublicCheckoutController("event1", null), {wrapper});
  await waitFor(() => expect(next.result.current.guestNames).toEqual(["Riya"]));
  expect(next.result.current.places).toBe(2);
  expect(next.result.current.nameLocked).toBe(true);
  await act(async () => {await next.result.current.pay();});
  expect(api.call).toHaveBeenLastCalledWith(sent);
});
it("shows the member price on the member's own place and the list price on each guest's", async () => {
  api.call.mockImplementation(async (input) => input.action === "find" ? response() :
    input.action === "quote" ? {...response(), quote: input.placeCount ? partyQuote(input.placeCount, true) : quote} : response(ready));
  render(<PublicPaidEventRegistration eventId="event1" inviteToken={null} />, {wrapper});
  fireEvent.click(await screen.findByRole("button", {name: "One more place"}));
  fireEvent.click(await screen.findByRole("button", {name: "One more place"}));
  expect(await screen.findByText("Your place, member price")).toBeTruthy();
  expect(screen.getByText("2 guest places × ₹100")).toBeTruthy();
  expect(screen.getByText("₹260")).toBeTruthy();
  expect(screen.getByRole("textbox", {name: "Guest 2’s name"})).toBeTruthy();
  expect(screen.getByRole("textbox", {name: "Guest 3’s name"})).toBeTruthy();
  expect(screen.getByRole("button", {name: "Reserve 3 places and pay ₹260"})).toBeTruthy();
});
it("sends the email a guest typed with the booking, and keeps it across a reload", async () => {
  api.call.mockImplementation(async (input) => input.action === "find" ? response() : input.action === "quote" ? {...response(), quote} : Promise.reject(new Error("Lost response")));
  const first = renderHook(() => usePublicCheckoutController("event1", null), {wrapper});
  await waitFor(() => expect(first.result.current.quote).toEqual(quote));
  act(() => {first.result.current.setName("Maya"); first.result.current.setEmail("maya@example");});
  await act(async () => {await first.result.current.pay();});
  expect(first.result.current.status.message).toBe(bookingEmailCopy.invalid);
  expect(api.call.mock.calls.some(([input]) => input.action === "prepare")).toBe(false);
  act(() => first.result.current.setEmail(" Maya@Example.test "));
  await act(async () => {await first.result.current.pay();});
  const sent = api.call.mock.calls.find(([input]) => input.action === "prepare")![0];
  expect(sent.email).toBe("maya@example.test");
  first.unmount();
  const next = renderHook(() => usePublicCheckoutController("event1", null), {wrapper});
  await waitFor(() => expect(next.result.current.email).toBe("maya@example.test"));
  await act(async () => {await next.result.current.pay();});
  expect(api.call).toHaveBeenLastCalledWith(sent);
});
it("asks for no email when the account already has a proven one", async () => {
  initial = {uid: "person", phoneNumber: "+919999999999", email: "maya@example.test", emailVerified: true} as User;
  render(<PublicPaidEventRegistration eventId="event1" inviteToken={null} />, {wrapper});
  expect(await screen.findByRole("button", {name: "One more place"})).toBeTruthy();
  expect(screen.queryByRole("textbox", {name: bookingEmailCopy.label})).toBeNull();
});
it("retains request identity after a lost prepare response and across reload", async () => {
  api.call.mockImplementation(async (input) => input.action === "find" ? response() : input.action === "quote" ? {...response(), quote} : Promise.reject(new Error("Lost response")));
  const first = renderHook(() => usePublicCheckoutController("event1", null), {wrapper});
  await waitFor(() => expect(first.result.current.quote).toEqual(quote));
  act(() => first.result.current.setName("Maya"));
  await act(async () => {await first.result.current.pay();});
  const sent = api.call.mock.calls.find(([input]) => input.action === "prepare")![0];
  first.unmount();
  const next = renderHook(() => usePublicCheckoutController("event1", null), {wrapper});
  await waitFor(() => expect(next.result.current.name).toBe("Maya"));
  await act(async () => {await next.result.current.pay();});
  expect(api.call).toHaveBeenLastCalledWith(sent);
});
it("recovers an existing checkout without creating a second order", async () => {
  api.call.mockResolvedValue(response(ready));
  const {result} = renderHook(() => usePublicCheckoutController("event1", null), {wrapper});
  await waitFor(() => expect(result.current.payment?.paymentId).toBe(ready.paymentId));
  await act(async () => {await result.current.pay();});
  expect(api.call.mock.calls.every(([input]) => input.action === "find" || input.action === "status")).toBe(true);
});
it("opens Razorpay's checkout for the server's SDK step", async () => {
  const nextAction = {type: "sdkCheckout", provider: "razorpay"};
  api.call.mockResolvedValue(response({...ready, nextAction}));
  const {result} = renderHook(() => usePublicCheckoutController("event1", null), {wrapper});
  await waitFor(() => expect(result.current.payment?.paymentId).toBe(ready.paymentId));
  await act(async () => {await result.current.pay();});
  expect(api.open).toHaveBeenCalledOnce();
  expect(api.open.mock.calls[0][0]).toEqual(ready.checkout);
});
it("never opens a checkout for an SDK provider the site cannot open", async () => {
  api.call.mockResolvedValue(response({...ready, nextAction: {type: "sdkCheckout", provider: "futurepay"}}));
  const {result} = renderHook(() => usePublicCheckoutController("event1", null), {wrapper});
  await waitFor(() => expect(api.call).toHaveBeenCalled());
  await act(async () => {await result.current.pay();});
  expect(result.current.payment).toBeNull();
  expect(api.open).not.toHaveBeenCalled();
});
it("discards old-account prepare before opening checkout", async () => {
  let resolve!: (value: unknown) => void;
  api.call.mockImplementation((input) => input.action === "find" ? Promise.resolve(response()) : input.action === "quote" ? Promise.resolve({...response(), quote}) : new Promise((done) => {resolve = done;}));
  const {result} = renderHook(() => usePublicCheckoutController("event1", null), {wrapper});
  await waitFor(() => expect(result.current.quote).toEqual(quote));
  act(() => result.current.setName("Maya"));
  let paying!: Promise<void>;
  act(() => {paying = result.current.pay();});
  await waitFor(() => expect(resolve).toBeDefined());
  act(() => auth(null));
  await act(async () => {resolve(response(ready)); await paying;});
  expect(api.open).not.toHaveBeenCalled();
  expect(result.current.payment).toBeNull();
  expect(result.current.phase).toBe("phone");
});
it("requires explicit cancellation review and submits exactly its refund amount", async () => {
  api.call.mockImplementation(async (input) => input.action === "cancelAdmission" ? response({...admitted, status: "refundPending", cancellationQuote: null, cancellationReason: "guestCancelled"}) : response(admitted, admission));
  render(<PublicPaidEventRegistration eventId="event1" inviteToken={null} />, {wrapper});
  fireEvent.click(await screen.findByRole("button", {name: "Cancel my place"}));
  await screen.findByRole("heading", {name: "Cancel your place?"});
  expect(document.activeElement).toBe(screen.getByRole("button", {name: "Keep my place"}));
  expect(api.call.mock.calls.some(([input]) => input.action === "cancelAdmission")).toBe(false);
  fireEvent.click(screen.getByRole("button", {name: "Confirm cancellation"}));
  await screen.findByRole("heading", {name: "Your place is cancelled"});
  expect(api.call).toHaveBeenLastCalledWith({action: "cancelAdmission", paymentId: ready.paymentId, expectedRefundAmountPaise: 10000});
});
it("does not show admission from a paid ledger without current attendee proof", async () => {
  api.call.mockResolvedValue(response({...admitted, cancellationQuote: null}));
  render(<PublicPaidEventRegistration eventId="event1" inviteToken={null} />, {wrapper});
  await screen.findByText(/couldn’t confirm your current place/u);
  expect(screen.queryByText("You’re on the guest list")).toBeNull();
  expect(screen.queryByRole("button", {name: "Cancel my place"})).toBeNull();
});
it("rejects crossed event, provider amount, and offer-ledger response authority", () => {
  expect(() => assertPublicCheckoutResponse(response(ready), "another")).toThrow();
  expect(() => assertPublicCheckoutResponse(response({...ready, paymentId: `ep_${"a".repeat(32)}`}), "event1")).toThrow();
  expect(() => assertPublicCheckoutResponse(response({...ready, checkout: {...ready.checkout, amountPaise: 1}}), "event1")).toThrow();
  expect(() => assertPublicCheckoutResponse(response({...ready, status: "refunded", checkout: null}, admission), "event1")).toThrow();
});
it("accepts the place fields of a multi-place quote, payment and admission, and rejects ones that do not add up", () => {
  expect(() => assertPublicCheckoutResponse({...response(), quote: partyQuote(3)}, "event1")).not.toThrow();
  expect(() => assertPublicCheckoutResponse({...response(), quote: partyQuote(2, true)}, "event1")).not.toThrow();
  expect(() => assertPublicCheckoutResponse(response({...admitted, placeCount: 1, unitAmountPaise: 10000}, {...admission, placeCount: 1}), "event1")).not.toThrow();
  expect(() => assertPublicCheckoutResponse({...response(), quote: {...partyQuote(3), amountPaise: 20000}}, "event1")).toThrow();
  expect(() => assertPublicCheckoutResponse({...response(), quote: {...quote, placeCount: 1, unitAmountPaise: 10000}}, "event1")).toThrow();
  expect(() => assertPublicCheckoutResponse({...response(), quote: {...partyQuote(5)}}, "event1")).toThrow();
  expect(() => assertPublicCheckoutResponse(response({...admitted, placeCount: 2, unitAmountPaise: 10000}), "event1")).toThrow();
  expect(() => assertPublicCheckoutResponse(response(admitted, {...admission, placeCount: 0}), "event1")).toThrow();
});
it("allows an explicit new booking after an expired hold without reusing the old attempt", async () => {
  const expired = {...ready, status: "expired", checkout: null};
  api.call.mockImplementation(async (input) => input.action === "find" || input.action === "status" ? response(expired) : input.action === "quote" ? {...response(), quote} : response(ready));
  const {result} = renderHook(() => usePublicCheckoutController("event1", null), {wrapper});
  await waitFor(() => expect(result.current.payment?.status).toBe("expired"));
  expect(result.current.quote).toBeNull();
  window.sessionStorage.setItem('catch-public-checkout:["person","event1"]', JSON.stringify({action: "prepare", eventId: "event1", requestId: "old-request", displayName: "Maya", reviewedQuote: quote, inviteToken: null}));
  await act(async () => {await result.current.startAgain();});
  expect(result.current.quote).toEqual(quote);
  expect(result.current.previousPayment?.status).toBe("expired");
  act(() => result.current.setName("Maya"));
  await act(async () => {await result.current.pay();});
  expect(api.call.mock.calls.find(([input]) => input.action === "prepare")![0].requestId).not.toBe("old-request");
});
it("closed registration still recovers a booking but never requests a new quote", async () => {
  const {result} = renderHook(() => usePublicCheckoutController("event1", null, false), {wrapper});
  await waitFor(() => expect(result.current.phase).toBe("ready"));
  expect(result.current.quote).toBeNull();
  expect(api.call.mock.calls.every(([input]) => input.action === "find")).toBe(true);
  await act(async () => {await result.current.pay(); await result.current.startAgain();});
  expect(api.open).not.toHaveBeenCalled();
});
it("opens the specific prior payment without replacing it with the latest booking", async () => {
  api.call.mockResolvedValue(response({...ready, status: "refunded", checkout: null, refundedAmountPaise: 10000}));
  const {result} = renderHook(() => usePublicCheckoutController("event1", null, false, ready.paymentId), {wrapper});
  await waitFor(() => expect(result.current.payment?.status).toBe("refunded"));
  expect(api.call.mock.calls.every(([input]) => input.action === "status" && input.paymentId === ready.paymentId)).toBe(true);
});
it("can explicitly review changed terms after a rejected unrecorded attempt", async () => {
  let latestQuote = quote;
  api.call.mockImplementation(async (input) => input.action === "find" ? response() : input.action === "quote" ? {...response(), quote: latestQuote} : Promise.reject(new Error("Terms changed")));
  const {result} = renderHook(() => usePublicCheckoutController("event1", null), {wrapper});
  await waitFor(() => expect(result.current.quote).toEqual(quote));
  act(() => result.current.setName("Maya"));
  await act(async () => {await result.current.pay();});
  expect(result.current.nameLocked).toBe(true);
  const original = api.call.mock.calls.find(([input]) => input.action === "prepare")![0];
  latestQuote = {...quote, registrationRevision: 2, amountPaise: 15000};
  await act(async () => {await result.current.load(true);});
  expect(result.current.nameLocked).toBe(false);
  expect(result.current.quote).toEqual(latestQuote);
  await act(async () => {await result.current.pay();});
  const attempts = api.call.mock.calls.filter(([input]) => input.action === "prepare");
  expect(attempts.at(-1)![0].requestId).not.toBe(original.requestId);
  expect(attempts.at(-1)![0].reviewedQuote.amountPaise).toBe(15000);
});
it("an invalid code does not return an already signed-in guest to checkout", async () => {
  api.otp.mockResolvedValue({clear: vi.fn(), confirm: vi.fn().mockRejectedValue(new Error("Invalid code"))});
  const {result} = renderHook(() => usePublicCheckoutController("event1", null), {wrapper});
  await waitFor(() => expect(result.current.phase).toBe("ready"));
  act(() => {result.current.changePhone(); result.current.setPhone("+919888888888");});
  const event = {preventDefault: vi.fn()} as unknown as Parameters<typeof result.current.sendCode>[0];
  await act(async () => {await result.current.sendCode(event);});
  act(() => result.current.setCode("123456"));
  await act(async () => {await result.current.verifyCode(event);});
  expect(result.current.phase).toBe("otp");
  expect(result.current.status.tone).toBe("is-error");
});
it("disabled session storage still allows a server-owned checkout", async () => {
  vi.spyOn(Storage.prototype, "getItem").mockImplementation(() => {throw new Error("Storage disabled");});
  vi.spyOn(Storage.prototype, "setItem").mockImplementation(() => {throw new Error("Storage disabled");});
  const {result} = renderHook(() => usePublicCheckoutController("event1", null), {wrapper});
  await waitFor(() => expect(result.current.quote).toEqual(quote));
  act(() => result.current.setName("Maya"));
  await act(async () => {await result.current.pay();});
  expect(result.current.admission).toEqual(admission);
});

it("recognizes an organizer whose payment account is not ready", () => {
  expect(organizerPaymentsNotReady({code: "functions/failed-precondition",
    details: {reason: "organizerPaymentsNotReady"}})).toBe(true);
  expect(organizerPaymentsNotReady({details: {reason: "other"}})).toBe(false);
  expect(organizerPaymentsNotReady(new Error("boom"))).toBe(false);
  expect(organizerPaymentsNotReady(null)).toBe(false);
});

const submitted = {preventDefault: vi.fn()} as unknown as React.FormEvent;
const signedInUser = {uid: "person", phoneNumber: "+919999999999"} as User;
/** A signed-out buyer who has asked for a code. */
async function toCode(challenge: {confirm: () => Promise<User>; clear?: () => void}) {
  initial = null;
  api.otp.mockResolvedValue({clear: vi.fn(), ...challenge});
  const {result} = renderHook(() => usePublicCheckoutController("event1", null), {wrapper});
  await waitFor(() => expect(result.current.phase).toBe("phone"));
  act(() => result.current.setPhone("+919999999999"));
  await act(async () => {await result.current.sendCode(submitted);});
  expect(result.current).toMatchObject({phase: "otp", resendIn: 60});
  act(() => result.current.setCode("123456"));
  return result;
}
const actions = (name: string) => api.call.mock.calls.filter(([input]) => input.action === name);

it.each([
  ["auth/invalid-verification-code", guestEventCopy.invalidCode, {code: "123456", resendIn: 60}],
  ["auth/too-many-requests", guestEventCopy.tooManyRequests, {code: "123456", resendIn: 60}],
  ["auth/code-expired", guestEventCopy.verificationExpired, {code: "", resendIn: 0}],
])("keeps the code step after %s and asks the server for nothing", async (code, message, state) => {
  const result = await toCode({confirm: vi.fn().mockRejectedValue(Object.assign(new Error("Firebase"), {code}))});
  await act(async () => {await result.current.verifyCode(submitted);});
  expect(result.current).toMatchObject({phase: "otp", status: {message, tone: "is-error"}, ...state});
  expect(api.call).not.toHaveBeenCalled();
});
it("resends only after the wait, and at once after a code expired", async () => {
  const result = await toCode({confirm: vi.fn().mockRejectedValue(Object.assign(new Error("Firebase"), {code: "auth/code-expired"}))});
  await act(async () => {await result.current.resendCode();});
  expect(api.otp).toHaveBeenCalledOnce();
  await act(async () => {await result.current.verifyCode(submitted);});
  await act(async () => {await result.current.resendCode();});
  expect(api.otp).toHaveBeenCalledTimes(2);
  expect(result.current).toMatchObject({phase: "otp", resendIn: 60, status: {message: "", tone: ""}});
});
it("sends to a changed number", async () => {
  const clear = vi.fn();
  const result = await toCode({confirm: vi.fn(), clear});
  act(() => result.current.changePhone());
  expect(clear).toHaveBeenCalledOnce();
  act(() => result.current.setPhone("+919888888888"));
  await act(async () => {await result.current.sendCode(submitted);});
  expect(api.otp).toHaveBeenLastCalledWith("+919888888888", result.current.recaptchaId);
});
it("starts one payment after signing in with a code, however often Verify and Pay are pressed", async () => {
  const confirm = vi.fn(async () => {auth(signedInUser); return signedInUser;});
  const result = await toCode({confirm});
  await act(async () => {void result.current.verifyCode(submitted); void result.current.verifyCode(submitted);});
  await waitFor(() => expect(result.current.quote).toEqual(quote));
  expect(confirm).toHaveBeenCalledOnce();
  // A code only signs in: nothing is held or charged until Pay.
  expect(actions("prepare")).toHaveLength(0);
  expect(api.open).not.toHaveBeenCalled();
  act(() => result.current.setName("Maya"));
  await act(async () => {const first = result.current.pay(); void result.current.pay(); void result.current.pay(); await first;});
  expect(actions("prepare")).toHaveLength(1);
  expect(api.open).toHaveBeenCalledOnce();
  expect(result.current.admission).toEqual(admission);
});
it("quotes the places chosen before signing in, at most four", async () => {
  api.call.mockImplementation(async (input) => input.action === "find" ? response() :
    {...response(), quote: {...quote, amountPaise: 10000 * input.placeCount, unitAmountPaise: 10000, placeCount: input.placeCount}});
  const {result} = renderHook(() => usePublicCheckoutController("event1", null, true, null, "", 9), {wrapper});
  await waitFor(() => expect(result.current.quote?.placeCount).toBe(4));
  expect(api.call).toHaveBeenCalledWith({action: "quote", eventId: "event1", placeCount: 4});
  expect([result.current.places, result.current.guestNames.length]).toEqual([4, 3]);
});
it("keeps a receipt's organizer and place, and refuses malformed or paymentless ones", async () => {
  const eventDetails = {organizerName: "Lantern Lane Social", locationName: "The Courtyard", endTimeMillis: null};
  api.call.mockResolvedValue({...response(admitted, admission), eventDetails});
  const {result} = renderHook(() => usePublicCheckoutController("event1", null, false, admitted.paymentId), {wrapper});
  await waitFor(() => expect(result.current.eventDetails).toEqual(eventDetails));
  expect(() => assertPublicCheckoutResponse({...response(), eventDetails}, "event1")).toThrow();
  expect(() => assertPublicCheckoutResponse({...response(admitted, admission), eventDetails: {...eventDetails, phone: "x"}}, "event1")).toThrow();
});
