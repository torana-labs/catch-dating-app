import {brand} from "@catch/brand";
import {interpolateContent as fill} from "@content/interpolate";
import {websiteCities} from "@content/markets";
import {tryItComeBackCopy} from "@content/tryItDrafts";
import type {TryItDrafts, TryItDraftsLinkStatus} from "../../../shared/firebase/firebase";

/** Where a phone number's drafts open, on any device. */
export const draftsPath = "/host/drafts/";
export const draftsUrl = new URL(draftsPath, brand.web.origin).href;

/** The two calls behind coming back to a draft: reading them, and asking for the link on WhatsApp. */
export interface TryItDraftsClient {
  read(): Promise<TryItDrafts>;
  sendLink(): Promise<TryItDraftsLinkStatus>;
}

export const siteTryItDraftsClient: TryItDraftsClient = {
  read: async () => (await import("../../../shared/firebase/firebase")).readTryItDrafts(),
  sendLink: async () => (await import("../../../shared/firebase/firebase")).sendTryItDraftsLink(),
};

/** The visitor's own WhatsApp chat with the drafts link typed in, ready to send to themselves. */
export function selfSendHref(phone: string): string {
  return `https://wa.me/${phone.replace(/\D/gu, "")}?text=${encodeURIComponent(fill(tryItComeBackCopy.selfMessage, {link: draftsUrl}))}`;
}

/** "30 January" for the last day drafts are kept, in the site's first market. */
export function keepDate(deletesAt: string, timeZone = websiteCities[0]?.timezone ?? "UTC"): string {
  return new Intl.DateTimeFormat("en-GB", {timeZone, day: "numeric", month: "long"}).format(new Date(deletesAt));
}

/** Whether an event's day has not passed yet, so tools can still work on it. */
export function isUpcoming(localDate: string, now: Date = new Date(), timeZone = websiteCities[0]?.timezone ?? "UTC"): boolean {
  return localDate >= new Intl.DateTimeFormat("en-CA", {timeZone, year: "numeric", month: "2-digit", day: "2-digit"}).format(now);
}
