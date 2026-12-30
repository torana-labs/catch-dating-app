import type {AdminGetMessagingStopsCallableResponse as Stops} from
  "../../generated/contracts/adminGetMessagingStopsCallableResponse";

/** Sample-mode stand-in for Settings → Messages, kept in memory. */
let stops: Stops = {channels: [], updatedAtMillis: null, updatedByUid: null};

/**
 * Restores the seed state.
 *
 * @internal each test starts from the seed
 */
export function resetSampleMessagingStops(): void {
  stops = {channels: [], updatedAtMillis: null, updatedByUid: null};
}

export function sampleGetMessagingStops(): Stops {
  return stops;
}

export function sampleUpdateMessagingStops(channels: Stops["channels"]):
  Stops {
  stops = {channels, updatedAtMillis: Date.parse("2026-12-28T09:30:00.000Z"),
    updatedByUid: "sample-owner"};
  return stops;
}
