// Server-side decision logic for the durable door check-in journal.
// The journal is the append-only record that door staff (function
// check-in) and dispatch ops write to; clients never own attendance
// truth, they only submit requests the server plans against this
// module. Field names mirror the W0 program contracts —
// programFunctionGuests.attendanceStatus ("expected"|"checkedIn"|
// "noShow"), programFunctionGuests.partySize (1..20, null reads as 1),
// and ProgramFunction.checkInEnabled / expectedCount / checkedInCount
// (shared/programEvents) — without importing generated contract code.
import {createHash} from "node:crypto";

// Document ids in this codebase are bounded well under this ceiling.
const MAX_ID_LENGTH = 180;
// programFunctionGuests.partySize contract bound; null reads as 1.
const MAX_PARTY_SIZE = 20;
// Journal notes mirror the 500-char bound on guest response notes.
const MAX_NOTE_LENGTH = 500;

export type JournalScopeKind = "event" | "program";

export interface JournalScope {
  kind: JournalScopeKind;
  id: string;
}

export type JournalAction =
  "checkIn" | "undoCheckIn" | "markNoShow" | "walkInCreate" |
  "partySizeAdjust";

// Mirrors programFunctionGuests.attendanceStatus.
export type JournalAttendanceStatus = "expected" | "checkedIn" | "noShow";

export interface JournalEntry {
  // Deterministic idempotency key from journalIdFor; retries collapse.
  journalId: string;
  scope: JournalScope;
  // Null for program-level entries that name no single function.
  functionId: string | null;
  guestId: string;
  actorUid: string;
  action: JournalAction;
  occurredAtMillis: number;
  deviceId: string | null;
  // New attending party size for partySizeAdjust, initial size for
  // walkInCreate; null on every other action. Bounds mirror the
  // contract (integer 1..20).
  partySize: number | null;
  note: string | null;
}

// A requested journal append. journalId is always derived, never
// supplied, so callers cannot mint conflicting idempotency keys.
export type JournalRequest = Omit<JournalEntry, "journalId">;

// The fields journalIdFor hashes into the idempotency key.
export type JournalIdInput = Pick<JournalRequest,
  "scope" | "functionId" | "guestId" | "action" | "occurredAtMillis" |
  "actorUid">;

// One guest's current state, as planJournalWrite reads it.
export interface GuestJournalState {
  attendanceStatus: JournalAttendanceStatus;
  // Null reads as 1, mirroring the contract.
  partySize: number | null;
  // Journal id of the most recent entry that touched this guest; null
  // on a caller-synthesized state for a listed guest with no entries.
  lastJournalId: string | null;
}

// The current state planJournalWrite decides against.
export interface JournalExisting {
  // Projected state for the target (functionId, guestId), or null when
  // the guest is not on the list and has no entries — only
  // walkInCreate may write an unlisted guest. Callers synthesize
  // {attendanceStatus: "expected", partySize: <doc>, lastJournalId:
  // null} for listed guests that have no journal entries yet.
  guest: GuestJournalState | null;
  // ProgramFunction.checkInEnabled for the target function.
  checkInEnabled: boolean;
  // Journal ids already appended in this scope; a request that hashes
  // to a known id is a retry and rejects as a duplicate.
  journalIds: ReadonlySet<string>;
}

export type JournalRejectReason =
  "alreadyCheckedIn" | "notCheckedIn" | "functionCheckInDisabled" |
  "duplicateJournalId" | "invalidTransition";

export type JournalPlan = {
  kind: "append";
  entry: JournalEntry;
} | {
  kind: "reject";
  reason: JournalRejectReason;
};

// Deterministic journal id: a fixed-order serialization of the fields
// that identify one logical door action, hashed with sha256. Two
// requests that serialize identically are the same logical action, so
// device retries collapse to one appended entry.
export function journalIdFor(input: JournalIdInput): string {
  requireScope(input.scope);
  requireNullableId(input.functionId, "functionId");
  requireId(input.guestId, "guestId");
  requireAction(input.action);
  requireMillis(input.occurredAtMillis, "occurredAtMillis");
  requireId(input.actorUid, "actorUid");
  const serialized = JSON.stringify([
    input.scope.kind,
    input.scope.id,
    input.functionId,
    input.guestId,
    input.action,
    input.occurredAtMillis,
    input.actorUid,
  ]);
  return createHash("sha256").update(serialized, "utf8").digest("hex");
}

// Decide whether a requested door action may append to the journal.
// Pure: the same projected state and request always yield the same
// plan, and a replayed request always yields duplicateJournalId.
export function planJournalWrite(
  existing: JournalExisting,
  requested: JournalRequest,
): JournalPlan {
  requireExisting(existing);
  requireRequest(requested);
  const journalId = journalIdFor(requested);
  // The idempotency key dominates every other rule: a retried request
  // collapses to a reject instead of a second entry, no matter how the
  // projected state has moved since the first attempt.
  if (existing.journalIds.has(journalId)) {
    return {kind: "reject", reason: "duplicateJournalId"};
  }
  const status = existing.guest?.attendanceStatus ?? null;
  const reason = rejectionFor(requested.action, status, existing);
  if (reason !== null) return {kind: "reject", reason};
  return {kind: "append", entry: {...requested, journalId}};
}

// The per-action transition rules. status is the projected
// attendanceStatus, or null for a guest that is neither listed nor
// journaled.
function rejectionFor(
  action: JournalAction,
  status: JournalAttendanceStatus | null,
  existing: JournalExisting,
): JournalRejectReason | null {
  switch (action) {
  case "checkIn":
    // The function-level kill switch dominates guest state.
    if (!existing.checkInEnabled) return "functionCheckInDisabled";
    // checkIn serves listed guests; an unlisted arrival is a
    // walkInCreate, never a bare checkIn.
    if (status === null) return "invalidTransition";
    if (status === "checkedIn") return "alreadyCheckedIn";
    // expected and noShow may both check in — a late arrival clears
    // the no-show mark.
    return null;
  case "undoCheckIn":
    return status === "checkedIn" ? null : "notCheckedIn";
  case "markNoShow":
    // A checked-in guest cannot be a no-show — the edge itself is
    // invalid and the check-in must be undone first. An unlisted
    // guest has no attendance to mark.
    if (status === null || status === "checkedIn") {
      return "invalidTransition";
    }
    return null;
  case "walkInCreate":
    // Always appends — even a re-creation is a fact worth keeping.
    return null;
  case "partySizeAdjust":
    // Only a guest who is expected or already in may resize.
    if (status !== "expected" && status !== "checkedIn") {
      return "invalidTransition";
    }
    return null;
  }
}

function requireExisting(existing: JournalExisting): void {
  if (typeof existing.checkInEnabled !== "boolean") {
    throw new RangeError("checkInEnabled must be a boolean.");
  }
  if (typeof existing.journalIds?.has !== "function") {
    throw new RangeError(
      "journalIds must be a ReadonlySet of journal ids.");
  }
  const guest = existing.guest ?? null;
  if (guest !== null) {
    requireAttendanceStatus(guest.attendanceStatus);
    requireNullablePartySize(guest.partySize);
    if (guest.lastJournalId !== null) {
      requireId(guest.lastJournalId, "lastJournalId");
    }
  }
}

function requireRequest(requested: JournalRequest): void {
  requireScope(requested.scope);
  requireNullableId(requested.functionId, "functionId");
  requireId(requested.guestId, "guestId");
  requireId(requested.actorUid, "actorUid");
  requireAction(requested.action);
  requireMillis(requested.occurredAtMillis, "occurredAtMillis");
  requireNullableId(requested.deviceId, "deviceId");
  requireNullableNote(requested.note);
  if (requested.action === "partySizeAdjust") {
    requirePartySize(requested.partySize);
  } else if (requested.action === "walkInCreate") {
    requireNullablePartySize(requested.partySize);
  } else if (requested.partySize !== null) {
    throw new RangeError(
      "partySize rides only on partySizeAdjust and walkInCreate entries.");
  }
}

function requireScope(scope: JournalScope): void {
  if (scope.kind !== "event" && scope.kind !== "program") {
    throw new RangeError("scope.kind must be \"event\" or \"program\".");
  }
  requireId(scope.id, "scope.id");
}

function requireAction(action: JournalAction): void {
  switch (action) {
  case "checkIn":
  case "undoCheckIn":
  case "markNoShow":
  case "walkInCreate":
  case "partySizeAdjust":
    return;
  }
  throw new RangeError(`Unknown journal action: ${String(action)}.`);
}

function requireAttendanceStatus(
  status: JournalAttendanceStatus,
): void {
  if (status !== "expected" && status !== "checkedIn" &&
      status !== "noShow") {
    throw new RangeError(
      "attendanceStatus must be \"expected\", \"checkedIn\" or \"noShow\".");
  }
}

function requireId(value: string, label: string): void {
  if (typeof value !== "string" ||
      value.length < 1 || value.length > MAX_ID_LENGTH) {
    throw new RangeError(
      `${label} must be a string of 1..${MAX_ID_LENGTH} characters.`);
  }
}

function requireNullableId(value: string | null, label: string): void {
  if (value !== null) requireId(value, label);
}

function requireMillis(value: number, label: string): void {
  if (!Number.isSafeInteger(value) || value < 1) {
    throw new RangeError(
      `${label} must be a positive safe integer of milliseconds.`);
  }
}

function requireNullablePartySize(value: number | null): void {
  if (value !== null) requirePartySizeValue(value);
}

function requirePartySize(value: number | null): void {
  if (value === null) {
    throw new RangeError(
      "partySizeAdjust entries must carry a partySize.");
  }
  requirePartySizeValue(value);
}

function requirePartySizeValue(value: number): void {
  if (!Number.isSafeInteger(value) ||
      value < 1 || value > MAX_PARTY_SIZE) {
    throw new RangeError(
      `partySize must be an integer of 1..${MAX_PARTY_SIZE}.`);
  }
}

function requireNullableNote(note: string | null): void {
  if (note !== null &&
      (typeof note !== "string" || note.length > MAX_NOTE_LENGTH)) {
    throw new RangeError(
      `note must be null or a string of 0..${MAX_NOTE_LENGTH} characters.`);
  }
}
