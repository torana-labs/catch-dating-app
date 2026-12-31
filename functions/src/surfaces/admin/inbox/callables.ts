/* eslint-disable max-len */
import {randomBytes} from "crypto";
import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import type {AdminListInboxItemsCallablePayload} from "../../../platform/generated/adminListInboxItemsCallablePayload";
import type {AdminListInboxItemsCallableResponse} from "../../../platform/generated/adminListInboxItemsCallableResponse";
import type {AdminGetInboxItemCallablePayload} from "../../../platform/generated/adminGetInboxItemCallablePayload";
import type {AdminGetInboxItemCallableResponse} from "../../../platform/generated/adminGetInboxItemCallableResponse";
import type {AdminUpdateInboxItemCallablePayload} from "../../../platform/generated/adminUpdateInboxItemCallablePayload";
import type {AdminUpdateInboxItemCallableResponse} from "../../../platform/generated/adminUpdateInboxItemCallableResponse";
import {validateAdminListInboxItemsCallablePayload} from "../../../platform/generated/validators/adminListInboxItemsInput";
import {validateAdminGetInboxItemCallablePayload} from "../../../platform/generated/validators/adminGetInboxItemInput";
import {validateAdminUpdateInboxItemCallablePayload} from "../../../platform/generated/validators/adminUpdateInboxItemInput";
import {checkRateLimit as defaultCheckRateLimit} from "../../../platform/callables/rateLimit";
import {setAdminAuditLogInTransaction} from "../../../platform/access/adminAudit";
import {
  INBOX_ITEMS_COLLECTION,
  INBOX_ITEM_TYPES,
  INBOX_JOURNEY_COLLECTION,
  InboxItemDocument,
  InboxItemType,
  InboxJourneyStepDocument,
  dismissedInboxItem,
  journeyStepDocId,
  reopenedInboxItem,
} from "./model";
import {journeyStepDocument} from "./store";
import {loadTestRecords, type AccountsByPhone} from "../../../platform/records/testRecords";
import {testInboxItemIds} from "../testRecords/testInboxItems";
import type {AdminContext} from "../../../platform/access/adminAuth";
import {
  callable,
  type CallableContext,
  type CallableSpec,
  runCallable,
} from "../../../platform/callables/callable";
import {adminRoles} from "../../../platform/callables/policies";
import {BRAND} from "../../../platform/generated/brand";

/** Ops and the owner work the inbox; a sales associate may open their own nominations. */
export const inboxRoles = ["admin", "adminOwner", "support"] as const;
const inboxReadRoles = [...inboxRoles, "salesStaff"] as const;
const maxSnoozeMs = 30 * 24 * 60 * 60 * 1000;

interface InboxDeps {
  firestore: () => FirebaseFirestore.Firestore;
  serverTimestamp: () => FirebaseFirestore.FieldValue;
  now: () => Date;
  checkRateLimit?: typeof defaultCheckRateLimit;
  /** Finds the accounts marked test phones sign in to. */
  accountsByPhone?: AccountsByPhone;
}

const defaultDeps: InboxDeps = {
  firestore: () => admin.firestore(),
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  now: () => new Date(),
  checkRateLimit: defaultCheckRateLimit,
};

type ListResponse = AdminListInboxItemsCallableResponse;
type Scope = AdminListInboxItemsCallablePayload["scope"];

/**
 * One page of the inbox, oldest waiting first (done: most recently decided
 * first), with real totals: how many items wait in each scope, and how many
 * of each type are in the scope you are looking at.
 * Policy: inboxRoles (STR-10).
 * @param {InboxDeps} deps Dependencies.
 * @return {CallableSpec} The callable.
 */
export function adminListInboxItemsSpec(deps: InboxDeps = defaultDeps):
  CallableSpec<AdminListInboxItemsCallablePayload, AdminContext, ListResponse> {
  return {
    name: "adminListInboxItems",
    policy: adminRoles(inboxRoles),
    input: validateAdminListInboxItemsCallablePayload,
    handle: (context) => adminListInboxItemsWork(context, deps),
  };
}

/** The deployed path of adminListInboxItems, for tests. */
export function adminListInboxItemsHandler(
  request: CallableRequest<unknown>, deps: InboxDeps = defaultDeps):
  Promise<ListResponse> {
  return runCallable(adminListInboxItemsSpec(deps), request);
}

async function adminListInboxItemsWork(
  {data, actor: adminContext}:
    CallableContext<AdminListInboxItemsCallablePayload, AdminContext>,
  deps: InboxDeps):
  Promise<ListResponse> {
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, adminContext.uid, "adminListInboxItems", {maxRequests: 120, windowMs: 60 * 1000});
  const items = db.collection(INBOX_ITEMS_COLLECTION);
  const inCity = (query: FirebaseFirestore.Query) => data.city ? query.where("city", "==", data.city) : query;
  const scoped = (scope: Scope) => {
    const query = items.where("status", "==", scope === "mine" ? "waiting" : scope);
    return inCity(scope === "mine" ? query.where("assigneeUid", "==", adminContext.uid) : query);
  };
  const base = scoped(data.scope);
  // Items marked as tests are read by id, so no index or stored flag is needed.
  const tests = data.includeTest ? [] : await testItems(db, deps.accountsByPhone);
  const testCount = (scope: Scope, type?: InboxItemType) => tests.filter((item) =>
    item.status === (scope === "mine" ? "waiting" : scope) && (scope !== "mine" || item.assigneeUid === adminContext.uid) &&
    (!data.city || item.city === data.city) && (!type || item.type === type)).length;
  const isTest = new Set(tests.map((item) => item.itemId));
  const byDone = data.scope === "done";
  const orderField = byDone ? "doneAt" : "waitingSince";
  const direction = byDone ? "desc" : "asc";
  let page = (data.type ? base.where("type", "==", data.type) : base)
    .orderBy(orderField, direction).orderBy(admin.firestore.FieldPath.documentId(), direction)
    .limit(data.limit + 1 + tests.length);
  if (data.cursor) {
    const cursor = decodeCursor(data.cursor);
    page = page.startAfter(cursor.value, cursor.itemId);
  }
  const count = async (query: FirebaseFirestore.Query) => (await query.count().get()).data().count;
  const [snapshot, typeCounts, all, scopeCounts, oldest] = await Promise.all([
    page.get(),
    Promise.all(INBOX_ITEM_TYPES.map(async (type) => await count(base.where("type", "==", type)) - testCount(data.scope, type))),
    count(base).then((total) => total - testCount(data.scope)),
    Promise.all((["waiting", "mine", "snoozed", "working"] as const).map(async (scope) => await count(scoped(scope)) - testCount(scope))),
    scoped("waiting").orderBy("waitingSince", "asc").limit(1 + tests.length).get(),
  ]);
  const visible = snapshot.docs.filter((doc) => !isTest.has(doc.id));
  const docs = visible.slice(0, data.limit);
  const last = docs.at(-1)?.data() as InboxItemDocument | undefined;
  const types = Object.fromEntries(INBOX_ITEM_TYPES.map((type, index) => [type, typeCounts[index]])) as Record<InboxItemType, number>;
  return {
    generatedAt: deps.now().toISOString(),
    scope: data.scope,
    type: data.type,
    city: data.city,
    items: docs.map((doc) => itemRow(doc.data() as InboxItemDocument)),
    nextCursor: visible.length > data.limit && last ?
      encodeCursor({value: (byDone ? last.doneAt : last.waitingSince) ?? "", itemId: last.itemId}) : null,
    totals: {
      scopes: {waiting: scopeCounts[0], mine: scopeCounts[1], snoozed: scopeCounts[2], working: scopeCounts[3]},
      types: {all, ...types},
    },
    oldestWaitingSince: (oldest.docs.find((doc) => !isTest.has(doc.id))?.data() as InboxItemDocument | undefined)?.waitingSince ?? null,
  };
}

/** The inbox items staff marked as tests, or that belong to something marked. */
async function testItems(db: FirebaseFirestore.Firestore, accountsByPhone?: AccountsByPhone): Promise<InboxItemDocument[]> {
  const ids = [...await testInboxItemIds(db, await loadTestRecords(db, accountsByPhone))];
  const items: InboxItemDocument[] = [];
  for (let index = 0; index < ids.length; index += 100) {
    const snapshots = await db.getAll(...ids.slice(index, index + 100).map((id) => db.collection(INBOX_ITEMS_COLLECTION).doc(id)));
    for (const snapshot of snapshots) if (snapshot.exists) items.push(snapshot.data() as InboxItemDocument);
  }
  return items;
}

/** One item with every step it took, oldest first. */
/**
 * adminGetInboxItem: inboxReadRoles only (STR-10 policy).
 * @param {InboxDeps} deps Dependencies.
 * @return {CallableSpec} The callable.
 */
export function adminGetInboxItemSpec(deps: InboxDeps = defaultDeps):
  CallableSpec<
    AdminGetInboxItemCallablePayload,
    AdminContext,
    AdminGetInboxItemCallableResponse> {
  return {
    name: "adminGetInboxItem",
    policy: adminRoles(inboxReadRoles),
    input: validateAdminGetInboxItemCallablePayload,
    handle: (context) => adminGetInboxItemWork(context, deps),
  };
}

/** The deployed path of adminGetInboxItem, for tests. */
export function adminGetInboxItemHandler(
  request: CallableRequest<unknown>, deps: InboxDeps = defaultDeps):
  Promise<AdminGetInboxItemCallableResponse> {
  return runCallable(adminGetInboxItemSpec(deps), request);
}

async function adminGetInboxItemWork(
  {data, actor: adminContext}:
    CallableContext<AdminGetInboxItemCallablePayload, AdminContext>,
  deps: InboxDeps):
  Promise<AdminGetInboxItemCallableResponse> {
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, adminContext.uid, "adminGetInboxItem", {maxRequests: 240, windowMs: 60 * 1000});
  const snap = await db.collection(INBOX_ITEMS_COLLECTION).doc(data.itemId).get();
  const item = snap.exists ? snap.data() as InboxItemDocument : null;
  const ops = adminContext.roles.some((role) => (inboxRoles as readonly string[]).includes(role));
  // A sales associate sees only what they nominated, and cannot tell other items exist.
  if (!item || (!ops && item.nominatorUid !== adminContext.uid)) {
    throw new HttpsError("not-found", "This inbox item was not found.");
  }
  const journey = await db.collection(INBOX_JOURNEY_COLLECTION).where("itemId", "==", item.itemId)
    .orderBy("occurredAt", "asc").orderBy(admin.firestore.FieldPath.documentId(), "asc").limit(200).get();
  return {
    item: itemRow(item),
    journey: journey.docs.map((doc) => {
      const step = doc.data() as InboxJourneyStepDocument;
      return {stepId: step.stepId, occurredAt: step.occurredAt, title: step.title, detail: step.detail,
        actorUid: step.actorUid, tone: step.tone};
    }),
    canWork: ops && item.status !== "done",
    canDecideClaim: item.type === "claim" &&
      adminContext.roles.some((role) => role === "admin" || role === "adminOwner"),
  };
}

/** Assign, unassign, snooze or wake one item. Audited, and a step in its journey. */
/**
 * The items nothing else closes: an imported event nobody will publish, intake nobody will rescue, a
 * website lead staff answered on WhatsApp (its note says what they replied), and a host enquiry that is
 * junk, a test or not a fit (its note says why). Closing only marks the inbox item done; the source
 * intent is kept as captured, and reopening brings the item back.
 */
const dismissableTypes: InboxItemType[] = ["event", "stuck", "lead", "enquiry"];

/**
 * adminUpdateInboxItem: inboxRoles only (STR-10 policy).
 * @param {InboxDeps} deps Dependencies.
 * @return {CallableSpec} The callable.
 */
export function adminUpdateInboxItemSpec(deps: InboxDeps = defaultDeps):
  CallableSpec<
    AdminUpdateInboxItemCallablePayload,
    AdminContext,
    AdminUpdateInboxItemCallableResponse> {
  return {
    name: "adminUpdateInboxItem",
    policy: adminRoles(inboxRoles),
    input: validateAdminUpdateInboxItemCallablePayload,
    handle: (context) => adminUpdateInboxItemWork(context, deps),
  };
}

/** The deployed path of adminUpdateInboxItem, for tests. */
export function adminUpdateInboxItemHandler(
  request: CallableRequest<unknown>, deps: InboxDeps = defaultDeps):
  Promise<AdminUpdateInboxItemCallableResponse> {
  return runCallable(adminUpdateInboxItemSpec(deps), request);
}

async function adminUpdateInboxItemWork(
  {request, data, actor: adminContext}:
    CallableContext<AdminUpdateInboxItemCallablePayload, AdminContext>,
  deps: InboxDeps):
  Promise<AdminUpdateInboxItemCallableResponse> {
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, adminContext.uid, "adminUpdateInboxItem", {maxRequests: 60, windowMs: 60 * 1000});
  const now = deps.now();
  const nowIso = now.toISOString();
  if (data.action === "assign" && !data.assigneeUid) {
    throw new HttpsError("invalid-argument", "Choose who the item is assigned to.");
  }
  if (data.action === "snooze") {
    const until = data.snoozedUntil ? Date.parse(data.snoozedUntil) : NaN;
    if (Number.isNaN(until) || until <= now.getTime() || until - now.getTime() > maxSnoozeMs) {
      throw new HttpsError("invalid-argument", "Snooze until a time in the next 30 days.");
    }
  }
  const itemRef = db.collection(INBOX_ITEMS_COLLECTION).doc(data.itemId);
  const assigneeRef = data.action === "assign" && data.assigneeUid && data.assigneeUid !== adminContext.uid ?
    db.collection("adminRoleAssignments").doc(data.assigneeUid) : null;
  if (data.action === "dismiss" && !data.note?.trim()) {
    throw new HttpsError("invalid-argument", "Say why this item needs nothing more.");
  }
  const item = await db.runTransaction(async (tx) => {
    const [itemSnap, assigneeSnap] = await tx.getAll(itemRef, ...(assigneeRef ? [assigneeRef] : []));
    if (!itemSnap.exists) throw new HttpsError("not-found", "This inbox item was not found.");
    const before = itemSnap.data() as InboxItemDocument;
    if (data.action === "reopen") {
      if (!before.dismissal) throw new HttpsError("failed-precondition", "Only a dismissed item can come back.");
    } else if (before.status !== "waiting" && before.status !== "snoozed") {
      throw new HttpsError("failed-precondition", before.status === "done" ?
        "This item is already done." : `${BRAND.name} is still working on this item.`);
    }
    if (data.action === "dismiss" && !dismissableTypes.includes(before.type)) {
      throw new HttpsError("failed-precondition", "Decide this item instead of dismissing it.");
    }
    if (assigneeSnap) {
      const assignment = assigneeSnap.data();
      if (!assigneeSnap.exists || assignment?.status === "revoked" ||
          !Array.isArray(assignment?.roles) || assignment.roles.length === 0) {
        throw new HttpsError("failed-precondition", `Items can only be assigned to ${BRAND.name} staff.`);
      }
    }
    let next: InboxItemDocument = {...before, updatedAt: nowIso};
    let title: string;
    switch (data.action) {
    case "dismiss":
      next = dismissedInboxItem(before, adminContext.uid, (data.note as string).trim(), now);
      title = before.type === "lead" || before.type === "enquiry" ? "Closed" : "Dismissed";
      break;
    case "reopen":
      next = reopenedInboxItem(before, now);
      title = "Back in the inbox";
      break;
    case "assign":
      next.assigneeUid = data.assigneeUid;
      title = data.assigneeUid === adminContext.uid ? "Picked up" : "Assigned";
      break;
    case "unassign":
      next.assigneeUid = null;
      title = "Unassigned";
      break;
    case "snooze":
      next.status = "snoozed";
      next.snoozedUntil = new Date(Date.parse(data.snoozedUntil as string)).toISOString();
      title = "Snoozed";
      break;
    case "wake":
      next.status = "waiting";
      next.snoozedUntil = null;
      title = "Back in the inbox";
      break;
    }
    // Two people can act in the same millisecond; each step keeps its own id.
    const stepId = `staff-${now.getTime()}-${data.action}-${randomBytes(4).toString("hex")}`;
    tx.create(db.collection(INBOX_JOURNEY_COLLECTION).doc(journeyStepDocId(before.itemId, stepId)),
      journeyStepDocument(before.itemId, {stepId, occurredAt: nowIso, title,
        detail: data.action === "snooze" ? `Until ${next.snoozedUntil}${data.note ? ` · ${data.note}` : ""}` : data.note,
        actorUid: adminContext.uid, tone: "ink"}));
    tx.set(itemRef, next);
    setAdminAuditLogInTransaction(tx, db, adminContext, {
      action: "adminUpdateInboxItem",
      targetPath: itemRef.path,
      request,
      before: {status: before.status, assigneeUid: before.assigneeUid, snoozedUntil: before.snoozedUntil},
      after: {status: next.status, assigneeUid: next.assigneeUid, snoozedUntil: next.snoozedUntil},
      note: data.note,
      serverTimestamp: deps.serverTimestamp,
    });
    return next;
  });
  return {item: itemRow(item)};
}

function itemRow(item: InboxItemDocument): ListResponse["items"][number] {
  return {
    itemId: item.itemId, type: item.type, sourceKind: item.sourceKind, sourceId: item.sourceId,
    sourcePath: item.sourcePath, title: item.title, subtitle: item.subtitle, cameFrom: item.cameFrom,
    nominatorUid: item.nominatorUid, city: item.city, state: item.state, status: item.status,
    waitingSince: item.waitingSince, doneAt: item.doneAt, assigneeUid: item.assigneeUid,
    snoozedUntil: item.snoozedUntil, recommendation: item.recommendation, listingEvent: item.listingEvent ?? null,
  };
}

function encodeCursor(cursor: {value: string; itemId: string}): string {
  return Buffer.from(JSON.stringify(cursor), "utf8").toString("base64url");
}

function decodeCursor(value: string): {value: string; itemId: string} {
  try {
    const cursor = JSON.parse(Buffer.from(value, "base64url").toString("utf8")) as Record<string, unknown>;
    if (typeof cursor.value === "string" && typeof cursor.itemId === "string") {
      return {value: cursor.value, itemId: cursor.itemId};
    }
  } catch {
    // Falls through to the refusal below.
  }
  throw new HttpsError("invalid-argument", "This page cursor is invalid; reload the inbox.");
}

export const adminListInboxItems = callable(adminListInboxItemsSpec());
export const adminGetInboxItem = callable(adminGetInboxItemSpec());
export const adminUpdateInboxItem = callable(adminUpdateInboxItemSpec());
