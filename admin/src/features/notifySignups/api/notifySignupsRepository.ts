import {httpsCallable} from "../../../shared/api/httpsCallable";
import {loadAdminCallableValidators} from "../../../generated/validators/adminCallableValidators";
import type {AdminListNotifySignupsCallablePayload} from "../../../generated/contracts/adminListNotifySignupsCallablePayload";
import type {AdminListNotifySignupsCallableResponse} from "../../../generated/contracts/adminListNotifySignupsCallableResponse";
import type {AdminManageNotifySignupsCallablePayload} from "../../../generated/contracts/adminManageNotifySignupsCallablePayload";
import type {AdminManageNotifySignupsCallableResponse} from "../../../generated/contracts/adminManageNotifySignupsCallableResponse";
import {brand} from "@catch/brand";
import {dataMode} from "../../../shared/api/dataMode";
import {functions} from "../../../shared/api/firebaseFunctions";
import {generatedMarketCities} from "../../../shared/config/generated/marketCatalog";

export type NotifySignups = AdminListNotifySignupsCallableResponse;
export type NotifySignupsManaged = AdminManageNotifySignupsCallableResponse;
export type SignupGroup = NotifySignups["groups"][number];
export type CityOpening = NonNullable<NotifySignups["opening"]>;
export type NotifySignupsAction = AdminManageNotifySignupsCallablePayload;

/** Who asked to be messaged; naming a group also asks what its city's message would do. */
export async function loadNotifySignups(group: SignupGroup | null): Promise<NotifySignups> {
  const payload: AdminListNotifySignupsCallablePayload = group ? {notice: group.notice, cityKey: group.cityKey,
    ...(group.cityId && group.notice === "cityLaunch" ? {openingCityId: group.cityId} : {})} : {};
  if (dataMode() === "sample") {
    await new Promise((resolve) => window.setTimeout(resolve, 120));
    return sampleNotifySignups(group);
  }
  const {validateAdminCallableRequest, validateAdminCallableResponse} = await loadAdminCallableValidators("adminListNotifySignups");
  validateAdminCallableRequest("adminListNotifySignups", payload);
  const response = await httpsCallable<AdminListNotifySignupsCallablePayload, NotifySignups>(functions, "adminListNotifySignups")(payload);
  validateAdminCallableResponse("adminListNotifySignups", response.data);
  return response.data;
}

/** Downloads numbers, or approves a city's message. */
export async function manageNotifySignups(payload: NotifySignupsAction): Promise<NotifySignupsManaged> {
  if (dataMode() === "sample") {
    await new Promise((resolve) => window.setTimeout(resolve, 120));
    return payload.action === "approveOpening" ? {export: null, queued: payload.people ?? 0} :
      {queued: null, export: {fileName: "get-notified-2027-01-09.csv", rowCount: 1, csv: "Phone,City\n'+15550100000,Sample\n"}};
  }
  const {validateAdminCallableRequest, validateAdminCallableResponse} = await loadAdminCallableValidators("adminManageNotifySignups");
  validateAdminCallableRequest("adminManageNotifySignups", payload);
  const response = await httpsCallable<NotifySignupsAction, NotifySignupsManaged>(functions, "adminManageNotifySignups")(payload);
  validateAdminCallableResponse("adminManageNotifySignups", response.data);
  return response.data;
}

// Sample mode. Made-up counts over the catalog's public cities.
const sampleAt = Date.parse("2027-01-09T06:30:00Z");
const day = 24 * 3_600_000;

export function sampleNotifySignups(group: SignupGroup | null, options: {canApprove?: boolean;
  blockedBy?: CityOpening["blockedBy"]} = {}): NotifySignups {
  const {canApprove = true, blockedBy = "switchedOff"} = options;
  const cities = generatedMarketCities.filter((city) => city.websiteListed);
  const live = cities.find((city) => city.lifecycle === "live")!;
  const [first, second] = cities.filter((city) => city.lifecycle === "waitlist");
  const row = (city: typeof cities[number] | null, notice: SignupGroup["notice"], people: number, last7: number, messaged = 0): SignupGroup =>
    ({cityKey: city?.marketId ?? "other:hillford", cityId: city?.marketId ?? null, label: city?.label ?? "Hillford", notice, people, last7, messaged,
      interests: notice === "cityLaunch" && city ? [{label: "Run clubs", people: Math.round(people / 2)},
        {label: "Dinners", people: Math.round(people / 3)}, {label: "Racket sports", people: Math.round(people / 5)}] : []});
  const groups = [row(first!, "cityLaunch", 184, 31), row(live, "cityLaunch", 96, 4, 0), row(live, "appLaunch", 72, 18),
    row(second!, "cityLaunch", 58, 6), row(null, "cityLaunch", 7, 1)];
  const shown = group ? groups.filter(({cityKey, notice}) => cityKey === group.cityKey && notice === group.notice) : groups;
  const isLive = group?.cityId === live.marketId;
  return {
    generatedAtMillis: sampleAt, complete: true, groups, canApproveOpening: canApprove,
    people: shown.reduce((sum, item) => sum + item.people, 0),
    signups: shown.flatMap((item, at) => [0, 1, 2].map((offset) => ({
      signupId: `${at}${offset}`.padStart(24, "0"), phoneMasked: `+91 ••••• 01${at}${offset}`, label: item.label, notice: item.notice,
      askedAtMillis: sampleAt - (at + offset * 2) * day, newPlans: item.notice === "appLaunch" && offset === 0,
      marketing: offset === 1, messagedAtMillis: null}))),
    opening: group?.cityId && group.notice === "cityLaunch" ? {
      cityId: group.cityId, label: group.label, people: isLive ? 93 : group.people, messaged: 0, stopped: isLive ? 3 : 0,
      message: isLive ? `${brand.name} is now open in ${group.label}. You asked us to message you the day we opened. See what's on: ` +
        `${brand.web.origin}/?city=${live.slug}\n\nThis is the only message we'll send about it. ` +
        `Reply STOP to stop WhatsApp messages from ${brand.name}.` : null,
      blockedBy: isLive ? blockedBy : "cityNotOpen", reviewHash: "0".repeat(64)} : null,
    recentExports: [{byUid: "sample-owner", atMillis: sampleAt - 2 * day, people: 72, label: `App launch, ${live.label}`}],
  };
}
