import * as admin from "firebase-admin";
import {HttpsError} from "firebase-functions/v2/https";
import {isInternalTestLead} from
  "../../../domain/sales/waitlist/internalTestLead";
import {setAdminAuditLogInTransaction} from
  "../../../platform/access/adminAudit";
import type {AdminContext} from "../../../platform/access/adminAuth";
import {
  callable,
  callableWithLimits,
  type CallableContext,
  type CallableSpec,
} from "../../../platform/callables/callable";
import {adminRoles} from "../../../platform/callables/policies";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import type {
  AdminInboxItemDocument,
  TestRecordDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import type {AdminListTestRecordsCallablePayload as ListPayload} from
  "../../../platform/generated/adminListTestRecordsCallablePayload";
import type {AdminListTestRecordsCallableResponse as ListResult} from
  "../../../platform/generated/adminListTestRecordsCallableResponse";
import type {AdminMarkTestRecordCallablePayload as MarkPayload} from
  "../../../platform/generated/adminMarkTestRecordCallablePayload";
import type {AdminMarkTestRecordCallableResponse as MarkResult} from
  "../../../platform/generated/adminMarkTestRecordCallableResponse";
import {validateAdminListTestRecordsCallablePayload} from
  "../../../platform/generated/validators/adminListTestRecordsInput";
import {validateAdminListTestRecordsCallableResponse} from
  "../../../platform/generated/validators/adminListTestRecordsOutput";
import {validateAdminMarkTestRecordCallablePayload} from
  "../../../platform/generated/validators/adminMarkTestRecordInput";
import {catchEventTitle} from "../../../platform/profiles/eventLabels";
import {
  authAccountsByPhone,
  loadTestRecords,
  TEST_RECORDS_COLLECTION,
  TEST_RECORDS_LIMIT,
  testRecordId,
  type AccountsByPhone,
} from "../../../platform/records/testRecords";
import {INBOX_ITEMS_COLLECTION, inboxItemId} from "../inbox/model";
import {testInboxItemIds} from "./testInboxItems";

type Suggestion = ListResult["suggested"][number];

const readLimit = 5000;
const roles = ["admin", "adminOwner"] as const;

export interface TestRecordsDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => Date;
  serverTimestamp: () => FirebaseFirestore.FieldValue;
  accountsByPhone: AccountsByPhone;
  checkRateLimit: typeof checkRateLimit;
}

const defaultDeps: TestRecordsDeps = {
  firestore: () => admin.firestore(),
  now: () => new Date(),
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  accountsByPhone: authAccountsByPhone,
  checkRateLimit,
};

/**
 * Whether a name, title or id says it is a test. "Test" counts only as a
 * whole word, so a name that contains it (a "Testament" reading group) does
 * not; a real "Taste Test Supper Club" would, which is why a person decides.
 * @param {string|null|undefined} text What a record is called.
 * @return {boolean} True when it reads like a test.
 */
export function readsLikeTest(text: string | null | undefined): boolean {
  return /(?:^|[^a-z0-9])(?:test|testing|qa|synthetic|dummy)(?:$|[^a-z])/iu
    .test(text ?? "") || /do not contact/iu.test(text ?? "");
}

/**
 * The owner reads the marks, and the dry-run list of what looks like a test.
 * @param {TestRecordsDeps} deps Dependencies.
 * @return {CallableSpec} The callable.
 */
export function adminListTestRecordsSpec(deps: TestRecordsDeps = defaultDeps):
  CallableSpec<ListPayload, AdminContext, ListResult> {
  return {
    name: "adminListTestRecords",
    policy: adminRoles(roles),
    input: validateAdminListTestRecordsCallablePayload,
    normalize: (value) => value ?? {},
    handle: (context) => adminListTestRecordsWork(context, deps),
  };
}

async function adminListTestRecordsWork(
  {actor}: CallableContext<ListPayload, AdminContext>,
  deps: TestRecordsDeps): Promise<ListResult> {
  const db = deps.firestore();
  await deps.checkRateLimit(db, actor.uid, "adminListTestRecords",
    {maxRequests: 30, windowMs: 60 * 1000});
  const now = deps.now();
  const at = admin.firestore.Timestamp.fromDate(now);
  const [marks, tests, organizers, items, intents, events] =
    await Promise.all([
      db.collection(TEST_RECORDS_COLLECTION).limit(TEST_RECORDS_LIMIT).get(),
      loadTestRecords(db, deps.accountsByPhone),
      db.collection("organizers").select("name", "status")
        .limit(readLimit).get(),
      db.collection(INBOX_ITEMS_COLLECTION)
        .where("status", "in", ["waiting", "snoozed", "working"])
        .limit(1000).get(),
      db.collection("salesInboundIntents")
        .where("status", "==", "needs_identity_review").limit(1000).get(),
      db.collection("events").where("startTime", ">=", at)
        .orderBy("startTime", "asc").select("name", "eventFormat",
          "organizerId").limit(readLimit).get(),
    ]);
  const covered = await testInboxItemIds(db, tests);
  const suggested: Suggestion[] = [];
  const testEventHosts = new Set(events.docs
    .filter((doc) => readsLikeTest(catchEventTitle(doc.data())))
    .map((doc) => doc.data().organizerId as unknown));
  for (const doc of organizers.docs) {
    const {name, status} = doc.data();
    if (tests.organizerIds.has(doc.id) || status === "archived") continue;
    const reason: Suggestion["reason"] | null =
      readsLikeTest(String(name ?? "")) || readsLikeTest(doc.id) ?
        "named_as_test" : testEventHosts.has(doc.id) ? "test_event" : null;
    if (reason) {
      suggested.push({kind: "organizer", value: doc.id,
        label: String(name || doc.id).slice(0, 200), reason});
    }
  }
  const testAddresses = new Set(intents.docs
    .filter((doc) => isInternalTestLead(doc.data()))
    .map((doc) => inboxItemId("salesInboundIntent", doc.id)));
  for (const doc of items.docs) {
    const item = doc.data() as AdminInboxItemDocument;
    if (covered.has(doc.id)) continue;
    const reason: Suggestion["reason"] | null =
      readsLikeTest(item.title) || readsLikeTest(item.subtitle) ?
        "named_as_test" : testAddresses.has(doc.id) ? "test_address" : null;
    if (reason) {
      suggested.push({kind: "inboxItem", value: doc.id,
        label: item.title.slice(0, 200) || doc.id, reason});
    }
  }
  const result: ListResult = {
    generatedAt: now.toISOString(),
    marked: marks.docs.map((doc) => {
      const {recordId, kind, value, label, note, markedAt} =
        doc.data() as TestRecordDocument;
      return {recordId, kind, value, label, note, markedAt};
    }).sort((a, b) => b.markedAt.localeCompare(a.markedAt)),
    suggested: suggested.slice(0, 500),
  };
  if (!validateAdminListTestRecordsCallableResponse(result)) {
    throw new HttpsError("internal", "Test records could not be read.");
  }
  return result;
}

/**
 * The owner marks or unmarks one record. Nothing but the mark is written.
 * @param {TestRecordsDeps} deps Dependencies.
 * @return {CallableSpec} The callable.
 */
export function adminMarkTestRecordSpec(deps: TestRecordsDeps = defaultDeps):
  CallableSpec<MarkPayload, AdminContext, MarkResult> {
  return {
    name: "adminMarkTestRecord",
    policy: adminRoles(roles),
    input: validateAdminMarkTestRecordCallablePayload,
    handle: (context) => adminMarkTestRecordWork(context, deps),
  };
}

async function adminMarkTestRecordWork(
  {request, data, actor}: CallableContext<MarkPayload, AdminContext>,
  deps: TestRecordsDeps): Promise<MarkResult> {
  const db = deps.firestore();
  await deps.checkRateLimit(db, actor.uid, "adminMarkTestRecord",
    {maxRequests: 120, windowMs: 60 * 1000});
  const {kind} = data;
  // Shape only: numbers set aside for testing are often not real mobiles.
  const value = kind === "phone" ? data.value.replace(/[\s().-]/gu, "") :
    data.value.trim();
  if (kind === "phone" && !/^\+[1-9][0-9]{7,14}$/u.test(value)) {
    throw new HttpsError("invalid-argument",
      "Enter the full number with its country code.");
  }
  if (!value || value.includes("/")) {
    throw new HttpsError("invalid-argument", "That is not a record id.");
  }
  const recordId = testRecordId(kind, value);
  const ref = db.collection(TEST_RECORDS_COLLECTION).doc(recordId);
  const target = kind === "phone" ? null : db.collection(
    kind === "organizer" ? "organizers" : INBOX_ITEMS_COLLECTION).doc(value);
  const changed = await db.runTransaction(async (tx) => {
    const existing = await tx.get(ref);
    if (existing.exists === data.test) return false;
    const found = target ? (await tx.get(target)).data() : undefined;
    if (data.test && target && !found) {
      throw new HttpsError("not-found", "There is no such record.");
    }
    if (data.test) {
      const label = found?.[kind === "organizer" ? "name" : "title"];
      const mark: TestRecordDocument = {schemaVersion: 1, recordId, kind,
        value, label: String(label || value).slice(0, 200),
        note: data.note?.trim() || null, markedByUid: actor.uid,
        markedAt: deps.now().toISOString()};
      tx.create(ref, mark);
    } else {
      tx.delete(ref);
    }
    setAdminAuditLogInTransaction(tx, db, actor, {
      action: "adminMarkTestRecord", targetPath: ref.path, request,
      // The number stays out of the log; the record id names it.
      after: {kind, test: data.test, ...(kind === "phone" ? {} : {value})},
      note: data.note?.trim() || null,
      serverTimestamp: deps.serverTimestamp});
    return true;
  });
  return {recordId, kind, value, test: data.test, changed};
}

export const adminListTestRecords = callableWithLimits(
  {timeoutSeconds: 60, maxInstances: 5}, adminListTestRecordsSpec());
export const adminMarkTestRecord = callable(adminMarkTestRecordSpec());
