import {reportCaughtError} from "@catch/web-config/errorReporting";
import type {WalkthroughProblem} from "./walkthroughModel";

/** The booking's two calls that can fail: reading the open slots, and booking one. */
export type WalkthroughBookingStep = "slots" | "book";

/**
 * The problems that are the booking's ordinary answers, which the page
 * explains and nobody needs to fix: the time went or the booking closed, the
 * visitor already has a booking, their number isn't verified yet or doesn't
 * match, and the manage-only answers. Never reported. `request_changed`
 * reaches a report only when the fresh request is refused the same way.
 */
export const visitorBookingProblems: readonly WalkthroughProblem[] = Object.freeze([
  "slot_taken",
  "slot_unavailable",
  "booking_closed",
  "has_upcoming_booking",
  "phone",
  "phone_mismatch",
  "slot_started",
  "booking_cancelled",
  "too_many_changes",
]);

const visitor = new Set<WalkthroughProblem>(visitorBookingProblems);

/**
 * The fixed name a failed call reports, or null when it isn't ours to fix.
 * The reason is the problem `walkthroughProblemFor` already chose from its
 * closed list (App Check, rate limits, a bad request, a build with no
 * configuration, the network, or anything else as `failed`), never the
 * error's own text, so no number, name, token or booking link can be in it.
 * Reading the slots has no ordinary refusal, so any failure there reports.
 */
export function walkthroughBookingFailureName(step: WalkthroughBookingStep, problem: WalkthroughProblem): string | null {
  if (step === "book" && visitor.has(problem)) return null;
  return `booking ${step} failed: ${problem}`;
}

const sentThisPageLoad = new Set<string>();

/**
 * Reports a failed booking call to the site's error reporter (Sentry), as a
 * new Error carrying only the fixed name, never the original error, as cause
 * or otherwise. Each name goes at most once per page load. Failures only: a
 * success, an attempt or a count would be usage, which needs the visitor's
 * analytics choice; a failure is a diagnostic event (privacy policy, "Device
 * and reliability information"), as the sign-in sheet's are
 * (`../account/signInFailure.ts`).
 */
export function reportWalkthroughBookingFailure(step: WalkthroughBookingStep, problem: WalkthroughProblem): void {
  const name = walkthroughBookingFailureName(step, problem);
  if (!name || sentThisPageLoad.has(name)) return;
  sentThisPageLoad.add(name);
  const failure = new Error(name);
  failure.name = "WalkthroughBookingFailure";
  reportCaughtError(failure);
}
