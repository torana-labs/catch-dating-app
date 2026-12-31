import type {WebsiteAccount} from "../../../shared/firebase/firebase";
import type {AccountPlan} from "./accountRows";
import type {AccountView} from "../controllers/useWebsiteAccountController";

export type {AccountPlan} from "./accountRows";
export const accountTabs = ["plans", "following", "reviews", "details", "messages", "privacy"] as const;
export type AccountTab = (typeof accountTabs)[number];
export type AccountMessages = NonNullable<WebsiteAccount["messages"]>[number];

/** Every section the page reads: messages through the account read, the rest from listeners. */
export const accountSections = ["plans", "following", "reviews", "messages"] as const;

/** The tab named by the URL fragment (`#following`), or Plans. */
export function tabFromHash(hash: string): AccountTab {
  const value = hash.replace(/^#/u, "");
  return (accountTabs as readonly string[]).includes(value) ? value as AccountTab : "plans";
}

/** The plan id a `?pass=<eventId>` link names, or null for a missing or malformed one. */
export function passFromSearch(search: string): string | null {
  const value = new URLSearchParams(search).get("pass");
  return value && /^[A-Za-z0-9_-]{1,128}$/u.test(value) ? value : null;
}

/** The deep link that opens one plan's pass on /account/, under My plans. */
export function passHref(eventId: string): string {
  return `/account/?pass=${encodeURIComponent(eventId)}#plans`;
}

/** The same address without its `pass` parameter, so a reload does not reopen the pass. */
export function withoutPassParam(pathname: string, search: string, hash: string): string {
  const params = new URLSearchParams(search);
  params.delete("pass");
  const rest = params.toString();
  return `${pathname}${rest ? `?${rest}` : ""}${hash}`;
}

/** The soonest upcoming plan that is still on (booked or waitlisted), for the account menu. */
export function nextPlan(plans: readonly AccountPlan[]): AccountPlan | null {
  return splitPlans(plans).upcoming.find((plan) => plan.status !== "cancelled") ?? null;
}

// Plans are India-first; the page reads them in the city's own time.
const zone = "Asia/Kolkata";
const dayFormat = new Intl.DateTimeFormat("en-IN", {weekday: "short", timeZone: zone});
const dateFormat = new Intl.DateTimeFormat("en-IN", {day: "numeric", timeZone: zone});
const whenFormat = new Intl.DateTimeFormat("en-IN", {weekday: "short", day: "numeric", month: "short",
  hour: "numeric", minute: "2-digit", timeZone: zone});
const shortDate = new Intl.DateTimeFormat("en-IN", {day: "numeric", month: "short", year: "numeric", timeZone: zone});

export function dateTile(iso: string | null): {day: string; date: string} | undefined {
  if (!iso) return undefined;
  const value = new Date(iso);
  return {day: dayFormat.format(value), date: dateFormat.format(value)};
}

export function whenLabel(iso: string | null): string {
  return iso ? whenFormat.format(new Date(iso)) : "";
}

export function shortDateLabel(iso: string | null): string {
  return iso ? shortDate.format(new Date(iso)) : "";
}

/** Upcoming soonest first; past most recent first. */
export function splitPlans(plans: readonly AccountPlan[]) {
  const upcoming = plans.filter((plan) => plan.timing === "upcoming")
    .sort((a, b) => (a.startsAt ?? "").localeCompare(b.startsAt ?? ""));
  const past = plans.filter((plan) => plan.timing === "past");
  return {upcoming, past};
}

/** The pass's QR payload: the same `catch:event-ticket` code the apps show and the door scans. */
export function passPayload(eventId: string, ticketCode: string): string {
  return JSON.stringify({kind: "catch:event-ticket", v: 1, eventId, ticketCode});
}

/** The download: exactly what the page read, as a readable JSON file. */
export function accountExport(account: AccountView, exportedAt: Date): string {
  return JSON.stringify({
    exportedAt: exportedAt.toISOString(),
    account: {uid: account.uid, name: account.displayName, phoneNumber: account.phoneNumber, dateOfBirth: account.dateOfBirth},
    plans: account.plans ?? [],
    following: account.follows ?? [],
    reviews: account.reviews ?? [],
    messages: account.messages ?? [],
  }, null, 2);
}

/** A request id for one withdrawal; the contract's document id shape. */
export function requestId(): string {
  const bytes = new Uint8Array(16);
  crypto.getRandomValues(bytes);
  return Array.from(bytes, (byte) => byte.toString(16).padStart(2, "0")).join("");
}
