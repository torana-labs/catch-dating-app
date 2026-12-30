import * as admin from "firebase-admin";
import {logger} from "firebase-functions";
import {onSchedule} from "firebase-functions/v2/scheduler";
import type {CityPlansDocument} from
  "../../platform/generated/cityPlansDocument";
import {canonicalMarkets} from "../../platform/locations/marketConfig";
import {sendMessage, type SendToDevice} from
  "../../platform/messaging/sendMessage";
import {activityNotificationId, createActivityForActiveUserIfAbsent} from
  "../../platform/push/notifications";
import {readRecord, readRecords} from
  "../../platform/records/checkedReads";
import {validateCityPlansDocument} from
  "../../platform/generated/validators/cityPlansDocument";
import {validateUserProfileDocument} from
  "../../platform/generated/validators/userProfileDocument";

/**
 * The weekly round-up: on Thursday evening, what is on in someone's city over
 * the next seven days, for people who turned it on. In the app only.
 */

const DAY = 24 * 60 * 60 * 1000;
const SEND_HOUR = 18;
/** Fewer plans than this is not worth a notification. */
const MIN_PLANS = 3;
const PAGE = 200;
/** Messages under way at once. */
const AT_ONCE = 20;

export interface RoundupDeps {
  db: () => FirebaseFirestore.Firestore;
  now: () => number;
  pageSize: number;
  sendToDevice?: SendToDevice;
}

type City = Pick<(typeof canonicalMarkets)[number],
  "marketId" | "slug" | "timeZone" | "launchStatus">;
type Plans = Pick<CityPlansDocument, "cityLabel" | "status" | "plans">;
type Format = Plans["plans"][number]["format"];

/** The city's own date when it is Thursday evening there, else null. */
export function roundupDay(timeZone: string, now: number): string | null {
  const parts = Object.fromEntries(new Intl.DateTimeFormat("en-CA", {
    timeZone, weekday: "short", year: "numeric", month: "2-digit",
    day: "2-digit", hour: "2-digit", hourCycle: "h23",
  }).formatToParts(now).map((part) => [part.type, part.value]));
  return parts.weekday === "Thu" && Number(parts.hour) === SEND_HOUR ?
    `${parts.year}-${parts.month}-${parts.day}` : null;
}

const formatNames: Readonly<Record<Exclude<Format, "other">,
  readonly [one: string, many: string]>> = {
    run: ["run", "runs"],
    dinner: ["dinner", "dinners"],
    games: ["game night", "game nights"],
    courts: ["court session", "court sessions"],
    nightsOut: ["night out", "nights out"],
  };

/** What the round-up says, or null in a week with too little on. */
export function roundupCopy(city: Plans, now: number):
  {title: string; body: string} | null {
  if (city.status !== "live") return null;
  const plans = city.plans.filter((plan) => {
    const start = Date.parse(plan.startTime);
    return start > now && start < now + 7 * DAY;
  });
  if (plans.length < MIN_PLANS) return null;
  const kinds = (Object.keys(formatNames) as (keyof typeof formatNames)[])
    .map((format) => ({names: formatNames[format],
      count: plans.filter((plan) => plan.format === format).length}))
    .filter(({count}) => count > 0)
    .sort((a, b) => b.count - a.count)
    .slice(0, 2);
  const named = kinds.reduce((total, {count}) => total + count, 0);
  const list = [
    ...kinds.map(({names, count}) => `${count} ${names[count === 1 ? 0 : 1]}`),
    ...(named > 0 && plans.length > named ?
      [`${plans.length - named} more`] : []),
  ];
  const what = list.length > 1 ?
    `${list.slice(0, -1).join(", ")} and ${list.at(-1)}` : list[0];
  return {
    title: `${plans.length} plans in ${city.cityLabel} this week`,
    body: what ? `${what}. Open Explore to pick one.` :
      "Open Explore to pick one.",
  };
}

/**
 * Sends the round-up in every city where it is Thursday evening. Running it
 * again is safe: a person's Activity entry for the day is made once, and only
 * making it sends.
 */
export async function sendWeeklyRoundups(deps: RoundupDeps,
  cities: readonly City[] = canonicalMarkets): Promise<number> {
  let sent = 0;
  for (const city of cities) {
    const day = city.launchStatus === "launched" ?
      roundupDay(city.timeZone, deps.now()) : null;
    if (!day) continue;
    const snap = await deps.db().collection("cityPlans").doc(city.slug).get();
    const copy = snap.exists ?
      roundupCopy(readRecord(snap,
        validateCityPlansDocument), deps.now()) : null;
    if (copy) sent += await sendToCity(deps, city, day, copy);
  }
  return sent;
}

async function sendToCity(deps: RoundupDeps, city: City, day: string,
  copy: {title: string; body: string}): Promise<number> {
  const db = deps.db();
  // Its Activity entry has a type every installed app can read: an unknown one
  // fails the whole list in apps from before 18 December 2026.
  const type = "organizerUpdate";
  const id = activityNotificationId(type, `weeklyRoundup_${day}`);
  let sent = 0;
  let after: string | null = null;
  for (;;) {
    let query = db.collection("users")
      .where("prefsWeeklyDigest", "==", true)
      .where("city", "==", city.marketId)
      .orderBy(admin.firestore.FieldPath.documentId())
      .limit(deps.pageSize);
    if (after) query = query.startAfter(after);
    const people = (await query.get()).docs;
    for (let i = 0; i < people.length; i += AT_ONCE) {
      const told = await Promise.all(readRecords(people.slice(i, i + AT_ONCE),
        validateUserProfileDocument)
        .map(async ({snap: person, data}) => {
          const made = await createActivityForActiveUserIfAbsent(db, {
            id, uid: person.id, type, ...copy,
            createdAt: admin.firestore.Timestamp.fromMillis(deps.now())});
          if (made !== "created") return false;
          const outcome = await sendMessage(db, {type: "weeklyRoundup",
            uid: person.id, person: {settings: data},
            content: {type: "weeklyRoundup", ...copy, notificationId: id}},
          deps.sendToDevice);
          return outcome.status === "accepted";
        }));
      sent += told.filter(Boolean).length;
    }
    if (people.length < deps.pageSize) return sent;
    after = people[people.length - 1].id;
  }
}

/** Hourly, because cities reach Thursday evening at different times. */
export const sendWeeklyRoundup = onSchedule({
  schedule: "0 * * * *", timeZone: "Asia/Kolkata", timeoutSeconds: 540,
  maxInstances: 1, retryCount: 2,
}, async () => {
  const sent = await sendWeeklyRoundups({db: () => admin.firestore(),
    now: () => Date.now(), pageSize: PAGE});
  if (sent) logger.info("The weekly round-up was sent.", {sent});
});
