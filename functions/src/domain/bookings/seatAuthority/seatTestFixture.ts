import {seededRecord} from "../../../platform/testing/storedRecord";
import assert from "node:assert/strict";
import {createHash} from "node:crypto";
import {FieldValue, Timestamp} from "firebase-admin/firestore";
import {publishedEventSetup} from
  "../../events/testing/eventSetupFixture";
import {deriveEventSeatPolicy} from "../../events/eventSeatPolicy";
import {seatIdentityAliasId, seatIdentityValueHash} from
  "../seatIdentityAuthority";
import {applySeatPlan, CanonicalSeatIdentity, prepareSeatCommand, SeatCommand,
  SeatTransaction} from "./seatAuthority";

// One organizer, one manager, one two-place event and its seat ledger, in a
// store with Firestore's read-before-write rule. Tests of every way into a
// seat (website checkout, form admission, offers) start from it.

export type Row = Record<string, unknown>;
export const org = "org1";
export const eventId = "event1";
export const actorUid = "manager1";
export const ts = (millis: number) => Timestamp.fromMillis(millis);
export const hash = (...parts: string[]) => createHash("sha256")
  .update(parts.join("\u001f")).digest("hex");

/** Plans one seat command and applies it in the same transaction. */
export async function applySeatCommand<Subject>(params: {
  tx: SeatTransaction;
  command: SeatCommand<Subject>;
  resolveIdentity: (subject: Subject) => Promise<CanonicalSeatIdentity>;
}) {
  return applySeatPlan(params.tx, await prepareSeatCommand(params));
}

export class Store {
  rows = new Map<string, Row>();
  failNextCommit = false;
  updateTimes = new Map<string, Timestamp>();
  timeline: string[] = [];
  writes: string[] = [];
  collection(name: string) {
    const query = (filters: Array<[string, string, unknown]>,
      order?: [string, string]) => ({
      collection: name, filters,
      where: (field: string, op: string, value: unknown) =>
        query([...filters, [field, op, value]], order),
      orderBy: (field: string, direction: string) => query(filters, [field,
        direction]),
      limit: (count: number) => ({collection: name, filters, count, order}),
    });
    return {doc: (id: string) => ({path: `${name}/${id}`, id,
      firestore: this,
      collection: (child: string) =>
        this.collection(`${name}/${id}/${child}`)}),
    where: (field: string, op: string, value: unknown) =>
      query([[field, op, value]])};
  }
  runTransaction<T>(callback: (tx: FirebaseFirestore.Transaction) =>
    Promise<T>): Promise<T> {
    const pending: Array<() => void> = [];
    let startedWrite = false;
    const stage = (kind: "create" | "set" | "update" | "merge",
      ref: {path: string}, value: Row) => {
      startedWrite = true;
      this.timeline.push(`write:${ref.path}`);
      pending.push(() => {
        if (kind === "create") assert.equal(this.rows.has(ref.path), false);
        if (kind === "update") assert.equal(this.rows.has(ref.path), true);
        // Like Firestore, server timestamps resolve when the write commits.
        const resolved = resolveWrites(value,
          this.rows.get(ref.path)) as Row;
        this.rows.set(ref.path, kind === "update" || kind === "merge" ?
          {...this.rows.get(ref.path), ...resolved} : resolved);
        this.writes.push(ref.path);
      });
    };
    const tx = {
      get: async (ref: {path?: string; collection?: string;
        filters?: Array<[string, string, unknown]>; count?: number;
          order?: [string, string]}) => {
        assert.equal(startedWrite, false, "no Firestore read after write");
        if (ref.collection && ref.filters) {
          this.timeline.push(`query:${ref.collection}`);
          const docs = [...this.rows].filter(([path, row]) =>
            path.startsWith(`${ref.collection}/`) &&
            ref.filters!.every(([field, op, value]) => op === "in" ?
              (value as unknown[]).includes(row[field]) : row[field] === value))
            .sort(([, a], [, b]) => {
              if (!ref.order) return 0;
              const [field, direction] = ref.order;
              const value = (row: Row) => row[field] instanceof Timestamp ?
                (row[field] as Timestamp).toMillis() : Number(row[field] ?? 0);
              return (value(a) - value(b)) * (direction === "desc" ? -1 : 1);
            })
            .slice(0, ref.count).map(([path, row]) => ({
              id: path.split("/").at(-1), data: () => row}));
          return {docs, size: docs.length, empty: docs.length === 0};
        }
        assert.ok(ref.path);
        this.timeline.push(`read:${ref.path}`);
        const value = this.rows.get(ref.path);
        return {exists: value !== undefined, data: () => value,
          updateTime: this.updateTimes.get(ref.path)};
      },
      create: (ref: {path: string}, value: Row) =>
        stage("create", ref, value),
      set: (ref: {path: string}, value: Row, options?: {merge?: boolean}) =>
        stage(options?.merge ? "merge" : "set", ref, value),
      update: (ref: {path: string}, value: Row) =>
        stage("update", ref, value),
    } as unknown as FirebaseFirestore.Transaction;
    return callback(tx).then((result) => {
      if (this.failNextCommit) {
        this.failNextCommit = false;
        throw new Error("Interrupted commit");
      }
      pending.forEach((apply) => apply());
      return result;
    });
  }
  db() {
    return this as unknown as FirebaseFirestore.Firestore;
  }
  put(path: string, value: Row) {
    this.rows.set(path, seededRecord(path, value));
  }
  get(path: string): Row | undefined {
    return this.rows.get(path);
  }
  alias(kind: "uid" | "phone" | "attendee" | "external" |
    "contactOrigin" | "contact", value: string, canonicalKey: string) {
    this.put(`eventSeatIdentityAliases/${seatIdentityAliasId(
      eventId, kind, value)}`, {eventId, organizerId: org, kind,
      valueHash: seatIdentityValueHash(kind, value), canonicalKey,
      identityRevision: 1, migrationRevision: 1, state: "ready"});
  }
}

/** A store holding the organizer, its manager, the event and its ledger. */
export function seatFixtureStore(): Store {
  const store = new Store();
  const event = seededRecord(`events/${eventId}`, {...publishedEventSetup(),
    organizerId: org, status: "active", startTime: ts(5_000_000),
    capacityLimit: 2, bookedCount: 0,
    eventPolicy: {version: 2, admission: {capacityLimit: 2}}});
  const policy = deriveEventSeatPolicy(event);
  store.put(`organizers/${org}`, {ownerUserId: actorUid,
    hostUserId: actorUid, hostUserIds: [actorUid], hostProfiles: [],
    archived: false, status: "active"});
  store.put(`users/${actorUid}`, {deleted: false, deletedAt: null});
  store.put(`events/${eventId}`, event);
  store.put(`eventSeatLedgers/${eventId}`, {eventId, capacity: 2,
    occupied: 0, revision: 3, capacityRevision: 1,
    policyVersion: policy.policyVersion, policyHash: policy.policyHash,
    migrationRevision: 1, state: "ready"});
  return store;
}

const SERVER_TIMESTAMP = FieldValue.serverTimestamp();

/**
 * Replaces server-timestamp sentinels, at any depth, with a commit time.
 * @param {unknown} value Written value.
 * @return {unknown} Value as Firestore stores it.
 */
function resolveWrites(value: unknown, before?: unknown): unknown {
  if (value instanceof FieldValue) {
    const {operand} = value as {operand?: unknown};
    if (typeof operand === "number") {
      return (typeof before === "number" ? before : 0) + operand;
    }
    return value.isEqual(SERVER_TIMESTAMP) ? Timestamp.now() : value;
  }
  if (Array.isArray(value)) return value.map((item) => resolveWrites(item));
  if (value && typeof value === "object" &&
      Object.getPrototypeOf(value) === Object.prototype) {
    return Object.fromEntries(Object.entries(value).map(([key, item]) =>
      [key, resolveWrites(item, (before as Row | undefined)?.[key])]));
  }
  return value;
}
