import * as admin from "firebase-admin";
import {logger} from "firebase-functions";
import {defineSecret, defineString} from "firebase-functions/params";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../platform/access/auth";
import type {CompleteOrganizerWhatsappConnectionCallablePayload} from
  "../../platform/generated/completeOrganizerWhatsappConnectionCallablePayload";
import type {
  OrganizerMessageTemplateDocument,
  OrganizerSenderConnectionDocument,
} from "../../platform/generated/firestoreAdminTypes";
import type {OrganizerMessagingSetupCallableResponse} from
  "../../platform/generated/organizerMessagingSetupCallableResponse";
import type {OrganizerSenderConnectionActionCallablePayload} from
  "../../platform/generated/organizerSenderConnectionActionCallablePayload";
import type {SendOrganizerWhatsappTestCallablePayload} from
  "../../platform/generated/sendOrganizerWhatsappTestCallablePayload";
import {
  validateCompleteOrganizerWhatsappConnectionCallablePayload,
} from
  "../../platform/generated/validators/completeOrganizerWhatsappConnectionInput";
import {
  validateOrganizerSenderConnectionActionCallablePayload,
} from
  "../../platform/generated/validators/organizerSenderConnectionActionInput";
import {
  validateSendOrganizerWhatsappTestCallablePayload,
} from
  "../../platform/generated/validators/sendOrganizerWhatsappTestInput";
import {requireOrganizerManager} from
  "../../platform/access/organizerManagerAuthority";
import {checkRateLimit, RateLimitConfig} from "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {
  organizerMessageTemplateId,
  organizerSenderConnectionId,
} from "./organizerCampaignModel";
import {hashEndpoint} from "../../platform/delivery/endpointHash";
import {
  MetaTemplateSnapshot,
  MetaWhatsappProvider,
  OrganizerTokenStore,
  metaTemplateFromDocument,
  metaWhatsappGraphVersion,
  whatsappAccessRemoved,
} from "../../platform/delivery/organizerWhatsappProvider";
import {openChannel} from "../../platform/messaging/openChannel";
import {whatsappRefusal} from "../organizers/whatsappRefusal";
import {addStarterMessages} from "./organizerStarterMessages";
import {assertOutboundContentAllowed} from
  "./communications/outboundContentPolicy";
import {organizerManagers} from "../../platform/callables/policies";
import {callableAsWhatsappReader, callableWithSecrets} from
  "../../platform/callables/callable";
import {errorFacts} from "../../platform/callables/errorFacts";

export const metaWhatsappAppId = defineString("META_WHATSAPP_APP_ID", {
  default: "",
});
export const metaWhatsappConfigId = defineString(
  "META_WHATSAPP_EMBEDDED_SIGNUP_CONFIG_ID", {default: ""}
);
export const metaWhatsappEnabled = defineString(
  "META_WHATSAPP_ENABLED", {default: "false"}
);
export const metaWhatsappAppSecret = defineSecret("META_WHATSAPP_APP_SECRET");
export const organizerWhatsappAccessTokens = defineSecret(
  "ORGANIZER_WHATSAPP_ACCESS_TOKENS"
);

interface OrganizerMessagingSetupDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
  provider: () => MetaWhatsappProvider;
  tokenStore: OrganizerTokenStore;
  now: () => FirebaseFirestore.Timestamp;
}

const defaultDeps: OrganizerMessagingSetupDeps = {
  firestore: () => admin.firestore(),
  checkRateLimit,
  provider: () => new MetaWhatsappProvider({
    appId: metaWhatsappAppId.value(),
    appSecret: metaWhatsappAppSecret.value(),
    configId: metaWhatsappConfigId.value(),
    graphVersion: metaWhatsappGraphVersion.value(),
  }),
  tokenStore: new OrganizerTokenStore(),
  now: () => admin.firestore.Timestamp.now(),
};

export async function completeOrganizerWhatsappConnectionHandler(
  request: CallableRequest<unknown>,
  deps: OrganizerMessagingSetupDeps = defaultDeps
): Promise<OrganizerMessagingSetupCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<
    CompleteOrganizerWhatsappConnectionCallablePayload
  >(
    request,
    validateCompleteOrganizerWhatsappConnectionCallablePayload,
    normalizePayload
  );
  const db = deps.firestore();
  await deps.checkRateLimit(
    db, actorUid, "completeOrganizerWhatsappConnection",
    {maxRequests: 10, windowMs: 60 * 60 * 1000}
  );
  await requireOrganizerManager({db, organizerId: data.organizerId, actorUid, need: "messages"});
  assertProviderConfigured();
  const provider = deps.provider();
  const accessToken = await provider.exchangeAuthorizationCode(
    data.authorizationCode
  ).catch((error: unknown) => {
    throw whatsappRefusal(error,
      "This WhatsApp sign-in has expired. Start the connection again.");
  });
  const phone = await provider.verifyAndSubscribe({
    accessToken,
    wabaId: data.wabaId,
    phoneNumberId: data.phoneNumberId ?? null,
    businessId: data.businessId,
  }).catch((error: unknown) => {
    throw whatsappRefusal(error, "WhatsApp didn’t let us use this number. " +
      "Check that you manage it in WhatsApp Business, then connect again.");
  });
  const connectionId = organizerSenderConnectionId(
    data.organizerId, phone.id
  );
  const secretVersionResource = await deps.tokenStore.store({
    organizerId: data.organizerId,
    connectionId,
    accessToken,
  });
  const connectionRef = db.collection("organizerSenderConnections")
    .doc(connectionId);
  const existing = await connectionRef.get();
  const previous = existing.data() as
    OrganizerSenderConnectionDocument | undefined;
  if (previous && previous.organizerId !== data.organizerId) {
    throw new HttpsError("already-exists",
      "This number couldn’t be connected. Try again.");
  }
  const now = deps.now();
  const connection: OrganizerSenderConnectionDocument = {
    organizerId: data.organizerId,
    channel: "whatsapp",
    provider: "metaCloudApi",
    status: "testing",
    wabaId: data.wabaId,
    phoneNumberId: phone.id,
    businessId: phone.businessId,
    displayPhoneNumber: phone.displayPhoneNumber,
    verifiedName: phone.verifiedName,
    secretVersionResource,
    qualityRating: qualityRating(phone.qualityRating),
    messagingLimitTier: phone.messagingLimitTier,
    templateSyncStatus: "notStarted",
    webhookStatus: "subscribed",
    testStatus: "notSent",
    testProviderMessageId: null,
    testRecipientHash: null,
    testFailure: null,
    connectedByUid: actorUid,
    revision: (previous?.revision ?? 0) + 1,
    createdAt: previous?.createdAt ?? now,
    updatedAt: now,
    lastHealthSyncAt: now,
    disconnectedAt: null,
    // What the same account already has, or had and deleted, still stands.
    ...(previous?.wabaId === data.wabaId && previous.starterMessages && {
      starterMessages: previous.starterMessages,
    }),
  };
  await connectionRef.set(connection);
  if (previous?.secretVersionResource &&
      previous.secretVersionResource !== secretVersionResource) {
    await deps.tokenStore.disable(previous.secretVersionResource)
      .catch(() => undefined);
  }
  await refreshTemplates({db, deps, connectionId, connection, accessToken})
    .catch((error: unknown) => {
      logger.warn("A new WhatsApp number's templates were not read yet.",
        {connectionId, error: errorFacts(error)});
    });
  return getSetupResponse(db, data.organizerId, connectionId);
}

export async function getOrganizerMessagingSetupHandler(
  request: CallableRequest<unknown>,
  deps: OrganizerMessagingSetupDeps = defaultDeps
): Promise<OrganizerMessagingSetupCallableResponse> {
  const {actorUid, data, db} = await authorizeAction(
    request, "getOrganizerMessagingSetup",
    {maxRequests: 30, windowMs: 60 * 1000}, deps
  );
  void actorUid;
  await refreshStaleConnection(db, data.organizerId,
    data.connectionId ?? null, deps);
  return getSetupResponse(db, data.organizerId, data.connectionId ?? null);
}

const MINUTE_MS = 60 * 1000;

/**
 * How long a connection's last read of WhatsApp stands. A number still being
 * set up is read often, so an approval shows soon after WhatsApp gives it.
 * @param {OrganizerSenderConnectionDocument} connection The connection.
 * @return {number} Milliseconds.
 */
function refreshAfterMillis(
  connection: OrganizerSenderConnectionDocument
): number {
  if (connection.templateSyncStatus === "failed") return 10 * MINUTE_MS;
  if (connection.templateSyncStatus !== "current") return 0;
  return connection.status === "active" ? 6 * 60 * MINUTE_MS : MINUTE_MS;
}

/**
 * Keeps an organizer's templates current, and notices access WhatsApp took
 * away, whenever the setup is read. A failure never fails the read.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {string} organizerId The organizer.
 * @param {string|null} requestedConnectionId One connection, or the latest.
 * @param {OrganizerMessagingSetupDeps} deps Outside services.
 * @return {Promise<void>} Settles when the refresh is over.
 */
async function refreshStaleConnection(
  db: FirebaseFirestore.Firestore,
  organizerId: string,
  requestedConnectionId: string | null,
  deps: OrganizerMessagingSetupDeps
): Promise<void> {
  if (!providerReady()) return;
  const found = await readConnection(db, organizerId, requestedConnectionId);
  if (!found || !found.connection.secretVersionResource ||
      ["disconnected", "tokenRevoked"].includes(found.connection.status)) {
    return;
  }
  const {connectionId, connection} = found;
  const lastRead = connection.lastHealthSyncAt?.toMillis() ?? 0;
  if (deps.now().toMillis() - lastRead < refreshAfterMillis(connection)) {
    return;
  }
  try {
    const accessToken = await requireConnectionToken(connection, deps);
    await refreshTemplates({db, deps, connectionId, connection, accessToken});
  } catch (error) {
    logger.warn("A WhatsApp number was not refreshed.", {connectionId, error: errorFacts(error)});
  }
}

/**
 * Reads the account's templates from WhatsApp, adds the starter messages it
 * lacks, and stores what changed. The
 * connection's revision stays as it is, because sends in progress are bound
 * to it; only losing access moves it.
 * @param {object} params The connection, its access token and the services.
 * @return {Promise<void>} Rejects with what WhatsApp answered.
 */
async function refreshTemplates(params: {
  db: FirebaseFirestore.Firestore;
  deps: OrganizerMessagingSetupDeps;
  connectionId: string;
  connection: OrganizerSenderConnectionDocument;
  accessToken: string;
}): Promise<void> {
  const {db, deps, connectionId, connection, accessToken} = params;
  const connectionRef = db.collection("organizerSenderConnections")
    .doc(connectionId);
  const templates = db.collection("organizerMessageTemplates");
  let current: MetaTemplateSnapshot[];
  try {
    current = await deps.provider().listTemplates({
      accessToken,
      wabaId: requiredProviderId(connection.wabaId, "WhatsApp account"),
    });
  } catch (error) {
    const now = deps.now();
    await connectionRef.update({
      templateSyncStatus: "failed", updatedAt: now, lastHealthSyncAt: now,
      ...(whatsappAccessRemoved(error) && {
        status: "tokenRevoked",
        revision: admin.firestore.FieldValue.increment(1),
      }),
    });
    throw error;
  }
  const now = deps.now();
  const starters = await addStarterMessages({
    provider: deps.provider(),
    accessToken,
    wabaId: requiredProviderId(connection.wabaId, "WhatsApp account"),
    current,
    recorded: connection.starterMessages ?? {},
    lastTriedMillis: connection.starterMessagesTriedAt?.toMillis() ?? 0,
    nowMillis: now.toMillis(),
  });
  const stored = new Map((await templates
    .where("organizerId", "==", connection.organizerId)
    .where("connectionId", "==", connectionId)
    .limit(TEMPLATE_LIMIT).get()).docs.map((doc) => [
    doc.id, doc.data() as OrganizerMessageTemplateDocument,
  ]));
  const batch = db.batch();
  for (const template of [...current, ...starters.added]) {
    const id = organizerMessageTemplateId(
      connectionId, template.providerTemplateId, template.language
    );
    const before = stored.get(id);
    stored.delete(id);
    if (before && before.status === template.status &&
        before.contentHash === template.contentHash) continue;
    batch.set(templates.doc(id), templateDocument({
      organizerId: connection.organizerId, connectionId, template, now,
    }));
  }
  // A full page may leave templates out, so only a short one proves a
  // template is gone.
  if (current.length < TEMPLATE_LIMIT) {
    for (const [id, template] of stored) {
      if (template.status === "DELETED") continue;
      batch.update(templates.doc(id), {status: "DELETED", syncedAt: now});
    }
  }
  batch.update(connectionRef, {
    templateSyncStatus: "current", updatedAt: now, lastHealthSyncAt: now,
    starterMessages: starters.record,
    ...(starters.tried && {starterMessagesTriedAt: now}),
  });
  await batch.commit();
}

const TEMPLATE_LIMIT = 200;

export async function syncOrganizerWhatsappTemplatesHandler(
  request: CallableRequest<unknown>,
  deps: OrganizerMessagingSetupDeps = defaultDeps
): Promise<OrganizerMessagingSetupCallableResponse> {
  const {data, db} = await authorizeAction(
    request, "syncOrganizerWhatsappTemplates",
    {maxRequests: 30, windowMs: 60 * 1000}, deps
  );
  assertProviderConfigured();
  const {connectionId, connection} = await requireConnection(
    db, data.organizerId, data.connectionId ?? null
  );
  const accessToken = await requireConnectionToken(connection, deps);
  await refreshTemplates({db, deps, connectionId, connection, accessToken})
    .catch((error: unknown) => {
      throw whatsappRefusal(error, "WhatsApp didn’t share your templates. " +
        "Reconnect your number, then try again.");
    });
  return getSetupResponse(db, data.organizerId, connectionId);
}

export async function sendOrganizerWhatsappTestHandler(
  request: CallableRequest<unknown>,
  deps: OrganizerMessagingSetupDeps = defaultDeps
): Promise<OrganizerMessagingSetupCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<
    SendOrganizerWhatsappTestCallablePayload
  >(
    request,
    validateSendOrganizerWhatsappTestCallablePayload,
    normalizePayload
  );
  assertOutboundContentAllowed(
    Object.values(data.templateVariables),
    "A WhatsApp test value contains language that cannot be delivered.",
  );
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "sendOrganizerWhatsappTest", {
    maxRequests: 5, windowMs: 60 * 60 * 1000,
  });
  await requireOrganizerManager({db, organizerId: data.organizerId, actorUid, need: "messages"});
  assertProviderConfigured();
  const {connection} = await requireConnection(
    db, data.organizerId, data.connectionId
  );
  const templateSnap = await db.collection("organizerMessageTemplates")
    .doc(data.templateId).get();
  const template = templateSnap.data() as
    OrganizerMessageTemplateDocument | undefined;
  if (!template || template.organizerId !== data.organizerId ||
      template.connectionId !== data.connectionId ||
      template.status !== "APPROVED") {
    throw new HttpsError(
      "failed-precondition", "Choose an approved WhatsApp template."
    );
  }
  assertExactTemplateVariables(template.variableNames, data.templateVariables);
  const whatsapp = await openChannel(db, "senderTest", "whatsapp");
  if (!whatsapp) {
    throw new HttpsError("unavailable", "WhatsApp messages are paused right " +
      "now. Your test wasn’t sent. Try again later.");
  }
  const accessToken = await requireConnectionToken(connection, deps);
  const result = await whatsapp.sendTemplate(deps.provider(), {
    accessToken,
    phoneNumberId: requiredProviderId(
      connection.phoneNumberId, "sender phone number"
    ),
    toE164: data.toE164,
    template: metaTemplateFromDocument(template),
    variables: data.templateVariables,
  }).catch(async (error: unknown) => {
    if (whatsappAccessRemoved(error)) {
      await db.collection("organizerSenderConnections")
        .doc(data.connectionId).update({
          status: "tokenRevoked", updatedAt: deps.now(),
          revision: admin.firestore.FieldValue.increment(1),
        });
    }
    throw whatsappRefusal(error, "WhatsApp didn’t send this test. " +
      "Check that the number is on WhatsApp, then try again.");
  });
  await db.collection("organizerSenderConnections")
    .doc(data.connectionId).update({
      // A number already in use stays in use while it is tested.
      ...(connection.status !== "active" && {status: "testing" as const}),
      testStatus: "pending",
      testProviderMessageId: result.providerMessageId,
      testRecipientHash: hashEndpoint(data.toE164),
      testFailure: null,
      updatedAt: deps.now(),
      revision: admin.firestore.FieldValue.increment(1),
    });
  return getSetupResponse(db, data.organizerId, data.connectionId);
}

export async function disconnectOrganizerWhatsappConnectionHandler(
  request: CallableRequest<unknown>,
  deps: OrganizerMessagingSetupDeps = defaultDeps
): Promise<OrganizerMessagingSetupCallableResponse> {
  const {data, db} = await authorizeAction(
    request, "disconnectOrganizerWhatsappConnection",
    {maxRequests: 30, windowMs: 60 * 1000}, deps
  );
  const {connectionId, connection} = await requireConnection(
    db, data.organizerId, data.connectionId ?? null
  );
  if (connection.status !== "disconnected" &&
      connection.secretVersionResource) {
    // Leaving works even when WhatsApp or the saved sign-in no longer does.
    const {secretVersionResource, wabaId} = connection;
    try {
      const accessToken = await deps.tokenStore.access(secretVersionResource);
      if (wabaId) await deps.provider().unsubscribe({accessToken, wabaId});
    } catch (error) {
      logger.warn("A WhatsApp number was disconnected here only.",
        {connectionId, error: errorFacts(error)});
    }
    await deps.tokenStore.disable(secretVersionResource);
  }
  const now = deps.now();
  await db.collection("organizerSenderConnections").doc(connectionId).update({
    status: "disconnected",
    webhookStatus: "notSubscribed",
    disconnectedAt: now,
    updatedAt: now,
    revision: admin.firestore.FieldValue.increment(1),
  });
  return getSetupResponse(db, data.organizerId, connectionId);
}

async function authorizeAction(
  request: CallableRequest<unknown>,
  operation: string,
  limit: RateLimitConfig,
  deps: OrganizerMessagingSetupDeps
): Promise<{
  actorUid: string;
  data: OrganizerSenderConnectionActionCallablePayload;
  db: FirebaseFirestore.Firestore;
}> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<
    OrganizerSenderConnectionActionCallablePayload
  >(
    request,
    validateOrganizerSenderConnectionActionCallablePayload,
    normalizePayload
  );
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, operation, limit);
  await requireOrganizerManager({db, organizerId: data.organizerId, actorUid,
    need: operation === "disconnectOrganizerWhatsappConnection" ?
      "owner" : "messages"});
  return {actorUid, data, db};
}

interface FoundConnection {
  connectionId: string;
  connection: OrganizerSenderConnectionDocument;
}

async function requireConnection(
  db: FirebaseFirestore.Firestore,
  organizerId: string,
  requestedConnectionId: string | null
): Promise<FoundConnection> {
  const snapshot = requestedConnectionId ?
    await db.collection("organizerSenderConnections")
      .doc(requestedConnectionId).get() :
    await db.collection("organizerSenderConnections")
      .where("organizerId", "==", organizerId)
      .where("channel", "==", "whatsapp")
      .where("status", "!=", "disconnected")
      .limit(1).get();
  const doc = "docs" in snapshot ? snapshot.docs[0] : snapshot;
  const connection = doc?.data() as
    OrganizerSenderConnectionDocument | undefined;
  if (!doc || !connection || connection.organizerId !== organizerId) {
    throw new HttpsError("not-found",
      "This WhatsApp number isn't connected. Connect it first.");
  }
  return {connectionId: doc.id, connection};
}

async function requireConnectionToken(
  connection: OrganizerSenderConnectionDocument,
  deps: OrganizerMessagingSetupDeps
): Promise<string> {
  if (!connection.secretVersionResource ||
      connection.status === "disconnected" ||
      connection.status === "tokenRevoked") {
    throw new HttpsError(
      "failed-precondition", "WhatsApp sender must be reconnected."
    );
  }
  return deps.tokenStore.access(connection.secretVersionResource);
}

/**
 * The connection asked for, or the organizer's most recent one.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {string} organizerId The organizer.
 * @param {string|null} requestedConnectionId One connection, or the latest.
 * @return {Promise<FoundConnection|null>} Null when there is none of theirs.
 */
async function readConnection(
  db: FirebaseFirestore.Firestore,
  organizerId: string,
  requestedConnectionId: string | null
): Promise<FoundConnection | null> {
  const connections = db.collection("organizerSenderConnections");
  const doc = requestedConnectionId ?
    await connections.doc(requestedConnectionId).get() :
    (await connections
      .where("organizerId", "==", organizerId)
      .where("channel", "==", "whatsapp")
      .orderBy("updatedAt", "desc")
      .limit(1).get()).docs[0];
  const connection = doc?.data() as
    OrganizerSenderConnectionDocument | undefined;
  return doc && connection?.organizerId === organizerId ?
    {connectionId: doc.id, connection} : null;
}

/**
 * Messages that went out from this number in the last 30 days, by the
 * delivery reports WhatsApp sent us, which we keep for 30 days.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {string} connectionId The connection.
 * @return {Promise<object>} Sent, delivered and read.
 */
async function recentMessageCounts(
  db: FirebaseFirestore.Firestore,
  connectionId: string
): Promise<{sent: number; delivered: number; read: number}> {
  const count = async (status: "sent" | "delivered" | "read") =>
    (await db.collection("organizerMessagingWebhookEvents")
      .where("connectionId", "==", connectionId)
      .where("deliveryStatus", "==", status)
      .count().get()).data().count;
  const [sent, delivered, read] = await Promise.all([
    count("sent"), count("delivered"), count("read"),
  ]);
  return {sent, delivered, read};
}

async function getSetupResponse(
  db: FirebaseFirestore.Firestore,
  organizerId: string,
  requestedConnectionId: string | null
): Promise<OrganizerMessagingSetupCallableResponse> {
  const found = await readConnection(db, organizerId, requestedConnectionId);
  const connectionId = found?.connectionId ?? null;
  const connection = found?.connection ?? null;
  const templates = !connectionId ? [] :
    (await db.collection("organizerMessageTemplates")
      .where("organizerId", "==", organizerId)
      .where("connectionId", "==", connectionId)
      .limit(TEMPLATE_LIMIT).get()).docs.map((doc) => ({
      templateId: doc.id,
      ...templateResponse(doc.data() as OrganizerMessageTemplateDocument),
    }));
  const providerConfigured = configured(metaWhatsappAppId.value()) &&
    configured(metaWhatsappConfigId.value()) && metaProviderEnabled();
  return {
    organizerId,
    providerConfigured,
    embeddedSignup: {
      appId: configured(metaWhatsappAppId.value()) ?
        metaWhatsappAppId.value() : null,
      configId: configured(metaWhatsappConfigId.value()) ?
        metaWhatsappConfigId.value() : null,
      graphVersion: providerConfigured ?
        metaWhatsappGraphVersion.value() : null,
    },
    connection: connection && connectionId ? {
      connectionId,
      status: connection.status,
      displayPhoneNumber: connection.displayPhoneNumber,
      verifiedName: connection.verifiedName,
      qualityRating: connection.qualityRating,
      messagingLimitTier: connection.messagingLimitTier,
      templateSyncStatus: connection.templateSyncStatus,
      webhookStatus: connection.webhookStatus,
      testStatus: connection.testStatus,
      testFailure: connection.testFailure ?? null,
      messageCounts: connection.status === "disconnected" ? null :
        await recentMessageCounts(db, connectionId),
      revision: connection.revision,
    } : null,
    templates,
  };
}

function templateResponse(template: OrganizerMessageTemplateDocument) {
  return {
    name: template.name,
    language: template.language,
    category: template.category,
    status: template.status,
    variableNames: template.variableNames,
    hasMediaHeader: template.hasMediaHeader,
    buttonKinds: template.buttonKinds,
  };
}

function templateDocument(params: {
  organizerId: string;
  connectionId: string;
  template: MetaTemplateSnapshot;
  now: FirebaseFirestore.Timestamp;
}): OrganizerMessageTemplateDocument {
  const {bodyText, ...template} = params.template;
  void bodyText;
  return {
    organizerId: params.organizerId,
    connectionId: params.connectionId,
    ...template,
    providerUpdatedAt: null,
    syncedAt: params.now,
  };
}

function providerReady(): boolean {
  return metaProviderEnabled() && configured(metaWhatsappAppId.value()) &&
    configured(metaWhatsappConfigId.value()) &&
    configured(metaWhatsappAppSecret.value());
}

function assertProviderConfigured(): void {
  if (!providerReady()) {
    throw new HttpsError(
      "failed-precondition",
      "WhatsApp can’t be connected yet. Contact support."
    );
  }
}

function metaProviderEnabled(): boolean {
  return metaWhatsappEnabled.value().trim().toLowerCase() === "true";
}

function configured(value: string): boolean {
  return value.trim().length > 0;
}

function qualityRating(value: string | null):
OrganizerSenderConnectionDocument["qualityRating"] {
  return ["GREEN", "YELLOW", "RED"].includes(value ?? "") ?
    value as OrganizerSenderConnectionDocument["qualityRating"] : "UNKNOWN";
}

function requiredProviderId(value: string | null, label: string): string {
  if (!value) {
    throw new HttpsError(
      "failed-precondition", `The ${label} is missing.`
    );
  }
  return value;
}

function assertExactTemplateVariables(
  expected: string[],
  provided: Record<string, string>
): void {
  const left = [...expected].sort();
  const right = Object.keys(provided).sort();
  if (left.length !== right.length || left.some((key, index) =>
    key !== right[index])) {
    throw new HttpsError(
      "failed-precondition",
      "Template variables no longer match the approved provider template."
    );
  }
}

function normalizePayload(data: unknown): unknown {
  if (typeof data !== "object" || data === null || Array.isArray(data)) {
    return data;
  }
  const normalized = {...data as Record<string, unknown>};
  for (const [key, value] of Object.entries(normalized)) {
    if (typeof value === "string") normalized[key] = value.trim();
  }
  if (typeof normalized.templateVariables === "object" &&
      normalized.templateVariables !== null &&
      !Array.isArray(normalized.templateVariables)) {
    normalized.templateVariables = Object.fromEntries(Object.entries(
      normalized.templateVariables as Record<string, unknown>
    ).map(([key, value]) => [
      key.trim(), typeof value === "string" ? value.trim() : value,
    ]));
  }
  return normalized;
}

const messagingCallableLimits = {
  timeoutSeconds: 60,
  maxInstances: 20,
  concurrency: 20,
};

export const completeOrganizerWhatsappConnection = callableWithSecrets(
  [metaWhatsappAppSecret, organizerWhatsappAccessTokens],
  messagingCallableLimits,
  {
    name: "completeOrganizerWhatsappConnection",
    policy: organizerManagers,
    input: validateCompleteOrganizerWhatsappConnectionCallablePayload,
    handler: (request) => completeOrganizerWhatsappConnectionHandler(request),
  },
);
export const getOrganizerMessagingSetup = callableAsWhatsappReader(
  [metaWhatsappAppSecret, organizerWhatsappAccessTokens],
  messagingCallableLimits,
  {
    name: "getOrganizerMessagingSetup",
    policy: organizerManagers,
    input: validateOrganizerSenderConnectionActionCallablePayload,
    handler: (request) => getOrganizerMessagingSetupHandler(request),
  },
);
export const syncOrganizerWhatsappTemplates = callableAsWhatsappReader(
  [metaWhatsappAppSecret, organizerWhatsappAccessTokens],
  messagingCallableLimits,
  {
    name: "syncOrganizerWhatsappTemplates",
    policy: organizerManagers,
    input: validateOrganizerSenderConnectionActionCallablePayload,
    handler: (request) => syncOrganizerWhatsappTemplatesHandler(request),
  },
);
export const sendOrganizerWhatsappTest = callableAsWhatsappReader(
  [metaWhatsappAppSecret, organizerWhatsappAccessTokens],
  messagingCallableLimits,
  {
    name: "sendOrganizerWhatsappTest",
    policy: organizerManagers,
    input: validateSendOrganizerWhatsappTestCallablePayload,
    handler: (request) => sendOrganizerWhatsappTestHandler(request),
  },
);
export const disconnectOrganizerWhatsappConnection = callableWithSecrets(
  [metaWhatsappAppSecret, organizerWhatsappAccessTokens],
  messagingCallableLimits,
  {
    name: "disconnectOrganizerWhatsappConnection",
    policy: organizerManagers,
    input: validateOrganizerSenderConnectionActionCallablePayload,
    handler: (request) => disconnectOrganizerWhatsappConnectionHandler(request),
  },
);
