import {brand} from "./brand.ts";
import {interpolateContent as fill} from "./interpolate.ts";
import {hostPricingFacts} from "./pricing.ts";

/** The founder as the note names them. Both facts come from the founder, never from us. */
export interface FounderProfile {
  /** The name the note is signed with. */
  readonly name: string | null;
  /** A photo of the founder that they chose for the site, under /assets/. */
  readonly photo: string | null;
}

/**
 * The person behind the note on /host/ and /about/. The note stays hidden
 * until both the name and the photo are here (readyFounder). Never put a
 * stand-in name, an illustration or someone else's photo in their place.
 */
export const founder: FounderProfile = {name: null, photo: null};

/** The founder with both facts supplied, or null while either is missing. */
export function readyFounder(profile: FounderProfile): {name: string; photo: string} | null {
  const name = profile.name?.trim();
  const photo = profile.photo?.trim();
  return name && photo?.startsWith("/assets/") ? {name, photo} : null;
}

export const founderNoteCopy = {
  kicker: "Who you’ll deal with",
  title: "I set up every new host myself. Message me.",
  lead: fill(
    "{brand} is new. That’s why founding hosts get {foundingTrialDays} days free instead of {trialDays}.",
    {brand: brand.name, foundingTrialDays: hostPricingFacts.foundingTrialDays, trialDays: hostPricingFacts.trialDays},
  ),
  role: `Founder, ${brand.name}`,
  action: "Message me on WhatsApp",
  message: `Hi, I host events and I’d like your help setting up on ${brand.name}.`,
} as const;
