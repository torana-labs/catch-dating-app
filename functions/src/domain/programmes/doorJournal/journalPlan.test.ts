import assert from "node:assert/strict";
import test from "node:test";
import {
  journalIdFor,
  planJournalWrite,
  type GuestJournalState,
  type JournalAttendanceStatus,
  type JournalExisting,
  type JournalRequest,
} from "./journalPlan";

const SCOPE = {kind: "program" as const, id: "program-1"};

function request(partial?: Partial<JournalRequest>): JournalRequest {
  return {
    scope: SCOPE,
    functionId: "fn-1",
    guestId: "guest-1",
    actorUid: "staff-1",
    action: "checkIn",
    occurredAtMillis: 1_000,
    deviceId: null,
    partySize: null,
    note: null,
    ...partial,
  };
}

function state(
  attendanceStatus: JournalAttendanceStatus,
  partial?: Partial<GuestJournalState>,
): GuestJournalState {
  return {attendanceStatus, partySize: null, lastJournalId: null,
    ...partial};
}

function existing(partial?: Partial<JournalExisting>): JournalExisting {
  return {
    guest: state("expected"),
    checkInEnabled: true,
    journalIds: new Set<string>(),
    ...partial,
  };
}

test("journalIdFor is deterministic and field-sensitive", () => {
  const req = request();
  const id = journalIdFor(req);
  assert.match(id, /^[0-9a-f]{64}$/);
  // Same input always hashes to the same id — retries collapse.
  assert.equal(journalIdFor({...req}), id);
  // Any hashed field change produces a different id.
  assert.notEqual(
    journalIdFor({...req, occurredAtMillis: 1_001}), id);
  assert.notEqual(journalIdFor({...req, action: "markNoShow"}), id);
  assert.notEqual(journalIdFor({...req, actorUid: "staff-2"}), id);
  assert.notEqual(
    journalIdFor({...req, scope: {kind: "event", id: "event-1"}}), id);
  assert.notEqual(journalIdFor({...req, functionId: "fn-2"}), id);
  assert.notEqual(journalIdFor({...req, guestId: "guest-2"}), id);
});

test("checkIn appends for an expected guest on an enabled function", () => {
  const req = request();
  const plan = planJournalWrite(existing(), req);
  assert.equal(plan.kind, "append");
  if (plan.kind !== "append") return;
  assert.equal(plan.entry.journalId, journalIdFor(req));
  assert.equal(plan.entry.action, "checkIn");
  assert.equal(plan.entry.guestId, "guest-1");
});

test("checkIn appends for a noShow guest — a late arrival clears it", () => {
  const plan = planJournalWrite(
    existing({guest: state("noShow")}), request());
  assert.equal(plan.kind, "append");
});

test("checkIn rejects a guest who is already checked in", () => {
  assert.deepEqual(
    planJournalWrite(existing({guest: state("checkedIn")}), request()),
    {kind: "reject", reason: "alreadyCheckedIn"});
});

test("checkIn rejects when the function disables check-in", () => {
  assert.deepEqual(
    planJournalWrite(existing({checkInEnabled: false}), request()),
    {kind: "reject", reason: "functionCheckInDisabled"});
});

test("checkIn rejects an unlisted guest — that path is walkInCreate", () => {
  assert.deepEqual(
    planJournalWrite(existing({guest: null}), request()),
    {kind: "reject", reason: "invalidTransition"});
});

test("undoCheckIn requires a checked-in guest", () => {
  assert.deepEqual(
    planJournalWrite(existing(), request({action: "undoCheckIn"})),
    {kind: "reject", reason: "notCheckedIn"});
  assert.deepEqual(
    planJournalWrite(existing({guest: state("noShow")}),
      request({action: "undoCheckIn"})),
    {kind: "reject", reason: "notCheckedIn"});
  assert.deepEqual(
    planJournalWrite(existing({guest: null}),
      request({action: "undoCheckIn"})),
    {kind: "reject", reason: "notCheckedIn"});
  const plan = planJournalWrite(
    existing({guest: state("checkedIn")}),
    request({action: "undoCheckIn"}));
  assert.equal(plan.kind, "append");
});

test("markNoShow appends for expected but never for checkedIn", () => {
  assert.equal(
    planJournalWrite(existing(), request({action: "markNoShow"})).kind,
    "append");
  // A checked-in guest cannot be a no-show — undo first.
  assert.deepEqual(
    planJournalWrite(existing({guest: state("checkedIn")}),
      request({action: "markNoShow"})),
    {kind: "reject", reason: "invalidTransition"});
  assert.deepEqual(
    planJournalWrite(existing({guest: null}),
      request({action: "markNoShow"})),
    {kind: "reject", reason: "invalidTransition"});
});

test("walkInCreate always appends, listed or not", () => {
  assert.equal(
    planJournalWrite(existing({guest: null}),
      request({action: "walkInCreate"})).kind,
    "append");
  assert.equal(
    planJournalWrite(existing({guest: state("checkedIn")}),
      request({action: "walkInCreate"})).kind,
    "append");
  // A walk-in may carry its initial party size.
  assert.equal(
    planJournalWrite(existing({guest: null}),
      request({action: "walkInCreate", partySize: 4})).kind,
    "append");
});

test("partySizeAdjust requires expected or checkedIn", () => {
  const adjust = request({action: "partySizeAdjust", partySize: 3});
  assert.equal(planJournalWrite(existing(), adjust).kind, "append");
  assert.equal(
    planJournalWrite(existing({guest: state("checkedIn")}), adjust).kind,
    "append");
  // A no-show has no attending party to resize.
  assert.deepEqual(
    planJournalWrite(existing({guest: state("noShow")}), adjust),
    {kind: "reject", reason: "invalidTransition"});
  assert.deepEqual(
    planJournalWrite(existing({guest: null}), adjust),
    {kind: "reject", reason: "invalidTransition"});
});

test("a retried request collapses to duplicateJournalId", () => {
  const req = request();
  const first = planJournalWrite(existing(), req);
  assert.equal(first.kind, "append");
  if (first.kind !== "append") return;
  // The retry sees the appended id — and the duplicate reason wins
  // even though the guest has since checked in.
  const replay = planJournalWrite(
    existing({
      guest: state("checkedIn", {lastJournalId: first.entry.journalId}),
      journalIds: new Set([first.entry.journalId]),
    }),
    req);
  assert.deepEqual(replay, {kind: "reject", reason: "duplicateJournalId"});
});

test("programmer-level bad inputs throw RangeError", () => {
  assert.throws(
    () => journalIdFor(request({occurredAtMillis: 0})), RangeError);
  assert.throws(
    () => journalIdFor(request({guestId: ""})), RangeError);
  assert.throws(
    () => planJournalWrite(existing(),
      request({action: "partySizeAdjust"})), RangeError);
  assert.throws(
    () => planJournalWrite(existing(), request({partySize: 2})),
    RangeError);
  assert.throws(
    () => planJournalWrite(existing(),
      request({partySize: 99, action: "walkInCreate"})), RangeError);
});
