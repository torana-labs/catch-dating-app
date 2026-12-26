import {describe, expect, it} from "vitest";
import {brand} from "@catch/brand";
import type {AdBooking} from "./adTags";
import {catchOrganizerProfilePage, organizerAdPage, publicAdPage} from "./catchMeasurement";
import {currencyFractionDigits, majorUnitValue, newOrganizerTagEventId, organizerBeginCheckout, organizerPageView,
  organizerPurchase, organizerViewContent} from "./organizerTagEvents";

const id = "org_synthetic00000001";
const eventPage = organizerAdPage("/events/synthetic-run/");
const profile = organizerAdPage("/organizers/harbour-line-run-club/");
const booking: AdBooking = {eventId: "synthetic-run", paymentId: `pp_${"a".repeat(32)}`, amountPaise: 45000, currency: "INR", places: 3,
  mode: "live"};
const page = (path: string) => ({page_location: `${brand.web.origin}${path}`, page_title: brand.name, page_referrer: ""});

describe("organiser tag eligible routes", () => {
  it.each([
    ["/organizers/harbour-line-run-club/", "organizer"],
    ["/organizers/harbour-line-run-club", "organizer"],
    ["/organizers/mumbai/harbour-line-run-club/", "organizer"],
    ["/events/synthetic-run/", "event"],
  ])("allows %s", (path, kind) => {
    expect(organizerAdPage(path)?.kind).toBe(kind);
  });

  it.each([
    "/organizers/", "/organizers", "/organizers/a/b/c/", "/organizers/Harbour/", "/organizers/harbour-line-run-club/claim/",
    "/organizers/claim/", "/organizers/harbour-line-run-club/owner/", "/organizers/harbour-line-run-club/offer/",
    "/claim/", "/claim/harbour-line-run-club/", "/f/form-1/", "/offer/", "/offer", "/account/", "/demo/invite-1/",
    "/booking/synthetic-run/", "/event-update/link-1/", "/join/token/", "/invite/token/", "/rsvp/token/",
    "/rehearse/token/", "/events/", "/events/synthetic-run/book/", "/listings/request/", "/", "/host/", "/mumbai/",
  ])("refuses %s", (path) => {
    expect(organizerAdPage(path)).toBeNull();
  });

  it("allows only the ad-click query keys fbclid, gclid and utm_* (owner decision, 19 Nov 2026)", () => {
    for (const search of ["?fbclid=abcdefghijkl", "?gclid=abcdefghijkl", "?utm_source=meta&utm_medium=paid_social",
      "?utm_campaign=autumn&utm_content=hero&utm_term=run&utm_id=7&fbclid=abcdefghijkl", "?"]) {
      expect(organizerAdPage("/events/synthetic-run/", search)?.kind).toBe("event");
      expect(organizerAdPage("/organizers/harbour-line-run-club/", search)?.kind).toBe("organizer");
    }
  });

  it("refuses any other query key, a repeated key and a non-anchor hash", () => {
    for (const search of ["?email=guest@example.com", "?fbclid=abcdefghijkl&phone=1", "?gbraid=abcdefghijkl", "?wbraid=abc",
      "?utm_unknown=x", "?ref=partner", "?gclid=a&gclid=b", "?token=abc", "?q=run"]) {
      expect(organizerAdPage("/events/synthetic-run/", search)).toBeNull();
    }
    expect(organizerAdPage("/organizers/harbour-line-run-club/", "", "#a=b&c")).toBeNull();
    expect(organizerAdPage("/organizers/harbour-line-run-club/", "", "#events")?.kind).toBe("organizer");
  });

  it("gives Catch's own tags the same organiser profile routes, never fewer (#2063 owner condition)", () => {
    for (const path of ["/organizers/harbour-line-run-club/", "/organizers/mumbai/harbour-line-run-club/"]) {
      expect(catchOrganizerProfilePage(path)).toBe(organizerAdPage(path)!.path);
    }
    for (const path of ["/organizers/", "/organizers/harbour-line-run-club/claim/", "/organizers/harbour-line-run-club/owner/",
      "/organizers/a/b/c/", "/organizers/Harbour/", "/events/synthetic-run/", "/claim/harbour-line-run-club/"]) {
      expect(catchOrganizerProfilePage(path)).toBeNull();
    }
  });

  it("keeps organiser pages closed in publicAdPage until the server classifies the organiser (fail closed)", () => {
    expect(publicAdPage("/organizers/harbour-line-run-club/")).toBeNull();
    expect(publicAdPage("/events/synthetic-run/")).toBe("/events/synthetic-run/");
  });
});

describe("organiser tag closed event map", () => {
  it("page_view / PageView carry only fixed page fields and the organiser event id", () => {
    expect(organizerPageView(profile, id)).toEqual({
      google: {name: "page_view", params: {...page("/organizers/harbour-line-run-club/"), event_id: id}},
      meta: {name: "PageView", params: {}, eventID: id},
    });
  });

  it("view_item / ViewContent: event id, activity kind, city and price only", () => {
    expect(organizerViewContent(eventPage, {eventId: "synthetic-run", activityKind: "running", city: " Mumbai ", amountPaise: 45000,
      currency: "INR"}, id))
      .toEqual({
        google: {name: "view_item", params: {...page("/events/synthetic-run/"), event_id: id, city: "Mumbai", value: 450,
          currency: "INR", items: [{item_id: "synthetic-run", item_category: "running"}]}},
        meta: {name: "ViewContent", params: {content_ids: ["synthetic-run"], content_type: "product", activity_kind: "running",
          city: "Mumbai", value: 450, currency: "INR"}, eventID: id},
      });
  });

  it("drops dating words and free text from parameters", () => {
    const command = organizerViewContent(eventPage, {eventId: "synthetic-run", activityKind: "singlesMixer",
      city: "Speed dating night", amountPaise: null, currency: "INR"}, id)!;
    expect(command.google.params).not.toHaveProperty("city");
    expect(command.meta.params).not.toHaveProperty("activity_kind");
    expect(JSON.stringify(command)).not.toMatch(/singl|mixer|dating|speed/iu);
  });

  it("booking events use the admitted booking, never the Catch payment id", () => {
    const started = organizerBeginCheckout(eventPage, booking, id)!;
    const completed = organizerPurchase(eventPage, booking, "org_synthetic00000002")!;
    expect(started.google).toEqual({name: "begin_checkout", params: {...page("/events/synthetic-run/"), event_id: id, value: 450,
      currency: "INR", items: [{item_id: "synthetic-run", quantity: 3}]}});
    expect(started.meta).toEqual({name: "InitiateCheckout", params: {content_ids: ["synthetic-run"], content_type: "product",
      num_items: 3, value: 450, currency: "INR"}, eventID: id});
    expect(completed.google.params.transaction_id).toBe("org_synthetic00000002");
    expect(completed.meta.name).toBe("Purchase");
    for (const command of [started, completed]) expect(JSON.stringify(command)).not.toContain(booking.paymentId);
  });

  it("prices view and booking events in their own currency, with that currency's decimal places", () => {
    const nepal = organizerViewContent(eventPage, {eventId: "synthetic-run", activityKind: "running", city: "Kathmandu",
      amountPaise: 150050, currency: "NPR"}, id)!;
    expect(nepal.google.params).toMatchObject({value: 1500.5, currency: "NPR"});
    expect(nepal.meta.params).toMatchObject({value: 1500.5, currency: "NPR"});
    const usd = organizerPurchase(eventPage, {...booking, amountPaise: 2599, currency: "USD"}, id)!;
    expect(usd.google.params).toMatchObject({value: 25.99, currency: "USD"});
    expect(usd.meta.params).toMatchObject({value: 25.99, currency: "USD"});
    // Yen has no minor unit: 4500 is ¥4,500, not ¥45.
    const yen = organizerBeginCheckout(eventPage, {...booking, amountPaise: 4500, currency: "JPY"}, id)!;
    expect(yen.google.params).toMatchObject({value: 4500, currency: "JPY"});
    expect(yen.meta.params).toMatchObject({value: 4500, currency: "JPY"});
  });

  it("reads decimal places from Intl and refuses anything that is not an ISO 4217 code", () => {
    expect([currencyFractionDigits("INR"), currencyFractionDigits("NPR"), currencyFractionDigits("USD"),
      currencyFractionDigits("JPY")]).toEqual([2, 2, 2, 0]);
    expect(majorUnitValue(49950, "INR")).toBe(499.5);
    for (const bad of ["", "inr", "RUPEES", "IN", null, undefined, 356]) expect(currencyFractionDigits(bad)).toBeNull();
    expect(organizerPurchase(eventPage, {...booking, currency: "usd"}, id)).toBeNull();
    const unpriced = organizerViewContent(eventPage, {eventId: "synthetic-run", activityKind: "running", city: "Mumbai",
      amountPaise: 45000, currency: ""}, id)!;
    expect(unpriced.google.params).not.toHaveProperty("value");
    expect(unpriced.meta.params).not.toHaveProperty("currency");
  });

  it("refuses test bookings, other events' pages, profile pages and non-organiser ids", () => {
    expect(organizerPurchase(eventPage, {...booking, mode: "test"}, id)).toBeNull();
    expect(organizerPurchase(organizerAdPage("/events/other-run/"), booking, id)).toBeNull();
    expect(organizerPurchase(profile, booking, id)).toBeNull();
    expect(organizerViewContent(profile, {eventId: "synthetic-run", activityKind: "running", city: "Mumbai", amountPaise: 0,
      currency: "INR"}, id)).toBeNull();
    for (const bad of [booking.paymentId, "catch_1800000000000_x", "org_", "org_short", ""]) {
      expect(organizerPageView(profile, bad)).toBeNull();
    }
    expect(organizerPageView(null, id)).toBeNull();
  });

  it("returns frozen commands with no keys outside the map", () => {
    const command = organizerViewContent(eventPage, {eventId: "synthetic-run", activityKind: "running", city: "Mumbai", amountPaise: 100,
      currency: "INR"}, id)!;
    expect(Object.isFrozen(command.google.params)).toBe(true);
    expect(Object.keys(command.google.params).sort()).toEqual(
      ["city", "currency", "event_id", "items", "page_location", "page_referrer", "page_title", "value"]);
    expect(Object.keys(command.meta.params).sort()).toEqual(
      ["activity_kind", "city", "content_ids", "content_type", "currency", "value"]);
  });

  it("generates opaque organiser event ids", () => {
    expect(newOrganizerTagEventId(() => "1b4e28ba-2fa1-11d2-883f-0016d3cca427")).toMatch(/^org_[A-Za-z0-9_-]{8,120}$/u);
  });
});
