import {homePageCopy as copy} from "@content/homePage";
import {websiteCities} from "@content/markets";
import {
  parseJoinWaitlistHttpResponse,
  type JoinWaitlistHTTPRequest,
  type JoinWaitlistHTTPResponse,
} from "../../../shared/api/joinWaitlistContract";

import type {WebsiteLeadAnswers, WebsiteLeadForm} from "../../../shared/api/websiteLead";

export type LaunchNoticeReceipt = Extract<JoinWaitlistHTTPResponse, {ok: true}>;

/** How the site came to its city, as the waitlist contract records it (features/marketing/model/cityChoice's CitySource). */
type CitySource = NonNullable<JoinWaitlistHTTPRequest["citySource"]>;

/** Which catalog city the notice is for, and how the site reached it. */
export interface LaunchNoticePlace {
  readonly slug: string;
  readonly source?: CitySource;
}

/** A kind of plan the person would come to, one of the sign-up's chips. */
export type LaunchInterest = NonNullable<NonNullable<JoinWaitlistHTTPRequest["whatsapp"]>["interests"]>[number];

/**
 * The phone-only member request: the launch notice, what they would come to
 * when they picked any, and marketing only when ticked. A listed city also sends its catalog id and country, and how the
 * site reached it, so interest counts by city; `city` keeps the label older
 * readers use.
 */
export function launchNoticeRequest(city: string, phone: string, marketing: boolean, place?: LaunchNoticePlace,
  interests: readonly LaunchInterest[] = []): JoinWaitlistHTTPRequest {
  const listed = place ? websiteCities.find((item) => item.slug === place.slug) : undefined;
  return {
    city,
    ...(listed ? {cityId: listed.id, countryIsoCode: listed.countryIsoCode, ...(place?.source ? {citySource: place.source} : {})} : {}),
    role: "member",
    website: "",
    whatsapp: {phone, launchNotice: true, marketing, consentVersion: copy.notice.consentVersion,
      ...(interests.length > 0 ? {interests: [...interests]} : {})},
  };
}

/**
 * The guest app's "Get notified" request: one WhatsApp message when the app
 * is on the stores, and new plans in the city only when ticked. It is its own
 * consent purpose (appLaunchNotice), never the city-opening notice.
 */
export function appNoticeRequest(city: string, phone: string, newPlans: boolean, place?: LaunchNoticePlace): JoinWaitlistHTTPRequest {
  const base = launchNoticeRequest(city, phone, false, place);
  return {...base, whatsapp: {phone, launchNotice: true, notice: "appLaunch", newPlans, marketing: false,
    consentVersion: copy.app.notify.consentVersion}};
}

/** What a person would go to, as the city_alerts lead names it. */
export type PlanInterest = WebsiteLeadAnswers["city_alerts"]["interests"][number];

/**
 * What they would go to, from someone who ticked "new plans in my city" on
 * /app/: a city_alerts lead, the one request that takes interests, under the
 * same purpose (cityNewPlans) and the wording they ticked. The launch notice
 * itself has no place for them, so without the tick nothing is sent.
 */
export function planInterestsLead(city: string, phone: string, interests: readonly PlanInterest[], place?: LaunchNoticePlace): WebsiteLeadForm<"city_alerts"> {
  const listed = place ? websiteCities.find((item) => item.slug === place.slug) : undefined;
  return {
    kind: "city_alerts",
    phone,
    consentVersion: copy.app.notify.consentVersion,
    sourcePage: "/app/",
    entry: "app_notify_interests",
    answers: {interests: [...interests]},
    city,
    ...(listed ? {cityId: listed.id, countryIsoCode: listed.countryIsoCode, ...(place?.source ? {citySource: place.source} : {})} : {}),
  };
}

/** Posts the request to the site's waitlist route and returns the accepted receipt. */
export async function postLaunchNotice(body: JoinWaitlistHTTPRequest): Promise<LaunchNoticeReceipt> {
  const response = await fetch("/api/join-waitlist", {
    method: "POST",
    headers: {"Content-Type": "application/json"},
    body: JSON.stringify(body),
  });
  const data = parseJoinWaitlistHttpResponse(await response.json().catch(() => ({})));
  if (!response.ok || !("ok" in data)) throw new Error("error" in data ? data.error : copy.notice.failed);
  return data;
}
