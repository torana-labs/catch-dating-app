import type {Channel} from "./channels";

/**
 * Why a message is sent. Service, billing and security messages report
 * something the person must know; the others need the person's agreement.
 */
export type Purpose =
  "service" | "billing" | "security" | "reminder" | "update" | "marketing";

export interface ChannelRule {
  readonly purpose: Purpose;
  /**
   * Every leg is delivered. Inside a leg the first usable channel is used,
   * and the next only when that one could not reach the person.
   */
  readonly legs: readonly (readonly Channel[])[];
  /** Channels in the legs that are built but not switched on. */
  readonly off: readonly Channel[];
}

/** What the person said about a channel; nothing is ever inferred. */
export type Permission = "granted" | "unknown" | "stopped";

export interface ChoiceInput {
  /** Channels that may be used in the person's country. */
  readonly country: ReadonlySet<Channel>;
  /** The person turned this kind of message off in the app's settings. */
  readonly settingOff: boolean;
  readonly permission: Readonly<Partial<Record<Channel, Permission>>>;
  /** Channels with a working address: a live device, a phone, an email. */
  readonly reachable: ReadonlySet<Channel>;
}

export type SkipReason = "country" | "switchedOff" | "setting" | "stopped" |
  "noPermission" | "unreachable" | "whatsappReaches" | "paused";

export interface Choice {
  readonly legs: readonly (readonly Channel[])[];
  /** Why each other channel is not used. */
  readonly skipped: Readonly<Partial<Record<Channel, SkipReason>>>;
}

const MUST_KNOW: ReadonlySet<Purpose> =
  new Set(["service", "billing", "security"]);

/**
 * Chooses the channels for one message to one person. Hosts never choose:
 * the message's rule, the country and the person decide.
 * @param {ChannelRule} rule The message type's rule.
 * @param {ChoiceInput} input What is known about the person now.
 * @return {Choice} The legs to deliver, each an ordered list of channels.
 */
export function chooseChannels(rule: ChannelRule, input: ChoiceInput): Choice {
  const skipped: Partial<Record<Channel, SkipReason>> = {};
  const used = new Set<Channel>();
  const legs: Channel[][] = [];
  for (const leg of rule.legs) {
    const usable: Channel[] = [];
    for (const channel of leg) {
      const reason = skipReason(rule, input, channel);
      if (reason) skipped[channel] = reason;
      else if (!used.has(channel)) usable.push(channel);
    }
    // A text costs money and repeats what WhatsApp already says.
    const kept = usable.includes("whatsapp") ?
      usable.filter((channel) => {
        const text = channel === "sms" || channel === "rcs";
        if (text) skipped[channel] = "whatsappReaches";
        return !text;
      }) : usable;
    kept.forEach((channel) => used.add(channel));
    if (kept.length > 0) legs.push(kept);
  }
  return {legs, skipped};
}

function skipReason(rule: ChannelRule, input: ChoiceInput, channel: Channel):
  SkipReason | null {
  const mustKnow = MUST_KNOW.has(rule.purpose);
  const permission = input.permission[channel] ?? "unknown";
  if (rule.off.includes(channel)) return "switchedOff";
  if (!input.country.has(channel)) return "country";
  // Turning a kind off stops it everywhere, except what a person must know:
  // that only leaves the phone notification out.
  if (input.settingOff && (!mustKnow || channel === "app")) return "setting";
  if (permission === "stopped") return "stopped";
  // WhatsApp always needs a yes; other channels need one unless the person
  // must know. The app is governed by its settings above.
  if (permission !== "granted" && channel !== "app" &&
      (channel === "whatsapp" || !mustKnow)) return "noPermission";
  if (!input.reachable.has(channel)) return "unreachable";
  return null;
}
