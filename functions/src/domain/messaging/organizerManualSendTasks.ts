import {createHash} from "node:crypto";
import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {
  organizerCommunicationPlanCapabilityVersion,
  resolveIndividualCommunicationPlan,
} from "../audience/organizerCommunicationPlan";
import {requireAuth} from "../../platform/access/auth";
import type {
  OrganizerContactChannelStateDocument,
  OrganizerContactDocument,
  OrganizerManualSendTaskDocument,
} from "../../platform/generated/firestoreAdminTypes";
import type {MarkOrganizerManualSendTaskCallablePayload} from
  "../../platform/generated/markOrganizerManualSendTaskCallablePayload";
import type {OpenOrganizerManualSendTaskCallablePayload} from
  "../../platform/generated/openOrganizerManualSendTaskCallablePayload";
import type {OrganizerManualSendTaskCallableResponse} from
  "../../platform/generated/organizerManualSendTaskCallableResponse";
import type {PrepareOrganizerManualSendTaskCallablePayload} from
  "../../platform/generated/prepareOrganizerManualSendTaskCallablePayload";
import type {ReplanOrganizerManualSendTasksCallablePayload} from
  "../../platform/generated/replanOrganizerManualSendTasksCallablePayload";
import type {ReplanOrganizerManualSendTasksCallableResponse} from
  "../../platform/generated/replanOrganizerManualSendTasksCallableResponse";
import type {ValidateOrganizerManualSendTaskLaunchCallablePayload} from
  "../../platform/generated/validateOrganizerManualSendTaskLaunchCallablePayload";
import {
  validateMarkOrganizerManualSendTaskCallablePayload,
} from
  "../../platform/generated/validators/markOrganizerManualSendTaskInput";
import {
  validateOpenOrganizerManualSendTaskCallablePayload,
} from
  "../../platform/generated/validators/openOrganizerManualSendTaskInput";
import {
  validatePrepareOrganizerManualSendTaskCallablePayload,
} from
  "../../platform/generated/validators/prepareOrganizerManualSendTaskInput";
import {
  validateReplanOrganizerManualSendTasksCallablePayload,
} from
  "../../platform/generated/validators/replanOrganizerManualSendTasksInput";
import {
  validateValidateOrganizerManualSendTaskLaunchCallablePayload,
} from
  "../../platform/generated/validators/validateOrganizerManualSendTaskLaunchInput";
import {requireOrganizerManager} from
  "../../platform/access/organizerManagerAuthority";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {hashCanonical} from "../../platform/records/canonicalHash";
import {hashEndpoint} from "../../platform/delivery/endpointHash";
import {organizerContactChannelStateId} from
  "../audience/contactChannelState";
import {organizerManagers} from "../../platform/callables/policies";
import {callableWithLimits} from "../../platform/callables/callable";
import {readRecordIfAny} from
  "../../platform/records/checkedReads";
import {validateOrganizerContactChannelStateDocument} from
  "../../platform/generated/validators/organizerContactChannelStateDocument";
import {validateOrganizerContactDocument} from
  "../../platform/generated/validators/organizerContactDocument";
import {validateOrganizerManualSendTaskDocument} from
  "../../platform/generated/validators/organizerManualSendTaskDocument";

const manualTaskTtlMillis = 30 * 24 * 60 * 60 * 1000;

interface ManualSendTaskDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
  now: () => FirebaseFirestore.Timestamp;
}

const defaultDeps: ManualSendTaskDeps = {
  firestore: () => admin.firestore(),
  checkRateLimit,
  now: () => admin.firestore.Timestamp.now(),
};

type ReplanResult =
  ReplanOrganizerManualSendTasksCallableResponse["results"][number];

export async function prepareOrganizerManualSendTaskHandler(
  request: CallableRequest<unknown>,
  deps: ManualSendTaskDeps = defaultDeps,
): Promise<OrganizerManualSendTaskCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<
    PrepareOrganizerManualSendTaskCallablePayload
  >(
    request,
    validatePrepareOrganizerManualSendTaskCallablePayload,
    normalizeManualTaskPayload,
  );
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "prepareOrganizerManualSendTask", {
    maxRequests: 30, windowMs: 60 * 1000,
  });
  await requireOrganizerManager({db, organizerId: data.organizerId, actorUid, need: "messages"});
  const now = deps.now();
  const taskId = organizerManualSendTaskId(
    data.organizerId,
    actorUid,
    data.requestId,
  );
  const requestHash = hashCanonical({
    organizerId: data.organizerId,
    contactId: data.contactId,
    intent: data.intent,
    prefillText: data.prefillText,
  });
  const taskRef = db.collection("organizerManualSendTasks").doc(taskId);
  const contactRef = db.collection("organizerContacts").doc(data.contactId);
  const channelRef = db.collection("organizerContactChannelStates").doc(
    organizerContactChannelStateId(data.organizerId, data.contactId),
  );
  const task = await db.runTransaction(async (transaction) => {
    const [existingSnapshot, contactSnapshot, channelSnapshot] =
      await Promise.all([
        transaction.get(taskRef),
        transaction.get(contactRef),
        transaction.get(channelRef),
      ]);
    const existing = readRecordIfAny(existingSnapshot,
      validateOrganizerManualSendTaskDocument);
    if (existing) {
      if (
        existing.organizerId !== data.organizerId ||
        existing.idempotencyKey !== data.requestId ||
        existing.requestHash !== requestHash
      ) {
        throw new HttpsError(
          "already-exists",
          "This handoff request id was already used for different work.",
        );
      }
      const active = activeManualTask(
        existing,
        data.organizerId,
        existing.revision,
        now,
      );
      return assertManualHandoffLaunchable({
        task: active,
        contact: readRecordIfAny(contactSnapshot,
          validateOrganizerContactDocument),
        channelState: readRecordIfAny(channelSnapshot,
          validateOrganizerContactChannelStateDocument),
        organizerId: data.organizerId,
      });
    }
    const contact = activeOrganizerContact(
      readRecordIfAny(contactSnapshot,
        validateOrganizerContactDocument),
      data.organizerId,
    );
    const channelState = readRecordIfAny(channelSnapshot,
      validateOrganizerContactChannelStateDocument);
    const plan = currentIndividualPlan(data.contactId, contact, channelState);
    const handoff = plan.routes.find((route) =>
      route.routeId === "personalWhatsappHandoff",
    );
    if (handoff?.availability !== "available" || !contact.phoneE164) {
      throw new HttpsError(
        "failed-precondition",
        "This customer is not currently available for a WhatsApp handoff.",
      );
    }
    const task: OrganizerManualSendTaskDocument = {
      organizerId: data.organizerId,
      taskId,
      contactId: data.contactId,
      sourceKind: "individualConversation",
      sourceId: data.contactId,
      intent: data.intent,
      routeId: "personalWhatsappHandoff",
      deliveryMode: "byHand",
      status: "queued",
      active: true,
      revision: 1,
      idempotencyKey: data.requestId,
      requestHash,
      displayNameSnapshot:
        contact.displayNameOverride?.trim() || contact.displayName,
      endpointE164Snapshot: contact.phoneE164,
      endpointHash: hashEndpoint(contact.phoneE164),
      permissionSnapshot: {
        whatsappStatus: contact.whatsappStatus === "optedIn" ?
          "optedIn" : "unknown",
        adminSuppressed: false,
        recordedAt: now,
      },
      capabilitySnapshot: {
        version: organizerCommunicationPlanCapabilityVersion,
        managedRouteAvailable:
          plan.routes.some((route) =>
            route.executionMode === "managedDelivery" &&
            route.availability === "available"),
      },
      prefillText: data.prefillText,
      prefillHash: hashCanonical(data.prefillText),
      openCount: 0,
      createdByUid: actorUid,
      updatedByUid: actorUid,
      createdAt: now,
      updatedAt: now,
      openedAt: null,
      hostMarkedSentAt: null,
      skippedAt: null,
      cancelledAt: null,
      supersededAt: null,
      expiresAt: admin.firestore.Timestamp.fromMillis(
        now.toMillis() + manualTaskTtlMillis,
      ),
    };
    transaction.create(taskRef, task);
    return task;
  });
  return manualTaskResponse(task, now);
}

export async function openOrganizerManualSendTaskHandler(
  request: CallableRequest<unknown>,
  deps: ManualSendTaskDeps = defaultDeps,
): Promise<OrganizerManualSendTaskCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<
    OpenOrganizerManualSendTaskCallablePayload
  >(
    request,
    validateOpenOrganizerManualSendTaskCallablePayload,
    normalizeManualTaskPayload,
  );
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "openOrganizerManualSendTask", {
    maxRequests: 30, windowMs: 60 * 1000,
  });
  await requireOrganizerManager({db, organizerId: data.organizerId, actorUid, need: "messages"});
  const now = deps.now();
  const taskRef = db.collection("organizerManualSendTasks").doc(data.taskId);
  const updated = await db.runTransaction(async (transaction) => {
    const task = await readLaunchableManualTask({
      transaction,
      db,
      organizerId: data.organizerId,
      taskId: data.taskId,
      expectedRevision: data.expectedRevision,
      now,
    });
    const next: OrganizerManualSendTaskDocument = {
      ...task,
      status: "handoffOpened",
      revision: task.revision + 1,
      openCount: task.openCount + 1,
      updatedByUid: actorUid,
      updatedAt: now,
      openedAt: now,
    };
    transaction.update(taskRef, {
      status: next.status,
      revision: next.revision,
      openCount: next.openCount,
      updatedByUid: next.updatedByUid,
      updatedAt: next.updatedAt,
      openedAt: next.openedAt,
    });
    return next;
  });
  return manualTaskResponse(updated, now);
}

export async function validateOrganizerManualSendTaskLaunchHandler(
  request: CallableRequest<unknown>,
  deps: ManualSendTaskDeps = defaultDeps,
): Promise<OrganizerManualSendTaskCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<
    ValidateOrganizerManualSendTaskLaunchCallablePayload
  >(
    request,
    validateValidateOrganizerManualSendTaskLaunchCallablePayload,
    normalizeManualTaskPayload,
  );
  const db = deps.firestore();
  await deps.checkRateLimit(
    db,
    actorUid,
    "validateOrganizerManualSendTaskLaunch",
    {maxRequests: 30, windowMs: 60 * 1000},
  );
  await requireOrganizerManager({db, organizerId: data.organizerId, actorUid, need: "messages"});
  const now = deps.now();
  const task = await db.runTransaction((transaction) =>
    readLaunchableManualTask({
      transaction,
      db,
      organizerId: data.organizerId,
      taskId: data.taskId,
      expectedRevision: data.expectedRevision,
      now,
    }),
  );
  return manualTaskResponse(task, now);
}

export async function markOrganizerManualSendTaskHandler(
  request: CallableRequest<unknown>,
  deps: ManualSendTaskDeps = defaultDeps,
): Promise<OrganizerManualSendTaskCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<
    MarkOrganizerManualSendTaskCallablePayload
  >(
    request,
    validateMarkOrganizerManualSendTaskCallablePayload,
    normalizeManualTaskPayload,
  );
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "markOrganizerManualSendTask", {
    maxRequests: 30, windowMs: 60 * 1000,
  });
  await requireOrganizerManager({db, organizerId: data.organizerId, actorUid, need: "messages"});
  const now = deps.now();
  const taskRef = db.collection("organizerManualSendTasks").doc(data.taskId);
  const updated = await db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(taskRef);
    const task = activeManualTask(
      readRecordIfAny(snapshot,
        validateOrganizerManualSendTaskDocument),
      data.organizerId,
      data.expectedRevision,
      now,
    );
    const next = terminalManualTask(task, data.action, actorUid, now);
    transaction.update(taskRef, {
      status: next.status,
      active: false,
      revision: next.revision,
      updatedByUid: actorUid,
      updatedAt: now,
      hostMarkedSentAt: next.hostMarkedSentAt,
      skippedAt: next.skippedAt,
      cancelledAt: next.cancelledAt,
    });
    return next;
  });
  return manualTaskResponse(updated, now);
}

export async function replanOrganizerManualSendTasksHandler(
  request: CallableRequest<unknown>,
  deps: ManualSendTaskDeps = defaultDeps,
): Promise<ReplanOrganizerManualSendTasksCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<
    ReplanOrganizerManualSendTasksCallablePayload
  >(
    request,
    validateReplanOrganizerManualSendTasksCallablePayload,
    normalizeManualTaskPayload,
  );
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "replanOrganizerManualSendTasks", {
    maxRequests: 20, windowMs: 60 * 1000,
  });
  await requireOrganizerManager({db, organizerId: data.organizerId, actorUid, need: "messages"});
  const taskSnapshots = await db.getAll(...data.taskIds.map((taskId) =>
    db.collection("organizerManualSendTasks").doc(taskId),
  ));
  const tasks = taskSnapshots.map((snapshot) => {
    const task = readRecordIfAny(snapshot,
      validateOrganizerManualSendTaskDocument);
    if (!task || task.organizerId !== data.organizerId) {
      throw new HttpsError("not-found", "Manual send task not found.");
    }
    return task;
  });
  const contactIds = [...new Set(tasks.map((task) => task.contactId))];
  const contactSnapshots = await db.getAll(...contactIds.map((contactId) =>
    db.collection("organizerContacts").doc(contactId),
  ));
  const channelSnapshots = await db.getAll(...contactIds.map((contactId) =>
    db.collection("organizerContactChannelStates").doc(
      organizerContactChannelStateId(data.organizerId, contactId),
    ),
  ));
  const contacts = new Map(contactIds.map((contactId, index) => [
    contactId,
    readRecordIfAny(contactSnapshots[index],
      validateOrganizerContactDocument),
  ]));
  const channels = new Map(contactIds.map((contactId, index) => [
    contactId,
    readRecordIfAny(channelSnapshots[index],
      validateOrganizerContactChannelStateDocument),
  ]));
  const now = deps.now();
  return {
    organizerId: data.organizerId,
    results: tasks.map((task) => manualTaskReplanResult({
      task,
      contact: contacts.get(task.contactId),
      channelState: channels.get(task.contactId),
      organizerId: data.organizerId,
      now,
    })),
    resolvedAtMillis: now.toMillis(),
  };
}

export function organizerManualSendTaskId(
  organizerId: string,
  actorUid: string,
  requestId: string,
): string {
  const digest = createHash("sha256")
    .update(`${organizerId}|${actorUid}|${requestId}`)
    .digest("hex")
    .slice(0, 48);
  return `omst_${digest}`;
}

export function terminalManualTask(
  task: OrganizerManualSendTaskDocument,
  action: "hostMarkedSent" | "skipped" | "cancelled",
  actorUid: string,
  now: FirebaseFirestore.Timestamp,
): OrganizerManualSendTaskDocument {
  if (!task.active || !["queued", "handoffOpened"].includes(task.status)) {
    throw new HttpsError("failed-precondition", "Manual task is not active.");
  }
  if (action === "hostMarkedSent" && task.status !== "handoffOpened") {
    throw new HttpsError(
      "failed-precondition",
      "Open the handoff before marking it sent.",
    );
  }
  return {
    ...task,
    status: action,
    active: false,
    revision: task.revision + 1,
    updatedByUid: actorUid,
    updatedAt: now,
    hostMarkedSentAt: action === "hostMarkedSent" ? now : null,
    skippedAt: action === "skipped" ? now : null,
    cancelledAt: action === "cancelled" ? now : null,
  };
}

export function manualTaskReplanResult(params: {
  task: OrganizerManualSendTaskDocument;
  contact: OrganizerContactDocument | undefined;
  channelState: OrganizerContactChannelStateDocument | undefined;
  organizerId: string;
  now: FirebaseFirestore.Timestamp;
}): ReplanResult {
  const {task, contact, channelState, organizerId, now} = params;
  if (!task.active || task.expiresAt.toMillis() <= now.toMillis()) {
    return {
      taskId: task.taskId,
      contactId: task.contactId,
      disposition: "taskInactive",
      recommendedRouteId: null,
      blocker: null,
    };
  }
  if (
    !contact ||
    contact.organizerId !== organizerId ||
    contact.deletedAt !== null ||
    contact.hiddenAt != null ||
    contact.identityState === "merged"
  ) {
    return {
      taskId: task.taskId,
      contactId: task.contactId,
      disposition: "unavailable",
      recommendedRouteId: null,
      blocker: "contactUnavailable",
    };
  }
  if (
    contact.phoneE164 &&
    hashEndpoint(contact.phoneE164) !== task.endpointHash
  ) {
    return {
      taskId: task.taskId,
      contactId: task.contactId,
      disposition: "unavailable",
      recommendedRouteId: null,
      blocker: "endpointChanged",
    };
  }
  const plan = currentIndividualPlan(task.contactId, contact, channelState);
  const recommended = plan.recommendedRouteId;
  if (recommended === "catchChat") {
    return {
      taskId: task.taskId,
      contactId: task.contactId,
      disposition: "managedRouteAvailable",
      recommendedRouteId: recommended,
      blocker: null,
    };
  }
  if (recommended === "personalWhatsappHandoff") {
    return {
      taskId: task.taskId,
      contactId: task.contactId,
      disposition: "keepByHand",
      recommendedRouteId: recommended,
      blocker: null,
    };
  }
  const handoff = plan.routes.find((route) =>
    route.routeId === "personalWhatsappHandoff",
  );
  return {
    taskId: task.taskId,
    contactId: task.contactId,
    disposition: "unavailable",
    recommendedRouteId: null,
    blocker: manualHandoffBlocker(handoff?.blocker),
  };
}

function currentIndividualPlan(
  contactId: string,
  contact: OrganizerContactDocument,
  channelState: OrganizerContactChannelStateDocument | undefined,
) {
  return resolveIndividualCommunicationPlan({
    contactId,
    displayName: contact.displayNameOverride?.trim() || contact.displayName,
    linkedUid: contact.linkedUid,
    identityState: contact.identityState === "merged" ?
      "ambiguous" : contact.identityState,
    ambiguousCandidateCount: contact.ambiguousCandidateContactIds.length,
    phoneE164: contact.phoneE164,
    email: contact.email ?? null,
    whatsappStatus: contact.whatsappStatus,
    whatsappAdminSuppressed: channelState?.adminSuppressed === true,
  });
}

interface LaunchableManualTaskRead {
  transaction: FirebaseFirestore.Transaction;
  db: FirebaseFirestore.Firestore;
  organizerId: string;
  taskId: string;
  expectedRevision: number;
  now: FirebaseFirestore.Timestamp;
}

async function readLaunchableManualTask(
  params: LaunchableManualTaskRead,
): Promise<OrganizerManualSendTaskDocument> {
  const {transaction, db, organizerId, taskId, expectedRevision, now} = params;
  const taskRef = db.collection("organizerManualSendTasks").doc(taskId);
  const taskSnapshot = await transaction.get(taskRef);
  const task = activeManualTask(
    readRecordIfAny(taskSnapshot,
      validateOrganizerManualSendTaskDocument),
    organizerId,
    expectedRevision,
    now,
  );
  const contactRef = db.collection("organizerContacts").doc(task.contactId);
  const channelRef = db.collection("organizerContactChannelStates").doc(
    organizerContactChannelStateId(organizerId, task.contactId),
  );
  const [contactSnapshot, channelSnapshot] = await Promise.all([
    transaction.get(contactRef),
    transaction.get(channelRef),
  ]);
  return assertManualHandoffLaunchable({
    task,
    contact: readRecordIfAny(contactSnapshot,
      validateOrganizerContactDocument),
    channelState: readRecordIfAny(channelSnapshot,
      validateOrganizerContactChannelStateDocument),
    organizerId,
  });
}

export function assertManualHandoffLaunchable(params: {
  task: OrganizerManualSendTaskDocument;
  contact: OrganizerContactDocument | undefined;
  channelState: OrganizerContactChannelStateDocument | undefined;
  organizerId: string;
}): OrganizerManualSendTaskDocument {
  const {task, channelState, organizerId} = params;
  const contact = activeOrganizerContact(params.contact, organizerId);
  const handoff = currentIndividualPlan(
    task.contactId,
    contact,
    channelState,
  ).routes.find((route) => route.routeId === "personalWhatsappHandoff");
  if (
    handoff?.availability !== "available" ||
    !contact.phoneE164 ||
    hashEndpoint(contact.phoneE164) !== task.endpointHash
  ) {
    throw new HttpsError(
      "failed-precondition",
      "The customer endpoint or handoff permission changed. " +
        "Start a fresh handoff.",
    );
  }
  return task;
}

function manualHandoffBlocker(
  blocker: string | null | undefined,
): ReplanResult["blocker"] {
  return switchValue(blocker, {
    missingPhone: "missingPhone",
    organizerSuppressed: "organizerSuppressed",
    contactOptedOut: "contactOptedOut",
  }) ?? "contactUnavailable";
}

function switchValue<T extends string>(
  value: string | null | undefined,
  values: Record<string, T>,
): T | null {
  return value == null ? null : values[value] ?? null;
}

function activeOrganizerContact(
  contact: OrganizerContactDocument | undefined,
  organizerId: string,
): OrganizerContactDocument {
  if (
    !contact ||
    contact.organizerId !== organizerId ||
    contact.deletedAt !== null ||
    contact.hiddenAt != null ||
    contact.identityState === "merged"
  ) {
    throw new HttpsError("not-found", "Customer not found.");
  }
  return contact;
}

function activeManualTask(
  task: OrganizerManualSendTaskDocument | undefined,
  organizerId: string,
  expectedRevision: number,
  now: FirebaseFirestore.Timestamp,
): OrganizerManualSendTaskDocument {
  if (!task || task.organizerId !== organizerId) {
    throw new HttpsError("not-found", "Manual send task not found.");
  }
  if (task.revision !== expectedRevision) {
    throw new HttpsError(
      "aborted",
      "Manual send task changed. Refresh before continuing.",
    );
  }
  if (
    !task.active ||
    !["queued", "handoffOpened"].includes(task.status) ||
    task.expiresAt.toMillis() <= now.toMillis()
  ) {
    throw new HttpsError("failed-precondition", "Manual task is not active.");
  }
  return task;
}

function manualTaskResponse(
  task: OrganizerManualSendTaskDocument,
  now: FirebaseFirestore.Timestamp,
): OrganizerManualSendTaskCallableResponse {
  const expired = task.expiresAt.toMillis() <= now.toMillis();
  return {
    organizerId: task.organizerId,
    taskId: task.taskId,
    contactId: task.contactId,
    displayName: task.displayNameSnapshot,
    intent: task.intent,
    routeId: task.routeId,
    deliveryMode: task.deliveryMode,
    status: expired && task.active ? "expired" : task.status,
    active: expired ? false : task.active,
    revision: task.revision,
    phoneE164: task.endpointE164Snapshot,
    prefillText: task.prefillText,
    openCount: task.openCount,
    createdAtMillis: task.createdAt.toMillis(),
    updatedAtMillis: task.updatedAt.toMillis(),
    openedAtMillis: task.openedAt?.toMillis() ?? null,
    expiresAtMillis: task.expiresAt.toMillis(),
  };
}

function normalizeManualTaskPayload(value: unknown): unknown {
  if (!value || typeof value !== "object" || Array.isArray(value)) return value;
  const result = {...value as Record<string, unknown>};
  for (const [key, child] of Object.entries(result)) {
    if (typeof child === "string") result[key] = child.trim();
  }
  if (Array.isArray(result.taskIds)) {
    result.taskIds = result.taskIds.map((item) =>
      typeof item === "string" ? item.trim() : item,
    );
  }
  return result;
}

const manualTaskCallableLimits = {
  timeoutSeconds: 60,
  maxInstances: 30,
  concurrency: 40,
};

export const prepareOrganizerManualSendTask = callableWithLimits(
  manualTaskCallableLimits,
  {
    name: "prepareOrganizerManualSendTask",
    policy: organizerManagers,
    input: validatePrepareOrganizerManualSendTaskCallablePayload,
    handler: (request) => prepareOrganizerManualSendTaskHandler(request),
  },
);
export const openOrganizerManualSendTask = callableWithLimits(
  manualTaskCallableLimits,
  {
    name: "openOrganizerManualSendTask",
    policy: organizerManagers,
    input: validateOpenOrganizerManualSendTaskCallablePayload,
    handler: (request) => openOrganizerManualSendTaskHandler(request),
  },
);
export const validateOrganizerManualSendTaskLaunch = callableWithLimits(
  manualTaskCallableLimits,
  {
    name: "validateOrganizerManualSendTaskLaunch",
    policy: organizerManagers,
    input: validateValidateOrganizerManualSendTaskLaunchCallablePayload,
    handler: (request) => validateOrganizerManualSendTaskLaunchHandler(request),
  },
);
export const markOrganizerManualSendTask = callableWithLimits(
  manualTaskCallableLimits,
  {
    name: "markOrganizerManualSendTask",
    policy: organizerManagers,
    input: validateMarkOrganizerManualSendTaskCallablePayload,
    handler: (request) => markOrganizerManualSendTaskHandler(request),
  },
);
export const replanOrganizerManualSendTasks = callableWithLimits(
  manualTaskCallableLimits,
  {
    name: "replanOrganizerManualSendTasks",
    policy: organizerManagers,
    input: validateReplanOrganizerManualSendTasksCallablePayload,
    handler: (request) => replanOrganizerManualSendTasksHandler(request),
  },
);
