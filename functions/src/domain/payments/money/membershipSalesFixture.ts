import type {FakeData} from "../../../platform/testing/fakeFirestore";

/** One membership payment into the organizer's own account, for tests. */
export const membershipCharge = (changes: FakeData = {}): FakeData => ({
  schemaVersion: 1, membershipId: `hm_${"a".repeat(64)}`,
  organizerId: "org-one", uid: "member-uid", provider: "razorpay",
  providerSubscriptionId: "sub_Member1", currency: "INR",
  amountPaise: 49_900, feePaise: 0, transferAmountPaise: 0,
  periodStartMillis: null, periodEndMillis: null,
  providerAccountId: "acc_Organizer1", mode: "live",
  moneyFlow: "hostCollected",
  transfer: {state: "notRequired", transferId: null, attempts: 0,
    lastError: null},
  createdAtMillis: Date.UTC(2026, 11, 10),
  updatedAtMillis: Date.UTC(2026, 11, 10), ...changes});
