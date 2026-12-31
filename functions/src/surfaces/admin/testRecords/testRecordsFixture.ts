import type {CallableRequest} from "firebase-functions/v2/https";
import {FakeFirestore} from "../../../platform/testing/fakeFirestore";
import {testRecordId, type TestRecordKind} from
  "../../../platform/records/testRecords";

export const now = new Date("2026-12-31T10:00:00.000Z");
export const testPhone = "+919000000099";

/** The shared dependencies the Admin reads in these tests take. */
export function adminDeps(db: FakeFirestore,
  accounts: Record<string, string> = {}) {
  return {
    firestore: () => db as unknown as FirebaseFirestore.Firestore,
    now: () => now,
    serverTimestamp: () => "SERVER_TIME" as never,
    checkRateLimit: (async () => undefined) as never,
    accountsByPhone: async (phones: string[]) => phones.flatMap((phone) =>
      accounts[phone] ? [[phone, accounts[phone]] as [string, string]] : []),
  };
}

export function ownerRequest(data: unknown): CallableRequest<unknown> {
  return {data, auth: {uid: "owner-1", token: {adminOwner: true}},
    rawRequest: {headers: {}}} as unknown as CallableRequest<unknown>;
}

/** A stored mark, as [path, document]. */
export function mark(kind: TestRecordKind, value: string):
  [string, Record<string, unknown>] {
  const recordId = testRecordId(kind, value);
  return [`testRecords/${recordId}`, {schemaVersion: 1, recordId, kind, value,
    label: value, note: null, markedByUid: "owner-1",
    markedAt: "2026-12-30T10:00:00.000Z"}];
}

/** The payload that marks a record, or takes its mark off. */
export function marking(kind: TestRecordKind, value: string, marked = true) {
  return {kind, value, test: marked};
}
