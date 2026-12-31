import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {contractFixture} from "../../../platform/testing/contractFixtures";
import {
  buildOrganizerDirectory,
  type DirectoryPage,
} from "./organizerDirectoryModel";
import type {CityMarket} from "./cityPlansModel";
import {storableDirectory} from "./rebuild";

const indore: CityMarket = {slug: "indore", label: "Indore",
  launchStatus: "launched", publishesPages: true};
const builtAt = Timestamp.fromMillis(0);
const base = contractFixture("organizer_public_page_doc") as DirectoryPage;

interface Changes {
  id?: string;
  state?: DirectoryPage["claim"]["state"];
  claimable?: boolean;
  ownershipState?: DirectoryPage["listing"]["authority"]["ownershipState"];
  indexing?: DirectoryPage["identity"]["indexing"];
  indexStatus?: DirectoryPage["listing"]["authority"]["indexStatus"];
  citySlug?: string;
}

function page(changes: Changes = {}): DirectoryPage {
  const {authority} = base.listing;
  return {
    ...base,
    organizerId: changes.id ?? base.organizerId,
    identity: {...base.identity,
      citySlug: changes.citySlug ?? base.identity.citySlug,
      indexing: changes.indexing ?? base.identity.indexing},
    claim: {...base.claim, state: changes.state ?? base.claim.state,
      claimable: changes.claimable ?? base.claim.claimable},
    listing: {...base.listing, authority: {...authority,
      ownershipState: changes.ownershipState ?? authority.ownershipState,
      indexStatus: changes.indexStatus ?? authority.indexStatus}},
  };
}

const one = (changes: Changes) =>
  buildOrganizerDirectory(indore, [page(changes)]).organizers[0];

test("an organizer is listed by what the claim search shows", () => {
  const directory = buildOrganizerDirectory(indore,
    [page({id: "b"}), page({id: "a"}), page({id: "c", citySlug: "mumbai"})]);

  assert.deepEqual(directory.organizers.map((item) => item.organizerId),
    ["a", "b"]);
  assert.deepEqual(directory.organizers[0], {
    organizerId: "a",
    slug: "next-proof",
    path: "/organizers/next-proof/",
    legacyPaths: [],
    name: "Next proof organizer",
    category: "Event producer",
    city: "Indore",
    region: "Madhya Pradesh",
    formats: ["social", "beginner-friendly", "indore"],
    claimStatus: "open",
    indexed: false,
    eventPaths: [],
  });
  assert(storableDirectory(directory, builtAt));
});

test("claim status follows the claim, then who answers for the page", () => {
  assert.equal(one({}).claimStatus, "open");
  assert.equal(one({state: "claimPending", claimable: false}).claimStatus,
    "inReview");
  assert.equal(one({state: "claimed", claimable: false,
    ownershipState: "claimed"}).claimStatus, "owned");
  assert.equal(one({state: "verified", claimable: false}).claimStatus,
    "owned");
  // A host's own organizer has nothing to claim, whatever its claim says.
  assert.equal(one({ownershipState: "userCreated"}).claimStatus, "owned");
  assert.equal(one({claimable: false}).claimStatus, "closed");
});

test("only an indexed organizer names its events for the sitemap", () => {
  const indexed = one({indexing: "index, follow", indexStatus: "indexReady"});
  assert.equal(indexed.indexed, true);
  assert.deepEqual(indexed.eventPaths,
    [...base.upcomingEvents, ...base.pastMoments].map((event) => event.path));
  assert.equal(one({indexing: "index, follow",
    indexStatus: "noindex"}).indexed, false);
});

test("an address two events share is left out, as its page is", () => {
  const [first] = base.upcomingEvents;
  const [organizer] = buildOrganizerDirectory(indore, [{
    ...page({indexing: "index, follow", indexStatus: "indexReady"}),
    upcomingEvents: [first, {path: "/events/only-once/"}],
    pastMoments: [first],
  }]).organizers;
  assert.deepEqual(organizer.eventPaths, ["/events/only-once/"]);
});

test("a directory too big for one document is not stored", () => {
  const organizers = Array.from({length: 500}, (_, index) =>
    ({...one({id: `org-${index}`}), name: "Long name ".repeat(200)}));
  const directory = {...buildOrganizerDirectory(indore, []), organizers};
  assert.equal(storableDirectory(directory, builtAt), false);
});
