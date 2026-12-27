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
