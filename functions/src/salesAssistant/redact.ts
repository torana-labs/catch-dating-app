import {GatewayError} from "./failures";

// An agent never receives a way to reach somebody. Every answer passes
// through here on its way out, so a new field in an Admin screen can't leak a
// phone number or an email to an agent before anybody thinks about it.

const HIDDEN = "[hidden]";
const CONTACT_KEY = /phone|email|e164|whatsapp|contactaddress|\bwaid\b/iu;
const ALWAYS_KEY = /^(?:contactAddress|phone|phoneE164|phoneNumber|email)$/u;
const REACHES = /@|\d{5}/u;
/** Emails and WhatsApp links. */
const ADDRESS = new RegExp([
  "[^\\s@<>\"'(),;:]+@[^\\s@<>\"'(),;:]+\\.[A-Za-z]{2,}",
  "(?:wa\\.me|api\\.whatsapp\\.com/send\\?phone=)/?\\+?\\d+",
].join("|"), "gu");
/** Digits however they are spaced; isNumber says which reach somebody. */
const DIGITS = /(?<![\w-])\+?\(?\d[\d ().-]{7,}\d(?![\w-])/gu;

function isNumber(text: string): boolean {
  if (text.startsWith("+")) return true;
  // A bracketed area code is how a phone number is written, nothing else.
  if (/^\(\d{2,5}\)/u.test(text)) return true;
  const digits = text.replace(/\D/gu, "");
  // Dates share the separators: 2026-12-23, or two of them side by side.
  if (/^\d{4}-\d{2}-\d{2}(?:\D|$)/u.test(text)) return false;
  // India and Nepal: ten digits from 6 to 9, with or without the country.
  return /^(?:0|91|977)?[6-9]\d{9}$/u.test(digits);
}

const withoutContacts = (text: string): string =>
  text.replace(ADDRESS, HIDDEN)
    .replace(DIGITS, (found) => isNumber(found.trim()) ? HIDDEN : found);

const plain = (value: object): value is {toDate(): Date} =>
  typeof (value as {toDate?: unknown}).toDate === "function";

/** The answer as plain JSON, without anybody's phone number or email. */
export function redactContacts(value: unknown, key = ""): unknown {
  if (typeof value === "string") {
    if (ALWAYS_KEY.test(key) && value) return HIDDEN;
    if (CONTACT_KEY.test(key) && REACHES.test(value)) return HIDDEN;
    return withoutContacts(value);
  }
  // A number kept as a number, in a field that says what it is.
  if (typeof value === "number" && CONTACT_KEY.test(key) && value >= 1e7 &&
      !/Millis$|Count$/u.test(key)) return HIDDEN;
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

/**
 * Answers that carry a message to send. Its words were approved as they are,
 * so a link or an address in them has to leave unchanged.
 */
const EXACT_WORDS = new Set(["outreach.next", "outreach.status"]);

/** A Sales answer as an assistant gets it. */
export const salesAnswer = (action: string, answer: unknown): unknown =>
  EXACT_WORDS.has(action) ? answer : redactContacts(answer);

/** Stops an agent writing back the placeholder it was shown. */
export function assertNoPlaceholder(input: unknown): void {
  if (JSON.stringify(input).includes(HIDDEN)) {
    throw new GatewayError(400,
      `${HIDDEN} stands for a phone number or email you can't see.`,
      "contact_hidden",
      "Leave that field out, or ask the person to fill it in in Admin.");
  }
}

/**
 * Refuses to look people up by phone number. The answer would hide the
 * number, but who matches a few digits, then a few more, gives it away.
 */
export function assertNoNumberSearch(input: Record<string, unknown>): void {
  const query = String(input.query ?? "").normalize("NFKD");
  const joined = query.replace(/[\s()+.-]/gu, "");
  if (/^\d{5}/u.test(joined) || /(?:^|[^\p{L}\p{N}])\d{5}/u.test(query)) {
    throw new GatewayError(400, "Assistants can't search by phone number.",
      "contact_hidden", "Search by name or by the person's id.");
  }
}
