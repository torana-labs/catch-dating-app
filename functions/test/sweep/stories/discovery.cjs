"use strict";

// Finding an event or a place, where another company's search answers.

const {EVENT, ORGANIZER} = require("./common.cjs");

module.exports = {
  "a guest searches Explore": async ({step, check, provider, settings}) => {
    settings({ALGOLIA_APPLICATION_ID: "sample"});
    const asked = [];
    provider("sample.algolia.net", ({body}) => {
      asked.push(body);
      return {results: [{hits: [{objectID: ORGANIZER}, {objectID: ORGANIZER}]}, {hits: [{objectID: EVENT}]}]};
    });
    const found = await step("exploreSearch", "guest", {query: "  board games ", cityName: "in-mh-mumbai", womenLedOnly: true});
    check(found.organizerIds.length === 1 && found.organizerIds[0] === ORGANIZER && found.eventIds[0] === EVENT, `search found ${JSON.stringify(found)}`);
    const [organizers, events] = asked[0].requests;
    check(organizers.query === "board games" && events.filters.includes("startTimeEpoch >= ") && [organizers, events].every(({filters}) => filters.includes("in-mh-mumbai") && filters.includes("womenLed:true")),
      `search asked for ${JSON.stringify(asked[0])}`);
  },
  "a host picks a meeting point": async ({step, check, provider}) => {
    const placeId = "samplePlace0001";
    provider("places.googleapis.com", ({url}) => url.endsWith(":autocomplete") ?
      {suggestions: [{queryPrediction: {text: {text: "sample hall near me"}}}, {placePrediction: {placeId, text: {text: "Sample Hall, 1 Sample Street"}, structuredFormat: {mainText: {text: "Sample Hall"}}}}]} :
      {id: placeId, displayName: {text: "Sample Hall"}, formattedAddress: "1 Sample Street", location: {latitude: 0, longitude: 75.8}});
    const session = {sessionToken: "story-session-1"};
    const {predictions} = await step("placesAutocomplete", "owner", {input: "Sample", ...session});
    check(predictions.length === 1 && predictions[0].mainText === "Sample Hall", `the list shows ${JSON.stringify(predictions)}`);
    const {place} = await step("placeDetails", "owner", {placeId: predictions[0].placeId, ...session});
    check(place.latitude === 0 && place.longitude === 75.8, `the place is at ${place.latitude}, ${place.longitude}`);
  },
};
