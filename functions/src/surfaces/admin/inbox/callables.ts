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
  repliedInboxItem,
  replyDueAt,
  unrepliedInboxItem,
} from "./model";
import {leadPhone, leadReplyDraft, readLeadSource} from "./leads";
import {median} from "./replyTime";
import {searchTerms} from "./search";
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

/** Ops and the owner work the whole inbox. */
export const inboxRoles = ["admin", "adminOwner", "support"] as const;
/** Sales works the host leads and walkthroughs, and may open its own nominations. */
const inboxReadRoles = [...inboxRoles, "salesStaff"] as const;
/** Who works leads in Sales. Support answers them, but Sales work is not theirs to open. */
const followUpRoles = ["admin", "adminOwner", "salesStaff"] as const;
/** Who may link a lead to an organizer: the Sales service's own rule for intents.link. */
const linkRoles = ["admin", "adminOwner"] as const;
const leadTypes: readonly InboxItemType[] = ["lead", "enquiry"];
const maxSnoozeMs = 30 * 24 * 60 * 60 * 1000;
const maxFollowUpMs = 180 * 24 * 60 * 60 * 1000;
const weekMs = 7 * 24 * 60 * 60 * 1000;
const maxSearchMatches = 500;
const maxWeekReplies = 1000;

const hasRole = (context: AdminContext, roles: readonly string[]) => context.roles.some((role) => roles.includes(role));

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
 * of each type are in the scope you are looking at. A search covers every
 * item in the scope, not the page. The overdue count and the week's usual
 * reply time cover everyone who wrote to us. Someone who only has Sales sees
 * host leads and walkthroughs, whatever they ask for.
 * Policy: inboxReadRoles (STR-10).
 * @param {InboxDeps} deps Dependencies.
 * @return {CallableSpec} The callable.
 */
export function adminListInboxItemsSpec(deps: InboxDeps = defaultDeps):
  CallableSpec<AdminListInboxItemsCallablePayload, AdminContext, ListResponse> {
  return {
    name: "adminListInboxItems",
    policy: adminRoles(inboxReadRoles),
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
  const now = deps.now();
  const ops = hasRole(adminContext, inboxRoles);
  const leadsOnly = !ops || data.leads === true;
  // Items marked as tests are read by id, so no index or stored flag is needed.
  const tests = data.includeTest ? [] : await testItems(db, deps.accountsByPhone);
  const view: InboxView = {uid: adminContext.uid, leadsOnly, ownFollowUps: !ops, data, now, tests};
  const terms = data.search ? searchTerms(data.search) : [];
  const [listed, replies] = await Promise.all([
    terms.length ? searchedPage(db, view, terms) : queriedPage(db, view),
    replyFigures(db, view),
  ]);
  const names = await staffNames(db, listed.items.map((item) => item.assigneeUid));
  return {
    generatedAt: now.toISOString(),
    scope: data.scope,
    type: data.type,
    city: data.city,
    items: listed.items.map((item) => itemRow(item, names)),
    nextCursor: listed.nextCursor,
    totals: listed.totals,
    oldestWaitingSince: listed.oldestWaitingSince,
    searchTruncated: listed.searchTruncated,
    replies,
  };
}

interface InboxView {
  uid: string;
  leadsOnly: boolean;
  /** A sales associate's follow-ups are their own; the owner sees the team's. */
  ownFollowUps: boolean;
  data: AdminListInboxItemsCallablePayload;
  now: Date;
  /** Items marked as tests, left out of the list, its counts and the reply figures. */
  tests: InboxItemDocument[];
}

interface InboxListing {
  items: InboxItemDocument[];
  nextCursor: string | null;
  totals: ListResponse["totals"];
  oldestWaitingSince: string | null;
  searchTruncated: boolean;
}

const countedScopes = ["waiting", "mine", "snoozed", "working"] as const;

/** What a scope is ordered by: done by when it was decided, follow-ups by their day, the rest by how long they wait. */
function orderOf(scope: Scope): {field: "doneAt" | "followUpAt" | "waitingSince"; direction: "asc" | "desc"} {
  return scope === "done" ? {field: "doneAt", direction: "desc"} :
    {field: scope === "followUps" ? "followUpAt" : "waitingSince", direction: "asc"};
}

/** Whether an item is one this reader's list can hold, in the city it is filtered to. */
const inView = (item: InboxItemDocument, {leadsOnly, data}: InboxView) =>
  (!leadsOnly || item.salesLead === true) && (!data.city || item.city === data.city);

const inScope = (item: InboxItemDocument, scope: Scope, {uid, ownFollowUps}: InboxView) =>
  scope === "followUps" ? Boolean(item.followUpAt) && (!ownFollowUps || item.assigneeUid === uid) :
    scope === "mine" ? item.status === "waiting" && item.assigneeUid === uid : item.status === scope;

async function queriedPage(db: FirebaseFirestore.Firestore, view: InboxView): Promise<InboxListing> {
  const {data} = view;
  let items: FirebaseFirestore.Query = db.collection(INBOX_ITEMS_COLLECTION);
  if (view.leadsOnly) items = items.where("salesLead", "==", true);
  if (data.city) items = items.where("city", "==", data.city);
  const scoped = (scope: Scope) => {
    if (scope === "followUps") {
      const due = items.where("followUpAt", ">", "");
      return view.ownFollowUps ? due.where("assigneeUid", "==", view.uid) : due;
    }
    const query = items.where("status", "==", scope === "mine" ? "waiting" : scope);
    return scope === "mine" ? query.where("assigneeUid", "==", view.uid) : query;
  };
  const base = scoped(data.scope);
  const tests = view.tests.filter((item) => inView(item, view));
  const testCount = (scope: Scope, type?: InboxItemType) =>
    tests.filter((item) => inScope(item, scope, view) && (!type || item.type === type)).length;
  const isTest = new Set(tests.map((item) => item.itemId));
  const {field, direction} = orderOf(data.scope);
  let page = (data.type ? base.where("type", "==", data.type) : base)
    .orderBy(field, direction).orderBy(admin.firestore.FieldPath.documentId(), direction)
    .limit(data.limit + 1 + tests.length);
  if (data.cursor) {
    const cursor = decodeCursor(data.cursor);
    page = page.startAfter(cursor.value, cursor.itemId);
  }
  const count = async (query: FirebaseFirestore.Query) => (await query.count().get()).data().count;
  const types = view.leadsOnly ? leadTypes : INBOX_ITEM_TYPES;
  const [snapshot, typeCounts, all, scopeCounts, oldest] = await Promise.all([
    page.get(),
    Promise.all(types.map(async (type) => await count(base.where("type", "==", type)) - testCount(data.scope, type))),
    count(base).then((total) => total - testCount(data.scope)),
    Promise.all(countedScopes.map(async (scope) => await count(scoped(scope)) - testCount(scope))),
    scoped("waiting").orderBy("waitingSince", "asc").limit(1 + tests.length).get(),
  ]);
  const real = (docs: FirebaseFirestore.QueryDocumentSnapshot[]) =>
    docs.filter((doc) => !isTest.has(doc.id)).map((doc) => doc.data() as InboxItemDocument);
  const rows = real(snapshot.docs);
  return {
    items: rows.slice(0, data.limit),
    nextCursor: nextCursorOf(rows, data),
    totals: totalsOf(all, (type) => types.includes(type) ? typeCounts[types.indexOf(type)] : 0,
      (scope) => scopeCounts[countedScopes.indexOf(scope)]),
    oldestWaitingSince: real(oldest.docs)[0]?.waitingSince ?? null,
    searchTruncated: false,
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

/** Every item that carries all the words, then the same scope, type, city and order the list has. */
async function searchedPage(db: FirebaseFirestore.Firestore, view: InboxView, terms: string[]): Promise<InboxListing> {
  const {data} = view;
  const found = await db.collection(INBOX_ITEMS_COLLECTION).where("searchTokens", "array-contains", terms[0])
    .limit(maxSearchMatches + 1).get();
  const isTest = new Set(view.tests.map((item) => item.itemId));
  const matches = found.docs.slice(0, maxSearchMatches).map((doc) => doc.data() as InboxItemDocument)
    .filter((item) => terms.every((term) => item.searchTokens?.includes(term)) && inView(item, view) && !isTest.has(item.itemId));
  const base = matches.filter((item) => inScope(item, data.scope, view));
  const {field, direction} = orderOf(data.scope);
  const sign = direction === "asc" ? 1 : -1;
  const compare = (left: {value: string; itemId: string}, right: {value: string; itemId: string}) =>
    sign * (left.value < right.value ? -1 : left.value > right.value ? 1 : left.itemId < right.itemId ? -1 : left.itemId > right.itemId ? 1 : 0);
  const place = (item: InboxItemDocument) => ({value: item[field] ?? "", itemId: item.itemId});
  const cursor = data.cursor ? decodeCursor(data.cursor) : null;
  const rows = base.filter((item) => (!data.type || item.type === data.type) && (!cursor || compare(place(item), cursor) > 0))
    .sort((left, right) => compare(place(left), place(right)));
  return {
    items: rows.slice(0, data.limit),
    nextCursor: nextCursorOf(rows, data),
    totals: totalsOf(base.length, (type) => base.filter((item) => item.type === type).length,
      (scope) => matches.filter((item) => inScope(item, scope, view)).length),
    oldestWaitingSince: matches.filter((item) => item.status === "waiting").map((item) => item.waitingSince).sort()[0] ?? null,
    searchTruncated: found.docs.length > maxSearchMatches,
  };
}

function totalsOf(all: number, ofType: (type: InboxItemType) => number,
  ofScope: (scope: typeof countedScopes[number]) => number): ListResponse["totals"] {
  const types = Object.fromEntries(INBOX_ITEM_TYPES.map((type) => [type, ofType(type)])) as Record<InboxItemType, number>;
  return {scopes: {waiting: ofScope("waiting"), mine: ofScope("mine"), snoozed: ofScope("snoozed"), working: ofScope("working")},
    types: {all, ...types}};
}

/** The cursor after the page, when there are more rows than the page holds. */
function nextCursorOf(rows: InboxItemDocument[], data: AdminListInboxItemsCallablePayload): string | null {
  const last = rows.length > data.limit ? rows[data.limit - 1] : null;
  return last ? encodeCursor({value: last[orderOf(data.scope).field] ?? "", itemId: last.itemId}) : null;
}

/** How many first replies are late now, and the usual working time to one over the last seven days. */
async function replyFigures(db: FirebaseFirestore.Firestore, {leadsOnly, now, tests}: InboxView):
  Promise<NonNullable<ListResponse["replies"]>> {
  const items = db.collection(INBOX_ITEMS_COLLECTION);
  const [overdue, week] = await Promise.all([
    (leadsOnly ? items.where("salesLead", "==", true) : items).where("replyDueAt", "<=", now.toISOString()).count().get(),
    items.where("firstReply.at", ">=", new Date(now.getTime() - weekMs).toISOString()).orderBy("firstReply.at", "desc")
      .limit(maxWeekReplies).get(),
  ]);
  const isTest = new Set(tests.map((item) => item.itemId));
  const lateTests = tests.filter((item) => (!leadsOnly || item.salesLead === true) &&
    item.replyDueAt && item.replyDueAt <= now.toISOString()).length;
  const minutes = week.docs.map((doc) => doc.data() as InboxItemDocument)
    .filter((item) => !isTest.has(item.itemId) && item.sourceKind === "salesInboundIntent" && (!leadsOnly || item.salesLead === true))
    .flatMap((item) => item.firstReply ? [item.firstReply.workingMinutes] : []);
  return {overdue: overdue.data().count - lateTests, weekCount: minutes.length, weekMedianMinutes: median(minutes)};
}

/** Staff names by account id, from the team list; a person without one stays unnamed. */
async function staffNames(db: FirebaseFirestore.Firestore, uids: ReadonlyArray<string | null | undefined>): Promise<Map<string, string>> {
  const wanted = [...new Set(uids.filter((uid): uid is string => Boolean(uid)))];
  const docs = await Promise.all(wanted.map((uid) => db.collection("adminRoleAssignments").doc(uid).get()));
  return new Map(docs.flatMap((doc, index) => {
    const name = doc.data()?.displayName;
    return typeof name === "string" && name.trim() ? [[wanted[index], name.trim().slice(0, 120)] as const] : [];
  }));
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
  const ops = hasRole(adminContext, inboxRoles);
  // Sales sees host leads and what they nominated, and cannot tell other items exist.
  if (!item || (!ops && !item.salesLead && item.nominatorUid !== adminContext.uid)) {
    throw new HttpsError("not-found", "This inbox item was not found.");
  }
  const canWork = (ops || item.salesLead === true) && item.status !== "done";
  const [names, source] = await Promise.all([
    staffNames(db, [item.assigneeUid, item.firstReply?.byUid, adminContext.uid]),
    canWork && answerable(item) ? readLeadSource(db, item) : null,
  ]);
  const phone = source ? leadPhone(source) : null;
  const journey = await db.collection(INBOX_JOURNEY_COLLECTION).where("itemId", "==", item.itemId)
    .orderBy("occurredAt", "asc").orderBy(admin.firestore.FieldPath.documentId(), "asc").limit(200).get();
  return {
    item: itemRow(item, names),
    journey: journey.docs.map((doc) => {
      const step = doc.data() as InboxJourneyStepDocument;
      return {stepId: step.stepId, occurredAt: step.occurredAt, title: step.title, detail: step.detail,
        actorUid: step.actorUid, tone: step.tone};
    }),
    canWork,
    canDecideClaim: item.type === "claim" &&
      adminContext.roles.some((role) => role === "admin" || role === "adminOwner"),
    lead: source ? {
      whatsapp: phone ? {phone, message: leadReplyDraft(item, source, names.get(adminContext.uid) ?? null)} : null,
      intentRevision: Number.isSafeInteger(source.revision) ? source.revision as number : null,
      canLink: item.sourceKind === "salesInboundIntent" && item.salesLead === true && hasRole(adminContext, linkRoles),
      canFollowUp: item.salesLead === true && hasRole(adminContext, followUpRoles),
      canSendTemplate: item.sourceKind === "salesInboundIntent" && ops,
    } : null,
  };
}

/** An item from someone who wrote to us: an enquiry or lead, or a walkthrough they booked. */
function answerable(item: InboxItemDocument): boolean {
  return item.sourceKind === "salesInboundIntent" || item.sourceKind === "walkthroughBooking";
}

/**
 * The items nothing else closes: an imported event nobody will publish, intake nobody will rescue, a
 * website lead staff answered on WhatsApp (its note says what they replied), and a host enquiry that is
 * junk, a test or not a fit (its note says why). Closing only marks the inbox item done; the source
 * intent is kept as captured, and reopening brings the item back.
 */
const dismissableTypes: InboxItemType[] = ["event", "stuck", "lead", "enquiry"];

/**
 * adminUpdateInboxItem: assign, unassign, snooze, wake, dismiss or reopen one
 * item; record the first reply to someone who wrote, or take it back; set or
 * clear the day to follow up a lead. Audited, and a step in its journey.
 * Someone who only has Sales may work host leads and walkthroughs, and take
 * them for themselves; Support may not set follow-ups, which are Sales work.
 * Policy: inboxReadRoles (STR-10), narrowed inside the transaction.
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
    policy: adminRoles(inboxReadRoles),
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
  const ops = hasRole(adminContext, inboxRoles);
  if (!ops && data.action === "assign" && data.assigneeUid !== adminContext.uid) {
    throw new HttpsError("permission-denied", "Ask an admin to give this lead to someone else.");
  }
  let followUpAt: string | null = null;
  if (data.action === "followUp") {
    if (!hasRole(adminContext, followUpRoles)) throw new HttpsError("permission-denied", "Only Sales can set a follow-up.");
    const at = data.followUpAt ? Date.parse(data.followUpAt) : null;
    if (at !== null && (Number.isNaN(at) || at <= now.getTime() || at - now.getTime() > maxFollowUpMs)) {
      throw new HttpsError("invalid-argument", "Follow up on a day in the next six months.");
    }
    followUpAt = at === null ? null : new Date(at).toISOString();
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
    if (!ops && !before.salesLead) throw new HttpsError("not-found", "This inbox item was not found.");
    if ((data.action === "reply" || data.action === "undoReply") && !answerable(before)) {
      throw new HttpsError("failed-precondition", "Nobody is waiting for a reply on this item.");
    }
    // A repeated tap keeps the first reply; it isn't a second step.
    if ((data.action === "reply" && before.firstReply) || (data.action === "undoReply" && !before.firstReply)) return before;
    if (data.action === "followUp" && !before.salesLead) {
      throw new HttpsError("failed-precondition", "Only a host lead can be followed up in Sales.");
    }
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
      // Closing a lead says what staff replied, so it counts as the reply when none was recorded.
      next = dismissedInboxItem(before.type === "lead" ? repliedInboxItem(before, adminContext.uid, now) : before,
        adminContext.uid, (data.note as string).trim(), now);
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
    case "reply":
      next = repliedInboxItem(before, adminContext.uid, now);
      title = "Replied on WhatsApp";
      break;
    case "undoReply":
      next = unrepliedInboxItem(before, now);
      title = "That reply wasn't sent";
      break;
    case "followUp":
      next.followUpAt = followUpAt;
      // Whoever says when they'll come back to it takes it, unless someone already has.
      if (followUpAt) next.assigneeUid = before.assigneeUid ?? adminContext.uid;
      title = followUpAt ? "Follow-up set" : "Follow-up cleared";
      break;
    }
    // Two people can act in the same millisecond; each step keeps its own id.
    const stepId = `staff-${now.getTime()}-${data.action}-${randomBytes(4).toString("hex")}`;
    tx.create(db.collection(INBOX_JOURNEY_COLLECTION).doc(journeyStepDocId(before.itemId, stepId)),
      journeyStepDocument(before.itemId, {stepId, occurredAt: nowIso, title,
        detail: data.action === "snooze" ? `Until ${next.snoozedUntil}${data.note ? ` · ${data.note}` : ""}` :
          followUpAt ? `${dayLabel(followUpAt)}${data.note ? ` · ${data.note}` : ""}` : data.note,
        actorUid: adminContext.uid, tone: "ink"}));
    tx.set(itemRef, next);
    setAdminAuditLogInTransaction(tx, db, adminContext, {
      action: "adminUpdateInboxItem",
      targetPath: itemRef.path,
      request,
      before: auditView(before),
      after: auditView(next),
      note: data.note,
      serverTimestamp: deps.serverTimestamp,
    });
    return next;
  });
  return {item: itemRow(item, await staffNames(db, [item.assigneeUid, item.firstReply?.byUid]))};
}

const auditView = (item: InboxItemDocument) => ({status: item.status, assigneeUid: item.assigneeUid, snoozedUntil: item.snoozedUntil,
  followUpAt: item.followUpAt ?? null, firstReplyAt: item.firstReply?.at ?? null});

const dayLabel = (value: string) => new Intl.DateTimeFormat("en-IN", {weekday: "short", day: "numeric", month: "short",
  timeZone: "Asia/Kolkata"}).format(new Date(value));

function itemRow(item: InboxItemDocument, names: ReadonlyMap<string, string>): ListResponse["items"][number] {
  return {
    itemId: item.itemId, type: item.type, sourceKind: item.sourceKind, sourceId: item.sourceId,
    sourcePath: item.sourcePath, title: item.title, subtitle: item.subtitle, cameFrom: item.cameFrom,
    nominatorUid: item.nominatorUid, city: item.city, state: item.state, status: item.status,
    waitingSince: item.waitingSince, doneAt: item.doneAt, assigneeUid: item.assigneeUid,
    snoozedUntil: item.snoozedUntil, recommendation: item.recommendation, listingEvent: item.listingEvent ?? null,
    assigneeName: item.assigneeUid ? names.get(item.assigneeUid) ?? null : null,
    // An item written before deadlines were stored works its own out until the nightly pass.
    replyDueAt: item.replyDueAt === undefined ? replyDueAt(item) : item.replyDueAt,
    firstReply: item.firstReply ? {at: item.firstReply.at, workingMinutes: item.firstReply.workingMinutes,
      byName: names.get(item.firstReply.byUid) ?? null} : null,
    followUpAt: item.followUpAt ?? null,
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
