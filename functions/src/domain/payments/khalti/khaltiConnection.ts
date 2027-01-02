import {randomBytes} from "node:crypto";
import * as admin from "firebase-admin";
import {FieldValue} from "firebase-admin/firestore";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import type {ManageOrganizerKhaltiConnectionCallablePayload as Payload} from
  "../../../platform/generated/manageOrganizerKhaltiConnectionCallablePayload";
import type {ManageOrganizerKhaltiConnectionCallableResponse as Response} from
  "../../../platform/generated/manageOrganizerKhaltiConnectionCallableResponse";
import {validateManageOrganizerKhaltiConnectionCallablePayload} from
  "../../../platform/generated/validators/manageOrganizerKhaltiConnectionInput";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {callableWithLimits, runCallable, type CallableContext,
  type CallableSpec} from "../../../platform/callables/callable";
import {organizerManager, type CallablePolicy} from
  "../../../platform/callables/policies";
import {KhaltiClient, type KhaltiMode} from "./khaltiClient";
import {KhaltiCredentialVault} from "./khaltiCredentialVault";
import {logHiddenCause} from "../../../platform/callables/hiddenCause";

/**
 * An organizer's own Khalti merchant account (#2714). The organizer pastes
 * their secret key; Catch checks it with Khalti, keeps it only in Secret
 * Manager, and records a connection in organizerPaymentConnections with
 * provider "khalti". One Khalti connection per organizer and mode is live
 * at a time: connecting again retires the previous one. A retired or
 * disconnected connection takes no new checkout, but its key stays readable
 * so payments already made on it can still be looked up and refunded.
 */
export const KHALTI_KEY_SECRET_ID = "ORGANIZER_KHALTI_KEYS";
const PRODUCTION_PROJECT_ID = "catch-dating-app-64e51";
const collection = "organizerPaymentConnections";

export interface KhaltiConnectionDeps {
  db: () => FirebaseFirestore.Firestore;
  vault: () => Pick<KhaltiCredentialVault, "save" | "access" | "disable">;
  client: (mode: KhaltiMode) => Pick<KhaltiClient, "acceptsKey">;
  mode: () => KhaltiMode;
  rateLimit: typeof checkRateLimit;
  newConnectionId: () => string;
}

function projectId(): string {
  return admin.app().options.projectId ?? process.env.GCLOUD_PROJECT ??
    process.env.GOOGLE_CLOUD_PROJECT ?? "";
}

export const defaultKhaltiConnectionDeps: KhaltiConnectionDeps = {
  db: () => admin.firestore(),
  vault: () => new KhaltiCredentialVault(projectId(), KHALTI_KEY_SECRET_ID),
  client: (mode) => new KhaltiClient(mode),
  // Production takes real payments; every other project uses Khalti's
  // sandbox, whose keys do not work live.
  mode: () => projectId() === PRODUCTION_PROJECT_ID ? "live" : "test",
  rateLimit: checkRateLimit,
  newConnectionId: () => `kpc_${randomBytes(16).toString("hex")}`,
};

type Connection = Response["connections"][number];

type Actor = {uid: string};

/**
 * Whoever may change how the organizer is paid connects, lists or re-checks
 * its Khalti account; only the owner disconnects it. Policy:
 * organizerManager (STR-10).
 * @param {KhaltiConnectionDeps} deps Dependencies.
 * @param {CallablePolicy} policy Who may call; tests replace it.
 * @return {CallableSpec} The callable.
 */
export function manageOrganizerKhaltiConnectionSpec(
  deps: KhaltiConnectionDeps = defaultKhaltiConnectionDeps,
  policy: CallablePolicy<Payload, Actor> =
  organizerManager<Payload>((data) => data.organizerId,
    (data) => data.action === "disconnect" ? "owner" : "money", deps.db)):
  CallableSpec<Payload, Actor, Response> {
  return {
    name: "manageOrganizerKhaltiConnection",
    policy,
    input: validateManageOrganizerKhaltiConnectionCallablePayload,
    handle: (context) => manageKhaltiConnection(context, deps),
  };
}

/**
 * The deployed path of manageOrganizerKhaltiConnection, for tests.
 * @internal Its tests call the deployed path here.
 */
export function manageOrganizerKhaltiConnectionHandler(
  request: CallableRequest<unknown>,
  deps: KhaltiConnectionDeps = defaultKhaltiConnectionDeps,
  policy?: CallablePolicy<Payload, Actor>): Promise<Response> {
  return runCallable(manageOrganizerKhaltiConnectionSpec(deps, policy),
    request);
}

async function manageKhaltiConnection(
  {data, actor}: CallableContext<Payload, Actor>,
  deps: KhaltiConnectionDeps): Promise<Response> {
  const db = deps.db();
  await deps.rateLimit(db, actor.uid, "manageOrganizerKhaltiConnection",
    {maxRequests: 20, windowMs: 60 * 1000});
  const mode = deps.mode();
  if (data.action === "connect") {
    await connect(deps, db, data.organizerId, actor.uid, mode,
      data.secretKey!);
  } else if (data.action === "disconnect") {
    await disconnect(db, data.organizerId, data.connectionId!);
  } else if (data.action === "check") {
    await check(deps, db, data.organizerId, data.connectionId!);
  }
  return {connections: await list(db, data.organizerId)};
}

async function connect(deps: KhaltiConnectionDeps,
  db: FirebaseFirestore.Firestore, organizerId: string, uid: string,
  mode: KhaltiMode, secretKey: string): Promise<void> {
  if (!await acceptsKey(deps, mode, secretKey)) {
    throw new HttpsError("invalid-argument",
      "Khalti did not accept this key. Copy the live secret key from your " +
      "Khalti merchant dashboard and try again.");
  }
  const connectionId = deps.newConnectionId();
  const vault = deps.vault();
  let version: string;
  try {
    version = await vault.save({organizerId, connectionId, mode, secretKey});
  } catch (error) {
    logHiddenCause("storing a Khalti key", error);
    throw new HttpsError("unavailable",
      "Khalti connection is unavailable. Try again later.");
  }
  try {
    await db.runTransaction(async (tx) => {
      const current = await tx.get(db.collection(collection)
        .where("organizerId", "==", organizerId).limit(100));
      const live = current.docs.filter((doc) => {
        const value = doc.data();
        return value.provider === "khalti" &&
          value.connection === "apiKeys" && value.mode === mode &&
          value.status !== "disconnected";
      });
      const now = FieldValue.serverTimestamp();
      for (const doc of live) {
        tx.update(doc.ref, {status: "disconnected", disconnectedAt: now,
          updatedAt: now, revision: FieldValue.increment(1)});
      }
      tx.create(db.collection(collection).doc(connectionId), {
        organizerId, provider: "khalti", connection: "apiKeys", mode,
        status: "ready",
        accountId: null, publicToken: null, secretVersionResource: version,
        tokenExpiresAt: null, webhookId: null, webhookUrl: null,
        webhookVerifiedAt: null, connectedByUid: uid, revision: 1,
        refreshLeaseUntil: null, createdAt: now, updatedAt: now,
        disconnectedAt: null, lastErrorCode: null,
      });
    });
  } catch (error) {
    logHiddenCause("saving a Khalti connection", error);
    await vault.disable(version).catch(() => undefined);
    throw new HttpsError("unavailable",
      "Khalti connection is unavailable. Try again later.");
  }
}

async function disconnect(db: FirebaseFirestore.Firestore,
  organizerId: string, connectionId: string): Promise<void> {
  const ref = db.collection(collection).doc(connectionId);
  await db.runTransaction(async (tx) => {
    const value = ownedKhaltiConnection(await tx.get(ref), organizerId);
    if (value.status === "disconnected") return;
    const now = FieldValue.serverTimestamp();
    tx.update(ref, {status: "disconnected", disconnectedAt: now,
      updatedAt: now, revision: FieldValue.increment(1)});
  });
}

async function check(deps: KhaltiConnectionDeps,
  db: FirebaseFirestore.Firestore, organizerId: string,
  connectionId: string): Promise<void> {
  const ref = db.collection(collection).doc(connectionId);
  const value = ownedKhaltiConnection(await ref.get(), organizerId);
  if (value.status === "disconnected" ||
      typeof value.secretVersionResource !== "string") return;
  const mode = value.mode as KhaltiMode;
  let secretKey: string;
  try {
    ({secretKey} = await deps.vault().access(value.secretVersionResource,
      {organizerId, connectionId, mode}));
  } catch (error) {
    logHiddenCause("reading a stored Khalti key", error);
    throw new HttpsError("unavailable",
      "Khalti connection is unavailable. Try again later.");
  }
  const accepted = await acceptsKey(deps, mode, secretKey);
  await db.runTransaction(async (tx) => {
    const latest = ownedKhaltiConnection(await tx.get(ref), organizerId);
    if (latest.status === "disconnected" ||
        latest.secretVersionResource !== value.secretVersionResource) return;
    tx.update(ref, {status: accepted ? "ready" : "needsAttention",
      lastErrorCode: accepted ? null : "keyRejected",
      updatedAt: FieldValue.serverTimestamp(),
      revision: FieldValue.increment(1)});
  });
}

async function acceptsKey(deps: KhaltiConnectionDeps, mode: KhaltiMode,
  secretKey: string): Promise<boolean> {
  try {
    return await deps.client(mode).acceptsKey(secretKey);
  } catch (error) {
    logHiddenCause("asking Khalti to accept a key", error);
    throw new HttpsError("unavailable",
      "Khalti could not be reached. Try again in a few minutes.");
  }
}

function ownedKhaltiConnection(snap: FirebaseFirestore.DocumentSnapshot,
  organizerId: string): FirebaseFirestore.DocumentData {
  const value = snap.data();
  if (!snap.exists || !value || value.provider !== "khalti" ||
      value.organizerId !== organizerId) {
    throw new HttpsError("not-found",
      "We couldn't find that payment account. It may have been removed.");
  }
  return value;
}

async function list(db: FirebaseFirestore.Firestore, organizerId: string):
  Promise<Connection[]> {
  // The organizer's connections of every provider share one index; Khalti
  // ones are picked here rather than needing an index of their own.
  const snaps = await db.collection(collection)
    .where("organizerId", "==", organizerId)
    .orderBy("createdAt", "desc").limit(100).get();
  return snaps.docs
    .filter((snap) => snap.data().provider === "khalti" &&
      snap.data().connection === "apiKeys" &&
      /^kpc_[a-f0-9]{32}$/u.test(snap.id))
    .slice(0, 20)
    .map((snap) => {
      const value = snap.data();
      return {connectionId: snap.id, status: value.status, mode: value.mode,
        lastErrorCode: typeof value.lastErrorCode === "string" ?
          value.lastErrorCode : null};
    });
}

export const manageOrganizerKhaltiConnection = callableWithLimits(
  {timeoutSeconds: 60, maxInstances: 10},
  manageOrganizerKhaltiConnectionSpec());
