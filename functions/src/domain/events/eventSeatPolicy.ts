import {createHash} from "crypto";
import {HttpsError} from "firebase-functions/v2/https";
import {isProgramEvent} from "../../platform/records/programEvents";

/**
 * One event's place inventory: its capacity and policy, from the event, and
 * how many places are taken or held. The events context creates it with the
 * event and changes its capacity; bookings moves the counts through
 * eventSeatLedgers.ts. Server-owned; no endpoint is registered here.
 */
export interface SeatLedger {
  eventId: string;
  /** Place limit; null while the host has set no capacity (no limit). */
  capacity: SeatCapacity;
  occupied: number;
  /** Missing means zero. Never include held seats in bookedCount. */
  checkoutHeld?: number;
  /** Policy-expiring holds, distinct from payment attempts. */
  temporaryHeld?: number;
  revision: number;
  capacityRevision: number;
  policyVersion: "legacy" | "v1" | "v2";
  policyHash: string;
  migrationRevision: number;
  state: "ready" | "unreconciled" | "revoked";
}

/**
 * A refused place. It is an HttpsError so that every caller, including one
 * that never thought about places, answers a refusal and not a crash.
 */
export class SeatAuthorityError extends HttpsError {
  constructor(readonly refusal: "invalid" | "conflict" | "unavailable",
    message: string) {
    super(refusal === "invalid" ? "invalid-argument" : "failed-precondition",
      message);
  }
}

/** A ledger's place limit. Null means the host has set no capacity yet, so
 * the event takes any number of places; a set limit is a positive integer. */
export type SeatCapacity = number | null;

/** Whether a stored capacity is a valid limit or the no-limit null. */
export function validSeatCapacity(value: unknown): value is SeatCapacity {
  return value === null ||
    typeof value === "number" && Number.isSafeInteger(value) && value >= 1;
}

/** Whether [places] fit within [capacity]; every count fits no limit. */
export function fitsSeatCapacity(capacity: SeatCapacity,
  places: number): boolean {
  return capacity === null || places <= capacity;
}

function nonnegative(value: unknown): value is number {
  return Number.isSafeInteger(value) && Number(value) >= 0;
}

/** Expired holds still consume capacity until atomically released. */
export function heldSeatCount(ledger: SeatLedger): number {
  const checkout = ledger.checkoutHeld === undefined ? 0 : ledger.checkoutHeld;
  const temporary = ledger.temporaryHeld === undefined ? 0 :
    ledger.temporaryHeld;
  const held = checkout + temporary;
  if (!nonnegative(checkout) || !nonnegative(temporary) ||
      !nonnegative(held) || !nonnegative(ledger.occupied) ||
      !Number.isSafeInteger(ledger.occupied + held) ||
      !fitsSeatCapacity(ledger.capacity, ledger.occupied + held)) {
    throw new SeatAuthorityError("unavailable",
      "Held seat inventory needs reconciliation.");
  }
  return held;
}

function object(value: unknown): value is Record<string, unknown> {
  return value !== null && typeof value === "object" &&
    !Array.isArray(value);
}

function canonical(value: unknown): unknown {
  if (Array.isArray(value)) return value.map(canonical);
  if (object(value)) {
    return Object.fromEntries(Object.keys(value).sort()
      .filter((key) => value[key] !== undefined)
      .map((key) => [key, canonical(value[key])]));
  }
  return value;
}

/** Source-owned policy projection for transactional seat reads.
 *
 * `capacity` is the event's `capacityLimit`, or null while none is set.
 * `policyHash` covers the capacity and the admission policy together;
 * `termsHash` covers the admission policy alone, so a capacity-only edit is
 * told apart from an admission policy change. `termsConfigured` is false
 * until the host sets a capacity or an admission policy: a new event's
 * ledger starts with no limit and no terms.
 */
export function deriveEventSeatPolicy(value: unknown): {
  organizerId: string;
  capacity: SeatCapacity;
  policyHash: string;
  termsHash: string;
  termsConfigured: boolean;
  policyVersion: SeatLedger["policyVersion"];
  status: "active" | "cancelled";
} {
  const capacity = object(value) ? value.capacityLimit ?? null : null;
  if (!object(value) || isProgramEvent(value) ||
      typeof value.organizerId !== "string" ||
      value.organizerId.length === 0 ||
      !validSeatCapacity(capacity) ||
      !["active", "cancelled"].includes(String(value.status))) {
    throw new SeatAuthorityError("unavailable",
      "Event capacity or revision is not configured.");
  }
  let policyVersion: SeatLedger["policyVersion"] = "legacy";
  let admissionPolicy: unknown = value.constraints ?? null;
  if (value.eventPolicy !== undefined && value.eventPolicy !== null) {
    const policy = value.eventPolicy;
    if (!object(policy) ||
        policy.version !== 1 && policy.version !== 2 ||
        !object(policy.admission) ||
        (policy.admission.capacityLimit ?? null) !== capacity) {
      throw new SeatAuthorityError("unavailable",
        "Event capacity policy is malformed or disagrees with the event.");
    }
    policyVersion = policy.version === 1 ? "v1" : "v2";
    admissionPolicy = policy.admission;
  }
  const policyHash = createHash("sha256").update(JSON.stringify(canonical({
    capacity, policyVersion, admissionPolicy,
  }))).digest("hex");
  const terms = object(admissionPolicy) ?
    {...admissionPolicy, capacityLimit: undefined} : admissionPolicy;
  const termsHash = createHash("sha256").update(JSON.stringify(canonical({
    policyVersion, admissionPolicy: terms,
  }))).digest("hex");
  return {organizerId: value.organizerId, capacity, policyHash, termsHash,
    termsConfigured: capacity !== null || admissionPolicy !== null,
    policyVersion, status: value.status as "active" | "cancelled"};
}
