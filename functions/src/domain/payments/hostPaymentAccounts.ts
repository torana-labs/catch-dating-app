import {HttpsError} from "firebase-functions/v2/https";
import type {
  OrganizerPaymentConnectionDocument,
} from "../../platform/generated/firestoreAdminTypes";

/**
 * Accounts the provider onboards for an organizer (Stripe Connect hosted
 * onboarding, Razorpay Route linked accounts) live in
 * organizerPaymentConnections beside OAuth and key connections. Each
 * organizer has at most one per provider and mode, at a deterministic id.
 */
export type OnboardedProvider = "stripe" | "razorpayRoute";
export type PaymentMode = "test" | "live";

export type OnboardedConnection = OrganizerPaymentConnectionDocument & {
  onboarding: NonNullable<OrganizerPaymentConnectionDocument["onboarding"]>;
};
export type ConnectionOnboarding = OnboardedConnection["onboarding"];

export const onboardedConnectionsCollection = "organizerPaymentConnections";

/** The connection document's provider and connection kind for each. */
export const onboardedProviderShape = {
  stripe: {provider: "stripe", connection: "hostedOnboarding"},
  razorpayRoute: {provider: "razorpay", connection: "linkedAccount"},
} as const satisfies Record<OnboardedProvider, {
  provider: OrganizerPaymentConnectionDocument["provider"];
  connection: OrganizerPaymentConnectionDocument["connection"];
}>;

export function onboardedConnectionId(
  organizerId: string,
  provider: OnboardedProvider,
  mode: PaymentMode
): string {
  return `${organizerId}_${provider}_${mode}`;
}

export function onboardedConnectionRef(
  db: FirebaseFirestore.Firestore,
  organizerId: string,
  provider: OnboardedProvider,
  mode: PaymentMode
): FirebaseFirestore.DocumentReference {
  return db.collection(onboardedConnectionsCollection)
    .doc(onboardedConnectionId(organizerId, provider, mode));
}

/** Whether a connection document is this organizer's onboarded account. */
export function isOnboardedConnection(
  value: unknown,
  provider?: OnboardedProvider
): value is OnboardedConnection {
  if (typeof value !== "object" || value === null) return false;
  const connection = value as Partial<OrganizerPaymentConnectionDocument>;
  const onboarding = connection.onboarding;
  if (typeof onboarding !== "object" || onboarding === null) return false;
  if (!provider) {
    return connection.connection === "hostedOnboarding" ||
      connection.connection === "linkedAccount";
  }
  const shape = onboardedProviderShape[provider];
  return connection.provider === shape.provider &&
    connection.connection === shape.connection;
}

export async function findOnboardedConnection(
  db: FirebaseFirestore.Firestore,
  organizerId: string,
  provider: OnboardedProvider,
  mode: PaymentMode,
  tx?: FirebaseFirestore.Transaction
): Promise<{
  ref: FirebaseFirestore.DocumentReference;
  connection: OnboardedConnection | null;
}> {
  const ref = onboardedConnectionRef(db, organizerId, provider, mode);
  const snap = tx ? await tx.get(ref) : await ref.get();
  const data = snap.exists ? snap.data() : undefined;
  return {
    ref,
    connection: isOnboardedConnection(data, provider) &&
      data.organizerId === organizerId && data.mode === mode ? data : null,
  };
}

/** The connection status an onboarding state maps to. */
export function onboardedConnectionStatus(
  onboarding: ConnectionOnboarding
): OrganizerPaymentConnectionDocument["status"] {
  if (onboarding.status === "restricted") return "needsAttention";
  if (onboarding.status === "complete" && onboarding.chargesEnabled &&
      onboarding.payoutsEnabled) return "ready";
  return "connecting";
}

/**
 * The whole connection document for an onboarded account. Fields that only
 * OAuth connections use stay null. `revision` starts at 1 and increments on
 * every write.
 */
export function onboardedConnectionDocument(params: {
  organizerId: string;
  provider: OnboardedProvider;
  mode: PaymentMode;
  accountId: string;
  connectedByUid: string;
  onboarding: ConnectionOnboarding;
  previous: OnboardedConnection | null;
  now: unknown;
}): OnboardedConnection {
  const {previous} = params;
  return {
    organizerId: params.organizerId,
    provider: onboardedProviderShape[params.provider].provider,
    connection: onboardedProviderShape[params.provider].connection,
    mode: params.mode,
    status: onboardedConnectionStatus(params.onboarding),
    accountId: params.accountId,
    publicToken: null,
    secretVersionResource: null,
    tokenExpiresAt: null,
    webhookId: null,
    webhookUrl: null,
    webhookVerifiedAt: null,
    connectedByUid: params.connectedByUid,
    revision: (previous?.revision ?? 0) + 1,
    refreshLeaseUntil: null,
    createdAt: previous?.createdAt ??
      params.now as FirebaseFirestore.Timestamp,
    updatedAt: params.now as FirebaseFirestore.Timestamp,
    disconnectedAt: null,
    lastErrorCode: null,
    onboarding: params.onboarding,
  };
}

/** Test or live, from a Stripe secret or restricted key. */
export function stripeModeFromKey(key: string): PaymentMode {
  const match = /^(?:sk|rk)_(test|live)_/u.exec(key.trim());
  if (!match) {
    throw new HttpsError("failed-precondition",
      "Stripe payments aren’t available yet.");
  }
  return match[1] as PaymentMode;
}

/** Test or live, from a Razorpay key id. */
export function razorpayModeFromKeyId(keyId: string): PaymentMode {
  const match = /^rzp_(test|live)_/u.exec(keyId.trim());
  if (!match) {
    throw new HttpsError("failed-precondition",
      "Razorpay payments aren’t available yet.");
  }
  return match[1] as PaymentMode;
}
