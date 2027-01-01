import {describe, expect, it} from "vitest";
import {
  bareEventPage,
  cancelledEventPage,
  eventPageFixtureNow,
  eventPageWithout,
  fullEventPage,
  importedEventPage,
  optionalEventFields,
} from "../../../stories/fixtures/eventPages";
import {buildEventPageView, type EventPageData} from "./eventPageModel";

const view = (page: EventPageData) => buildEventPageView(page, eventPageFixtureNow);

describe("buildEventPageView", () => {
  it("shows the organizer's uploaded logo, and none without one", () => {
    const {organizer} = fullEventPage;
    const withLogo = {...fullEventPage, organizer: {...organizer, logo: {...organizer.logo, imageUrl: "https://media.example.test/logo.jpg"}}};
    expect(view(withLogo).organizer.logoUrl).toBe("https://media.example.test/logo.jpg");
    expect(view(fullEventPage).organizer.logoUrl).toBeUndefined();
  });

  it("shows every section for a Catch event with all ten optional fields", () => {
    const full = view(fullEventPage);
    expect(full.photo).toEqual({url: "/assets/events/social-run-music-hero-960.jpg", alt: "Photo for Half-marathon training: 15K"});
    expect([full.kicker, full.format, full.status]).toEqual(["Running", "run", null]);
    expect(full.organizer).toEqual({name: "Salt Air Run Club", path: "/organizers/mumbai/salt-air-run-club/", logoUrl: undefined,
      verified: true, rating: "4.8 from 186 reviews"});
    expect(full.when).toEqual({value: "Sun 22 Nov", note: "5:45 to 8:30 AM"});
    // The meeting point's own address, whatever the record's one-line location says.
    expect(full.where).toEqual({value: "Seaface Steps", note: "Bandra West"});
    expect(full.price).toEqual({label: "₹299", unit: "a place", places: "13 places left", when: "Sun 22 Nov, 5:45 AM"});
    expect(full.terms).toEqual({sale: {unitAmountPaise: 29_900, currency: "INR", maxPlaces: 4},
      refund: "Full refund if you cancel at least 24 hours before the start."});
    expect(full.calendar).toEqual({eventId: fullEventPage.eventId, title: "Half-marathon training: 15K",
      startMillis: Date.parse(fullEventPage.item.event.startTime), endMillis: Date.parse(fullEventPage.item.event.endTime!),
      location: "Seaface Steps, Bandra West", timeZone: fullEventPage.item.event.timezone});
    expect(full.womenLed).toBe(false);
    expect(full.welcome?.heading).toBe("You won’t be running alone.");
    expect(full.welcome?.moments.map((moment) => moment.title)).toEqual(["A first hello", "Something to do together"]);
    expect(full.plan).toEqual({title: "The plan for the morning", steps: [
      {title: "Meet at the steps", body: "Bag drop opens. Find your pace group’s flag.", marker: "5:45"},
      {title: "Warm-up", body: "Ten minutes, led by Pooja.", marker: "6:00"},
      {title: "15K in three pace groups", body: "6:00, 6:45 and 7:30 per km, along the promenade and back twice.", marker: "6:10", tag: "15 km"},
      {title: "Stretch and breakfast", body: "Poha and coffee by the steps, included.", marker: "7:50"},
    ]});
    expect(full.gettingThere).toEqual({
      place: {value: "Seaface Steps", note: "Bandra West"},
      note: "Meet by the orange club flag at the north end of the promenade. Bag drop opens at 5:45.",
      mapsHref: "https://www.google.com/maps/search/?api=1&query=19.0668%2C72.8231",
      map: {latitude: 19.0668, longitude: 72.8231, alt: "Map of Seaface Steps, Bandra West"},
    });
    expect(full.goodToKnow.map((item) => item.key)).toEqual(["included", "bring", "accessibility", "cancellation"]);
    expect(full.goodToKnow[3].body).toBe("Full refund if you cancel at least 24 hours before the start.");
    expect(full.going).toBe(27);
    expect(full.reviews.map((review) => [review.name, review.meta, review.verified, review.reply])).toEqual([
      ["Ananya K.", "Nov 2026", true, undefined],
      ["Nikhil J.", "Oct 2026", true, "Pooja replied: Thanks Nikhil. We've added a 7:00 per km group from this Sunday."],
    ]);
    expect(full.more.map((event) => [event.date, event.detail, event.price, event.soldOn])).toEqual([
      [{month: "Nov", day: "29"}, "Sun, 6:30 AM · Bandra West", "Free", null],
      [{month: "Dec", day: "5"}, "Sat, 5:30 PM · Worli Sea Face", "₹799", "Tickets on Luma"],
      [{month: "Dec", day: "9"}, "Wed, 7:00 PM · Bandra West", "Free", null],
    ]);
    expect(full.booking).toEqual({kind: "catch", eventId: "salt-air-15k-training"});
  });

  it("says a cancelled event is off, without refund terms", () => {
    const called = view(cancelledEventPage);
    expect(called.status).toEqual({kind: "cancelled", title: "This event is cancelled", body: "The organizer called it off."});
    expect(called.title).toBe("Half-marathon training: 15K");
    expect(called.goodToKnow.map((item) => item.key)).toEqual(["included", "bring", "accessibility"]);
    expect(called.more).toHaveLength(3);
  });

  it("says an event is over once it has ended, not before", () => {
    const at = (iso: string) => buildEventPageView(fullEventPage, Date.parse(iso)).status?.kind ?? null;
    expect(at("2026-11-22T02:59:00.000Z")).toBeNull();
    expect(at("2026-11-22T03:01:00.000Z")).toBe("ended");
  });

  it("never lists the event under its organizer's other events", () => {
    const [first, ...rest] = fullEventPage.moreEvents;
    const page = {...fullEventPage, moreEvents: [{...first, eventId: fullEventPage.eventId, path: fullEventPage.path}, ...rest]};
    expect(view(page).more.map((event) => event.title)).toEqual(["Sunset Run & Social", "Wednesday Tempo 6K"]);
  });

  it("closes every optional section when each field is absent", () => {
    const bare = view(bareEventPage);
    expect([bare.photo, bare.plan, bare.going, bare.welcome]).toEqual([null, null, null, null]);
    expect([bare.goodToKnow, bare.reviews]).toEqual([[], []]);
    expect(bare.gettingThere).toEqual({place: {value: "Bandra West", note: "Mumbai"}, note: null,
      mapsHref: "https://www.google.com/maps/search/?api=1&query=Bandra+West%2C+Mumbai", map: null});
    expect(bare.where).toEqual({value: "Bandra West", note: "Mumbai"});
    // Title, time, place, price, description, the organizer and more events always stay.
    expect(bare.title).toBe("Half-marathon training: 15K");
    expect(bare.description).toHaveLength(1);
    expect(bare.more).toHaveLength(3);
  });

  it.each(optionalEventFields)("drops only its own section when %s is absent", (field) => {
    const full = view(fullEventPage);
    const without = view(eventPageWithout([field]));
    const changed = (Object.keys(full) as (keyof typeof full)[])
      .filter((key) => JSON.stringify(full[key]) !== JSON.stringify(without[key]));
    const expected: Record<typeof field, string[]> = {
      photo: ["photo"], moments: ["welcome"], itinerary: ["plan"], map: ["where", "gettingThere", "calendar"], included: ["goodToKnow"],
      bring: ["goodToKnow"], accessibility: ["goodToKnow"], // The booking card repeats the refund rule beside its button.
      cancellation: ["goodToKnow", "terms"], capacity: ["going", "price"],
      reviews: ["reviews"],
    };
    expect(changed).toEqual(expected[field]);
  });

  it("completes an imported event from its five fields", () => {
    const imported = view(importedEventPage);
    expect([imported.kicker, imported.photo]).toEqual(["Social run", null]);
    expect(imported.when).toEqual({value: "Sat 5 Dec", note: "5:30 PM"});
    expect(imported.where).toEqual({value: "Worli Sea Face", note: "Mumbai"});
    expect(imported.price).toEqual({label: "₹799", places: null, when: "Sat 5 Dec, 5:30 PM"});
    expect(imported.gettingThere.note).toBe("The exact meeting point is on the Luma page.");
    expect([imported.welcome, imported.plan, imported.going, imported.goodToKnow]).toEqual([null, null, null, []]);
    expect(imported.reviewsNote).toMatch(/^Reviews marked Unverified/u);
    expect(imported.reviews.every((review) => !review.verified)).toBe(true);
    expect(imported.booking).toEqual({kind: "external", url: "https://lu.ma/salt-air-sunset-run-social", label: "Luma"});
  });

  it("falls back to the published date when the event has no usable time zone", () => {
    const page = eventPageWithout(["photo"]);
    const event = {...page.item.event, timezone: "Not/AZone"};
    const unzoned = view({...page, item: {...page.item, event} as EventPageData["item"]});
    expect(unzoned.when).toEqual({value: "Sun, 22 Nov 2026, 5:45 AM-8:30 AM"});
    expect(unzoned.plan?.title).toBe("The plan");
    expect(unzoned.plan?.steps.map((step) => step.marker)).toEqual(["Start", "+15 min", "+25 min", "+125 min"]);
    expect(unzoned.more[0]).toMatchObject({date: null, detail: "Sun, 29 Nov 2026, 6:30 AM-7:45 AM · Bandra West"});
  });

  it("states a full event and an overnight end", () => {
    const event = {...fullEventPage.item.event, endTime: "2026-11-22T19:30:00.000Z"};
    const full = view({...fullEventPage, item: {...fullEventPage.item, event} as EventPageData["item"],
      capacity: {...fullEventPage.capacity, state: "full", spotsLeft: 0, bookedCount: 40, waitlistAvailable: true}});
    expect([full.going, full.price.places]).toEqual([40, "Full"]);
    expect(full.when.note).toBe("5:45 AM to Mon 23 Nov, 1:00 AM");
  });

  it("says how to join an event with admission requirements", () => {
    const event = {...fullEventPage.item.event, admissionLabels: ["approval", "membership"]} as const;
    const page = view({...fullEventPage, item: {...fullEventPage.item, event} as EventPageData["item"]});
    expect(page.goodToKnow.at(-1)).toEqual({key: "joining", label: "How to join",
      body: "The organizer reviews requests before confirming places. This event is for the organizer’s members."});
  });

  it("shows no welcome without a participation declaration, and no free event's cancellation terms", () => {
    const event = {...fullEventPage.item.event, cancellationPolicy: "notApplicable",
      catchExperienceActivities: undefined} as const;
    const page = view({...fullEventPage, item: {...fullEventPage.item, event} as EventPageData["item"]});
    expect(page.welcome).toBeNull();
    expect(page.goodToKnow.map((item) => item.key)).not.toContain("cancellation");
  });

  it.each([
    ["dinner", "You won’t be sitting alone."], ["pubQuiz", "You won’t be sitting alone."], ["socialRun", "You won’t be running alone."],
    ["pickleball", "You won’t be playing alone."], ["barCrawl", "You won’t be on your own."], ["yoga", "You won’t be on your own."],
  ])("welcomes someone coming alone to %s in its own words", (activityKind, heading) => {
    const event = {...fullEventPage.item.event, activityKind};
    expect(view({...fullEventPage, item: {...fullEventPage.item, event} as EventPageData["item"]}).welcome?.heading).toBe(heading);
  });

  it("leads with the first paragraph of a longer description", () => {
    const event = {...fullEventPage.item.event, summary: "One.\n\n Two.\nStill two.\n \n"};
    expect(view({...fullEventPage, item: {...fullEventPage.item, event} as EventPageData["item"]}).description).toEqual(["One.", "Two.\nStill two."]);
  });

  it("offers Follow on the organizer's page, and counts followers only once there are enough", () => {
    const followed = (followerCount: number) => view({...fullEventPage, organizer: {...fullEventPage.organizer, followerCount}}).follow;
    expect(followed(1284)).toEqual({href: "/organizers/mumbai/salt-air-run-club/#follow", label: "Follow Salt Air Run Club", followers: "1,284 followers"});
    expect(followed(24).followers).toBeNull();
  });

  it("honors the host's guest settings: hidden guest list, hidden price, tickets sold elsewhere", () => {
    const withSettings = (settings: Record<string, unknown>) => {
      const event = {...fullEventPage.item.event, ...settings};
      return view({...fullEventPage, item: {...fullEventPage.item, event} as EventPageData["item"]});
    };
    expect(withSettings({showGuestList: false}).going).toBeNull();
    expect(withSettings({priceHidden: true}).price).toEqual({label: "Price when booking opens", when: "Sun 22 Nov, 5:45 AM", places: "13 places left"});
    const elsewhere = withSettings({externalBooking: {provider: "luma", url: "https://lu.ma/salt-air"}});
    expect(elsewhere.booking).toEqual({kind: "external", url: "https://lu.ma/salt-air", label: "Luma"});
    expect(elsewhere.price.unit).toBeUndefined();
    // Nobody here counts tickets sold elsewhere.
    expect(elsewhere.price.places).toBeNull();
  });

  it("says an early-bird price goes up, only while it can", () => {
    const price = (settings: Record<string, unknown>) => {
      const event = {...fullEventPage.item.event, ...settings};
      return view({...fullEventPage, item: {...fullEventPage.item, event} as EventPageData["item"]}).price;
    };
    expect(price({priceRises: true}).note).toBe("The price goes up as places fill.");
    expect(price({}).note).toBeUndefined();
    // Nobody here sets the price of tickets sold elsewhere.
    expect(price({priceRises: true, externalBooking: {provider: "luma", url: "https://lu.ma/salt-air"}}).note).toBeUndefined();
  });
});

describe("booking terms", () => {
  const catchPage = (event: object, capacity: object = {}) => ({...fullEventPage, capacity: {...fullEventPage.capacity, ...capacity},
    item: {...fullEventPage.item, event: {...fullEventPage.item.event, ...event}}}) as EventPageData;

  it("offers no more places than are left", () => {
    expect(view(catchPage({}, {spotsLeft: 2})).terms?.sale?.maxPlaces).toBe(2);
  });

  it.each([
    ["a free event", {registrationMode: "free", amountPaise: 0}, {}],
    ["a hidden price", {priceHidden: true}, {}],
    ["an event that picks its guests", {admissionLabels: ["approval"]}, {}],
    ["a full event", {}, {state: "full", spotsLeft: 0}],
  ])("states no total for %s", (_name, event, capacity) => {
    expect(view(catchPage(event, capacity)).terms?.sale).toBeNull();
  });

  it("states none for an event sold elsewhere, and no refund once called off", () => {
    expect(view(importedEventPage).terms).toBeNull();
    expect(view(cancelledEventPage).terms?.refund).toBeNull();
  });
});
