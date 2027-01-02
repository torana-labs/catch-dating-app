import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import type {
  OrganizerPaymentConnectionDocument,
  UserProfileDocument,
} from "../../platform/generated/firestoreAdminTypes";
import {requireAuth} from "../../platform/access/auth";
import {checkRateLimit as defaultCheckRateLimit} from "../../platform/callables/rateLimit";
import {normalizePayloadStrings} from "../../platform/callables/callablePayloadNormalization";
import {requireDoc, validateCallableWithAjv} from "../../platform/callables/validation";
import {publicDisplayName} from "../../platform/profiles/profileProjection";
import type {
  CreateStripeHostOnboardingLinkCallablePayload,
} from "../../platform/generated/createStripeHostOnboardingLinkCallablePayload";
import type {
  RefreshStripeHostPaymentAccountCallablePayload,
} from "../../platform/generated/refreshStripeHostPaymentAccountCallablePayload";
import {
  validateCreateStripeHostOnboardingLinkCallablePayload,
} from
  "../../platform/generated/validators/createStripeHostOnboardingLinkInput";
import {
  validateRefreshStripeHostPaymentAccountCallablePayload,
} from
  "../../platform/generated/validators/refreshStripeHostPaymentAccountInput";
import {
  createStripeClient,
  StripeAccountSnapshot,
  StripeClient,
  stripeConnectRefreshUrlValue,
  stripeConnectReturnUrlValue,
  stripeSecretKey,
} from "./stripe";
import {requireOrganizerManager} from "../../platform/access/organizerManagerAuthority";
import {
  type ConnectionOnboarding,
  findOnboardedConnection,
  isOnboardedConnection,
  type OnboardedConnection,
  onboardedConnectionDocument,
  type PaymentMode,
  stripeModeFromKey,
} from "./hostPaymentAccounts";
import {organizerManagers} from "../../platform/callables/policies";
import {callableWithSecrets} from "../../platform/callables/callable";

interface StripeHostAccountDeps {
  firestore: () => FirebaseFirestore.Firestore;
  stripe: () => StripeClient;
  serverTimestamp: () => unknown;
  /** Test or live, from the configured Stripe key. */
  mode?: () => PaymentMode;
  checkRateLimit?: typeof defaultCheckRateLimit;
  requireManager?: typeof requireOrganizerManager;
}

const defaultDeps: StripeHostAccountDeps = {
  firestore: () => admin.firestore(),
  stripe: createStripeClient,
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  mode: () => stripeModeFromKey(stripeSecretKey.value()),
  checkRateLimit: defaultCheckRateLimit,
  requireManager: requireOrganizerManager,
};

/** The Stripe mode the deps run in; defaults to the configured key's mode. */
function stripeMode(deps: StripeHostAccountDeps): PaymentMode {
  return (deps.mode ?? (() => stripeModeFromKey(stripeSecretKey.value())))();
}

/**
 * Starts or resumes an organizer's Stripe Connect hosted onboarding. The
 * account belongs to the organizer, at organizerPaymentConnections/
 * {organizerId}_stripe_{mode}; any owner or manager may continue it.
 */
export async function createStripeHostOnboardingLinkHandler(
  request: CallableRequest<unknown>,
  deps: StripeHostAccountDeps = defaultDeps
): Promise<{accountId: string; onboardingUrl: string}> {
  const uid = requireAuth(request);
  const payload = validateCallableWithAjv<
    CreateStripeHostOnboardingLinkCallablePayload
  >(
    request,
    validateCreateStripeHostOnboardingLinkCallablePayload,
    normalizeStripeHostOnboardingPayload
  );
  const {organizerId} = payload;
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, uid, "createStripeHostOnboardingLink", {
    maxRequests: 5, windowMs: 60 * 1000,
  });
  await (deps.requireManager ?? requireOrganizerManager)({
    db, organizerId, actorUid: uid,
    need: "money",
  });
  const mode = stripeMode(deps);

  const [userSnap, existing] = await Promise.all([
    db.collection("users").doc(uid).get(),
    findOnboardedConnection(db, organizerId, "stripe", mode),
  ]);
  if (!userSnap.exists) {
    throw new HttpsError("not-found",
      "We couldn't find that profile. It may have been removed.");
  }

  const user = requireDoc<UserProfileDocument>(
    userSnap,
    "UserProfileDocument"
  );
  const stripe = deps.stripe();
  const previous = existing.connection;
  const account = previous?.accountId ?
    await stripe.retrieveConnectedAccount(previous.accountId) :
    await stripe.createConnectedAccount({
      organizerId,
      contactEmail: user.email,
      displayName: publicDisplayName(user),
      country: payload.country ?? "US",
      defaultCurrency: payload.defaultCurrency ?? "USD",
    });

  await existing.ref.set(stripeConnectionDocument({
    organizerId,
    mode,
    connectedByUid: uid,
    account,
    previous,
    now: deps.serverTimestamp(),
  }));

  const link = await stripe.createAccountLink({
    accountId: account.id,
    returnUrl: stripeConnectReturnUrlValue(),
    refreshUrl: stripeConnectRefreshUrlValue(),
  });
  return {accountId: account.id, onboardingUrl: link.url};
}

export async function refreshStripeHostPaymentAccountHandler(
  request: CallableRequest<unknown>,
  deps: StripeHostAccountDeps = defaultDeps
): Promise<{connection: OrganizerPaymentConnectionDocument | null}> {
  const uid = requireAuth(request);
  const {organizerId} = validateCallableWithAjv<
    RefreshStripeHostPaymentAccountCallablePayload
  >(
    request,
    validateRefreshStripeHostPaymentAccountCallablePayload,
    normalizeRefreshStripeHostPayload
  );
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, uid, "refreshStripeHostPaymentAccount", {
    maxRequests: 20, windowMs: 60 * 1000,
  });
  await (deps.requireManager ?? requireOrganizerManager)({
    db, organizerId, actorUid: uid,
    need: "money",
  });
  const mode = stripeMode(deps);
  const existing = await findOnboardedConnection(db, organizerId, "stripe",
    mode);
  const previous = existing.connection;
  if (!previous?.accountId) {
    return {connection: null};
  }
  const account = await deps.stripe().retrieveConnectedAccount(
    previous.accountId
  );
  const next = stripeConnectionDocument({
    organizerId,
    mode,
    connectedByUid: previous.connectedByUid,
    account,
    previous,
    now: deps.serverTimestamp(),
  });
  await existing.ref.set(next);
  return {connection: next};
}

/** Applies a Stripe account webhook to the organizer connection it names. */
export async function syncStripeConnectionByAccountId({
  db,
  stripeAccountId,
  account,
  serverTimestamp,
  lastProviderEventId,
}: {
  db: FirebaseFirestore.Firestore;
  stripeAccountId: string;
  account: StripeAccountSnapshot;
  serverTimestamp: unknown;
  lastProviderEventId?: string;
}): Promise<void> {
  const snap = await db
    .collection("organizerPaymentConnections")
    .where("provider", "==", "stripe")
    .where("accountId", "==", stripeAccountId)
    .limit(1)
    .get();
  if (snap.empty) return;
  const doc = snap.docs[0];
  const previous = doc.data();
  if (!isOnboardedConnection(previous, "stripe")) return;
  await doc.ref.set(stripeConnectionDocument({
    organizerId: previous.organizerId,
    mode: previous.mode,
    connectedByUid: previous.connectedByUid,
    account,
    previous,
    now: serverTimestamp,
    lastProviderEventId,
  }));
}

function stripeConnectionDocument({
  organizerId,
  mode,
  connectedByUid,
  account,
  previous,
  now,
  lastProviderEventId,
}: {
  organizerId: string;
  mode: PaymentMode;
  connectedByUid: string;
  account: StripeAccountSnapshot;
  previous: OnboardedConnection | null;
  now: unknown;
  lastProviderEventId?: string;
}): OnboardedConnection {
  const onboarding: ConnectionOnboarding = {
    country: account.country,
    defaultCurrency: account.defaultCurrency,
    chargesEnabled: account.chargesEnabled,
    payoutsEnabled: account.payoutsEnabled,
    detailsSubmitted: account.detailsSubmitted,
    status: onboardingStatus(account),
    disabledReason: account.requirements.disabledReason,
    requirementsCurrentlyDue: unique(account.requirements.currentlyDue),
    requirementsPastDue: unique(account.requirements.pastDue),
    requirementsPendingVerification:
      unique(account.requirements.pendingVerification),
    razorpayProductId: null,
    lastProviderEventId: lastProviderEventId ??
      previous?.onboarding.lastProviderEventId ?? null,
  };
  return onboardedConnectionDocument({
    organizerId,
    provider: "stripe",
    mode,
    accountId: account.id,
    connectedByUid,
    onboarding,
    previous,
    now,
  });
}

function onboardingStatus(
  account: StripeAccountSnapshot
): ConnectionOnboarding["status"] {
  if (account.requirements.pastDue.length > 0 ||
      account.requirements.disabledReason !== null) {
    return "restricted";
  }
  if (
    account.chargesEnabled &&
    account.payoutsEnabled &&
    account.requirements.currentlyDue.length === 0
  ) {
    return "complete";
  }
  return "pending";
}

function normalizeStripeHostOnboardingPayload(data: unknown): unknown {
  const normalized = normalizePayloadStrings(data, {
    stringFields: ["organizerId", "country", "defaultCurrency"],
  });
  if (normalized === null || typeof normalized !== "object") return normalized;
  const payload = normalized as Record<string, unknown>;
  if (typeof payload.country === "string") {
    payload.country = payload.country.toUpperCase();
  }
  if (typeof payload.defaultCurrency === "string") {
    payload.defaultCurrency = payload.defaultCurrency.toUpperCase();
  }
  return payload;
}

function normalizeRefreshStripeHostPayload(data: unknown): unknown {
  return normalizePayloadStrings(data ?? {}, {stringFields: ["organizerId"]});
}

function unique(values: string[]): string[] {
  return [...new Set(values)];
}

export const createStripeHostOnboardingLink = callableWithSecrets(
  [stripeSecretKey],
  {},
  {
    name: "createStripeHostOnboardingLink",
    policy: organizerManagers,
    input: validateCreateStripeHostOnboardingLinkCallablePayload,
    handler: (request) => createStripeHostOnboardingLinkHandler(request),
  },
);

export const refreshStripeHostPaymentAccount = callableWithSecrets(
  [stripeSecretKey],
  {},
  {
    name: "refreshStripeHostPaymentAccount",
    policy: organizerManagers,
    input: validateRefreshStripeHostPaymentAccountCallablePayload,
    handler: (request) => refreshStripeHostPaymentAccountHandler(request),
  },
);
