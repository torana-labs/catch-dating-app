import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {buildOrganizerScope, type OrganizerScopePages} from "./pageModel";
import {
  eventAsPublished,
  organizerAsPublished,
  organizerIsPublished,
} from "./pagePreview";
import {
  parityCase,
  parityInputs,
  type ParityCase,
  type Row,
} from "./publicPageTestFixtures";
import {contractValidPages} from "./rebuild";

const {now, liveMarkets} = parityInputs();
const owned = parityCase("owner-created organizer in another live market");

/** The pages as the reader builds them, published or as a preview. */
function pages(parity: ParityCase, preview: boolean): OrganizerScopePages {
  const {id, data} = parity.organizer;
  const published = organizerIsPublished(data);
  return contractValidPages(buildOrganizerScope({
    organizerId: id,
    organizer: {id, data: preview ? organizerAsPublished(id, data) : data},
    pathConflict: false,
    catchEvents: preview ?
      parity.catchEvents.map((doc) => eventAsPublished(doc, published)) :
      parity.catchEvents,
    externalEvents: parity.externalEvents,
    ambiguousEventIds: new Set(),
    reviews: [],
    reviewCounts: {count: 0, verifiedCount: 0, verifiedAverage: null,
      distribution: {"1": 0, "2": 0, "3": 0, "4": 0, "5": 0}},
    recommendationCandidates: [],
    liveMarkets: new Set(liveMarkets),
    now,
  }), Timestamp.fromMillis(now));
}

const withOrganizer = (parity: ParityCase, data: Row): ParityCase =>
  ({...parity, organizer: {...parity.organizer,
    data: {...parity.organizer.data, ...data}}});

const draftOf = (parity: ParityCase, extra: Row = {}): ParityCase => ({
  ...withOrganizer(parity, {appVisibility: "hidden", publicPage: {
    ...(parity.organizer.data.publicPage as Row), publishStatus: "draft",
    indexStatus: "noindex", robots: "noindex, follow"}, ...extra}),
  catchEvents: parity.catchEvents.map((doc) =>
    ({...doc, data: {...doc.data, publicationState: "private"}})),
});

test("a draft previews exactly as its page once published", () => {
  const page = pages(withOrganizer(owned, {publicPage: {
    ...(owned.organizer.data.publicPage as Row), publishStatus: "published",
    indexStatus: "indexReady", robots: "index, follow"},
  appVisibility: "discoverable"}), false);
  assert(page.organizerPage);
  assert(page.eventPages.length > 0);
  const draft = draftOf(owned);
  assert.deepEqual(pages(draft, false), {organizerPage: null, eventPages: []});
  assert.deepEqual(pages(draft, true), page);
});

test("a draft with no words yet, no page route or demo data still previews",
  () => {
    for (const [name, parity] of Object.entries({
      wordless: draftOf(owned, {description: "  "}),
      routeless: draftOf(owned, {publicPage: null}),
      demo: draftOf(owned, {synthetic: true, dataOrigin: "catchDemo",
        seedPrefix: "demo"}),
    })) {
      const {organizerPage} = pages(parity, true);
      assert(organizerPage, name);
      assert(organizerPage.identity.description, name);
      assert.match(organizerPage.path, /^\/organizers\//u, name);
    }
  });

test("what publishing could not build, a preview does not promise", () => {
  for (const data of [{claim: {state: "suppressed"}}, {archived: true},
    {ownership: undefined, claim: undefined},
    {location: "nowhere", publicPage: null}]) {
    assert.equal(pages(draftOf(owned, data), true).organizerPage, null,
      JSON.stringify(data));
  }
});

test("a private event shows on a draft page but only by link on a live one",
  () => {
    const everything = parityCase(
      "unclaimed organizer with every event and review variant");
    const event = everything.catchEvents
      .find((doc) => doc.id === "open-upcoming")!;
    const hidden = {...event, data: {...event.data,
      publicationState: "private"}};
    assert.equal(organizerIsPublished(everything.organizer.data), true);
    const live = pages({...everything, catchEvents: [hidden]}, true);
    assert(live.organizerPage);
    const onLists = (page: OrganizerScopePages) =>
      [...page.organizerPage!.upcomingEvents,
        ...page.organizerPage!.pastMoments].map((item) => item.eventId);
    assert(!onLists(live).includes("open-upcoming"));
    assert(live.eventPages.some((page) => page.eventId === "open-upcoming"));
    const draft = pages(draftOf({...everything, catchEvents: [hidden]}), true);
    assert(onLists(draft).includes("open-upcoming"));
    // An event without a venue, format or price has no page to preview yet.
    const bare = {id: "bare", data: {organizerId: everything.organizer.id,
      status: "active", publicationState: "private", name: "New event"}};
    assert(pages({...everything, catchEvents: [bare]}, true).eventPages
      .every((page) => page.eventId !== "bare"));
  });

test("previewing never edits the documents it reads", () => {
  const draft = draftOf(owned);
  const before = JSON.stringify(draft);
  pages(draft, true);
  assert.equal(JSON.stringify(draft), before);
});
