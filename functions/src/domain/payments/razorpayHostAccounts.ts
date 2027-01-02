import {RAZORPAY_MARKET} from "../../platform/payments/paymentRoutes";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import {createRazorpayClient, razorpayKeyId, razorpayKeySecret} from
  "./razorpay";
import {requireAuth} from "../../platform/access/auth";
import {fromOutside} from "../../platform/callables/outsideService";
import {normalizePayloadStrings} from
  "../../platform/callables/callablePayloadNormalization";
import {checkRateLimit as defaultCheckRateLimit} from "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import type {CreateRazorpayHostPaymentAccountCallablePayload} from
  "../../platform/generated/createRazorpayHostPaymentAccountCallablePayload";
import type {RefreshRazorpayHostPaymentAccountCallablePayload} from
  "../../platform/generated/refreshRazorpayHostPaymentAccountCallablePayload";
import {
  validateCreateRazorpayHostPaymentAccountCallablePayload,
} from
  "../../platform/generated/validators/createRazorpayHostPaymentAccountInput";
import {
  validateRefreshRazorpayHostPaymentAccountCallablePayload,
} from
  "../../platform/generated/validators/refreshRazorpayHostPaymentAccountInput";
import type {
  OrganizerPaymentConnectionDocument,
} from "../../platform/generated/firestoreAdminTypes";
import {requireOrganizerManager} from "../../platform/access/organizerManagerAuthority";
import {
  type ConnectionOnboarding,
  findOnboardedConnection,
  type OnboardedConnection,
  onboardedConnectionDocument,
  type PaymentMode,
  razorpayModeFromKeyId,
} from "./hostPaymentAccounts";
import {organizerManagers} from "../../platform/callables/policies";
import {callableWithSecrets} from "../../platform/callables/callable";

interface RazorpayLinkedAccountSnapshot {
  id: string;
  status: string;
  notes?: unknown;
}

interface RazorpayRouteRequirement {
  field_reference?: string;
  reason_code?: string;
  status?: string;
}

interface RazorpayRouteProductSnapshot {
  id: string;
  activation_status: string;
  requirements?: RazorpayRouteRequirement[];
}

interface RazorpayHostAccountClient {
  accounts: {
    create(input: Record<string, unknown>):
      Promise<RazorpayLinkedAccountSnapshot>;
    fetch(accountId: string): Promise<RazorpayLinkedAccountSnapshot>;
  };
  stakeholders: {
    all(accountId: string): Promise<{items: unknown[]}>;
    create(accountId: string, input: Record<string, unknown>):
      Promise<unknown>;
  };
  products: {
    requestProductConfiguration(
      accountId: string,
      input: Record<string, unknown>
    ): Promise<RazorpayRouteProductSnapshot>;
    fetch(accountId: string, productId: string):
      Promise<RazorpayRouteProductSnapshot>;
    edit(
      accountId: string,
      productId: string,
      input: Record<string, unknown>
    ): Promise<RazorpayRouteProductSnapshot>;
  };
}

interface RazorpayHostAccountDeps {
  firestore: () => FirebaseFirestore.Firestore;
  razorpay: () => RazorpayHostAccountClient;
  serverTimestamp: () => unknown;
  /** Test or live, from the configured Razorpay key id. */
  mode: () => PaymentMode;
  checkRateLimit?: typeof defaultCheckRateLimit;
  requireManager?: typeof requireOrganizerManager;
}

const defaultDeps: RazorpayHostAccountDeps = {
  firestore: () => admin.firestore(),
  razorpay: () => createRazorpayClient() as unknown as
    RazorpayHostAccountClient,
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  mode: () => razorpayModeFromKeyId(razorpayKeyId.value()),
  checkRateLimit: defaultCheckRateLimit,
  requireManager: requireOrganizerManager,
};

/**
 * Opens the organizer's account. Razorpay has no repeat key for this, and
 * refuses an email it already knows. So when its first answer got lost, the
 * refusal names the account it made then. That one is used only if it carries
 * this organizer's id, since the email could be anybody's.
 */
async function openAccount(razorpay: RazorpayHostAccountClient,
  organizerId: string, details: Record<string, unknown>):
  Promise<RazorpayLinkedAccountSnapshot> {
  try {
    return await razorpay.accounts.create(details);
  } catch (refused) {
    const said = (refused as {error?: {description?: unknown}} | null)
      ?.error?.description;
    const known = /already exists for account - (?:acc_)?([A-Za-z0-9]{14})\b/u
      .exec(String(said))?.[1];
    if (!known) throw refused;
    const account = await razorpay.accounts.fetch(`acc_${known}`);
    const notes = (account.notes ?? {}) as Record<string, unknown>;
    if (notes.catch_organizer_id !== organizerId) throw refused;
    return account;
  }
}

/** Razorpay says which detail it won't take, and only the host can fix it. */
const fromRazorpay = <T>(work: () => Promise<T>) =>
  fromOutside("Razorpay", work, (thrown) => {
    const {statusCode, error} = (thrown ?? {}) as
      {statusCode?: number; error?: {description?: unknown}};
    return statusCode === 400 && typeof error?.description === "string" ?
      `Razorpay didn't accept this: ${error.description}` : null;
  });

export async function createRazorpayHostPaymentAccountHandler(
  request: CallableRequest<unknown>,
  deps: RazorpayHostAccountDeps = defaultDeps
): Promise<{accountId: string; onboardingStatus: string}> {
  const uid = requireAuth(request);
  const payload = validateCallableWithAjv<
    CreateRazorpayHostPaymentAccountCallablePayload
  >(
    request,
    validateCreateRazorpayHostPaymentAccountCallablePayload,
    normalizeRazorpayHostPayload
  );
  if (payload.termsAccepted !== true) {
    throw new HttpsError(
      "failed-precondition",
      "Accept the Razorpay Route terms before continuing."
    );
  }

  const {organizerId} = payload;
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, uid, "createRazorpayHostPaymentAccount", {
    maxRequests: 5, windowMs: 60 * 1000,
  });
  await (deps.requireManager ?? requireOrganizerManager)({
    db, organizerId, actorUid: uid,
    need: "money",
  });
  const mode = deps.mode();

  const existing = await findOnboardedConnection(db, organizerId,
    "razorpayRoute", mode);
  const razorpay = deps.razorpay();
  let previous = existing.connection;
  let accountId = previous?.accountId ?? "";
  let productId = previous?.onboarding.razorpayProductId ?? null;
  let accountStatus = "created";
  const write = async (onboarding: ConnectionOnboarding) => {
    const next = routeConnectionDocument({organizerId, mode,
      connectedByUid: uid, accountId, onboarding, previous,
      now: deps.serverTimestamp()});
    await existing.ref.set(next);
    previous = next;
    return next;
  };

  if (!accountId) {
    const account = await fromRazorpay(() => openAccount(razorpay, organizerId, {
      email: payload.email,
      phone: payload.phone,
      type: "route",
      legal_business_name: payload.legalBusinessName,
      customer_facing_business_name: payload.legalBusinessName,
      business_type: payload.businessType,
      contact_name: payload.contactName,
      profile: {business_model: payload.businessModel},
      legal_info: {pan: payload.businessPan},
      notes: {catch_organizer_id: organizerId, catch_host_uid: uid},
    }));
    accountId = account.id;
    accountStatus = account.status;
    await write(pendingOnboarding(null));
  }

  const stakeholders = await fromRazorpay(() =>
    razorpay.stakeholders.all(accountId));
  if (stakeholders.items.length === 0) {
    await fromRazorpay(() => razorpay.stakeholders.create(accountId, {
      name: payload.stakeholderName,
      email: payload.stakeholderEmail,
      phone: {primary: payload.stakeholderPhone},
      kyc: {pan: payload.stakeholderPan},
      percentage_ownership: payload.stakeholderOwnershipPercent,
      relationship: {
        director: payload.stakeholderIsDirector,
        executive: payload.stakeholderIsExecutive,
      },
    }));
  }

  if (!productId) {
    const product = await fromRazorpay(() =>
      razorpay.products.requestProductConfiguration(accountId,
        {product_name: "route", tnc_accepted: true}));
    productId = product.id;
    // Persist each provider-side identifier as soon as it exists. A retry after
    // a later settlement-details failure can then continue the same Route
    // product instead of requesting a duplicate configuration.
    await write({
      ...(previous?.onboarding ?? pendingOnboarding(null)),
      razorpayProductId: productId,
    });
  }

  const settledProductId = productId;
  const product = await fromRazorpay(() =>
    razorpay.products.edit(accountId, settledProductId, {
      settlements: {
        account_number: payload.bankAccountNumber,
        ifsc_code: payload.ifscCode,
        beneficiary_name: payload.beneficiaryName,
      },
      tnc_accepted: true,
    }));
  const next = await write(routeOnboarding({productId, accountStatus,
    product}));
  return {accountId, onboardingStatus: next.onboarding.status};
}

export async function refreshRazorpayHostPaymentAccountHandler(
  request: CallableRequest<unknown>,
  deps: RazorpayHostAccountDeps = defaultDeps
): Promise<{connection: OrganizerPaymentConnectionDocument | null}> {
  const uid = requireAuth(request);
  const {organizerId} = validateCallableWithAjv<
    RefreshRazorpayHostPaymentAccountCallablePayload
  >(
    request,
    validateRefreshRazorpayHostPaymentAccountCallablePayload,
    (data) => normalizePayloadStrings(data ?? {},
      {stringFields: ["organizerId"]})
  );
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, uid, "refreshRazorpayHostPaymentAccount", {
    maxRequests: 20, windowMs: 60 * 1000,
  });
  await (deps.requireManager ?? requireOrganizerManager)({
    db, organizerId, actorUid: uid,
    need: "money",
  });
  const mode = deps.mode();
  const existing = await findOnboardedConnection(db, organizerId,
    "razorpayRoute", mode);
  const previous = existing.connection;
  if (!previous) return {connection: null};

  const accountId = previous.accountId;
  const productId = previous.onboarding.razorpayProductId;
  if (!accountId || !productId) {
    return {connection: previous};
  }
  const razorpay = deps.razorpay();
  const [account, product] = await fromRazorpay(() => Promise.all([
    razorpay.accounts.fetch(accountId),
    razorpay.products.fetch(accountId, productId),
  ]));
  const next = routeConnectionDocument({organizerId, mode,
    connectedByUid: previous.connectedByUid, accountId,
    onboarding: routeOnboarding({productId, accountStatus: account.status,
      product}),
    previous, now: deps.serverTimestamp()});
  await existing.ref.set(next);
  return {connection: next};
}

function routeConnectionDocument(params: {
  organizerId: string;
  mode: PaymentMode;
  connectedByUid: string;
  accountId: string;
  onboarding: ConnectionOnboarding;
  previous: OnboardedConnection | null;
  now: unknown;
}): OnboardedConnection {
  return onboardedConnectionDocument({...params, provider: "razorpayRoute"});
}

function pendingOnboarding(productId: string | null): ConnectionOnboarding {
  return {
    country: RAZORPAY_MARKET.merchantCountry,
    defaultCurrency: RAZORPAY_MARKET.currency,
    chargesEnabled: false,
    payoutsEnabled: false,
    detailsSubmitted: false,
    status: "pending",
    disabledReason: null,
    requirementsCurrentlyDue: [],
    requirementsPastDue: [],
    requirementsPendingVerification: [],
    razorpayProductId: productId,
    lastProviderEventId: null,
  };
}

function routeOnboarding({
  productId,
  accountStatus,
  product,
}: {
  productId: string;
  accountStatus: string;
  product: RazorpayRouteProductSnapshot;
}): ConnectionOnboarding {
  const requirements = (product.requirements ?? [])
    .map((requirement) =>
      requirement.field_reference ?? requirement.reason_code
    )
    .filter((value): value is string => Boolean(value));
  const restricted = accountStatus === "suspended" ||
    product.activation_status === "needs_clarification" ||
    product.activation_status === "suspended";
  const complete = accountStatus !== "suspended" &&
    product.activation_status === "activated";
  return {
    ...pendingOnboarding(productId),
    chargesEnabled: complete,
    payoutsEnabled: complete,
    detailsSubmitted: true,
    status: complete ? "complete" : restricted ? "restricted" : "pending",
    disabledReason: restricted ?
      "Razorpay needs more information before Route payouts can be enabled." :
      null,
    requirementsCurrentlyDue: restricted ? requirements : [],
    requirementsPendingVerification: restricted ? [] : requirements,
  };
}

function normalizeRazorpayHostPayload(data: unknown): unknown {
  const normalized = normalizePayloadStrings(data, {
    stringFields: [
      "organizerId", "legalBusinessName", "businessType", "contactName",
      "email", "phone",
      "businessModel", "businessPan", "bankAccountNumber", "ifscCode",
      "beneficiaryName", "stakeholderName", "stakeholderEmail",
      "stakeholderPhone", "stakeholderPan",
    ],
  });
  if (normalized === null || typeof normalized !== "object") return normalized;
  const payload = normalized as Record<string, unknown>;
  for (const field of ["businessPan", "stakeholderPan", "ifscCode"]) {
    if (typeof payload[field] === "string") {
      payload[field] = payload[field].toUpperCase();
    }
  }
  return payload;
}

export const createRazorpayHostPaymentAccount = callableWithSecrets(
  [razorpayKeySecret],
  {},
  {
    name: "createRazorpayHostPaymentAccount",
    policy: organizerManagers,
    input: validateCreateRazorpayHostPaymentAccountCallablePayload,
    handler: (request) => createRazorpayHostPaymentAccountHandler(request),
  },
);

export const refreshRazorpayHostPaymentAccount = callableWithSecrets(
  [razorpayKeySecret],
  {},
  {
    name: "refreshRazorpayHostPaymentAccount",
    policy: organizerManagers,
    input: validateRefreshRazorpayHostPaymentAccountCallablePayload,
    handler: (request) => refreshRazorpayHostPaymentAccountHandler(request),
  },
);
