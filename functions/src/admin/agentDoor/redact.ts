import {GatewayError} from "../../salesAssistant/failures";

// An agent never receives a way to reach somebody. Every answer passes
// through here on its way out, so a new field in an Admin screen can't leak a
// phone number or an email to an agent before anybody thinks about it.

const HIDDEN = "[hidden]";
const CONTACT_KEY = /phone|email|e164|whatsapp|contactaddress|\bwaid\b/iu;
const ALWAYS_KEY = /^(?:contactAddress|phone|phoneE164|phoneNumber|email)$/u;
const REACHES = /@|\d{5}/u;
/** Emails, international and Indian mobile numbers, and WhatsApp links. */
const IN_TEXT = new RegExp([
  "[^\\s@<>\"'(),;:]+@[^\\s@<>\"'(),;:]+\\.[A-Za-z]{2,}",
  "(?:wa\\.me|api\\.whatsapp\\.com/send\\?phone=)/?\\+?\\d+",
  "\\+\\d[\\d ().-]{7,}\\d",
  "(?<![\\w-])(?:91[ -]?|0)?[6-9]\\d{4}[ -]?\\d{5}(?![\\w-])",
].join("|"), "gu");

const plain = (value: object): value is {toDate(): Date} =>
  typeof (value as {toDate?: unknown}).toDate === "function";

/** The answer as plain JSON, without anybody's phone number or email. */
export function redactContacts(value: unknown, key = ""): unknown {
  if (typeof value === "string") {
    if (ALWAYS_KEY.test(key) && value) return HIDDEN;
    if (CONTACT_KEY.test(key) && REACHES.test(value)) return HIDDEN;
    return value.replace(IN_TEXT, HIDDEN);
  }
  if (!value || typeof value !== "object") {
    return typeof value === "bigint" ? String(value) : value;
  }
  if (value instanceof Date) return value.toISOString();
  if (plain(value)) return value.toDate().toISOString();
  if (Array.isArray(value)) {
    return value.map((entry) => redactContacts(entry, key));
  }
  return Object.fromEntries(Object.entries(value)
    .filter(([, entry]) => entry !== undefined)
    .map(([name, entry]) => [name, redactContacts(entry, name)]));
}

/** Stops an agent writing back the placeholder it was shown. */
export function assertNoPlaceholder(input: unknown): void {
  if (JSON.stringify(input).includes(HIDDEN)) {
    throw new GatewayError(400,
      `${HIDDEN} stands for a phone number or email you can't see.`,
      "contact_hidden",
      "Leave that field out, or ask the person to fill it in in Admin.");
  }
}
