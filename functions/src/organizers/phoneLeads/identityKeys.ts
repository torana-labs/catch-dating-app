/* eslint-disable max-len */
import path from "node:path";
import {pathToFileURL} from "node:url";

// Identity keys: the one way Functions turns a phone, an email, an Instagram
// handle or a link into a string two records can be compared by. Handles and
// links go through Supply Intake's organizer-matching normalizer (copied into
// functions/lib with the Operations runtime), so a key made here equals the
// key Supply Intake, listing approval and the do-not-list derive for the same
// page. Phones and emails are normalized here, once.
//
// Key forms:
//   phone:<E.164>               phone:+919876543210
//   email:<lowercased address>  email:host@example.com
//   instagram:<handle>, luma:calendar:<slug>, domain:<host>, url:<url>
//                               from organizer-matching; a shared host such as
//                               a link-in-bio service keys the whole page URL,
//                               never the bare domain.

const E164 = /^\+[1-9][0-9]{7,14}$/u;
const EMAIL = /^[^\s@<>()[\],;:"]+@[^\s@<>()[\],;:"]+\.[a-z]{2,63}$/u;
const HANDLE = /^[a-z0-9._]{1,30}$/u;

// National significant-number length for each country in
// contracts/catalogs/markets.json, so a number typed without its country
// code can be completed only when its length leaves no doubt. A test fails
// when a catalog country has no entry here.
export const NATIONAL_NUMBER_DIGITS: Readonly<Record<string, number>> = Object.freeze({
  "+91": 10,
  "+977": 10,
  "+61": 9,
  "+1": 10,
});

/**
 * A phone in E.164, or null when it cannot be one without guessing.
 *
 * A number with a leading + or 00 is taken as written. Without one, it is
 * completed with [dialCode] only when the digits are exactly a national
 * number of that country, or that country's code followed by one (a 12-digit
 * 91... Indian number from a WhatsApp link). Anything else, including an
 * extension, two numbers in one cell or an unknown country, is null.
 * @return {string | null} The E.164 number.
 */
export function normalizePhone(value: unknown, options: {dialCode?: string | null} = {}): string | null {
  if (typeof value !== "string") return null;
  const raw = value.trim();
  if (!raw || /[a-z]/iu.test(raw.replace(/^tel:/iu, ""))) return null;
  let compact = raw.replace(/^tel:/iu, "").replace(/[\s().-]/gu, "");
  if (compact.startsWith("00")) compact = `+${compact.slice(2)}`;
  if (compact.startsWith("+")) return E164.test(compact) ? compact : null;
  if (!/^[0-9]+$/u.test(compact)) return null;
  const dialCode = options.dialCode ?? null;
  const national = dialCode ? NATIONAL_NUMBER_DIGITS[dialCode] : undefined;
  if (!dialCode || !national) return null;
  const dialDigits = dialCode.slice(1);
  const digits = compact.replace(/^0+/u, "");
  let candidate: string | null = null;
  if (digits.length === national) candidate = `${dialCode}${digits}`;
  else if (digits.length === dialDigits.length + national && digits.startsWith(dialDigits)) candidate = `+${digits}`;
  return candidate && E164.test(candidate) ? candidate : null;
}

/**
 * An email address as a key compares it: trimmed, lowercased, without a
 * mailto: prefix. Null when it is not one address.
 * @return {string | null} The address.
 */
export function normalizeEmail(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const address = value.trim().replace(/^mailto:/iu, "").toLowerCase();
  return EMAIL.test(address) ? address : null;
}

/**
 * Mail providers, as organizer-matching/normalize.mjs lists them (a test
 * keeps the two equal). "@gmail.com" in a handle column is the tail of an
 * address, never an account.
 */
export const MAIL_PROVIDERS: ReadonlySet<string> = new Set(["gmail.com", "googlemail.com", "hotmail.com",
  "icloud.com", "live.com", "msn.com", "outlook.com", "proton.me", "protonmail.com", "rediffmail.com",
  "yahoo.co.in", "yahoo.com", "yahoo.in", "ymail.com", "zohomail.in"]);

/**
 * The Instagram profile URL for a bare handle ("@example.club"), or null when
 * the value is not a handle. A URL is left for the link normalizer.
 * @return {string | null} The profile URL.
 */
export function instagramProfileUrl(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const handle = value.trim().replace(/^@/u, "").toLowerCase();
  if (MAIL_PROVIDERS.has(handle)) return null;
  if (!HANDLE.test(handle) || handle.startsWith(".") || handle.endsWith(".") || handle.includes("..")) return null;
  return `https://www.instagram.com/${handle}/`;
}

interface LinkKeyModule {
  identityKeysForLink: (link: string, options?: {organizerRole?: boolean}) => string[];
}

let linkModule: Promise<LinkKeyModule> | null = null;

/** Supply Intake's link normalizer, from the Operations runtime copied into functions/lib. */
export function linkKeyModule(): Promise<LinkKeyModule> {
  linkModule ??= import(pathToFileURL(path.resolve(__dirname, "..", "..", "operations", "src",
    "workflows/supply-intake/organizer-matching/normalize.mjs")).href).catch((error: unknown) => {
    linkModule = null;
    throw error;
  }) as Promise<LinkKeyModule>;
  return linkModule;
}

export interface IdentityInput {
  phones?: unknown[];
  emails?: unknown[];
  /** Bare handles ("@example.club") or Instagram profile URLs. */
  instagramHandles?: unknown[];
  /** The organizer's own pages: website, link-in-bio, calendar, profile. */
  links?: unknown[];
}

/**
 * Sorted, unique identity keys for what one record says about an
 * organizer. Values that cannot be normalized are dropped, never guessed.
 * @return {Promise<string[]>} Keys.
 */
export async function identityKeys(input: IdentityInput,
  options: {dialCode?: string | null; links?: LinkKeyModule} = {}): Promise<string[]> {
  const keys = new Set<string>();
  for (const phone of input.phones ?? []) {
    const number = normalizePhone(phone, options);
    if (number) keys.add(`phone:${number}`);
  }
  for (const email of input.emails ?? []) {
    const address = normalizeEmail(email);
    if (address) keys.add(`email:${address}`);
  }
  const urls: string[] = [];
  for (const handle of input.instagramHandles ?? []) {
    const url = instagramProfileUrl(handle) ?? (typeof handle === "string" && /instagram\.com\//iu.test(handle) ? handle : null);
    if (url) urls.push(url);
  }
  for (const link of input.links ?? []) {
    if (typeof link === "string" && link.trim()) urls.push(link.trim());
  }
  if (urls.length > 0) {
    const module = options.links ?? await linkKeyModule();
    for (const url of urls) {
      const absolute = /^[a-z][a-z0-9+.-]*:\/\//iu.test(url) ? url : `https://${url}`;
      // An address before the path is an email or URL credentials, never the
      // organizer's site: "host@example.com" must not key example.com.
      if (absolute.replace(/^[a-z][a-z0-9+.-]*:\/\//iu, "").split(/[/?#]/u)[0].includes("@")) continue;
      try {
        for (const key of module.identityKeysForLink(absolute)) keys.add(key);
      } catch {
        // An unparseable link names no organizer.
      }
    }
  }
  return [...keys].sort();
}

/** The kind a key names: phone, email, or the link normalizer's namespace. */
export function identityKeyKind(key: string): string {
  if (key.startsWith("url:")) return "url";
  const parts = key.split(":");
  return parts.length > 2 && parts[0] === "luma" ? `${parts[0]}:${parts[1]}` : parts[0];
}
