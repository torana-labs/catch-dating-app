import {randomBytes} from "node:crypto";
import * as admin from "firebase-admin";
import {FieldValue} from "firebase-admin/firestore";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import type {ManageOrganizerKhaltiConnectionCallablePayload as Payload} from
  "../../shared/generated/manageOrganizerKhaltiConnectionCallablePayload";
import type {ManageOrganizerKhaltiConnectionCallableResponse as Response} from
  "../../shared/generated/manageOrganizerKhaltiConnectionCallableResponse";
import {validateManageOrganizerKhaltiConnectionCallablePayload} from
  "../../shared/generated/validators/manageOrganizerKhaltiConnectionInput";
import {requireAuth} from "../../shared/auth";
import {checkRateLimit} from "../../shared/rateLimit";
import {requireOrganizerManager} from "../../shared/organizerManagerAuthority";
import {validateCallableWithAjv} from "../../shared/validation";
import {KhaltiClient, type KhaltiMode} from "./khaltiClient";
import {KhaltiCredentialVault} from "./khaltiCredentialVault";

/**
 * An organizer's own Khalti merchant account (#2714). The organizer pastes
 * their secret key; Catch checks it with Khalti, keeps it only in Secret
 * Manager, and records a connection in organizerPaymentConnections with
 * provider "khalti". One Khalti connection per organizer and mode is live
 * at a time: connecting again retires the previous one.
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
  requireManager: typeof requireOrganizerManager;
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
  requireManager: requireOrganizerManager,
  newConnectionId: () => `kpc_${randomBytes(16).toString("hex")}`,
};

type Connection = Response["connections"][number];

export async function manageOrganizerKhaltiConnectionHandler(
  request: CallableRequest<unknown>,
  deps: KhaltiConnectionDeps = defaultKhaltiConnectionDeps):
  Promise<Response> {
  const uid = requireAuth(request);
  const data = validateCallableWithAjv<Payload>(request,
    validateManageOrganizerKhaltiConnectionCallablePayload);
  const db = deps.db();
  await deps.rateLimit(db, uid, "manageOrganizerKhaltiConnection",
    {maxRequests: 20, windowMs: 60 * 1000});
  await deps.requireManager({db, organizerId: data.organizerId,
    actorUid: uid});
  const mode = deps.mode();
  if (data.action === "connect") {
    await connect(deps, db, data.organizerId, uid, mode, data.secretKey!);
  } else if (data.action === "disconnect") {
    await disconnect(deps, db, data.organizerId, data.connectionId!);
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
  } catch {
    throw new HttpsError("unavailable",
      "Khalti connection is unavailable. Try again later.");
  }
  let retired: string[] = [];
  try {
    retired = await db.runTransaction(async (tx) => {
      const current = await tx.get(db.collection(collection)
        .where("organizerId", "==", organizerId).limit(100));
      const live = current.docs.filter((doc) => {
        const value = doc.data();
        return value.provider === "khalti" && value.mode === mode &&
          value.status !== "disconnected";
      });
      const now = FieldValue.serverTimestamp();
      for (const doc of live) {
        tx.update(doc.ref, {status: "disconnected", disconnectedAt: now,
          updatedAt: now, revision: FieldValue.increment(1)});
      }
      tx.create(db.collection(collection).doc(connectionId), {
        organizerId, provider: "khalti", mode, status: "ready",
        accountId: null, publicToken: null, secretVersionResource: version,
        tokenExpiresAt: null, webhookId: null, webhookUrl: null,
        webhookVerifiedAt: null, connectedByUid: uid, revision: 1,
        refreshLeaseUntil: null, createdAt: now, updatedAt: now,
        disconnectedAt: null, lastErrorCode: null,
      });
      return live.flatMap((doc) => {
        const previous = doc.data().secretVersionResource;
        return typeof previous === "string" ? [previous] : [];
      });
    });
  } catch {
    await vault.disable(version).catch(() => undefined);
    throw new HttpsError("unavailable",
      "Khalti connection is unavailable. Try again later.");
  }
  // A retired key is never read again; disabling it is housekeeping.
  await Promise.all(retired.map((previous) =>
    vault.disable(previous).catch(() => undefined)));
}

async function disconnect(deps: KhaltiConnectionDeps,
  db: FirebaseFirestore.Firestore, organizerId: string,
  connectionId: string): Promise<void> {
  const ref = db.collection(collection).doc(connectionId);
  const version = await db.runTransaction(async (tx) => {
    const value = ownedKhaltiConnection(await tx.get(ref), organizerId);
    if (value.status === "disconnected") return null;
    const now = FieldValue.serverTimestamp();
    tx.update(ref, {status: "disconnected", disconnectedAt: now,
      updatedAt: now, revision: FieldValue.increment(1)});
    return typeof value.secretVersionResource === "string" ?
      value.secretVersionResource : null;
  });
  if (version) {
    await deps.vault().disable(version).catch(() => undefined);
  }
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
  } catch {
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
  } catch {
    throw new HttpsError("unavailable",
      "Khalti could not be reached. Try again in a few minutes.");
  }
}

function ownedKhaltiConnection(snap: FirebaseFirestore.DocumentSnapshot,
  organizerId: string): FirebaseFirestore.DocumentData {
  const value = snap.data();
  if (!snap.exists || !value || value.provider !== "khalti" ||
      value.organizerId !== organizerId) {
    throw new HttpsError("not-found", "Khalti connection not found.");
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
      /^kpc_[a-f0-9]{32}$/u.test(snap.id))
    .slice(0, 20)
    .map((snap) => {
      const value = snap.data();
      return {connectionId: snap.id, status: value.status, mode: value.mode,
        lastErrorCode: typeof value.lastErrorCode === "string" ?
          value.lastErrorCode : null};
    });
}
