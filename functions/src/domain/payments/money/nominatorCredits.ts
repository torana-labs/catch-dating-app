import * as admin from "firebase-admin";
import {HttpsError, type CallableRequest} from
  "firebase-functions/v2/https";
import {setAdminAuditLogInTransaction} from "../../../platform/access/adminAudit";
import {growthFactsCollection} from "../growth/organizerGrowthFacts";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import type {
  NominatorCreditDocument,
  OrganizerBillDocument,
  OrganizerGrowthFactsDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import type {AdminManageNominatorCreditsCallablePayload as Payload} from
  "../../../platform/generated/adminManageNominatorCreditsCallablePayload";
import type {AdminManageNominatorCreditsCallableResponse as Result} from
  "../../../platform/generated/adminManageNominatorCreditsCallableResponse";
import {validateAdminManageNominatorCreditsCallablePayload} from
  "../../../platform/generated/validators/adminManageNominatorCreditsInput";
import {validateAdminManageNominatorCreditsCallableResponse} from
  "../../../platform/generated/validators/adminManageNominatorCreditsOutput";
import {validateNominatorCreditDocument} from
  "../../../platform/generated/validators/nominatorCreditDocument";
import {
  billOwnTotalMinor,
  billPaidBeforeGst,
  monthsBetween,
  type MoneySettings,
} from "./billComputation";
import {moneyRoles, readMoneySettings} from "./moneySettings";
import {organizerReferralsCollection} from "./organizerReferrals";
import {
  callableWithLimits,
  type CallableContext,
  type CallableSpec,
  runCallable,
} from "../../../platform/callables/callable";
import {adminRoles} from "../../../platform/callables/policies";
import type {AdminContext} from "../../../platform/access/adminAuth";
import {readRecord, readRecordIfAny} from
  "../../../platform/records/checkedReads";
import {validateOrganizerBillDocument} from
  "../../../platform/generated/validators/organizerBillDocument";
import {validateOrganizerGrowthFactsDocument} from
  "../../../platform/generated/validators/organizerGrowthFactsDocument";

export const nominatorCreditsCollection = "nominatorCredits";
const dayMillis = 24 * 60 * 60 * 1000;

type Db = FirebaseFirestore.Firestore;
type Tx = FirebaseFirestore.Transaction;

/**
 * The credit one paid bill earns its organizer's first nominator, or null.
 * The nominator's role must earn credit, the organizer must have claimed
 * within the lapse window of the nomination, and the bill must fall within
 * the credit months counted from the organizer's first paid bill.
 * @param {object} input Bill, facts, first paid month, rule and time.
 * @return {NominatorCreditDocument|null} The credit, or null.
 */
export function creditForPaidBill(input: {
  bill: OrganizerBillDocument;
  facts: OrganizerGrowthFactsDocument | undefined;
  firstPaidMonth: string;
  rule: MoneySettings["nominatorCredit"];
  nowMillis: number;
  /** The host who referred the organizer, when a host referral attached. */
  hostReferrerUid?: string | null;
}): NominatorCreditDocument | null {
  const {bill, facts, rule} = input;
  const nominator = facts?.nominator;
  if (!nominator || !rule.earningRoles.includes(nominator.role)) return null;
  // A host who referred the organizer earns a free month instead of cash
  // (owner, 19 Nov 2026: no cash payouts for host referrals).
  if (input.hostReferrerUid && nominator.uid === input.hostReferrerUid) {
    return null;
  }
  const claimedAt = facts.milestones.claimedAt?.toMillis();
  if (claimedAt === undefined || claimedAt - nominator.nominatedAt.toMillis() >
    rule.lapseDays * dayMillis) return null;
  const monthIndex = monthsBetween(input.firstPaidMonth, bill.month) + 1;
  if (monthIndex < 1 || monthIndex > rule.months) return null;
  const billPaidMinor = billPaidBeforeGst(bill);
  const creditMinor = Math.floor(billPaidMinor * rule.rateBasisPoints /
    10_000);
  if (creditMinor <= 0) return null;
  return {schemaVersion: 1, creditId: bill.billId, billId: bill.billId,
    organizerId: bill.organizerId, organizerName: bill.organizerName,
    nominatorUid: nominator.uid, nominatorRole: nominator.role,
    billMonth: bill.month, monthIndex, billPaidMinor,
    rateBasisPoints: rule.rateBasisPoints, creditMinor, status: "owed",
    approvedAtMillis: null, approvedByUid: null, paidAtMillis: null,
    paidByUid: null, createdAtMillis: input.nowMillis,
    updatedAtMillis: input.nowMillis};
}

/**
 * Reads what crediting a paid bill needs, inside the paying transaction,
 * and returns the write to make after every read.
 * @param {Db} db Firestore.
 * @param {Tx} tx The transaction marking the bill paid.
 * @param {OrganizerBillDocument} bill The bill as it will be stored, paid.
 * @param {number} nowMillis Now.
 * @return {Promise<Function>} Applies the credit write, if any.
 */
export async function prepareNominatorCredit(db: Db, tx: Tx,
  bill: OrganizerBillDocument, nowMillis: number):
  Promise<() => NominatorCreditDocument | null> {
  const creditRef = db.collection(nominatorCreditsCollection).doc(bill.billId);
  const [facts, paidBills, existing, {settings}, referral] =
    await Promise.all([
      tx.get(db.collection(growthFactsCollection).doc(bill.organizerId)),
      tx.get(db.collection("organizerBills")
        .where("organizerId", "==", bill.organizerId)
        .where("status", "==", "paid")),
      tx.get(creditRef),
      readMoneySettings(db, tx),
      tx.get(db.collection(organizerReferralsCollection)
        .doc(bill.organizerId)),
    ]);
  if (existing.exists) return () => null;
  // The first month is the first Catch earned something: a bill of message
  // charges alone does not start the clock.
  const months = [bill, ...paidBills.docs.map((doc) =>
    readRecord(doc,
      validateOrganizerBillDocument))]
    .filter((paid) => paid.messages ? billOwnTotalMinor(paid) > 0 : true)
    .map((paid) => paid.month).sort();
  const credit = creditForPaidBill({bill,
    facts: readRecordIfAny(facts,
      validateOrganizerGrowthFactsDocument),
    firstPaidMonth: months[0] ?? bill.month,
    rule: settings.nominatorCredit, nowMillis,
    hostReferrerUid: referral.exists ?
      String(referral.data()?.referrerUid ?? "") || null : null});
  return () => {
    if (!credit) return null;
    if (!validateNominatorCreditDocument(credit)) {
      throw new HttpsError("internal", "Invalid nominator credit.");
    }
    tx.create(creditRef, credit);
    return credit;
  };
}

/**
 * Sums credit per nominator, newest first.
 * @param {NominatorCreditDocument[]} credits Ledger entries.
 * @param {number} minimumPayoutMinor Minimum payout.
 * @return {Result["nominators"]} Totals per nominator.
 */
export function nominatorTotals(credits: NominatorCreditDocument[],
  minimumPayoutMinor: number): Result["nominators"] {
  const totals = new Map<string, Result["nominators"][number] &
    {organizers: Set<string>}>();
  for (const credit of credits) {
    const row = totals.get(credit.nominatorUid) ?? {
      nominatorUid: credit.nominatorUid, nominatorRole: credit.nominatorRole,
      owedMinor: 0, approvedMinor: 0, paidMinor: 0, payable: false,
      organizerCount: 0, organizers: new Set<string>()};
    row[`${credit.status}Minor` as "owedMinor"] += credit.creditMinor;
    row.organizers.add(credit.organizerId);
    totals.set(credit.nominatorUid, row);
  }
  return [...totals.values()].map(({organizers, ...row}) => ({...row,
    organizerCount: organizers.size,
    payable: row.owedMinor > 0 && row.owedMinor >= minimumPayoutMinor}))
    .sort((a, b) => b.owedMinor + b.approvedMinor -
      (a.owedMinor + a.approvedMinor));
}

interface Dependencies {
  db: () => Db;
  rateLimit: typeof checkRateLimit;
  now: () => number;
}
const defaults: Dependencies = {db: () => admin.firestore(),
  rateLimit: checkRateLimit, now: Date.now};

/**
 * The owner reads the credit ledger, approves a nominator's owed credit
 * once it reaches the minimum payout, or records that it was paid.
 * Policy: moneyRoles (STR-10).
 * @param {Dependencies} deps Dependencies.
 * @return {CallableSpec} The callable.
 */
export function adminManageNominatorCreditsSpec(deps: Dependencies = defaults):
  CallableSpec<Payload, AdminContext, Result> {
  return {
    name: "adminManageNominatorCredits",
    policy: adminRoles(moneyRoles),
    input: validateAdminManageNominatorCreditsCallablePayload,
    handle: (context) => adminManageNominatorCreditsWork(context, deps),
  };
}

/** The deployed path of adminManageNominatorCredits, for tests. */
export function adminManageNominatorCreditsHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults):
  Promise<Result> {
  return runCallable(adminManageNominatorCreditsSpec(deps), request);
}

async function adminManageNominatorCreditsWork(
  {request, data, actor}: CallableContext<Payload, AdminContext>,
  deps: Dependencies):
  Promise<Result> {
  if ((data.action === "list") !== (data.nominatorUid === null)) {
    throw new HttpsError("invalid-argument", "Invalid credit action.");
  }
  const db = deps.db();
  await deps.rateLimit(db, actor.uid, "adminManageNominatorCredits", {
    maxRequests: 30, windowMs: 60 * 1000});
  const {settings} = await readMoneySettings(db);
  const minimum = settings.nominatorCredit.minimumPayoutMinor;
  if (data.action !== "list") {
    const from = data.action === "approve" ? "owed" : "approved";
    await db.runTransaction(async (tx) => {
      const snap = await tx.get(db.collection(nominatorCreditsCollection)
        .where("nominatorUid", "==", data.nominatorUid)
        .where("status", "==", from));
      const entries = snap.docs.map((doc) =>
        readRecord(doc,
          validateNominatorCreditDocument));
      const sum = entries.reduce((total, entry) =>
        total + entry.creditMinor, 0);
      if (!entries.length) {
        throw new HttpsError("failed-precondition",
          `This nominator has no ${from} credit.`);
      }
      if (data.action === "approve" && sum < minimum) {
        throw new HttpsError("failed-precondition",
          "Credit under the minimum payout rolls over to next month.");
      }
      const now = deps.now();
      for (const doc of snap.docs) {
        tx.update(doc.ref, data.action === "approve" ?
          {status: "approved", approvedAtMillis: now,
            approvedByUid: actor.uid, updatedAtMillis: now} :
          {status: "paid", paidAtMillis: now, paidByUid: actor.uid,
            updatedAtMillis: now});
      }
      setAdminAuditLogInTransaction(tx, db, actor, {
        action: `adminManageNominatorCredits.${data.action}`,
        targetPath: `${nominatorCreditsCollection}?nominatorUid=` +
          data.nominatorUid,
        request, before: {status: from, creditMinor: sum},
        after: {status: data.action === "approve" ? "approved" : "paid",
          creditIds: snap.docs.map((doc) => doc.id)},
        note: data.note,
        serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
      });
    });
  }
  const snap = await db.collection(nominatorCreditsCollection)
    .orderBy("createdAtMillis", "desc").limit(2000).get();
  const credits = snap.docs.map((doc) =>
    readRecord(doc,
      validateNominatorCreditDocument));
  const result: Result = {minimumPayoutMinor: minimum,
    nominators: nominatorTotals(credits, minimum), credits};
  if (!validateAdminManageNominatorCreditsCallableResponse(result)) {
    throw new HttpsError("internal", "Invalid nominator credit ledger.");
  }
  return result;
}

export const adminManageNominatorCredits = callableWithLimits(
  {timeoutSeconds: 60, maxInstances: 10},
  adminManageNominatorCreditsSpec());
