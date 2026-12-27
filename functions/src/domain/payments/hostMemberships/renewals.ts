import {defineBoolean} from "firebase-functions/params";
import type {HostMembershipDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {validateHostMembershipDocument} from
  "../../../platform/generated/validators/hostMembershipDocument";
import {validateHostMembershipProgramDocument} from
  "../../../platform/generated/validators/hostMembershipProgramDocument";
import {
  canonicalMarkets,
} from "../../../platform/locations/marketConfig";
import {marketCatalogDefaultCurrencyCode} from
  "../../../platform/generated/marketCatalog";
import {pastDueGraceMillis} from "./entitlement";
import {applyPrepaidIntent, collections} from "./membershipStore";
import {
  nextPrepaidState,
  prepaidPeriodEnded,
  prepaidRenewalLeadMillis,
  prepaidStateOf,
} from "./stateMachine";

const hourMillis = 60 * 60 * 1000;
const dayMillis = 24 * hourMillis;

/** The local hour each market's renewal work runs in: 10:00 to 10:59. */
export const renewalLocalHour = 10;
/**
 * How far back the scan reaches past a period end. Longer than the grace
 * period, so a lapse held while expiry is switched off, or missed while the
 * job was down, is still applied when it runs again.
 */
export const renewalLookbackMillis = 30 * dayMillis;
/** How far ahead the scan reaches: the longest reminder lead. */
export const renewalLookaheadMillis = Math.max(
  ...Object.values(prepaidRenewalLeadMillis));
/**
 * A reminder is sent only this soon after it falls due. The job runs once a
 * day per market, so the first run after it falls due is inside the window;
 * a reminder missed for longer (the job was down, or its lanes were off) is
 * not sent late. It stays inside the messaging bridge's 48-hour lifetime.
 */
export const reminderSendWindowMillis = 36 * hourMillis;
const pageSize = 200;
const budgetMillis = 8 * 60 * 1000;

/**
 * The lapse of a prepaid member who did not renew (expired, notRenewed) is
 * off until the owner turns it on, so the pilot never ends a membership
 * before members can be reminded. Member and host choices that take effect
 * at the period end (cancel, pause, host billing pause) apply regardless.
 */
const expiryEnabled = defineBoolean("HOST_MEMBERSHIP_PREPAID_EXPIRY_ENABLED",
  {default: false});

export function prepaidExpiryEnabled(): boolean {
  return expiryEnabled.value();
}

// Each market's time zone, by the currency its memberships are bought in:
// the first catalog city that uses the currency, as the catalog orders
// them. A membership keeps the currency it was bought in.
const timeZoneByCurrency = new Map<string, string>();
for (const market of canonicalMarkets) {
  if (!timeZoneByCurrency.has(market.currencyCode)) {
    timeZoneByCurrency.set(market.currencyCode, market.timeZone);
  }
}
const defaultTimeZone =
  timeZoneByCurrency.get(marketCatalogDefaultCurrencyCode) ?? "Asia/Kolkata";

/** The time zone a membership's renewal work runs in. */
export function renewalTimeZoneFor(currency: string): string {
  return timeZoneByCurrency.get(currency.toUpperCase()) ?? defaultTimeZone;
}

/** The hour of the day, 0 to 23, at a moment in a time zone. */
export function localHour(millis: number, timeZone: string): number {
  const hour = new Intl.DateTimeFormat("en-US", {timeZone, hour: "numeric",
    hourCycle: "h23"}).formatToParts(new Date(millis))
    .find((part) => part.type === "hour")?.value;
  return Number(hour) % 24;
}

/**
 * The market time zones whose renewal hour a run scheduled at this moment
 * falls in. The job runs at the top of every UTC hour, and each local hour
 * holds exactly one such moment whatever the zone's offset, so every market
 * is acted on once a day.
 */
export function actingTimeZones(scheduledAtMillis: number): Set<string> {
  const zones = new Set([...timeZoneByCurrency.values(), defaultTimeZone]);
  return new Set([...zones].filter((zone) =>
    localHour(scheduledAtMillis, zone) === renewalLocalHour));
}

export type RenewalReminderKind = "lead" | "due";

export interface RenewalReminder {
  membershipId: string;
  kind: RenewalReminderKind;
  periodEndMillis: number;
  /** When the reminder fell due: the reported fact's time. */
  createdAtMillis: number;
}

/**
 * Whether a membership still wants a reminder of this kind for this period
 * end: a prepaid member with no cancel or pause pending, whose organizer has
 * not paused billing, who has not paid the next period (which moves the
 * period end), and whose status matches the kind (lead: active, due: the
 * renewal is due). Test-mode memberships are never reminded.
 * @param {HostMembershipDocument} membership The membership.
 * @param {object} reminder The reminder's kind and period end.
 * @param {boolean} hostPaused Whether the host's billing pause is on.
 * @return {boolean} Whether it applies.
 */
export function renewalReminderApplies(membership: HostMembershipDocument,
  reminder: Pick<RenewalReminder, "kind" | "periodEndMillis">,
  hostPaused: boolean): boolean {
  return membership.billing === "prepaid" &&
    membership.currentPeriodEndMillis === reminder.periodEndMillis &&
    membership.payment?.mode !== "test" && !membership.cancelAtPeriodEnd &&
    prepaidStateOf(membership).atPeriodEnd === "remind" && !hostPaused &&
    (reminder.kind === "lead" ?
      membership.status === "active" || membership.status === "trialing" :
      membership.status === "past_due");
}

/**
 * The reminder a prepaid membership is due now, if any. lead: the renewal
 * window has opened (3 days before a monthly period end, 7 before an annual
 * one). due: the period has ended and the grace period runs. Only while
 * renewalReminderApplies, and only within reminderSendWindowMillis of when
 * it fell due.
 * @param {HostMembershipDocument} membership The membership.
 * @param {object} params Whether the host's billing pause is on, and now.
 * @return {object | null} The reminder without its id, or null.
 */
export function renewalReminderDue(membership: HostMembershipDocument,
  params: {hostPaused: boolean; nowMillis: number}):
  Omit<RenewalReminder, "membershipId"> | null {
  const {nowMillis} = params;
  const end = membership.currentPeriodEndMillis;
  if (end === null) return null;
  const lead = prepaidRenewalLeadMillis[membership.interval];
  const reminder: Omit<RenewalReminder, "membershipId"> | null =
    nowMillis < end ?
      nowMillis >= end - lead ?
        {kind: "lead", periodEndMillis: end, createdAtMillis: end - lead} :
        null :
      nowMillis < end + pastDueGraceMillis ?
        {kind: "due", periodEndMillis: end, createdAtMillis: end} : null;
  if (!reminder ||
      !renewalReminderApplies(membership, reminder, params.hostPaused) ||
      nowMillis >= reminder.createdAtMillis + reminderSendWindowMillis) {
    return null;
  }
  return reminder;
}

/** The messaging bridge subject of one reminder; enqueued once. */
export function renewalReminderSubject(reminder: Pick<RenewalReminder,
  "membershipId" | "periodEndMillis" | "kind">): string {
  return `${reminder.membershipId}:${reminder.periodEndMillis}:` +
    reminder.kind;
}

export function parseRenewalReminderSubject(subjectId: string):
  Pick<RenewalReminder, "membershipId" | "periodEndMillis" | "kind"> | null {
  const match = /^(hm_[0-9a-f]{64}):([0-9]{1,16}):(lead|due)$/u
    .exec(subjectId);
  if (!match) return null;
  return {membershipId: match[1], periodEndMillis: Number(match[2]),
    kind: match[3] as RenewalReminderKind};
}

/**
 * Sends one reminder: the messaging context enqueues it, rechecking the
 * membership in its own transaction. held: every lane is switched off, so
 * nothing was enqueued. skipped: the membership changed, or the reminder
 * was already enqueued.
 */
export type RenewalReminderPort = (reminder: RenewalReminder,
  nowMillis: number) => Promise<"queued" | "held" | "skipped">;

export interface PrepaidRenewalsInput {
  db: FirebaseFirestore.Firestore;
  nowMillis: number;
  /** The run's scheduled time, which picks the markets it acts for. */
  scheduledAtMillis: number;
  expiryEnabled: boolean;
  remind: RenewalReminderPort;
  clock?: () => number;
  pageSize?: number;
}

export interface PrepaidRenewalsSummary {
  timeZones: string[];
  scanned: number;
  acted: number;
  periodEnds: number;
  expired: number;
  /** Members a lapse would expire now, held while expiry is off. */
  wouldExpire: number;
  queued: number;
  held: number;
  skipped: number;
  failed: number;
  /** The time budget ran out before the scan did. */
  deferred: boolean;
}

/**
 * One run of the daily prepaid renewal job, for the markets whose 10:00
 * hour the run falls in. It pages memberships by currentPeriodEndMillis
 * (one single-field range ordered by that field, no other filter, so no
 * composite index), from 30 days back to 7 days ahead, and keeps prepaid
 * ones in memory. For each, in order and each in its own transaction:
 * 1. once the period has ended, apply prepaid.atPeriodEnd (periodEnded);
 * 2. once the grace period has ended too, lapse a member still due
 *    (renewalLapsed), only while expiry is switched on, else count it;
 * 3. enqueue the reminder the membership is due, if any.
 * Every step is idempotent, so a repeated run changes and sends nothing
 * new.
 * @param {PrepaidRenewalsInput} input Firestore, times, switches and port.
 * @return {Promise<PrepaidRenewalsSummary>} Counts for the log.
 */
export async function runPrepaidRenewals(input: PrepaidRenewalsInput):
  Promise<PrepaidRenewalsSummary> {
  const {db, nowMillis} = input;
  const clock = input.clock ?? Date.now;
  const deadline = clock() + budgetMillis;
  const limit = input.pageSize ?? pageSize;
  const zones = actingTimeZones(input.scheduledAtMillis);
  const summary: PrepaidRenewalsSummary = {timeZones: [...zones].sort(),
    scanned: 0, acted: 0, periodEnds: 0, expired: 0, wouldExpire: 0,
    queued: 0, held: 0, skipped: 0, failed: 0, deferred: false};
  if (zones.size === 0) return summary;
  const hostPausedByOrganizer = new Map<string, Promise<boolean>>();
  const hostPausedFor = (organizerId: string) => {
    if (!hostPausedByOrganizer.has(organizerId)) {
      hostPausedByOrganizer.set(organizerId, db
        .collection(collections.programs).doc(organizerId).get()
        .then((snap) => {
          const program = snap.data();
          const state = validateHostMembershipProgramDocument(program) ?
            program.billingPause.state : null;
          return state === "pausing" || state === "paused";
        }));
    }
    return hostPausedByOrganizer.get(organizerId)!;
  };
  let cursor: FirebaseFirestore.QueryDocumentSnapshot | null = null;
  for (;;) {
    if (clock() >= deadline) {
      summary.deferred = true;
      break;
    }
    let query = db.collection(collections.memberships)
      .where("currentPeriodEndMillis", ">=", nowMillis - renewalLookbackMillis)
      .where("currentPeriodEndMillis", "<=", nowMillis +
        renewalLookaheadMillis)
      .orderBy("currentPeriodEndMillis")
      .limit(limit);
    if (cursor) query = query.startAfter(cursor);
    const page = await query.get();
    for (const doc of page.docs) {
      summary.scanned++;
      const membership = doc.data();
      if (!validateHostMembershipDocument(membership) ||
          membership.billing !== "prepaid" ||
          membership.status === "expired" ||
          !zones.has(renewalTimeZoneFor(membership.currency))) continue;
      summary.acted++;
      try {
        await renewOne(doc.id, membership, {db, nowMillis,
          expiryEnabled: input.expiryEnabled, remind: input.remind,
          hostPaused: await hostPausedFor(membership.organizerId)}, summary);
      } catch {
        // One membership's failure must not stall the market's run.
        summary.failed++;
      }
    }
    if (page.docs.length < limit) break;
    cursor = page.docs[page.docs.length - 1];
  }
  return summary;
}

async function renewOne(membershipId: string,
  start: HostMembershipDocument, context: {
    db: FirebaseFirestore.Firestore; nowMillis: number;
    expiryEnabled: boolean; remind: RenewalReminderPort; hostPaused: boolean;
  }, summary: PrepaidRenewalsSummary): Promise<void> {
  const {db, nowMillis, hostPaused} = context;
  let membership = start;
  if (prepaidPeriodEnded(membership, nowMillis) &&
      nextPrepaidState({current: membership, intent: "periodEnded",
        nowMillis, hostPaused}).changed) {
    const applied = await applyPrepaidIntent({db, membershipId,
      intent: "periodEnded", nowMillis});
    if (applied.changed) summary.periodEnds++;
    if (!applied.membership) return;
    membership = applied.membership;
  }
  if (nextPrepaidState({current: membership, intent: "renewalLapsed",
    nowMillis, hostPaused}).changed) {
    if (!context.expiryEnabled) {
      summary.wouldExpire++;
    } else {
      const applied = await applyPrepaidIntent({db, membershipId,
        intent: "renewalLapsed", nowMillis});
      if (applied.changed) summary.expired++;
      if (!applied.membership) return;
      membership = applied.membership;
    }
  }
  const due = renewalReminderDue(membership, {hostPaused, nowMillis});
  if (!due) return;
  const outcome = await context.remind({membershipId, ...due}, nowMillis);
  summary[outcome]++;
}
