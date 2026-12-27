import {HttpsError} from "firebase-functions/v2/https";
import type {PaymentRouteBinding, PaymentRoutingSnapshot} from
  "../paymentRouting";
import type {CheckoutMerchant} from "../checkout/checkoutProcessor";
import {paymentConnectionsQuery} from "../paymentConnections";
import {defaultKhaltiConnectionDeps} from "./khaltiConnection";
import type {KhaltiCredentialVault} from "./khaltiCredentialVault";
import type {KhaltiMode} from "./khaltiClient";

/**
 * How the Nepal route collects through an organizer's own Khalti account
 * (#2714). The routing snapshot binds a payment to one Khalti connection;
 * the connection's secret key stays in the key vault and is read only to
 * talk to Khalti.
 */
const CONNECTIONS = "organizerPaymentConnections";

/** Names the Khalti API version a payment was prepared against. Khalti
 * needs no platform configuration, so this only marks the integration. */
export const KHALTI_CONFIGURATION_VERSION = "khalti-epayment-v2";

interface KhaltiConnection {
  organizerId: string;
  provider: "khalti";
  mode: KhaltiMode;
  status: string;
  secretVersionResource: string;
  disconnectedAt: unknown;
  lastErrorCode: string | null;
}

function parseConnection(id: string, value: unknown): KhaltiConnection {
  const connection = value as Partial<KhaltiConnection> | undefined;
  if (!/^kpc_[a-f0-9]{32}$/u.test(id) || !connection ||
      connection.provider !== "khalti" ||
      (connection.mode !== "test" && connection.mode !== "live") ||
      typeof connection.organizerId !== "string" ||
      typeof connection.status !== "string" ||
      typeof connection.secretVersionResource !== "string") {
    unavailable();
  }
  return connection as KhaltiConnection;
}

function isReady(connection: KhaltiConnection, organizerId: string,
  mode: KhaltiMode): boolean {
  return connection.organizerId === organizerId && connection.mode === mode &&
    connection.status === "ready" && !connection.disconnectedAt &&
    !connection.lastErrorCode;
}

/**
 * The organizer's one ready Khalti connection in a mode. Two ready ones
 * cannot be told apart, so they block checkout rather than guess.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {object} input The organizer and mode.
 * @return {Promise<string>} The connection id.
 */
async function readyConnectionId(db: FirebaseFirestore.Firestore,
  input: {organizerId: string; mode: KhaltiMode;
    tx?: FirebaseFirestore.Transaction}): Promise<string> {
  const query = paymentConnectionsQuery(db, {organizerId: input.organizerId,
    mode: input.mode, status: "ready", provider: "khalti",
    connection: "apiKeys"}).limit(2);
  const found = input.tx ? await input.tx.get(query) : await query.get();
  if (found.docs.length !== 1) unavailable();
  const [doc] = found.docs;
  if (!isReady(parseConnection(doc.id, doc.data()), input.organizerId,
    input.mode)) {
    unavailable();
  }
  return doc.id;
}

/**
 * What a new Nepal-route payment through Khalti is bound to.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {object} input The organizer and the selected mode.
 * @return {Promise<PaymentRouteBinding>} The routing binding.
 */
export async function prepareKhaltiBinding(db: FirebaseFirestore.Firestore,
  input: {organizerId: string; mode: KhaltiMode}):
  Promise<PaymentRouteBinding> {
  const connectionId = await readyConnectionId(db, input);
  // Khalti has no merchant id Catch can read; the connection stands for it.
  return {bindingId: connectionId, merchantAccountId: connectionId,
    destinationAccountId: null, checkoutKey: null,
    configurationVersion: KHALTI_CONFIGURATION_VERSION,
    transferAmountMinor: null, settlementHold: null, provider: "khalti"};
}

/** Whether a new Khalti payment could start for the organizer now. */
export async function khaltiCollectionReady(db: FirebaseFirestore.Firestore,
  input: {organizerId: string; mode: KhaltiMode}): Promise<boolean> {
  try {
    await readyConnectionId(db, input);
    return true;
  } catch {
    return false;
  }
}

/**
 * Inside a reservation or checkout transaction: the payment's connection is
 * still the organizer's one ready Khalti connection in its mode.
 * @param {object} params Firestore, the transaction and the snapshot.
 * @return {Promise<void>} Resolves when ready.
 */
export async function assertKhaltiBindingReady(params: {
  db: FirebaseFirestore.Firestore; tx: FirebaseFirestore.Transaction;
  snapshot: PaymentRoutingSnapshot;
}): Promise<void> {
  const {db, tx, snapshot} = params;
  if (snapshot.provider !== "khalti" ||
      snapshot.configurationVersion !== KHALTI_CONFIGURATION_VERSION ||
      snapshot.merchantAccountId !== snapshot.bindingId) unavailable();
  const id = await readyConnectionId(db, {tx, organizerId:
    snapshot.organizerId, mode: snapshot.selection.mode});
  if (id !== snapshot.bindingId) unavailable();
}

export interface KhaltiMerchantDeps {
  vault: () => Pick<KhaltiCredentialVault, "access">;
}

export const defaultKhaltiMerchantDeps: KhaltiMerchantDeps = {
  vault: defaultKhaltiConnectionDeps.vault,
};

/**
 * The merchant credential for a saved Khalti payment. A connection retired
 * or disconnected since still resolves, so payments already made on it can
 * be looked up and refunded; only new checkouts need a ready one.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {PaymentRoutingSnapshot} snapshot The payment's saved route.
 * @param {KhaltiMerchantDeps} deps The key vault.
 * @return {Promise<CheckoutMerchant>} The organizer's secret key as handle.
 */
export async function resolveKhaltiMerchant(db: FirebaseFirestore.Firestore,
  snapshot: PaymentRoutingSnapshot,
  deps: KhaltiMerchantDeps = defaultKhaltiMerchantDeps):
  Promise<CheckoutMerchant> {
  const snap = await db.collection(CONNECTIONS).doc(snapshot.bindingId).get();
  if (!snap.exists) unavailable();
  const connection = parseConnection(snap.id, snap.data());
  const mode = snapshot.selection.mode;
  if (connection.organizerId !== snapshot.organizerId ||
      connection.mode !== mode) unavailable();
  let secretKey: string;
  try {
    ({secretKey} = await deps.vault().access(
      connection.secretVersionResource,
      {organizerId: snapshot.organizerId, connectionId: snap.id, mode}));
  } catch {
    unavailable();
  }
  return {accountId: snap.id, mode, authorizationHandle: secretKey,
    checkoutKey: "", expiresAtMillis: Number.MAX_SAFE_INTEGER};
}

function unavailable(): never {
  throw new HttpsError("failed-precondition",
    "The organizer's Khalti account is not ready.");
}
