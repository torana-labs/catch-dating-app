import {describe, expect, it} from "vitest";
import {claimedOrganizerPage, organizerPageReadAt, organizerStoryListing} from "../../../stories/fixtures/organizerPages";
import {atReadTime, organizerPageRecord} from "./organizerPage";
import type {OrganizerPublicPageDocument} from "./types";

function readModel(): OrganizerPublicPageDocument {
  const {profile, links, notes, ...page} = claimedOrganizerPage;
  return {
    ...page, schemaVersion: 1, legacyPaths: [], builtAt: {_seconds: 1_790_000_000, _nanoseconds: 0}, contentHash: "hash",
    links: links.map((link) => ({...link, showUntil: link.showUntil ? {_seconds: Date.parse(link.showUntil) / 1000, _nanoseconds: 0} : null})),
    notes: notes.map((note) => ({...note, createdAt: {_seconds: Date.parse(note.createdAt) / 1000, _nanoseconds: 0}})),
    recommendable: true, recommendedOrganizers: [],
    listing: {...organizerStoryListing(claimedOrganizerPage), facts: profile.facts, host: profile.host},
  };
}

describe("organizerPageRecord", () => {
  it("keeps the read model's sections and hands the client ISO times", () => {
    const record = organizerPageRecord(readModel(), organizerPageReadAt);
    expect(record.links[0].showUntil).toBe("2026-11-14T12:00:00.000Z");
    expect(record.identity).toEqual(claimedOrganizerPage.identity);
    expect(record.reviewSummary).toEqual(claimedOrganizerPage.reviewSummary);
    expect(record.profile).toMatchObject({listingVariant: "appCreatedOrganizer", host: {name: "Kabir Rao"}});
    expect(record).not.toHaveProperty("listing");
    expect(record).not.toHaveProperty("recommendedOrganizers");
  });

  it("carries the team's notes, and none from a page built before them", () => {
    expect(organizerPageRecord(readModel(), organizerPageReadAt).notes).toEqual(claimedOrganizerPage.notes);
    const {notes: _omitted, ...before} = readModel();
    expect(organizerPageRecord(before, organizerPageReadAt).notes).toEqual([]);
  });

  it("carries the read model's women-led label and reads an absent one as false", () => {
    expect(organizerPageRecord({...readModel(), womenLed: true}, organizerPageReadAt).womenLed).toBe(true);
    const {womenLed: _omitted, ...before} = readModel();
    expect(organizerPageRecord(before, organizerPageReadAt).womenLed).toBe(false);
  });

  it("moves events that ended after the page was built into past moments", () => {
    const later = Date.parse("2026-11-10T00:00:00+05:30");
    const record = organizerPageRecord(readModel(), later);
    expect(record.upcomingEvents.map((item) => item.eventId)).toEqual(["lantern-night-14", "lantern-15k-22", "lantern-sun-29"]);
    expect(record.pastMoments.slice(0, 3).map((item) => item.eventId)).toEqual(["lantern-wed-4", "lantern-sun-1", "lantern-sun-oct-25"]);
  });

  it("caps past moments at the read model's limit", () => {
    const many = Array.from({length: 30}, (_, index) => ({...claimedOrganizerPage.pastMoments[0], eventId: `past-${index}`}));
    expect(atReadTime({...claimedOrganizerPage, pastMoments: many}, organizerPageReadAt).pastMoments).toHaveLength(24);
  });
});
