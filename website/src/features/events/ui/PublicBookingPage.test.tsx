import {cleanup, render, screen, waitFor, within} from "@testing-library/react";
import {CatchButton} from "@catch/web-ui";
import {MemoryRouter, Route, Routes} from "react-router";
import {afterEach, expect, it, vi} from "vitest";

vi.mock("./GuestEventEntry", () => ({GuestEventEntry: ({eventId}: {eventId: string}) => <p>{`Booking steps for ${eventId}`}</p>}));
vi.mock("./PublicPaidEventRegistration", () => ({
  PublicPaidEventRegistration: ({eventId, initialPaymentId, allowNewBookings, eventHref}: {
    eventId: string; initialPaymentId: string; allowNewBookings: boolean; eventHref?: string;
  }) => <><p>{`Receipt ${eventId}:${initialPaymentId}:${allowNewBookings}`}</p>{eventHref ? <CatchButton href={eventHref} label="Event page" onPressed={() => undefined} /> : null}</>,
}));

import {PublicBookingPage} from "./PublicBookingPage";

const paymentId = `pp_${"a".repeat(32)}`;

function renderBooking(path: string, exists: boolean) {
  const pageExists = vi.fn(async () => exists);
  const redirect = vi.fn();
  render(
    <MemoryRouter initialEntries={[path]}>
      <Routes>
        <Route path="/booking/:eventId" element={<PublicBookingPage pageExists={pageExists} redirect={redirect} />} />
      </Routes>
    </MemoryRouter>
  );
  return {pageExists, redirect};
}

afterEach(cleanup);

it("sends the old booking link to the event page, whose booking card does its job", async () => {
  const {pageExists, redirect} = renderBooking("/booking/salt-air-15k/", true);
  await waitFor(() => expect(redirect).toHaveBeenCalledWith("/events/salt-air-15k/"));
  expect(pageExists).toHaveBeenCalledWith("/events/salt-air-15k/");
  expect(screen.queryByText("Booking steps for salt-air-15k")).toBeNull();
});

it("keeps the booking steps here, with no event detail, when the event has no public page", async () => {
  const {redirect} = renderBooking("/booking/withdrawn-event/", false);
  expect(await screen.findByText("Booking steps for withdrawn-event")).toBeTruthy();
  expect(redirect).not.toHaveBeenCalled();
  expect(screen.getByRole("heading", {level: 1}).textContent).toBe("Your event booking");
});

it("keeps a payment receipt here, private, even while the event page exists", async () => {
  const {pageExists, redirect} = renderBooking(`/booking/salt-air-15k/?payment=${paymentId}`, true);
  expect(screen.getByText(`Receipt salt-air-15k:${paymentId}:false`)).toBeTruthy();
  // The receipt links to the event page; the payment ID stays off its address.
  expect((await screen.findByRole("link", {name: "Event page"})).getAttribute("href")).toBe("/events/salt-air-15k/");
  expect(pageExists).toHaveBeenCalledWith("/events/salt-air-15k/");
  expect(redirect).not.toHaveBeenCalled();
});

it("gives a receipt no link once the event page is gone", async () => {
  const {pageExists} = renderBooking(`/booking/withdrawn-event/?payment=${paymentId}`, false);
  await waitFor(() => expect(pageExists).toHaveBeenCalled());
  expect(screen.queryByRole("link", {name: "Event page"})).toBeNull();
});

it("carries one quiet Help link beside the wordmark", () => {
  renderBooking(`/booking/salt-air-15k/?payment=${paymentId}`, true);
  expect(within(screen.getByRole("banner")).getByRole("link", {name: "Help"}).getAttribute("href")).toBe("/help/");
});

it("refuses a malformed payment or event without checking anything", async () => {
  const malformed = renderBooking("/booking/salt-air-15k/?payment=pp_nope", true);
  expect(screen.getByRole("status").textContent).toContain("Registration is unavailable");
  await Promise.resolve();
  expect(malformed.pageExists).not.toHaveBeenCalled();
  cleanup();
  const badEvent = renderBooking("/booking/bad%20id/", true);
  expect(screen.getByRole("status").textContent).toContain("Registration is unavailable");
  expect(badEvent.redirect).not.toHaveBeenCalled();
});
