import {createHash} from "node:crypto";
import {getAuth} from "firebase-admin/auth";
import type {TestRecordDocument} from "../generated/firestoreAdminTypes";

/**
 * Records staff marked as tests (testRecords, adminMarkTestRecord). Admin
 * counts and lists read this once and leave the marked records out; nothing
 * on the records themselves changes.
 */
export const TEST_RECORDS_COLLECTION = "testRecords";
export const TEST_RECORDS_LIMIT = 500;

export type TestRecordKind = TestRecordDocument["kind"];

export interface TestRecordSet {
  /** Marked organizers, and every organizer a marked phone's account owns. */
  organizerIds: ReadonlySet<string>;
  phones: ReadonlySet<string>;
  /** The accounts the marked phones sign in to. */
  uids: ReadonlySet<string>;
  inboxItemIds: ReadonlySet<string>;
}

export const NO_TEST_RECORDS: TestRecordSet = {organizerIds: new Set(),
  phones: new Set(), uids: new Set(), inboxItemIds: new Set()};

/** Finds the accounts phone numbers sign in to, as [phone, uid] pairs. */
export type AccountsByPhone =
  (phones: string[]) => Promise<Array<[string, string]>>;

export const authAccountsByPhone: AccountsByPhone = async (phones) => {
  const found: Array<[string, string]> = [];
  for (let index = 0; index < phones.length; index += 100) {
    const {users} = await getAuth().getUsers(phones.slice(index, index + 100)
      .map((phoneNumber) => ({phoneNumber})));
    for (const user of users) {
      if (user.phoneNumber) found.push([user.phoneNumber, user.uid]);
    }
  }
  return found;
};

/** One id per marked thing, so marking it twice is one record. */
export function testRecordId(kind: TestRecordKind, value: string): string {
  return createHash("sha256").update(JSON.stringify([kind, value]))
    .digest("hex");
}

/**
 * The organizers the given accounts own.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {string[]} uids Account ids.
 * @return {Promise<Array<[string, string]>>} [organizer id, owner] pairs.
 */
export async function organizersOwnedBy(db: FirebaseFirestore.Firestore,
  uids: string[]): Promise<Array<[string, string]>> {
  const pages: string[][] = [];
  for (let index = 0; index < uids.length; index += 30) {
    pages.push(uids.slice(index, index + 30));
  }
  const owned = await Promise.all(pages.map((page) =>
    db.collection("organizers").where("ownerUserId", "in", page)
      .select("ownerUserId").limit(1000).get()));
  return owned.flatMap((snapshot) => snapshot.docs.map((doc) =>
    [doc.id, String(doc.data().ownerUserId)] as [string, string]));
}

/**
 * Every record marked as a test. One small read when nothing is marked.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {AccountsByPhone} accountsByPhone Looks up a phone's account.
 * @return {Promise<TestRecordSet>} The marks, by kind.
 */
export async function loadTestRecords(db: FirebaseFirestore.Firestore,
  accountsByPhone: AccountsByPhone = authAccountsByPhone):
  Promise<TestRecordSet> {
  const snapshot = await db.collection(TEST_RECORDS_COLLECTION)
    .limit(TEST_RECORDS_LIMIT).get();
  if (!snapshot.docs.length) return NO_TEST_RECORDS;
  const marks = snapshot.docs.map((doc) => doc.data() as TestRecordDocument);
  const values = (kind: TestRecordKind) => marks
    .filter((mark) => mark.kind === kind).map((mark) => mark.value);
  const phones = values("phone");
  const uids = phones.length ?
    (await accountsByPhone(phones)).map(([, uid]) => uid) : [];
  const owned = uids.length ? await organizersOwnedBy(db, uids) : [];
  return {
    organizerIds: new Set([...values("organizer"),
      ...owned.map(([organizerId]) => organizerId)]),
    phones: new Set(phones),
    uids: new Set(uids),
    inboxItemIds: new Set(values("inboxItem")),
  };
}
