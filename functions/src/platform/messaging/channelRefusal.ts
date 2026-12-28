import {channelsForPhone, type Channel} from "./channels";
import {skipReason, type Permission, type SkipReason} from "./chooser";
import {messageRules, type MessageType} from "./messageTypes";

export interface ChannelPerson {
  /** The number whose country counts; null for a person without one. */
  readonly phoneE164: string | null;
  /** What the person said about this channel, for this sender. */
  readonly permission: Permission;
  /** Whether the channel has a working address for them. */
  readonly reachable: boolean;
}

/**
 * Why a message may not use a channel for a person, or null when it may. For
 * a sender that keeps its own record of each send: it reads what the person
 * said and asks here, instead of holding a rule of its own.
 * @param {MessageType} type The kind of message.
 * @param {Channel} channel The channel the sender uses.
 * @param {ChannelPerson} person What is known about the person now.
 * @return {SkipReason | null} The reason, or null.
 */
export function channelRefusal(type: MessageType, channel: Channel,
  person: ChannelPerson): SkipReason | null {
  const rule = messageRules[type];
  if (!rule.legs.some((leg) => leg.includes(channel))) return "switchedOff";
  return skipReason(rule, {
    country: channelsForPhone(person.phoneE164),
    settingOff: false,
    permission: {[channel]: person.permission},
    reachable: new Set(person.reachable ? [channel] : []),
  }, channel);
}

/** A stored answer in this module's words. */
export function permissionFrom(
  status: "optedIn" | "optedOut" | "unknown"): Permission {
  return status === "optedIn" ? "granted" :
    status === "optedOut" ? "stopped" : "unknown";
}
