import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {validateEventPublicPageDocument} from
  "../../../platform/generated/validators/eventPublicPageDocument";
import {validateOrganizerPublicPageDocument} from
  "../../../platform/generated/validators/organizerPublicPageDocument";
import {
  buildOrganizerScope,
  contentHash,
  recommendationCard,
  type EventPage,
  type OrganizerPage,
  type OrganizerScopeSources,
} from "./pageModel";
import {contractValidPages} from "./rebuild";
import {
  FixtureTimestamp,
  parityCase,
  parityInputs,
  type ParityCase,
} from "./publicPageTestFixtures";

const inputs = parityInputs();
const everyVariant = "unclaimed organizer with every event and review variant";

function newestFirst(parity: ParityCase) {
  const millis = (doc: {data: Record<string, unknown>}) =>
    (doc.data.createdAt as FixtureTimestamp | undefined)?.toMillis() ?? 0;
  return [...parity.reviews].sort((a, b) => millis(b) - millis(a));
}

function sources(
  parity: ParityCase, overrides: Partial<OrganizerScopeSources> = {}
): OrganizerScopeSources {
  return {
    organizerId: parity.organizer.id,
    organizer: parity.organizer,
    pathConflict: false,
    catchEvents: parity.catchEvents,
    externalEvents: parity.externalEvents,
    ambiguousEventIds: new Set(),
    reviews: newestFirst(parity),
    reviewCounts: {count: 4, verifiedCount: 2, verifiedAverage: 4.5,
      distribution: {"1": 0, "2": 0, "3": 1, "4": 1, "5": 2}},
    recommendationCandidates: [],
    liveMarkets: new Set(inputs.liveMarkets),
    now: inputs.now,
    ...overrides,
  };
}

const stored = (page: OrganizerPage | EventPage) => ({...page,
  builtAt: {_seconds: Math.floor(inputs.now / 1000), _nanoseconds: 0},
  contentHash: contentHash(page)});

function built(overrides: Partial<OrganizerScopeSources> = {}) {
  const pages = buildOrganizerScope(sources(parityCase(everyVariant),
    overrides));
  assert(pages.organizerPage);
  return {organizerPage: pages.organizerPage, eventPages: pages.eventPages};
}

test("published pages validate and carry no private or dating fields",
  () => {
    const {organizerPage, eventPages} = built();
    assert.equal(validateOrganizerPublicPageDocument(stored(organizerPage)),
      true, JSON.stringify(validateOrganizerPublicPageDocument.errors));
    assert(eventPages.length > 0);
    for (const page of eventPages) {
      assert.equal(validateEventPublicPageDocument(stored(page)), true,
        `${page.eventId} ${
          JSON.stringify(validateEventPublicPageDocument.errors)}`);
    }
    const serialized = JSON.stringify([organizerPage, eventPages]);
    for (const secret of ["race.course@example.test", "+918800000001",
      "ownerUserId", "hostUserId", "reviewerUserId", "genderCounts",
      "cohortCounts", "balanced", "rotations", "singlesMixer",
      "Singles mixer", "mutualMatchCount", "scorecard"]) {
      assert(!serialized.includes(secret), secret);
    }
    const mixer = organizerPage.upcomingEvents
      .find((item) => item.eventId === "mixer-restricted");
    assert.equal(mixer?.event.activityKind, "openActivity");
    assert.equal(mixer?.event.title, "Hosted event");
    const open = organizerPage.upcomingEvents
      .find((item) => item.eventId === "open-upcoming");
    assert(open?.source === "catch");
    assert.deepEqual(open.event.catchExperienceActivities, ["introductions"]);
  });

test("organizer pages list every source in time order with booking targets",
  () => {
    const {organizerPage} = built();
    assert.deepEqual(organizerPage.upcomingEvents.map((item) => item.eventId),
      ["legacy-club-only", "open-upcoming", "mixer-restricted"]);
    assert.deepEqual(organizerPage.pastMoments.map((item) => item.eventId),
      ["paid-past", "ext-public"]);
    const open = organizerPage.upcomingEvents[1];
    assert.deepEqual(open.booking, {kind: "catch",
      path: "/events/open-upcoming/", registrationAccess: "open",
      spotsLeft: 8});
    const external = organizerPage.pastMoments[1];
    assert.equal(external.source, "external");
    assert.equal(external.booking.kind, "external");
    assert.match(String(
      (external.booking as {url: string}).url), /^https:\/\//u);
    assert.deepEqual(organizerPage.links, []);
    assert.equal(organizerPage.followerCount, 7);
    assert.deepEqual(organizerPage.claim, {state: "unclaimed",
      claimable: true, href: "/organizers/next-proof/#claim",
      label: "Claim this listing"});
    assert.deepEqual(organizerPage.listing.catchEvents, []);
    assert.deepEqual(organizerPage.listing.reviews, []);
  });

test("pages carry the resolved women-led label, never its audit fields",
  () => {
    const parity = parityCase(everyVariant);
    const setAt = Timestamp.fromMillis(inputs.now);
    const declaration = (value: boolean | null, lockedByAdmin = false) => ({
      value, setByUid: "host-secret-uid",
      setByRole: lockedByAdmin ? "admin" : "owner", setAt, lockedByAdmin});
    const organizer = {...parity.organizer,
      data: {...parity.organizer.data, womenLed: declaration(true)}};
    const catchEvents = parity.catchEvents.map((doc) =>
      doc.id === "open-upcoming" ?
        {...doc, data: {...doc.data, womenLed: declaration(false)}} : doc);
    const {organizerPage, eventPages} = built({organizer, catchEvents});
    assert.equal(organizerPage.womenLed, true);
    const byId = Object.fromEntries([...organizerPage.upcomingEvents,
      ...organizerPage.pastMoments].map((item) => [item.eventId,
      item.womenLed]));
    assert.deepEqual(byId, {"legacy-club-only": true, "open-upcoming": false,
      "mixer-restricted": true, "paid-past": true, "ext-public": true});
    const page = eventPages.find((item) => item.eventId === "open-upcoming");
    assert(page);
    assert.equal(page.item.womenLed, false);
    assert.equal(page.organizer.womenLed, true);
    assert.deepEqual(page.moreEvents.map((card) => card.womenLed),
      [true, true]);
    assert.equal(validateOrganizerPublicPageDocument(stored(organizerPage)),
      true, JSON.stringify(validateOrganizerPublicPageDocument.errors));
    for (const eventPage of eventPages) {
      assert.equal(validateEventPublicPageDocument(stored(eventPage)), true,
        JSON.stringify(validateEventPublicPageDocument.errors));
    }
    assert(!JSON.stringify([organizerPage, eventPages])
      .includes("host-secret-uid"));

    // An admin lock on the organizer clears every plan's label.
    const lockedPages = built({catchEvents: parity.catchEvents.map((doc) =>
      ({...doc, data: {...doc.data, womenLed: declaration(true)}})),
    organizer: {...parity.organizer, data: {...parity.organizer.data,
      womenLed: declaration(false, true)}}});
    assert.equal(lockedPages.organizerPage.womenLed, false);
    assert([...lockedPages.organizerPage.upcomingEvents,
      ...lockedPages.organizerPage.pastMoments]
      .every((item) => item.womenLed === false));

    // Undeclared organizers publish false, not an absent label.
    const plain = built();
    assert.equal(plain.organizerPage.womenLed, false);
    assert(plain.organizerPage.upcomingEvents
      .every((item) => item.womenLed === false));
  });

test("a page an owner answers for carries their logo and approved photos",
  () => {
    const parity = parityCase("owner-created organizer in another live market");
    const picture = (name: string, position: number, extra = {}) => ({
      id: name, url: `https://media.example.test/${name}.jpg`,
      thumbnailUrl: `https://media.example.test/${name}-small.jpg`,
      storagePath: `organizers/private/${name}.jpg`,
      thumbnailStoragePath: null, position,
      createdAt: new FixtureTimestamp(1, 0),
      updatedAt: new FixtureTimestamp(1, 0), ...extra});
    const pagesFor = (data: Record<string, unknown>,
      base: ParityCase = parity) => buildOrganizerScope(sources(base,
      {organizer: {...base.organizer, data: {...base.organizer.data,
        ...data}}}));
    const media = {logoPhoto: picture("logo", 0), organizerPhotos: [
      picture("second", 1, {thumbnailUrl: null}), picture("first", 0),
      picture("waiting", 2, {moderation: {status: "pending"}}),
      picture("refused", 3, {moderation: {status: "rejected"}}),
      picture("approved", 4, {moderation: {status: "approved"}}),
    ]};
    const {organizerPage} = pagesFor(media);
    assert(organizerPage);
    const logo = "https://media.example.test/logo-small.jpg";
    assert.equal(organizerPage.identity.logo.imageUrl, logo);
    assert.equal(organizerPage.listing.logo.imageUrl, logo);
    assert.deepEqual(organizerPage.identity.photos, [
      {url: "https://media.example.test/first.jpg",
        thumbnailUrl: "https://media.example.test/first-small.jpg"},
      {url: "https://media.example.test/second.jpg", thumbnailUrl: null},
      {url: "https://media.example.test/approved.jpg",
        thumbnailUrl: "https://media.example.test/approved-small.jpg"},
    ]);
    assert(!JSON.stringify(organizerPage).includes("organizers/private"));
    assert.equal(validateOrganizerPublicPageDocument(stored(organizerPage)),
      true, JSON.stringify(validateOrganizerPublicPageDocument.errors));

    // Without pictures the page holds neither field, as the contract asks.
    const plain = pagesFor({logoPhoto: null, organizerPhotos: []})
      .organizerPage;
    assert(plain);
    assert(!("photos" in plain.identity));
    assert(!("imageUrl" in plain.identity.logo));

    // The same pictures on an unclaimed page stay off it.
    const unclaimed = pagesFor(media, parityCase(everyVariant)).organizerPage;
    assert(unclaimed);
    assert(!("photos" in unclaimed.identity));
    assert(!("imageUrl" in unclaimed.identity.logo));
  });

test("reviews carry their verification state and a verified-only rating",
  () => {
    const {organizerPage} = built();
    assert.deepEqual(organizerPage.latestReviews.map((review) =>
      [review.id, review.verificationStatus]), [
      ["review-verified", "verified"],
      ["review-public", "unverified"],
      ["review-anonymous", "verified"],
    ]);
    assert.deepEqual(organizerPage.reviewSummary, {readState: "enabled",
      rating: 4.5, count: 4, verifiedCount: 2,
      distribution: {"1": 0, "2": 0, "3": 1, "4": 1, "5": 2}});
    const noRating = built({reviewCounts: {count: 1, verifiedCount: 0,
      verifiedAverage: null,
      distribution: {"1": 0, "2": 0, "3": 0, "4": 1, "5": 0}}});
    assert.equal(noRating.organizerPage.reviewSummary.rating, null);
  });

test("event pages hold capacity, two reviews and three more events", () => {
  const {eventPages} = built();
  const page = eventPages.find((item) => item.eventId === "open-upcoming");
  assert(page);
  assert.deepEqual(page.capacity, {state: "open", capacityLimit: 12,
    bookedCount: 4, waitlistedCount: 0, spotsLeft: 8,
    waitlistAvailable: true});
  assert.deepEqual(page.reviews.map((review) => review.id),
    ["review-verified", "review-public"]);
  assert.deepEqual(page.moreEvents.map((card) => card.eventId),
    ["legacy-club-only", "mixer-restricted"]);
  assert.equal(page.organizer.upcomingEventCount, 3);
  assert.equal(page.organizer.rating, 4.5);
  // Today's event page reads organizer-wide and event reviews.
  assert.deepEqual(page.listing.reviews.map((review) => review.id),
    ["review-verified", "review-public", "review-anonymous"]);
  const external = eventPages.find((item) => item.eventId === "ext-public");
  assert.deepEqual(external?.capacity, {state: "external",
    capacityLimit: null, bookedCount: null, waitlistedCount: null,
    spotsLeft: null, waitlistAvailable: false});
});

test("withheld organizers build no pages", () => {
  for (const name of ["suppressed claim", "draft page", "removed page",
    "market not live", "synthetic organizer", "archived organizer",
    "contract-invalid document"]) {
    const pages = buildOrganizerScope(sources(parityCase(name)));
    assert.equal(pages.organizerPage, null, name);
    assert.deepEqual(pages.eventPages, [], name);
  }
  const missing = buildOrganizerScope(sources(parityCase(everyVariant),
    {organizer: null}));
  assert.equal(missing.organizerPage, null);
  const shared = buildOrganizerScope(sources(parityCase(everyVariant),
    {pathConflict: true}));
  assert.equal(shared.organizerPage, null);
  assert.deepEqual(shared.eventPages, []);
});

test("withdrawn events leave both pages; ambiguous ids lose the event page",
  () => {
    const parity = parityCase(everyVariant);
    const withdrawn = parity.catchEvents.map((doc) =>
      doc.id === "open-upcoming" ?
        {...doc, data: {...doc.data, publicationState: "unpublished"}} : doc);
    const {organizerPage, eventPages} = built({catchEvents: withdrawn,
      ambiguousEventIds: new Set(["ext-public"])});
    const listed = [...organizerPage.upcomingEvents,
      ...organizerPage.pastMoments].map((item) => item.eventId);
    assert(!listed.includes("open-upcoming"));
    assert(listed.includes("ext-public"));
    const pages = eventPages.map((page) => page.eventId);
    assert(!pages.includes("open-upcoming"));
    assert(!pages.includes("ext-public"));
    assert(!pages.includes("draft-event"));
  });

test("a cancelled event keeps a page that says so and leaves every list",
  () => {
    const parity = parityCase(everyVariant);
    const cancel = (data: Record<string, unknown>) =>
      buildOrganizerScope(sources(parity, {catchEvents: parity.catchEvents
        .map((doc) => doc.id === "open-upcoming" ?
          {...doc, data: {...doc.data, status: "cancelled", ...data}} : doc)}));
    const {organizerPage, eventPages} = cancel({});
    assert(organizerPage);
    const listed = [...organizerPage.upcomingEvents,
      ...organizerPage.pastMoments].map((item) => item.eventId);
    assert(!listed.includes("open-upcoming"));
    const page = eventPages.find((item) => item.eventId === "open-upcoming");
    assert(page);
    assert.equal(page.cancelled, true);
    assert.equal(page.item.event.title, "Sunrise Social 5K");
    assert.equal(page.organizer.upcomingEventCount,
      organizerPage.upcomingEvents.length);
    assert.equal(validateEventPublicPageDocument(stored(page)), true,
      JSON.stringify(validateEventPublicPageDocument.errors));
    for (const other of eventPages) {
      assert(other.moreEvents.every((card) =>
        card.eventId !== "open-upcoming"));
      if (other !== page && other.eventId !== "cancelled-event") {
        assert(!("cancelled" in other));
      }
    }
    // Calling off an event nobody could see gives it no page.
    for (const data of [{publicationState: "private"}, {synthetic: true}]) {
      assert(cancel(data).eventPages.every((item) =>
        item.eventId !== "open-upcoming"));
    }
  });

test("an organizer's area, handle and main activity reach their page", () => {
  const owned = parityCase("owner-created organizer in another live market");
  const identity = (base: ParityCase, data: Record<string, unknown> = {},
    overrides: Partial<OrganizerScopeSources> = {}) => {
    const {organizerPage} = buildOrganizerScope(sources(base, {
      organizer: {...base.organizer, data: {...base.organizer.data, ...data}},
      ...overrides}));
    assert(organizerPage);
    assert.equal(validateOrganizerPublicPageDocument(stored(organizerPage)),
      true, JSON.stringify(validateOrganizerPublicPageDocument.errors));
    return organizerPage.identity;
  };
  assert.equal(identity(owned).area, "Race Course Road");
  assert.equal(identity(owned).instagramHandle, "racecourseevents");
  // Intake found the unclaimed page's handle; its owner has not given it.
  const unclaimed = parityCase(everyVariant);
  assert.equal(identity(unclaimed).area, "Race Course Road");
  assert(!("instagramHandle" in identity(unclaimed)));
  const bare = identity(owned, {area: " mumbai ",
    instagramHandle: "https://example.test/not-a-handle"},
  {catchEvents: [], externalEvents: []});
  assert(!("area" in bare));
  assert(!("instagramHandle" in bare));
  assert(!("activityKind" in bare));

  const kinds = built().organizerPage;
  assert(kinds);
  const shown = [...kinds.upcomingEvents, ...kinds.pastMoments]
    .map((item) => item.event.activityKind);
  const most = Math.max(...shown.map((kind) =>
    shown.filter((other) => other === kind).length));
  assert.equal(shown.filter((kind) =>
    kind === kinds.identity.activityKind).length, most);
});

test("a price that moves with demand says where it starts", () => {
  const parity = parityCase(everyVariant);
  const label = (rules: unknown[], price: number) => {
    const pages = built({catchEvents: parity.catchEvents.map((doc) =>
      doc.id === "open-upcoming" ? {...doc, data: {...doc.data,
        priceInPaise: price, publicRegistrationEnabled: false, eventPolicy: {
          ...(doc.data.eventPolicy as object), pricing: {
            basePriceInPaise: price, demandPricingRules: rules}}}} : doc)});
    return pages.eventPages.find((page) => page.eventId === "open-upcoming")
      ?.item.event.priceLabel;
  };
  assert.equal(label([], 49900), "₹499");
  assert.equal(label([{stepInPaise: 5000}], 49900), "From ₹499");
  assert.equal(label([{stepInPaise: 5000}], 0), "Free");
});

test("an early-bird event shows what the next guest pays", () => {
  const parity = parityCase(everyVariant);
  const shown = (bookedCount: number, change: object = {}) => {
    const pages = built({catchEvents: parity.catchEvents.map((doc) =>
      doc.id === "open-upcoming" ? {...doc, data: {...doc.data,
        priceInPaise: 50000, capacityLimit: 20, bookedCount,
        publicRegistrationEnabled: true, publicRegistrationMode: "paid",
        eventPolicy: {...(doc.data.eventPolicy as object), pricing: {
          basePriceInPaise: 50000, fillPricing: {stepInPaise: 10000,
            maxIncreaseInPaise: 20000, placesPerStep: 5}}},
        ...change}} : doc)});
    const event = pages.eventPages.find((page) =>
      page.eventId === "open-upcoming")?.item.event;
    assert(event && "amountPaise" in event);
    // The host's numbers stay off the page.
    assert(!JSON.stringify(event).includes("fillPricing"));
    return [event.amountPaise, event.priceLabel, event.priceRises,
      event.registrationMode];
  };
  assert.deepEqual(shown(4), [50000, "₹500", true, "paid"]);
  assert.deepEqual(shown(5), [60000, "₹600", true, "paid"]);
  // At its highest the price no longer goes up.
  assert.deepEqual(shown(10), [70000, "₹700", undefined, "paid"]);
  assert.deepEqual(shown(5, {publicRegistrationEnabled: false,
    priceHiddenUntilBookingOpens: true}),
  [0, "Price when booking opens", undefined, "closed"]);
});

test("link-only events keep their page but leave every list", () => {
  const parity = parityCase(everyVariant);
  const linked = parity.catchEvents.map((doc) =>
    doc.id === "open-upcoming" ?
      {...doc, data: {...doc.data, listing: "link"}} : doc);
  const {organizerPage, eventPages} = built({catchEvents: linked});
  const listed = [...organizerPage.upcomingEvents,
    ...organizerPage.pastMoments].map((item) => item.eventId);
  assert(!listed.includes("open-upcoming"));
  const page = eventPages.find((item) => item.eventId === "open-upcoming");
  assert(page);
  assert(eventPages.every((item) => item.moreEvents
    .every((card) => card.eventId !== "open-upcoming")));
});

test("pages whose reviews are not readable show none", () => {
  const pages = buildOrganizerScope(sources(
    parityCase("noindex page stays readable")));
  assert(pages.organizerPage);
  assert.deepEqual(pages.organizerPage.latestReviews, []);
  assert.equal(pages.organizerPage.reviewSummary.readState, "disabled");
  assert.equal(pages.organizerPage.reviewSummary.count, 0);
  assert.equal(pages.organizerPage.listing.reviewReadState, undefined);
});

test("the recommendation rail shows three other recommendable organizers",
  () => {
    const owner = buildOrganizerScope(sources(
      parityCase("owner-created organizer in another live market")));
    assert(owner.organizerPage);
    assert.equal(owner.organizerPage.recommendable, true);
    assert.equal(owner.organizerPage.identity.verified, true);
    const card = recommendationCard(owner.organizerPage);
    assert.equal(card.reviewReadState, undefined);
    const others = ["a", "b", "c"].map((id) => ({...card, id}));
    const {organizerPage} = built({
      recommendationCandidates: [others[0], {...card, id: "next-proof"},
        others[1], others[2]],
    });
    assert.deepEqual(organizerPage.recommendedOrganizers.map((item) =>
      item.id), ["a", "b", "c"]);
    assert.equal(organizerPage.recommendable, false);
  });

test("content hashes ignore key order and follow content", () => {
  assert.equal(contentHash({a: 1, b: [1, {c: 2, d: 3}]}),
    contentHash({b: [1, {d: 3, c: 2}], a: 1}));
  assert.notEqual(contentHash({a: 1}), contentHash({a: 2}));
});

test("a hidden price says so and never withholds the organizer's pages", () => {
  const parity = parityCase("owner-created organizer in another live market");
  const pages = buildOrganizerScope(sources(parity));
  assert(pages.organizerPage);
  const hidden = pages.organizerPage.upcomingEvents.filter((item) =>
    item.source === "catch" && item.event.priceHidden);
  assert(hidden.length > 0);
  for (const item of hidden) {
    assert.equal(item.event.priceLabel, "Price when booking opens");
    // The price itself stays off the page.
    assert(item.source === "catch");
    assert.equal(item.event.amountPaise, 0);
  }
  const kept = contractValidPages(pages, Timestamp.fromMillis(inputs.now));
  assert(kept.organizerPage);
  assert.equal(kept.eventPages.length, pages.eventPages.length);
  assert(pages.eventPages.length > 0);
});

test("a plan the host keeps from guests stays off every page", () => {
  const parity = parityCase("owner-created organizer in another live market");
  const planned = (settings: Record<string, unknown>) => {
    const scope = sources(parity);
    const pages = buildOrganizerScope({...scope,
      catchEvents: scope.catchEvents.map((doc) => ({...doc, data: {
        ...doc.data as Record<string, unknown>, ...settings,
        itinerary: [{id: "gather", kind: "gather", offsetMinutes: 0,
          title: "Gather at the gate"}]}}))});
    return pages.eventPages.filter((page) => page.item.source === "catch" &&
      page.item.event.itinerary).length;
  };
  assert(planned({}) > 0);
  assert(planned({planVisibleToGuests: true}) > 0);
  assert.equal(planned({planVisibleToGuests: false}), 0);
});

test("pages that break their contract are withheld before writing", () => {
  const {organizerPage, eventPages} = built();
  const builtAt = Timestamp.fromMillis(inputs.now);
  const valid = contractValidPages({organizerPage, eventPages}, builtAt);
  assert.equal(valid.organizerPage, organizerPage);
  assert.equal(valid.eventPages.length, eventPages.length);
  const brokenEvent = {...eventPages[0], moreEvents: [
    ...eventPages[0].moreEvents, ...eventPages[0].moreEvents,
    ...eventPages[0].moreEvents]};
  assert.equal(contractValidPages({organizerPage,
    eventPages: [brokenEvent, ...eventPages.slice(1)]}, builtAt)
    .eventPages.length, eventPages.length - 1);
  const brokenOrganizer = {...organizerPage,
    identity: {...organizerPage.identity, name: ""}};
  assert.deepEqual(contractValidPages({organizerPage: brokenOrganizer,
    eventPages}, builtAt), {organizerPage: null, eventPages: []});
});

test("the organizer's own web address is on the page only while it serves",
  () => {
    const {organizerPage} = built({servedHostname: "www.example-events.test"});
    assert.deepEqual(organizerPage.customDomain,
      {hostname: "www.example-events.test",
        origin: "https://www.example-events.test"});
    assert.equal(validateOrganizerPublicPageDocument(stored(organizerPage)),
      true, JSON.stringify(validateOrganizerPublicPageDocument.errors));
    assert.equal("customDomain" in built().organizerPage, false);
    assert.equal("customDomain" in
      built({servedHostname: null}).organizerPage, false);
  });
