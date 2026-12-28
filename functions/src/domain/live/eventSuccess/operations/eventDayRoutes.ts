import {messageRules, usesChannel, type ChannelOf} from
  "../../../../platform/messaging/messageTypes";
import type {EventAssistanceMessageIntent as MessageIntent} from
  "../../../../platform/generated/eventAssistanceMessageIntent";

type Route = MessageIntent["permittedRoutes"][number];
const routeOf: Record<ChannelOf<"eventDayNotice">, Route> = {
  whatsapp: "organizerEventWhatsapp",
  rcs: "catchEventRcs",
  sms: "catchEventSms",
};

/** The order the message module tries event-day channels in. */
export const eventDayRoutes: readonly Route[] =
  messageRules.eventDayNotice.legs.flat()
    .filter((channel) => usesChannel("eventDayNotice", channel))
    .map((channel) => routeOf[channel as keyof typeof routeOf]);
