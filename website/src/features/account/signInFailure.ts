import {reportCaughtError} from "@catch/web-config/errorReporting";

/** The sign-in sheet's two steps that can fail. */
export type SignInStep = "send-code" | "verify";

/**
 * Firebase Auth refusals that are ours to fix, not the visitor's: reCAPTCHA,
 * App Check, quotas, project settings, the network and Firebase itself. These
 * are the only codes a report names; any other `auth/` code is `auth-other`.
 * For a server message it doesn't know, the Auth SDK makes the code from the
 * text, lowercased with only spaces and underscores turned into dashes, so
 * punctuation stays: "Firebase App Check token is invalid." arrives as
 * `auth/firebase-app-check-token-is-invalid.`. Trailing dots are dropped
 * before the lookup, and only the listed name is ever reported.
 */
export const reportedAuthCodes = Object.freeze([
  "auth/too-many-requests",
  "auth/quota-exceeded",
  "auth/captcha-check-failed",
  "auth/invalid-app-credential",
  "auth/missing-app-credential",
  "auth/firebase-app-check-token-is-invalid",
  "auth/app-not-authorized",
  "auth/unauthorized-domain",
  "auth/operation-not-allowed",
  "auth/billing-not-enabled",
  "auth/network-request-failed",
  "auth/internal-error",
  // Firebase's own refusal to send a text (anti-abuse or per-number limits), from a 503.
  "auth/error-code:-39",
] as const);

/** The visitor's own mistakes, which the sheet explains and nobody needs to fix. Never reported. */
export const visitorAuthCodes = Object.freeze([
  "auth/invalid-verification-code",
  "auth/missing-verification-code",
  "auth/code-expired",
  "auth/session-expired",
  "auth/invalid-phone-number",
  "auth/missing-phone-number",
] as const);

const reported = new Set<string>(reportedAuthCodes);
const visitor = new Set<string>(visitorAuthCodes);

/**
 * The fixed name a failed step reports, or null when it isn't ours to fix.
 * Built only from the step and a reason from a fixed list, never from the
 * error's own text, so no number, code, token or account detail can be in it.
 *
 * - An `auth/` code on the list names itself; any other `auth/` code is
 *   `auth-other`; the visitor's own mistakes are null.
 * - A plain Error is how the account-linking boundary explains a refusal in
 *   plain words (the sheet shows it), so it is null, except a build with no
 *   Firebase configuration, which is `not-configured`.
 * - Anything else (a TypeError, a non-Error) is `unexpected`.
 */
export function signInFailureName(step: SignInStep, error: unknown): string | null {
  const code = typeof error === "object" && error !== null && "code" in error ? error.code : undefined;
  let reason: string | null;
  if (typeof code === "string" && code.startsWith("auth/")) {
    const known = code.replace(/\.+$/u, "");
    reason = visitor.has(known) ? null : reported.has(known) ? known : "auth-other";
  } else if (error instanceof Error && error.constructor === Error && code === undefined) {
    reason = /not configured for this build/u.test(error.message) ? "not-configured" : null;
  } else {
    reason = "unexpected";
  }
  return reason && `sign-in ${step} failed: ${reason}`;
}

const sentThisPageLoad = new Set<string>();

/**
 * Reports a failed sign-in step to the site's error reporter (Sentry), as a
 * new Error carrying only the fixed name: never the original error, as cause
 * or otherwise. Each name goes at most once per page load, so a visitor who
 * keeps retrying can't flood the reporter. Failures only: a success, an
 * attempt or a count would be usage, which needs the visitor's analytics
 * choice; a failure is a diagnostic event (privacy policy, "Device and
 * reliability information").
 */
export function reportSignInFailure(step: SignInStep, error: unknown): void {
  const name = signInFailureName(step, error);
  if (!name || sentThisPageLoad.has(name)) return;
  sentThisPageLoad.add(name);
  const failure = new Error(name);
  failure.name = "SignInFailure";
  reportCaughtError(failure);
}
