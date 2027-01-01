import assert from "node:assert/strict";
import test from "node:test";
import {eventCityForVenue} from "./eventVenueCity";

const indore = {eventMarketId: "in-mp-indore"};
const mumbai = {eventCityId: "in-mh-mumbai", eventMarketId: "in-mh-mumbai"};

test("a venue in another city of the same country moves the event there",
  () => {
    assert.deepEqual(eventCityForVenue(indore,
      {latitude: 19.06, longitude: 72.83}), mumbai);
  });

test("a venue in the event's own city, or its suburbs, changes nothing",
  () => {
    assert.equal(eventCityForVenue({eventMarketId: "in-mh-mumbai"},
      {latitude: 19.22, longitude: 72.98}), null);
    assert.equal(eventCityForVenue(indore,
      {latitude: 22.72, longitude: 75.86}), null);
  });

test("a venue in a city guests can't find yet still moves the event there",
  () => {
    assert.deepEqual(eventCityForVenue(indore,
      {latitude: 26.9, longitude: 75.8}),
    {eventCityId: "in-rj-jaipur", eventMarketId: "in-rj-jaipur"});
  });

test("a venue far from every listed city keeps the event's city", () => {
  assert.equal(eventCityForVenue(indore,
    {latitude: 27.0, longitude: 71.0}), null);
});

test("another country never changes the currency or clock by itself", () => {
  assert.equal(eventCityForVenue({eventMarketId: "in-mh-mumbai"},
    {latitude: 27.717, longitude: 85.324}), null);
});

test("a venue without a map point, or an unknown city, changes nothing",
  () => {
    assert.equal(eventCityForVenue(indore, {}), null);
    assert.equal(eventCityForVenue(indore, null), null);
    assert.equal(eventCityForVenue({eventMarketId: "nowhere"},
      {latitude: 19.06, longitude: 72.83}), null);
  });
