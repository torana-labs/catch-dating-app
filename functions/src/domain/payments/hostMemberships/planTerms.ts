import * as logger from "firebase-functions/logger";
import type {
  HostMembershipPlanDocument,
  HostMembershipProgramDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {validateHostMembershipPlanDocument} from
  "../../../platform/generated/validators/hostMembershipPlanDocument";
import {providerDomesticMarket} from "../../../platform/payments/paymentMarkets";
import {maxPlansPerOrganizer} from "./entitlementReader";
import {collections, readProgram} from "./membershipStore";
import {membershipBillingOf} from "./prepaidRouting";

type Db = FirebaseFirestore.Firestore;

/** How a guest pays for a published plan; see the plan contract. */
export type PlanTerms = NonNullable<HostMembershipPlanDocument["terms"]>;

/**
 * The terms a program sells its plans on, from its payment binding: the
 * provider that takes the payment, how it bills (the provider's payments
 * catalog recurring ability) and the currency of the one market the
 * provider serves. Checkout charges in that currency: a membership route
 * runs only in its providers' market. Null for a provider serving several
 * markets, whose currency the binding alone cannot name; no membership
 * program runs on one today.
 * @param {object} program The program, or just its payment binding.
 * @return {PlanTerms | null} The terms, or null.
 */
export function planTermsFor(program: Pick<HostMembershipProgramDocument,
  "payment">): PlanTerms | null {
  const {provider} = program.payment;
  const market = providerDomesticMarket(provider);
  return market ? {currency: market.currency,
    billing: membershipBillingOf(provider), provider} : null;
}

/**
 * Whether two terms are the same, absent equal to absent.
 * @param {PlanTerms | undefined | null} left One side.
 * @param {PlanTerms | undefined | null} right The other.
 * @return {boolean} True when equal.
 */
export function samePlanTerms(left: PlanTerms | undefined | null,
  right: PlanTerms | undefined | null): boolean {
  if (!left || !right) return !left && !right;
  return left.currency === right.currency && left.billing === right.billing &&
    left.provider === right.provider;
}

/**
 * The plan with these terms, or with none. Only published plans carry
 * terms: guests read nothing else, and a draft's terms are set when it is
 * published.
 * @param {HostMembershipPlanDocument} plan The plan as it will be stored.
 * @param {PlanTerms | null} terms The program's current terms.
 * @return {HostMembershipPlanDocument} The plan to store.
 */
export function withPlanTerms(plan: HostMembershipPlanDocument,
  terms: PlanTerms | null): HostMembershipPlanDocument {
  const next = {...plan};
  delete next.terms;
  return terms && plan.status === "published" ? {...next, terms} : next;
}

/**
 * Writes the program's current terms on each of the organizer's published
 * plans that does not already carry them, in one transaction with the
 * program read, so a concurrent rebind never leaves older terms behind.
 * Bounded by the per-organizer plan cap, on an organizerId equality query
 * that needs no composite index. Terms are a server projection: they leave
 * the plan's revision alone, so a host's open editor is not invalidated.
 * @param {Db} db Firestore.
 * @param {string} organizerId The organizer.
 * @return {Promise<number>} How many plans were rewritten.
 */
export async function syncPlanTerms(db: Db, organizerId: string):
  Promise<number> {
  return db.runTransaction(async (tx) => {
    const program = await readProgram(db, tx, organizerId);
    if (!program) return 0;
    const terms = planTermsFor(program);
    const plans = await tx.get(db.collection(collections.plans)
      .where("organizerId", "==", organizerId).limit(maxPlansPerOrganizer));
    let rewritten = 0;
    for (const doc of plans.docs) {
      const plan = doc.data();
      if (!validateHostMembershipPlanDocument(plan) ||
          plan.status !== "published" ||
          samePlanTerms(plan.terms, terms)) continue;
      tx.set(doc.ref, withPlanTerms(plan, terms));
      rewritten++;
    }
    return rewritten;
  });
}

/**
 * {@link syncPlanTerms} that never fails its caller: a program read or
 * enable still answers, and the next program read retries. Guests fall back
 * to inferring terms from the organizer's market meanwhile.
 * @param {Db} db Firestore.
 * @param {string} organizerId The organizer.
 * @return {Promise<void>} Resolves when done or logged.
 */
export async function syncPlanTermsBestEffort(db: Db, organizerId: string):
  Promise<void> {
  try {
    await syncPlanTerms(db, organizerId);
  } catch (error) {
    logger.warn("Membership plan terms were not refreshed", {organizerId,
      error: error instanceof Error ? error.message : String(error)});
  }
}
