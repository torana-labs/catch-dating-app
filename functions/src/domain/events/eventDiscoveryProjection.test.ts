import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import test from "node:test";
import {eventDiscoveryProjection} from "./eventDiscoveryProjection";

type Input = Parameters<typeof eventDiscoveryProjection>[0];

const event = JSON.parse(readFileSync(
  "../contracts/fixtures/valid/event_doc.json", "utf8")) as Input["event"];

test("Explore lists an event in the city it is held in", () => {
  const project = (eventMarketId?: string) => {
    const {discoveryMarketId, discoveryCityName} = eventDiscoveryProjection({
      event: {...event, eventMarketId} as Input["event"],
      organizerLocation: "indore", organizerLocationMarketId: "in-mp-indore",
    });
    return [discoveryMarketId, discoveryCityName];
  };
  assert.deepEqual(project("in-mh-mumbai"), ["in-mh-mumbai", "mumbai"]);
  assert.deepEqual(project(), ["in-mp-indore", "indore"]);
});

test("a limit for women or men decides which groups Explore shows as open",
  () => {
    const project = (genderCounts: Record<string, number>) => {
      const {discoveryOpenCohorts, discoveryWaitlistCohorts} =
        eventDiscoveryProjection({
          event: {...event, capacityLimit: 20, bookedCount: 6,
            cohortCounts: {}, genderCounts: {}, eventPolicy: {
              ...event.eventPolicy, admission: {
                ...event.eventPolicy!.admission, format: "fixedCohortCaps",
                capacityLimit: 20, manualApprovalRequired: false,
                inviteRequired: false, membershipRequired: false,
                waitlistPolicy: {mode: "rankedOffer", offerWindowMinutes: 20},
                balancedRatioPolicy: null,
                cohortCapacityLimits:
                  {menInterestedInWomen: 3, womenInterestedInMen: 3}}},
          } as Input["event"],
          organizerLocation: "indore",
          organizerLocationMarketId: "in-mp-indore", genderCounts});
      return [discoveryOpenCohorts, discoveryWaitlistCohorts];
    };
    // The write's own totals count, so the last place closes at once.
    assert.deepEqual(project({man: 3, woman: 2}), [
      ["womenInterestedInMen", "queerOrOpen", "nonBinaryOrOther"],
      ["menInterestedInWomen"]]);
    assert.deepEqual(project({man: 3, woman: 3}), [["nonBinaryOrOther"],
      ["menInterestedInWomen", "womenInterestedInMen", "queerOrOpen"]]);
  });
