import {parsePhoneNumberFromString} from "libphonenumber-js/mobile";

/** The ways a message can reach a person. */
export type Channel = "app" | "whatsapp" | "rcs" | "sms" | "email";

/**
 * The channels each country can use. Texts and RCS are listed only where we
 * have a provider; WhatsApp is left out where people don't use it for this.
 */
const COUNTRY_CHANNELS: Readonly<Record<string, readonly Channel[]>> = {
  IN: ["app", "whatsapp", "sms", "email"],
  NP: ["app", "whatsapp", "email"],
  AU: ["app", "whatsapp", "email"],
  US: ["app", "rcs", "sms", "email"],
};

/** Anywhere else, and for a person with no phone number. */
const ANYWHERE: readonly Channel[] = ["app", "email"];

/**
 * The channels that may reach a person, going by their phone's country.
 * @param {string | null} phoneE164 Their verified number, if they have one.
 * @return {ReadonlySet<Channel>} The channels.
 */
export function channelsForPhone(phoneE164: string | null):
  ReadonlySet<Channel> {
  const country = phoneE164 ?
    parsePhoneNumberFromString(phoneE164)?.country : undefined;
  return new Set(country ? COUNTRY_CHANNELS[country] ?? ANYWHERE : ANYWHERE);
}
