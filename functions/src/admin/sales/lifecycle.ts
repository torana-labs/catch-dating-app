/**
 * Where an organizer is in its life with us, derived from facts Sales does
 * not edit: the milestones in organizerGrowthFacts (prospect chain, owner
 * decision D4 of 18 Dec 2026). Sales stages say what staff are doing; the
 * lifecycle says what the organizer has done.
 */
export const SALES_LIFECYCLE_STAGES = ["listed", "claim_requested",
  "claimed", "hosted_event", "paid_booking"] as const;
export type SalesLifecycleStage = typeof SALES_LIFECYCLE_STAGES[number];

export interface SalesLifecycle {
  stage: SalesLifecycleStage;
  /** ISO time the organizer reached the stage, when the fact records it. */
  since: string | null;
}

const MILESTONE_OF: Record<SalesLifecycleStage, string> = {
  listed: "listedAt", claim_requested: "claimRequestedAt",
  claimed: "claimedAt", hosted_event: "firstEventAt",
  paid_booking: "firstPaidBookingAt",
};

function iso(value: unknown): string | null {
  const toDate = (value as {toDate?: unknown} | null)?.toDate;
  if (typeof toDate !== "function") return null;
  const date = (toDate as () => Date).call(value);
  return Number.isFinite(date.getTime()) ? date.toISOString() : null;
}

/**
 * The furthest stage the growth facts record, or null without facts.
 * @param {unknown} facts An organizerGrowthFacts document.
 * @return {SalesLifecycle | null} The lifecycle.
 */
export function salesLifecycle(facts: unknown): SalesLifecycle | null {
  const milestones = (facts as {milestones?: unknown} | undefined)
    ?.milestones as Record<string, unknown> | undefined;
  if (!milestones || typeof milestones !== "object") return null;
  for (const stage of [...SALES_LIFECYCLE_STAGES].reverse()) {
    const since = iso(milestones[MILESTONE_OF[stage]]);
    if (since) return {stage, since};
  }
  // Facts exist from the moment a page is published or set up.
  return {stage: "listed", since: null};
}
