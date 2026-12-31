import {describe, expect, it} from "vitest";
import {brand} from "@catch/brand";
import {organizerPageCopy as copy, unclaimedListingCopy} from "../../../content/organizerPage";
import {
  claimedOrganizerPage,
  emptyCalendarOrganizerPage,
  generatedOrganizerPage,
  noReviewsOrganizerPage,
  organizerPageReadAt,
} from "../../../stories/fixtures/organizerPages";
import type {OrganizerPageRecord} from "./organizerPage";
import {organizerPageKind, organizerPageView} from "./organizerPageView";

const view = (page: OrganizerPageRecord) => organizerPageView(page, organizerPageReadAt);

describe("organizerPageView", () => {
  it("tells a claimed page from one generated from public pages", () => {
    expect(organizerPageKind(claimedOrganizerPage)).toBe("claimed");
    expect(organizerPageKind(generatedOrganizerPage)).toBe("generated");
    expect(organizerPageKind({...generatedOrganizerPage, claim: {...generatedOrganizerPage.claim, state: "claimPending"}})).toBe("generated");
    expect(organizerPageKind({...generatedOrganizerPage, claim: {...generatedOrganizerPage.claim, state: "claimed"}})).toBe("claimed");
  });

  it("heads a claimed page with its verified seal, cover photo, own line and three stats, the rating paired with its count", () => {
    const {header} = view(claimedOrganizerPage);
    expect(header).toMatchObject({verified: true, monogram: "LL", accent: "coral",
      coverUrl: "/assets/events/social-run-music-hero-960.jpg", headline: claimedOrganizerPage.identity.headline});
    expect(header.kicker).toBe(`${claimedOrganizerPage.identity.category} · Bandra West, Mumbai`);
    expect(header.tag).toBeUndefined();
    expect(header.tagActions).toBeUndefined();
    expect(header.labels).toEqual([]);
    expect(header.stats.map((stat) => `${stat.value} ${stat.label}`)).toEqual([
      "4.8 from 120 reviews", "2,140 followers", "12 events hosted",
    ]);
  });

  it("dates each note in the order the page keeps them", () => {
    expect(view(claimedOrganizerPage).notes.map((note) => [note.pinned, note.when])).toEqual([[true, "12 Oct"], [false, "26 Oct"]]);
  });

  it("heads a generated page with its tag and who is waiting", () => {
    const {header} = view(generatedOrganizerPage);
    expect(header).toMatchObject({verified: false, coverUrl: null,
      tag: `Unclaimed · Not affiliated with ${brand.name}. Built from public pages.`});
    expect(header.kicker).toMatch(/ · Colaba, Mumbai$/u);
    // No verified review yet, so there is no rating: unverified reviews never make an average.
    expect(header.stats.map((stat) => [stat.value, stat.label])).toEqual([["38", copy.stats.waiting]]);
  });

  it("leaves out a headline that only repeats the name", () => {
    const {identity} = generatedOrganizerPage;
    const headed = (headline: string) => view({...generatedOrganizerPage, identity: {...identity, headline}}).header.headline;
    expect(headed(`${identity.name} in ${identity.city}`)).toBeNull();
    expect(headed("  ")).toBeNull();
    expect(headed("Easy miles by the harbor wall.")).toBe("Easy miles by the harbor wall.");
  });

  it("puts Claim and Report or remove beside a generated page's tag, the report carrying the organizer's id", () => {
    expect(unclaimedListingCopy.tag).toBe(`Unclaimed · Not affiliated with ${brand.name}. Built from public pages.`);
    const actions = view(generatedOrganizerPage).header.tagActions;
    expect(actions?.claim?.label).toBe("Claim this page");
    expect(actions?.claim?.href).toBe("/claim/harbour-line-run-club/");
    expect(actions?.report.label).toBe("Report or remove this listing");
    expect(actions?.report.href).toBe("/listings/request/?organizer=harbour-line-run-club");
    // While a claim is reviewed there is nothing to claim, but the listing can still be reported.
    const pending = view({...generatedOrganizerPage, claim: {...generatedOrganizerPage.claim, state: "claimPending"}}).header;
    expect(pending.tag).toBe(unclaimedListingCopy.tag);
    expect(pending.tagActions).toEqual({claim: null, report: expect.objectContaining({href: "/listings/request/?organizer=harbour-line-run-club"})});
    // An id is encoded into the address the request form reads.
    const odd = view({...generatedOrganizerPage, organizerId: "a b&c"});
    expect(odd.header.tagActions?.report.href).toBe("/listings/request/?organizer=a%20b%26c");
  });

  it("takes its place and color from the record when the record names them", () => {
    const {identity} = claimedOrganizerPage;
    const named = view({...claimedOrganizerPage, identity: {...identity, area: "Khar", city: "Mumbai", activityKind: "pubQuiz"}}).header;
    const own = view(claimedOrganizerPage).header;
    expect(named.kicker).toBe(`${identity.category} · Khar, Mumbai`);
    expect(named.accent).not.toEqual(own.accent);
    // An activity without a color of its own leaves the events to decide.
    const unknown = view({...claimedOrganizerPage, identity: {...identity, activityKind: "somethingNew"}}).header;
    expect(unknown.accent).toEqual(own.accent);
  });

  it("takes the color its category or formats describe when no event has one", () => {
    const {activityKind: _named, ...identity} = {...claimedOrganizerPage.identity, category: "Community", formats: [] as string[]};
    const accent = (over: Partial<typeof identity>, page: Partial<OrganizerPageRecord> = {}) =>
      view({...claimedOrganizerPage, upcomingEvents: [], pastMoments: [], ...page, identity: {...identity, ...over}}).header.accent;
    expect(accent({formats: ["Supper club"]})).toBe("pink");
    expect(accent({category: "Trivia nights"})).toBe("yellow");
    expect(accent({category: "Community", formats: ["Pickleball mornings"]})).toBe("mint");
    expect(accent({formats: ["Table tennis"]})).toBe("mint");
    expect(accent({category: "Progressive techno run club"})).toBe("coral");
    // Nothing named: the first color.
    expect(accent({})).toBe("coral");
    // Its events speak first.
    const court = claimedOrganizerPage.pastMoments.slice(0, 1).map((item) =>
      ({...item, event: {...item.event, activityKind: "pickleball"}}) as typeof item);
    expect(accent({formats: ["Supper club"]}, {pastMoments: court})).toBe("mint");
  });

  it("shows the women-led label only when the record is women-led", () => {
    expect(view({...claimedOrganizerPage, womenLed: true}).header.labels).toEqual(["Women-led"]);
    expect(view(claimedOrganizerPage).header.labels).toEqual([]);
  });

  it("labels a women-led event in the calendar only when the organizer's own label does not already say so", () => {
    const [first, ...rest] = claimedOrganizerPage.upcomingEvents;
    const page = {...claimedOrganizerPage, upcomingEvents: [{...first, womenLed: true}, ...rest]};
    expect(view(page).upcoming.map((row) => row.womenLed)).toEqual([true, false, false, false, false]);
    expect(view({...page, womenLed: true}).upcoming.some((row) => row.womenLed)).toBe(false);
  });

  it("counts imported past events as events hosted, as well as Catch ones", () => {
    const imported = generatedOrganizerPage.pastMoments;
    const page = {...claimedOrganizerPage, pastMoments: [...claimedOrganizerPage.pastMoments.slice(0, 2), ...imported]};
    expect(view(page).header.stats.at(-1)).toEqual({value: "6", label: copy.stats.hosted(2)});
    // The record keeps the latest 24, so a full list may stand for more.
    const many = Array.from({length: 24}, (_, index) => ({...imported[0], eventId: `past-${index}`}));
    expect(view({...claimedOrganizerPage, pastMoments: many}).header.stats.at(-1)).toEqual({value: "24+", label: copy.stats.hosted(2)});
    expect(view({...claimedOrganizerPage, pastMoments: many.slice(0, 1)}).header.stats.at(-1)).toEqual({value: "1", label: copy.stats.hosted(1)});
  });

  it("hides numbers that have no data behind them", () => {
    const quiet = view({...claimedOrganizerPage, followerCount: 0, pastMoments: [],
      reviewSummary: {...claimedOrganizerPage.reviewSummary, rating: null, verifiedCount: 0}});
    expect(quiet.header.stats).toEqual([]);
    expect(quiet.about.facts.map((fact) => fact.label)).not.toContain(copy.facts.turnout);
  });

  it("counts down to the next event and describes it wherever it is sold", () => {
    const next = view(claimedOrganizerPage).nextUp!;
    expect([next.label, next.title, next.when, next.meta, next.action, next.href]).toEqual([
      "Next up · in 2 days", "Sunday Social Run", "Sun 1 Nov, 6:30 AM · Lantern Lane jetty",
      "Free · 31 places left", copy.book, "/events/lantern-sun-1/",
    ]);
    expect(view(generatedOrganizerPage).nextUp).toMatchObject({
      soldOn: "Luma", meta: "Free · Register on Luma", action: "Get tickets", href: "https://luma.com/lantern-harbour-sun-1",
    });
    expect(view(emptyCalendarOrganizerPage).nextUp).toBeNull();
  });

  it("says once when the next event is full or closed", () => {
    const first = claimedOrganizerPage.upcomingEvents[0];
    if (first.source !== "catch") throw new Error("The first sample event is booked here.");
    const nextWith = (event: Partial<typeof first.event>, spotsLeft: number) => {
      const {action, meta} = view({...claimedOrganizerPage,
        upcomingEvents: [{...first, event: {...first.event, ...event}, booking: {...first.booking, spotsLeft}}]}).nextUp!;
      return [meta, action];
    };
    expect(nextWith({waitlistAvailable: false}, 0)).toEqual([`Free · ${copy.full}`, copy.details]);
    expect(nextWith({waitlistAvailable: true}, 0)).toEqual([`Free · ${copy.waitlist}`, copy.details]);
    expect(nextWith({registrationMode: "closed"}, 8)).toEqual(["Free", copy.details]);
  });

  it("lists the dates after the next one with their price or that they are full, and who sells them", () => {
    const {moreDates, upcoming} = view(claimedOrganizerPage);
    expect(upcoming).toHaveLength(5);
    expect(moreDates.map((row) => [row.date.weekday, row.date.day, row.date.month, row.title, row.status ?? row.price, row.soldOn])).toEqual([
      ["Wed", "4", "Nov", "Wednesday Tempo 6K", "Free", null],
      ["Sat", "14", "Nov", "Lantern Night: Sunset Edition", "₹799", "Luma"],
      ["Sun", "22", "Nov", "Half-marathon training: 15K", "₹299", null],
      ["Sun", "29", "Nov", "Sunday Social Run", "Free", null],
    ]);
    expect(upcoming[0].detail).toBe("6:30 AM · Lantern Lane jetty, Bandra West");
    expect(upcoming.map((row) => row.format)).toEqual(["run", "run", "run", "run", "run"]);
  });

  it("plays the first of their links that is one video, and lists the rest", () => {
    const video = (id: string, url: string) => ({id, label: id, subtitle: null, url, icon: null, pinned: false, showUntil: null});
    const links = [...claimedOrganizerPage.links, video("one", "https://youtu.be/abcdefghi_1"), video("two", "https://vimeo.com/123456789")];
    const page = view({...claimedOrganizerPage, links});
    expect(page.video).toMatchObject({host: "YouTube", link: {key: "one", analytics: {linkId: "one"}}, stillUrl: page.header.coverUrl});
    expect(page.links.map((link) => link.key)).not.toContain("one");
    expect(page.links.map((link) => link.key)).toContain("two");
    // A channel stays a link, and a page nobody has claimed only links out.
    expect(view(claimedOrganizerPage).video).toBeNull();
    expect(view({...generatedOrganizerPage, links}).video).toBeNull();
  });

  it("shows owner links pinned first and drops one past its date", () => {
    const links = view(claimedOrganizerPage).links;
    expect(links.map((link) => [link.title, link.icon, link.subtitle])).toEqual([
      ["Lantern Night · Sat 14 Nov", "event", "luma.com/lantern-night-14"],
      ["Join the WhatsApp community", "chat", "chat.whatsapp.com/lantern-lane"],
      ["Strava club", "route", "Every run, logged"],
      ["Club tees and caps", "pricing", "Ships across India"],
      ["Instagram", "photo", "instagram.com/lanternlaneruns"],
      ["YouTube", "play", "youtube.com/@lanternlaneruns"],
    ]);
    expect(links[1].analytics).toEqual({eventName: "linkClick", source: "organizer_page", linkId: "whatsapp"});
    const expired = organizerPageView(claimedOrganizerPage, Date.parse("2026-11-20T00:00:00Z")).links;
    expect(expired.map((link) => link.title)).not.toContain("Lantern Night · Sat 14 Nov");
  });

  it("adds the organizer's Instagram only when their links leave it out", () => {
    const identity = {...claimedOrganizerPage.identity, instagramHandle: "lanternlaneruns"};
    expect(view({...claimedOrganizerPage, identity}).links.filter((link) => link.title === "Instagram")).toHaveLength(1);
    const {links} = view({...claimedOrganizerPage, identity, links: claimedOrganizerPage.links.filter((link) => link.id === "strava")});
    expect(links.map((link) => [link.title, link.subtitle, link.href])).toEqual([
      ["Strava club", "Every run, logged", expect.any(String)],
      ["Instagram", "@lanternlaneruns", "https://www.instagram.com/lanternlaneruns/"],
    ]);
  });

  it("draws each owner link role with its icon", () => {
    const roles = ["community", "social", "tickets", "calendar", "shop", "partner", "video", "route", "website", "link"] as const;
    const page = {...claimedOrganizerPage, links: roles.map((icon) =>
      ({...claimedOrganizerPage.links[3], id: icon, url: `https://example.org/${icon}`, icon}))};
    expect(view(page).links.map((link) => link.icon)).toEqual(
      // A social profile whose address names no platform keeps the role's icon.
      ["chat", "photo", "ticket", "event", "pricing", "partner", "play", "route", "web", "link"]);
  });

  it("falls back to the public pages a listing came from, never its seeding notes", () => {
    const links = view(generatedOrganizerPage).links;
    expect(links.map((link) => [link.title, link.subtitle, link.icon, link.analytics])).toEqual([
      ["Luma calendar", "luma.com/harbour-line", "event", {eventName: "outboundClick", source: "source_eventPlatform"}],
      ["Instagram", "instagram.com/harbourlineruns", "photo", {eventName: "contactClick", source: "source_socialProfile"}],
    ]);
  });

  it("fills a claimed page's photos from past events, and shows none on a generated page", () => {
    // Lantern Night's photo is the cover until they add one, so it does not show again.
    expect(view(claimedOrganizerPage).photos.map((photo) => [photo.title, photo.caption])).toEqual([["Night 5K, September", "64 went"]]);
    expect(view(generatedOrganizerPage).photos).toEqual([]);
  });

  it("shows a photo once, however many events in a series use it", () => {
    const [latest, ...older] = claimedOrganizerPage.pastMoments;
    if (latest?.source !== "catch") throw new Error("The fixture's latest event is one of ours.");
    const using = (eventId: string, photoUrl: string) => ({...latest, eventId, event: {...latest.event, photoUrl}});
    const series = {...claimedOrganizerPage, upcomingEvents: [], pastMoments: [
      using("a", "https://media.example.test/cover.jpg"), using("b", "https://media.example.test/series.jpg"),
      using("c", "https://media.example.test/series.jpg"), using("d", "https://media.example.test/cover.jpg"),
      ...older.map((item) => ({...item, event: {...item.event, photoUrl: undefined}} as typeof item)),
    ]};
    expect(view(series).photos.map((photo) => photo.key)).toEqual(["photo-b"]);
  });

  describe("with the host's own logo and photos", () => {
    const photosOf = (count: number) => Array.from({length: count}, (_, index) => ({
      url: `https://media.example.test/photo-${index + 1}.jpg`,
      thumbnailUrl: index === 1 ? null : `https://media.example.test/photo-${index + 1}-small.jpg`,
    }));
    const pageWith = (count: number): OrganizerPageRecord => ({...claimedOrganizerPage, identity: {...claimedOrganizerPage.identity,
      logo: {...claimedOrganizerPage.identity.logo, imageUrl: "https://media.example.test/logo.jpg"}, photos: photosOf(count)}});

    it("shows the logo, and the first photo as the cover ahead of an event's photo", () => {
      expect(view(claimedOrganizerPage).header.logoUrl).toBeNull();
      const {header, photos} = view(pageWith(1));
      expect(header).toMatchObject({logoUrl: "https://media.example.test/logo.jpg", monogram: "LL",
        coverUrl: "https://media.example.test/photo-1.jpg", coverAlt: undefined});
      // One photo is the cover alone, so the section shows every event photo.
      expect(photos.map((photo) => photo.title)).toEqual(["Lantern Night, October", "Night 5K, September"]);
    });

    it("shows the other photos without captions", () => {
      expect(view(pageWith(4)).photos.slice(0, 3).map((photo) => [photo.imageUrl, photo.title ?? null, photo.imageAlt])).toEqual([
        ["https://media.example.test/photo-2.jpg", null, "Photo 2 from Lantern Lane Runners"],
        ["https://media.example.test/photo-3-small.jpg", null, "Photo 3 from Lantern Lane Runners"],
        ["https://media.example.test/photo-4-small.jpg", null, "Photo 4 from Lantern Lane Runners"],
      ]);
    });

    it("never drops a photo the host uploaded, however many there are", () => {
      for (const count of [2, 3, 5, 6, 7, 8, 12]) {
        const shown = view(pageWith(count)).photos.filter((photo) => photo.key.startsWith("host-photo-"));
        expect(shown).toHaveLength(count - 1);
      }
    });
  });

  it("marks reviews verified or unverified, with the organizer's reply", () => {
    const claimed = view(claimedOrganizerPage).reviews;
    expect(claimed.items.map((item) => [item.name, item.verified, item.meta, item.reply?.split(" ")[0] ?? null])).toEqual([
      ["Riya S.", true, "Sunday Social Run · Oct 2026", "Kabir"],
      ["Arjun M.", false, "Lantern Night · Sep 2026", null],
      ["Neha K.", true, "Sunday Social Run · Sep 2026", "Meera"],
    ]);
    expect(claimed.note).toBe(`Reviews marked Unverified weren’t booked on ${brand.name}.`);
    const verifiedOnly = claimedOrganizerPage.latestReviews.filter((review) => review.verificationStatus === "verified");
    expect(view({...claimedOrganizerPage, latestReviews: verifiedOnly}).reviews.note).toBeNull();
    expect(claimed.writable).toBe(false);
    // Anyone can review an unclaimed page once one of its events has passed, marked Unverified.
    expect(view(generatedOrganizerPage).reviews.writable).toBe(true);
    expect(view({...generatedOrganizerPage, pastMoments: []}).reviews.writable).toBe(false);
    const disabled = view({...generatedOrganizerPage, reviewSummary: {...generatedOrganizerPage.reviewSummary, readState: "disabled"}});
    expect(disabled.reviews).toMatchObject({writable: false, items: []});
    expect(view(noReviewsOrganizerPage).reviews).toMatchObject({readable: true, items: [], note: null});
  });

  it("lists what they do, their own facts and what their events are usually like, never intake notes", () => {
    const {about} = view(claimedOrganizerPage);
    expect(about.facts[0]).toEqual({label: copy.facts.formats, value: "Social runs, Tempo runs, Lantern Night, Half-marathon training"});
    expect(about.host).toEqual({name: "Kabir Rao", role: "Founder · pace lead", initials: "KR"});
    const generated = view(generatedOrganizerPage).about.facts;
    expect(generated.slice(1)).toEqual([
      expect.objectContaining({value: "Harbour walk, Colaba"}),
      {label: copy.facts.when, value: "Mostly Sundays, 6:30 AM"},
      {label: copy.facts.price, value: "Free to ₹799, most are free"},
    ]);
  });

  it("offers the claim on a generated page only", () => {
    expect(view(claimedOrganizerPage).claim).toBeNull();
    expect(view(generatedOrganizerPage).claim).toEqual({href: "/claim/harbour-line-run-club/", pending: false});
    expect(JSON.stringify(unclaimedListingCopy.claim)).not.toMatch(/already working for you|Pixel|Analytics/u);
    const anchored = view({...generatedOrganizerPage, claim: {...generatedOrganizerPage.claim, href: "/organizers/harbour-line-run-club/#claim"}});
    expect(anchored.claim?.href).toBe("/claim/?listing=harbour-line-run-club");
    const pending = view({...generatedOrganizerPage, claim: {...generatedOrganizerPage.claim, state: "claimPending"}}).claim;
    expect(pending).toEqual({href: null, pending: true});
    // With no way to claim it, the page does not invite one.
    expect(view({...generatedOrganizerPage, claim: {...generatedOrganizerPage.claim, claimable: false}}).claim).toBeNull();
  });

  it("signs a claimed page off as made with Catch, with its report, and a generated one with where it came from", () => {
    expect(view(claimedOrganizerPage).credits).toEqual({line: `Made with ${brand.name}`, actions: [
      {label: copy.credits.makeOne, href: "/host/", tone: "accent"},
      {label: unclaimedListingCopy.reportActionLabel, href: `/listings/request/?organizer=${claimedOrganizerPage.organizerId}`, tone: "neutral"},
    ]});
    // The report is beside a generated page's tag, once.
    expect(view(generatedOrganizerPage).credits).toEqual({line: `Built by ${brand.name} from public Luma and Instagram pages.`, actions: []});
  });

  it("draws only the first pinned link as a tile, in the page's own color", () => {
    const pinned = (page: typeof claimedOrganizerPage) => view(page).links.filter((link) => link.pinned).map((link) => [link.key, link.pinned]);
    expect(pinned(claimedOrganizerPage)).toEqual([["night", "run"]]);
    expect(pinned({...claimedOrganizerPage, links: claimedOrganizerPage.links.map((link) => ({...link, pinned: true}))})).toHaveLength(1);
    expect(pinned({...claimedOrganizerPage, links: claimedOrganizerPage.links.map((link) => ({...link, pinned: false}))})).toEqual([]);
  });

  it("shows the star bars once there are enough reviews, and explains the score only when it counts fewer", () => {
    const stars = (summary: Partial<typeof claimedOrganizerPage.reviewSummary>) =>
      view({...claimedOrganizerPage, reviewSummary: {...claimedOrganizerPage.reviewSummary, ...summary}}).reviews.stars;
    expect(stars({})?.rows.map((row) => [row.label, row.value])).toEqual([["5 stars", 142], ["4 stars", 32], ["3 stars", 8], ["2 stars", 3], ["1 star", 1]]);
    expect(stars({verifiedCount: 186})?.note).toBe("All 186 published reviews.");
    expect(stars({count: 4})).toBeNull();
    expect(stars({readState: "disabled"})).toBeNull();
  });

  it("says the places left and what to do on each date", () => {
    expect(view(claimedOrganizerPage).moreDates.map((row) => [row.places, row.action])).toEqual([
      ["18 places left", "Book"], [null, "Get tickets"], ["18 places left", "Book"], [null, "Details"]]);
  });
});
