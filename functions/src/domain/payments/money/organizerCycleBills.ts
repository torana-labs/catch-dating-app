import * as logger from "firebase-functions/logger";
import {HttpsError} from "firebase-functions/v2/https";
import {effectiveCommercialTerms, readCommercialTerms} from
  "../commercialTerms/resolver";
import type {CommercialTerms} from "../commercialTerms/terms";
import {growthFactsCollection} from "../growth/organizerGrowthFacts";
import type {
  OrganizerBillDocument,
  OrganizerBillingCycleDocument,
  OrganizerGrowthFactsDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {validateOrganizerBillDocument} from
  "../../../platform/generated/validators/organizerBillDocument";
import {validateOrganizerBillingCycleDocument} from
  "../../../platform/generated/validators/organizerBillingCycleDocument";
import {
  closedCycles,
  cycleBillId,
  cycleBillingEpochMillis,
  cycleCapMinor,
  cycleLengthMillis,
  firstCycle,
  type CycleWindow,
} from "./billCycles";
import {
  billOwnTotalMinor,
  billWithMessages,
  computeBill,
  messagesAloneMinimumMinor,
  monthOf,
  type BillablePayment,
  type RefundCreditSource,
} from "./billComputation";
import {refundCreditSources, refundCreditWindowStart} from
  "./billRefundCredits";
import {billablePaymentsByOrganizer} from "./billSources";
import {dayMillis, trialAnchorsFromFacts, trialWindow} from "./hostTrial";
import {messageWindow, readSettledCharges, type MessageWindow,
  type SettledCharge} from "./messageChargeTotals";
import {readMoneySettings} from "./moneySettings";
import {prepareNominatorCredit} from "./nominatorCredits";
import {
  nextEarnedReward,
  organizerReferralsCollection,
  prepareReferralReward,
  referralRewardNote,
  referralsByReferrerQuery,
  referralWithReward,
  type OrganizerReferral,
} from "./organizerReferrals";
import {billingPlanForCycle, planOfBill, type BillingPlan} from
  "./billingPlan";
import {readRecord, readRecordIfAny, readRecords, unlessBroken} from
  "../../../platform/records/checkedReads";
import {validateOrganizerBillingPlanDocument} from
  "../../../platform/generated/validators/organizerBillingPlanDocument";
import {validateOrganizerGrowthFactsDocument} from
  "../../../platform/generated/validators/organizerGrowthFactsDocument";
import {validateOrganizerReferralDocument} from
  "../../../platform/generated/validators/organizerReferralDocument";

/**
 * Rolling cycle bills (#1126): once a day, every organizer whose free trial
 * has ended gets a bill for each billing cycle that has closed, in arrears.
 * A cycle with nothing to bill advances the organizer's cycle pointer without
 * a bill. WhatsApp messages sent from the platform's number go on the bill at
 * what they cost, whatever the plan or trial (owner, 27 Dec 2026).
 *
 * Staff review (owner, 9 Nov 2026): until staff have sent two of a host's
 * cycle bills, every new cycle bill waits for staff to review and send it.
 * From then on a new cycle bill is sent automatically by the daily run about
 * a day after it is made, unless staff hold the bill or the organizer. The
 * count is of cycle bills actually sent, so it counts cycles, never calendar
 * months, and a free bill (nothing due) or a bill prepaid by the tools-only
 * purchase, which are never sent, does not use up the review.
 */
export const organizerBillingCyclesCollection = "organizerBillingCycles";
export const organizerBillsCollectionName = "organizerBills";
const organizerBillingPlansCollectionName = "organizerBillingPlans";
const historyLimit = 60;
const pageSize = 300;

/** Cycle bills staff send before later ones are sent automatically. */
export const staffReviewedCycles = 2;
/** A bill sent automatically goes out this long after it is made. */
export const autoSendDelayMillis = dayMillis;
/** Slack for the daily run firing a little earlier than a day after. */
export const autoSendToleranceMillis = 60 * 60 * 1000;

type Db = FirebaseFirestore.Firestore;
type Bill = OrganizerBillDocument;
type Pointer = OrganizerBillingCycleDocument;

export interface CycleBillDeps {
  db: () => Db;
  now: () => number;
}

interface OrganizerWork {
  organizerId: string;
  terms: CommercialTerms;
  platformRevision: number;
  organizerRevision: number;
  ownTerms: boolean;
  trialEndsAtMillis: number;
  pointer: Pointer;
  cycles: CycleWindow[];
  /** Cycle bills of this organizer that staff have sent. */
  reviewedCycles: number;
  /** The organizer's bills when the run began, to size the payment read. */
  bills: Bill[];
}

function checkedBill(bill: Bill): Bill {
  const id = bill.billId;
  if (!validateOrganizerBillDocument(bill)) {
    throw new HttpsError("internal", `Bill ${id} is not valid.`);
  }
  return bill;
}

/**
 * Whether a bill counts toward the staff review of a host's first cycles: a
 * cycle bill that was sent. Calendar-month bills, free bills and bills
 * prepaid by the tools-only purchase are never sent and do not count.
 * @param {Bill} bill A bill.
 * @return {boolean} Whether it was a reviewed cycle.
 */
export function isReviewedCycleBill(bill: Pick<Bill, "periodKind" |
  "sentAtMillis">): boolean {
  return bill.periodKind === "cycle" && bill.sentAtMillis !== null;
}

/**
 * When a new cycle bill is sent automatically, or null when staff must
 * review and send it.
 * @param {number} reviewedCycles Cycle bills of the organizer already sent.
 * @param {number} nowMillis When the bill is made.
 * @return {number|null} Automatic send time.
 */
export function autoSendAtFor(reviewedCycles: number, nowMillis: number):
  number | null {
  return reviewedCycles >= staffReviewedCycles ?
    nowMillis + autoSendDelayMillis : null;
}

/**
 * Validates a cycle pointer before it is written.
 * @param {Pointer} pointer Pointer.
 * @return {Pointer} The same pointer.
 */
export function checkedPointer(pointer: Pointer): Pointer {
  const id = pointer.organizerId;
  if (!validateOrganizerBillingCycleDocument(pointer)) {
    throw new HttpsError("internal",
      `Billing cycle pointer ${id} is not valid.`);
  }
  return pointer;
}

/**
 * One organizer's bills, in no particular order.
 * @param {Db} db Firestore.
 * @param {string} organizerId Organizer.
 * @return {FirebaseFirestore.Query} Its bills.
 */
function organizerBillsQuery(db: Db, organizerId: string):
  FirebaseFirestore.Query {
  return db.collection(organizerBillsCollectionName)
    .where("organizerId", "==", organizerId).limit(240);
}

/**
 * When the organizer's calendar-month bills end: payments before it were
 * already billed (or forgiven) by a month bill and are never counted again.
 * @param {Db} db Firestore.
 * @param {string} organizerId Organizer.
 * @return {Promise<number>} Count-from instant.
 */
export async function legacyBilledThroughMillis(db: Db, organizerId: string):
  Promise<number> {
  const snap = await db.collection(organizerBillsCollectionName)
    .where("organizerId", "==", organizerId).limit(240).get();
  let through = cycleBillingEpochMillis;
  for (const doc of snap.docs) {
    const bill = readRecord(doc, validateOrganizerBillDocument);
    if ((bill.periodKind ?? "calendarMonth") === "calendarMonth") {
      through = Math.max(through, bill.periodEndMillis);
    }
  }
  return through;
}

/**
 * What one organizer has to bill now, or null when nothing has closed.
 * @param {Db} db Firestore.
 * @param {string} organizerId Organizer.
 * @param {OrganizerGrowthFactsDocument|undefined} facts Growth facts.
 * @param {number} nowMillis Now.
 * @return {Promise<OrganizerWork|null>} Work for the organizer.
 */
async function organizerWork(db: Db, organizerId: string,
  facts: OrganizerGrowthFactsDocument | undefined, nowMillis: number):
  Promise<OrganizerWork | null> {
  const stored = await readCommercialTerms({db, organizerId});
  const terms = effectiveCommercialTerms(stored);
  if (!terms || !stored.platform) return null;
  const lengthMillis = cycleLengthMillis(terms);
  if (lengthMillis === null) {
    logger.error("Commission cycle anchor is not implemented.",
      {organizerId, anchor: terms.commission.cycleAnchor});
    return null;
  }
  const pointerRef = db.collection(organizerBillingCyclesCollection)
    .doc(organizerId);
  let pointer = readRecordIfAny(await pointerRef.get(),
    validateOrganizerBillingCycleDocument);
  if (!pointer) {
    const window = trialWindow(trialAnchorsFromFacts(facts),
      terms.trial.days);
    if (!window || window.endsAtMillis > nowMillis) return null;
    const first = firstCycle({trialEndsAtMillis: window.endsAtMillis,
      lengthMillis,
      countFromMillis: await legacyBilledThroughMillis(db, organizerId)});
    pointer = {schemaVersion: 1, organizerId,
      trialEndsAtMillis: window.endsAtMillis,
      countFromMillis: first.countFromMillis,
      nextCycleNumber: first.nextCycleNumber,
      nextCycleStartMillis: first.nextCycleStartMillis,
      lastBillId: null, createdAtMillis: nowMillis,
      updatedAtMillis: nowMillis};
  }
  const cycles = closedCycles({pointer: pointer, lengthMillis,
    countFromMillis: pointer.countFromMillis, nowMillis});
  if (cycles.length === 0) return null;
  const bills = (await organizerBillsQuery(db, organizerId).get()).docs
    .map((doc) => readRecord(doc, validateOrganizerBillDocument));
  return {organizerId, terms, platformRevision: stored.platform.revision,
    organizerRevision: stored.organizer?.revision ?? 0,
    ownTerms: stored.organizer !== null,
    trialEndsAtMillis: pointer.trialEndsAtMillis, pointer, cycles, bills,
    reviewedCycles: bills.filter(isReviewedCycleBill).length};
}

/**
 * Every organizer that may owe a cycle: those with a cycle pointer or a
 * dated first event or paid booking, and those holding a tools-only plan.
 * @param {Db} db Firestore.
 * @return {Promise<Map>} Growth facts by organizer (undefined when none).
 */
async function candidateOrganizers(db: Db):
  Promise<Map<string, OrganizerGrowthFactsDocument | undefined>> {
  const result = new Map<string, OrganizerGrowthFactsDocument | undefined>();
  let cursor: FirebaseFirestore.QueryDocumentSnapshot | null = null;
  for (;;) {
    const query = db.collection(growthFactsCollection).orderBy("__name__")
      .limit(pageSize);
    const snap: FirebaseFirestore.QuerySnapshot = await (cursor ?
      query.startAfter(cursor) : query).get();
    for (const {snap: doc, data: facts} of readRecords(snap.docs,
      validateOrganizerGrowthFactsDocument)) {
      const milestones = facts.milestones;
      if (milestones?.firstEventAt || milestones?.firstPaidBookingAt) {
        result.set(doc.id, facts);
      }
    }
    if (snap.size < pageSize) break;
    cursor = snap.docs[snap.docs.length - 1];
  }
  return result;
}

/**
 * The figures and stored shape of one cycle bill.
 * @param {object} input Organizer work, cycle, payments, plan and settings.
 * @return {Bill} A new bill, or the existing one recomputed.
 */
export function cycleBill(input: {
  work: Pick<OrganizerWork, "organizerId" | "terms" | "platformRevision" |
    "organizerRevision" | "ownTerms" | "trialEndsAtMillis">;
  cycle: CycleWindow; payments: BillablePayment[]; plan: BillingPlan;
  organizerName: string; gstRegistered: boolean; gstRateBasisPoints: number;
  current: Bill | undefined; nowMillis: number; actorUid: string | null;
  /** For a new bill: when it is sent automatically, or null for staff. */
  autoSendAtMillis?: number | null;
  /** Refund credit owed from earlier bills, oldest first. */
  credit?: RefundCreditSource[];
  /**
   * A host referral reward to make this bill free with, if it has
   * something to bill. The caller computes such a bill without refund
   * credit, so the credit carries forward untouched.
   */
  referralReward?: Pick<OrganizerReferral, "referredOrganizerId" |
    "referredOrganizerName"> | null;
  /**
   * For a new bill: message charges waiting to be billed. When they are all
   * that is due and come to too little, they wait for the next bill. A
   * recomputed bill keeps the ones it was made with.
   */
  messages?: MessageWindow | null;
}): Bill | null {
  const {work, cycle, current, nowMillis} = input;
  const figures = computeBill({
    payments: input.payments.filter((payment) =>
      payment.capturedAtMillis >= cycle.countFromMillis &&
      payment.capturedAtMillis < cycle.endMillis),
    terms: work.terms,
    trialEndsAtMillis: work.trialEndsAtMillis,
    capMinor: cycleCapMinor(work.terms.commission.capMinor, cycle),
    plan: input.plan,
    gstRegistered: input.gstRegistered,
    gstRateBasisPoints: input.gstRateBasisPoints,
    credit: input.credit});
  // A host referral reward waives everything the cycle would bill, except
  // the message charges, which WhatsApp charged for.
  const reward = input.referralReward && figures.totalMinor > 0 ? {
    referredOrganizerId: input.referralReward.referredOrganizerId,
    waivedMinor: figures.totalMinor} : null;
  const waiting = input.messages ?? null;
  const messages = current ? current.messages ?? null :
    waiting && ((figures.totalMinor > 0 && !reward) ||
      waiting.amountMinor >= messagesAloneMinimumMinor) ? waiting : null;
  // A cycle with nothing to bill makes no bill; one that refund credit
  // brought to zero does, so the credit it used is recorded.
  // One whose withholding went over the cap does too, to record what Catch
  // owes back.
  if (!current && !messages && figures.totalMinor === 0 &&
    !figures.refundCredit?.appliedMinor && figures.commission.trialWaivedMinor === 0 &&
    !figures.commission.overCapWithheldMinor) return null;
  const id = cycleBillId(work.organizerId, cycle.startMillis);
  if (reward) {
    figures.commission = {...figures.commission, amountMinor: 0};
    figures.gst = {...figures.gst, amountMinor: 0};
    figures.totalMinor = 0;
    figures.refundCredit = null;
  }
  const billed = billWithMessages(figures, messages, work.terms);
  const status = billed.totalMinor > 0 ? "toSend" as const : "free" as const;
  // A recomputed bill keeps how it is sent; one that was free, and now has
  // something to bill, waits for staff.
  const autoSendAtMillis = status !== "toSend" ? null : current ?
    current.status === "toSend" ? current.autoSendAtMillis ?? null : null :
    input.autoSendAtMillis ?? null;
  const base: Bill = current ?? {schemaVersion: 1, billId: id,
    organizerId: work.organizerId, organizerName: "",
    month: monthOf(cycle.endMillis - 1), periodStartMillis: cycle.startMillis,
    periodEndMillis: cycle.endMillis, revision: 0, status: "toSend",
    ...billed, terms: {platformRevision: 0, organizerRevision: 0,
      ownTerms: false},
    invoiceNumber: null, dueAtMillis: null, paymentLink: null,
    sentAtMillis: null, reminders: [], paidAtMillis: null, paidMinor: null,
    paidVia: null, writtenOffAtMillis: null, history: [],
    generatedAtMillis: nowMillis, updatedAtMillis: nowMillis};
  return checkedBill({...base, ...billed,
    organizerName: input.organizerName.slice(0, 160),
    periodKind: "cycle", cycleNumber: cycle.cycleNumber,
    countFromMillis: cycle.countFromMillis,
    revision: base.revision + 1,
    status, autoSendAtMillis, sendHold: current?.sendHold ?? null,
    ...(reward ? {referralReward: reward} :
      current?.referralReward ? {referralReward: null} : {}),
    terms: {platformRevision: work.platformRevision,
      organizerRevision: work.organizerRevision, ownTerms: work.ownTerms},
    history: [...base.history, {atMillis: nowMillis,
      action: current ? "regenerated" as const : "generated" as const,
      byUid: input.actorUid, note: reward && input.referralReward ?
        referralRewardNote(input.referralReward) : null}]
      .slice(-historyLimit),
    generatedAtMillis: nowMillis, updatedAtMillis: nowMillis});
}

/**
 * A charge is stamped just before it is saved. Charges this recent wait for
 * the next bill, so one still being saved can never fall between two bills.
 */
const chargeSettleMarginMillis = 10 * 60 * 1000;
const billChargeReadLimit = {read: 500_000, pageSize: 1000};

/**
 * Message charges not on a bill yet. The rest of the bill does not depend on
 * them: when they cannot be read, the bill is made without them and they
 * wait for the next one.
 */
async function chargesToBill(db: Db, item: OrganizerWork, nowMillis: number):
  Promise<SettledCharge[]> {
  try {
    return await readSettledCharges(db, {organizerId: item.organizerId,
      fromMillis: item.pointer.messagesBilledThroughMillis ?? 0,
      toMillis: nowMillis}, billChargeReadLimit);
  } catch (error) {
    logger.error("Message charges were left for the next bill.", {
      organizerId: item.organizerId,
      error: error instanceof Error ? error.message : String(error)});
    return [];
  }
}

/**
 * Makes the bill of every cycle that has closed, for every organizer, and
 * advances each organizer's cycle pointer in the same transaction, so a
 * cycle is billed at most once however often this runs.
 * @param {CycleBillDeps} deps Dependencies.
 * @param {string|null} actorUid Staff member, or null for the schedule.
 * @return {Promise<number>} Bills written.
 */
export async function generateCycleBills(deps: CycleBillDeps,
  actorUid: string | null): Promise<number> {
  const db = deps.db();
  const now = deps.now();
  const candidates = await candidateOrganizers(db);
  const work: OrganizerWork[] = [];
  for (const [organizerId, facts] of candidates) {
    // An organizer whose records can't be read is billed once they can.
    const item = await unlessBroken(() =>
      organizerWork(db, organizerId, facts, now));
    if (item) work.push(item);
  }
  if (work.length === 0) return 0;
  // Earlier bills that may owe refund credit need their payments too.
  const from = Math.min(...work.flatMap((item) => [
    ...item.cycles.map((cycle) => cycle.countFromMillis),
    refundCreditWindowStart(item.bills, item.cycles[0].startMillis, now) ??
      Infinity]));
  const to = Math.max(...work.flatMap((item) =>
    item.cycles.map((cycle) => cycle.endMillis)));
  const byOrganizer = await billablePaymentsByOrganizer(db, from, to);
  const {settings} = await readMoneySettings(db);
  let written = 0;
  for (const item of work) {
    const charges = await chargesToBill(db, item, now);
    const organizerSnap = await db.collection("organizers")
      .doc(item.organizerId).get();
    const organizerName = String(organizerSnap.data()?.name ??
      item.organizerId);
    for (const cycle of item.cycles) {
      const plan = await billingPlanForCycle({db,
        organizerId: item.organizerId, cycle, terms: item.terms});
      const pointerRef = db.collection(organizerBillingCyclesCollection)
        .doc(item.organizerId);
      const billRef = db.collection(organizerBillsCollectionName)
        .doc(cycleBillId(item.organizerId, cycle.startMillis));
      const planRef = db.collection(organizerBillingPlansCollectionName)
        .doc(item.organizerId);
      const wrote = await unlessBroken(() => db.runTransaction(async (tx) => {
        const [pointerSnap, billSnap, planSnap, billsSnap, referralsSnap] =
          await Promise.all([tx.get(pointerRef), tx.get(billRef),
            tx.get(planRef), tx.get(organizerBillsQuery(db, item.organizerId)),
            tx.get(referralsByReferrerQuery(db, item.organizerId))]);
        const pointer = readRecordIfAny(pointerSnap,
          validateOrganizerBillingCycleDocument) ??
          item.pointer;
        // Another run already billed this cycle.
        if (pointer.nextCycleStartMillis !== cycle.startMillis ||
            billSnap.exists) {
          return false;
        }
        const storedPlan = readRecordIfAny(planSnap,
          validateOrganizerBillingPlanDocument);
        // The web purchase prepaid the first tools-only cycle, once.
        const prepaid = plan.kind === "toolsOnly" ? plan.prepaid : null;
        const usesPrepaid = prepaid !== null &&
          storedPlan?.prepaidBillId === null;
        const payments = byOrganizer.get(item.organizerId) ?? [];
        // A prepaid bill is already paid, so its message charges wait.
        const messagesThrough = Math.min(cycle.endMillis,
          now - chargeSettleMarginMillis);
        const messages = usesPrepaid ? null : messageWindow(charges,
          pointer.messagesBilledThroughMillis ?? 0, messagesThrough);
        const billInput = {work: item, cycle, payments, plan, messages,
          organizerName, gstRegistered: settings.gstRegistered,
          gstRateBasisPoints: settings.gstRateBasisPoints, current: undefined,
          nowMillis: now, actorUid,
          autoSendAtMillis: autoSendAtFor(item.reviewedCycles, now)};
        let bill = cycleBill({...billInput,
          // A prepaid bill is already paid; credit waits for the next one.
          credit: usesPrepaid ? undefined : refundCreditSources({
            billId: billRef.id, periodStartMillis: cycle.startMillis,
            bills: billsSnap.docs.map((doc) => readRecord(doc,
              validateOrganizerBillDocument)), payments,
            terms: item.terms, nowMillis: now})});
        // A host referral reward makes the next bill with something to
        // bill free (never a prepaid one), oldest reward first. The bill is
        // made without refund credit, so the credit waits for the next. One
        // with only message charges has nothing the reward can take off.
        const reward = bill?.status === "toSend" && !usesPrepaid &&
          billOwnTotalMinor(bill) > 0 ?
          nextEarnedReward(referralsSnap.docs.map((doc) =>
            readRecord(doc, validateOrganizerReferralDocument))) : null;
        if (reward) {
          bill = cycleBill({...billInput, referralReward: reward});
        }
        let credit: () => unknown = () => null;
        let earned: () => unknown = () => null;
        if (bill && prepaid && usesPrepaid && storedPlan) {
          // The purchase paid for this cycle at the fee it was bought at;
          // GST switched on since is not charged on top.
          bill = checkedBill({...bill, status: "paid", autoSendAtMillis: null,
            paidAtMillis: prepaid.paidAtMillis, paidMinor: prepaid.paidMinor,
            paidVia: "planPurchase", history: [...bill.history,
              {atMillis: now, action: "paid" as const, byUid: null,
                note: "Prepaid by the tools-only purchase"}]
              .slice(-historyLimit)});
          credit = await prepareNominatorCredit(db, tx, bill, now);
          earned = await prepareReferralReward(db, tx, bill, now);
          tx.set(planRef, {...storedPlan, prepaidBillId: bill.billId,
            revision: storedPlan.revision + 1, updatedAtMillis: now,
            history: [...storedPlan.history, {atMillis: now,
              action: "prepaidUsed" as const, byUid: null}]
              .slice(-historyLimit)});
        }
        if (bill) tx.set(billRef, bill);
        if (reward && bill?.referralReward) {
          tx.set(db.collection(organizerReferralsCollection)
            .doc(reward.referredOrganizerId),
          referralWithReward(reward, bill.billId, now));
        }
        credit();
        earned();
        tx.set(pointerRef, checkedPointer({...pointer,
          nextCycleNumber: cycle.cycleNumber + 1,
          nextCycleStartMillis: cycle.endMillis,
          lastBillId: bill ? bill.billId : pointer.lastBillId,
          ...(bill?.messages ?
            {messagesBilledThroughMillis: bill.messages.toMillis} : {}),
          updatedAtMillis: now}));
        return bill !== null;
      }));
      // The next cycle follows on from this one, so it waits too.
      if (wrote === null) break;
      if (wrote) written++;
    }
  }
  return written;
}

/**
 * Recomputes every cycle bill not yet sent, so staff send figures that
 * include refunds made since the cycle closed. Sent and closed bills keep
 * their figures.
 * @param {CycleBillDeps} deps Dependencies.
 * @param {string|null} actorUid Staff member, or null for the daily run.
 * @param {ReadonlySet<string>} onlyBillIds Only these bills, when given.
 * @return {Promise<number>} Bills rewritten.
 */
export async function regenerateToSendCycleBills(deps: CycleBillDeps,
  actorUid: string | null, onlyBillIds?: ReadonlySet<string>):
  Promise<number> {
  const db = deps.db();
  const now = deps.now();
  const snap = await db.collection(organizerBillsCollectionName)
    .where("status", "in", ["toSend", "free"]).limit(500).get();
  const bills = snap.docs.map((doc) => readRecord(doc,
    validateOrganizerBillDocument))
    .filter((bill) => bill.periodKind === "cycle" &&
      (!onlyBillIds || onlyBillIds.has(bill.billId)));
  if (bills.length === 0) return 0;
  // Earlier bills that may owe refund credit need their payments too.
  const creditStarts = await Promise.all([...new Set(bills.map((bill) =>
    bill.organizerId))].map(async (organizerId) => {
    const own = (await organizerBillsQuery(db, organizerId).get()).docs
      .map((doc) => readRecord(doc, validateOrganizerBillDocument));
    return Math.min(...bills.filter((bill) => bill.organizerId === organizerId)
      .map((bill) => refundCreditWindowStart(own, bill.periodStartMillis,
        now) ?? Infinity));
  }));
  const from = Math.min(...creditStarts, ...bills.map((bill) =>
    bill.countFromMillis ?? bill.periodStartMillis));
  const to = Math.max(...bills.map((bill) => bill.periodEndMillis));
  const byOrganizer = await billablePaymentsByOrganizer(db, from, to);
  const {settings} = await readMoneySettings(db);
  let written = 0;
  for (const stale of bills) {
    const stored = await readCommercialTerms({db,
      organizerId: stale.organizerId});
    const terms = effectiveCommercialTerms(stored);
    if (!terms || !stored.platform) continue;
    const cycle: CycleWindow = {cycleNumber: stale.cycleNumber ?? 1,
      startMillis: stale.periodStartMillis, endMillis: stale.periodEndMillis,
      countFromMillis: stale.countFromMillis ?? stale.periodStartMillis};
    // A bill keeps the plan it was made on (#1126: never both).
    const plan = planOfBill(stale);
    const ref = db.collection(organizerBillsCollectionName).doc(stale.billId);
    const wrote = await unlessBroken(() => db.runTransaction(async (tx) => {
      const [currentSnap, billsSnap] = await Promise.all([tx.get(ref),
        tx.get(organizerBillsQuery(db, stale.organizerId))]);
      const current = readRecordIfAny(currentSnap,
        validateOrganizerBillDocument);
      if (!current || !["toSend", "free"].includes(current.status) ||
          current.revision !== stale.revision) return false;
      // A free month from a host referral stays free while there is
      // something to waive, and is given back when there is not.
      const rewardRef = current.referralReward ?
        db.collection(organizerReferralsCollection)
          .doc(current.referralReward.referredOrganizerId) : null;
      const referral = rewardRef ? readRecordIfAny(await tx.get(rewardRef),
        validateOrganizerReferralDocument) : undefined;
      const payments = byOrganizer.get(stale.organizerId) ?? [];
      const bill = cycleBill({work: {organizerId: stale.organizerId, terms,
        platformRevision: stored.platform!.revision,
        organizerRevision: stored.organizer?.revision ?? 0,
        ownTerms: stored.organizer !== null,
        trialEndsAtMillis: current.trialEndsAtMillis ?? cycle.startMillis},
      cycle, payments, plan,
      organizerName: current.organizerName,
      gstRegistered: settings.gstRegistered,
      gstRateBasisPoints: settings.gstRateBasisPoints, current, nowMillis: now,
      actorUid,
      ...(current.referralReward ? {referralReward: referral ?? {
        referredOrganizerId: current.referralReward.referredOrganizerId,
        referredOrganizerName: ""}} :
        {credit: refundCreditSources({billId: current.billId,
          periodStartMillis: current.periodStartMillis,
          bills: billsSnap.docs.map((doc) => readRecord(doc,
            validateOrganizerBillDocument)), payments,
          terms, nowMillis: now})})});
      if (!bill) return false;
      tx.set(ref, bill);
      if (rewardRef && referral && !bill.referralReward &&
          referral.reward.appliedBillId === bill.billId) {
        tx.set(rewardRef, referralWithReward(referral, null, now));
      }
      return true;
    }));
    if (wrote) written++;
  }
  return written;
}
