import {getMessagingStops, updateMessagingStops} from
  "../../../shared/api/adminApi";
import type {AdminGetMessagingStopsCallableResponse} from
  "../../../generated/contracts/adminGetMessagingStopsCallableResponse";

export type MessagingStops = AdminGetMessagingStopsCallableResponse;
export type MessagingChannel = MessagingStops["channels"][number];

export function loadMessagingStops(): Promise<MessagingStops> {
  return getMessagingStops();
}

export function saveMessagingStops(channels: MessagingChannel[]):
  Promise<MessagingStops> {
  return updateMessagingStops({channels});
}
