import {createHash} from "node:crypto";
import {parsePhoneNumberFromString} from "libphonenumber-js/mobile";
import {validMobileNumber} from "../../../platform/contact/mobileNumber";
import {marketForIdOrAlias} from "../../../platform/locations/marketConfig";
import {timestampMillis} from "../../../platform/records/dates";
import {csvField} from "../../../platform/records/csv";
import {askedAboutOpening, LAUNCH_WAITLIST, type LaunchNotice} from
  "../../messaging/cityOpeningMessage";

// Who asked, on the homepage or the app page, to be messaged on WhatsApp
// (waitlist/joinWaitlist.ts). One notice is one number asking about one city.

export type Notice = "cityLaunch" | "appLaunch";

export interface Signup {
  noticeId: string;
  phoneE164: string;
  /** The catalog's id, or other:<the city as typed>. */
  cityKey: string;
  cityId: string | null;
  label: string;
  notice: Notice;
  askedAtMillis: number;
  newPlans: boolean;
  marketing: boolean;
  /** The kinds of plan they picked, in the words staff read. */
  interests: string[];
  /** Asked for the WhatsApp message itself, so it may be sent. */
  mayMessage: boolean;
  /** When their city's message was approved and queued. */
  messagedAtMillis: number | null;
}

export interface SignupFilter {
  notice?: Notice;
  cityKey?: string;
}

/** The most notices one read covers. */
const MAX_NOTICES = 10_000;
const FIELDS = ["channel", "notice", "phone", "city", "cityId", "consents",
  "createdAt", "opening", "interests"];

/** The sign-up form's chips (contracts/http/join_waitlist_request). */
const interestLabels: ReadonlyMap<unknown, string> = new Map([
  ["runs", "Run clubs"], ["courts", "Racket sports"], ["dinners", "Dinners"],
  ["quizzes", "Quiz and game nights"], ["nights_out", "Nights out"],
  ["fitness", "Yoga and fitness"], ["workshops", "Workshops"],
  ["books", "Book clubs"],
]);

function readSignup(noticeId: string, data: LaunchNotice): Signup | null {
  const phoneE164 = validMobileNumber(data.phone);
  if (!phoneE164) return null;
  const market = typeof data.cityId === "string" ?
    marketForIdOrAlias(data.cityId) : null;
  const typed = typeof data.city === "string" && data.city.trim() ?
    data.city.trim().slice(0, 80) : "City not given";
  const consents = (data.consents ?? {}) as
    Record<string, {granted?: unknown} | undefined>;
  const queued = (data.opening as {queuedAtMillis?: unknown} | undefined)
    ?.queuedAtMillis;
  return {
    noticeId, phoneE164,
    cityKey: market?.marketId ?? `other:${typed.toLowerCase()}`,
    cityId: market?.marketId ?? null,
    label: market?.label ?? typed,
    notice: data.notice === "appLaunch" ? "appLaunch" : "cityLaunch",
    askedAtMillis: timestampMillis(data.createdAt) ?? 0,
    newPlans: consents.newPlans?.granted === true,
    marketing: consents.marketing?.granted === true,
    interests: (Array.isArray(data.interests) ? data.interests : [])
      .flatMap((interest) => interestLabels.get(interest) ?? []),
    mayMessage: askedAboutOpening(data),
    messagedAtMillis: typeof queued === "number" ? queued : null,
  };
}

/** Every WhatsApp notice, newest first, and whether that is all of them. */
export async function readSignups(db: FirebaseFirestore.Firestore):
  Promise<{signups: Signup[]; complete: boolean}> {
  const rows = await db.collection(LAUNCH_WAITLIST)
    .where("channel", "==", "whatsapp").select(...FIELDS)
    .limit(MAX_NOTICES).get();
  return {
    signups: rows.docs
      .flatMap((doc) => readSignup(doc.id, doc.data() as LaunchNotice) ?? [])
      .sort((a, b) => b.askedAtMillis - a.askedAtMillis ||
        a.noticeId.localeCompare(b.noticeId)),
    complete: rows.docs.length < MAX_NOTICES,
  };
}

export const matching = (signups: readonly Signup[],
  {notice, cityKey}: SignupFilter): Signup[] => signups.filter((signup) =>
  (!notice || signup.notice === notice) &&
  (!cityKey || signup.cityKey === cityKey));

/** Different people, however often each of them asked. */
export const peopleIn = (signups: readonly Signup[]): number =>
  new Set(signups.map(({phoneE164}) => phoneE164)).size;

const WEEK_MILLIS = 7 * 24 * 3_600_000;

/** People by city and by what they asked for, busiest first. */
export function groupSignups(signups: readonly Signup[], now: number) {
  const groups = new Map<string, Signup[]>();
  for (const signup of signups) {
    const key = JSON.stringify([signup.cityKey, signup.notice]);
    groups.set(key, [...groups.get(key) ?? [], signup]);
  }
  return [...groups.values()].map((rows) => {
    const [{cityKey, cityId, label, notice}] = rows;
    // Someone who asked twice first asked at the earlier time.
    const first = new Map<string, number>();
    for (const {phoneE164, askedAtMillis} of rows) {
      first.set(phoneE164, Math.min(askedAtMillis,
        first.get(phoneE164) ?? Infinity));
    }
    return {cityKey, cityId, label, notice, people: first.size,
      last7: [...first.values()].filter((at) => at > now - WEEK_MILLIS).length,
      messaged: peopleIn(rows.filter((row) => row.messagedAtMillis !== null)),
      interests: [...interestLabels.values()].map((interest) => ({
        label: interest,
        people: peopleIn(rows.filter((row) =>
          row.interests.includes(interest)))}))
        .filter((interest) => interest.people > 0)
        .sort((a, b) => b.people - a.people)};
  }).sort((a, b) => b.people - a.people || a.label.localeCompare(b.label) ||
    a.notice.localeCompare(b.notice));
}

/** +919800000001 as +91 ••••• 0001. */
export function maskPhone(phoneE164: string): string {
  const code = parsePhoneNumberFromString(phoneE164)?.countryCallingCode;
  return `${code ? `+${code} ` : ""}••••• ${phoneE164.slice(-4)}`;
}

/** Names a row on screen without its number, which the notice id holds. */
export const signupId = (noticeId: string): string =>
  createHash("sha256").update(noticeId).digest("hex").slice(0, 24);

export const noticeLabels: Readonly<Record<Notice, string>> = {
  cityLaunch: "City opening",
  appLaunch: "App launch",
};

const yesNo = (value: boolean) => value ? "Yes" : "No";
const date = (millis: number) => new Date(millis).toISOString();

/** The download: one row for each notice, numbers in full. */
export function signupsCsv(signups: readonly Signup[]): string {
  const header = ["Phone", "City", "Asked for", "Asked at (UTC)",
    "Would come to", "Wants new plans in the city", "Agreed to marketing",
    "City opening message queued (UTC)"];
  return [header, ...signups.map((row) => [row.phoneE164, row.label,
    noticeLabels[row.notice], date(row.askedAtMillis),
    row.interests.join("; "), yesNo(row.newPlans), yesNo(row.marketing),
    row.messagedAtMillis === null ? "" : date(row.messagedAtMillis)])]
    .map((fields) => fields.map(csvField).join(",")).join("\n") + "\n";
}
