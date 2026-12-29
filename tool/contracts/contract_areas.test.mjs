import assert from "node:assert/strict";
import {test} from "node:test";
import {contractAreas, functionNames} from "./contract_areas.mjs";

function run({schemas, sources = {}, writers = {}, exceptions = {}, files = {}}) {
  return contractAreas({
    schemas: new Map(Object.entries(schemas)),
    sources: new Map(Object.entries(sources)),
    writers: new Map(Object.entries(writers)),
    areas: ["bookings", "payments", "host", "platform"],
    contexts: new Set(["bookings", "payments"]),
    exceptions,
    readText: (file) => files[file] ?? null,
  });
}
const payload = "contracts/callables/hold_seat_payload.schema.json";
const inDomain = (area) => `functions/src/domain/${area}/seats.ts`;

test("a stored record belongs to the context that writes it", () => {
  const file = "contracts/firestore/seats.schema.json";
  const {areas} = run({
    schemas: {[file]: {"title": "SeatDocument", "x-firestore-path": "seats/{seatId}"}},
    sources: {[inDomain("payments")]: "const seat: SeatDocument = read();"},
    writers: {"seats/{}": "bookings"},
  });
  assert.equal(areas.get(file), "bookings");
});

test("a contract belongs to the context using it, before a surface that shows it", () => {
  const {areas, problems} = run({
    schemas: {[payload]: {title: "HoldSeatPayload"}},
    sources: {
      "functions/src/surfaces/host/a.ts": "type A = HoldSeatPayload;",
      "functions/src/surfaces/host/b.ts": "type B = HoldSeatPayload;",
      [inDomain("bookings")]: "validateHoldSeatPayload(data);",
    },
  });
  assert.equal(areas.get(payload), "bookings");
  assert.deepEqual(problems, []);
});

test("a contract no code names belongs with the function it is named after", () => {
  const {areas} = run({
    schemas: {[payload]: {title: "HoldSeatPayload"}},
    sources: {[inDomain("payments")]: "export const holdSeat = callable(spec);"},
  });
  assert.equal(areas.get(payload), "payments");
  assert.deepEqual(functionNames(payload, {"x-callables": ["keepSeat"]}), ["keepSeat", "holdSeat"]);
});

test("a shared part takes its users' area, and is shared when they differ", () => {
  const part = "contracts/shared/seat.schema.json";
  const other = "contracts/callables/pay_seat_payload.schema.json";
  const schemas = {
    [part]: {title: "Seat"},
    [payload]: {title: "HoldSeatPayload", properties: {seat: {$ref: "../shared/seat.schema.json#/definitions/id"}}},
    [other]: {title: "PaySeatPayload", properties: {seat: {$ref: "../shared/seat.schema.json"}}},
  };
  const uses = (area) => ({[inDomain("bookings")]: "HoldSeatPayload", [`functions/src/domain/${area}/pay.ts`]: "PaySeatPayload"});
  assert.equal(run({schemas, sources: uses("bookings")}).areas.get(part), "bookings");
  assert.equal(run({schemas, sources: uses("payments")}).areas.get(part), "shared");
});

test("a contract nothing uses fails until it is deleted or its reader is named", () => {
  const schemas = {[payload]: {title: "HoldSeatPayload"}};
  assert.match(run({schemas}).problems[0], /hold_seat_payload.*nothing uses it/u);

  const exceptions = {"contracts/callables/hold_*": {area: "bookings", readBy: "app/seat.dart"}};
  const named = run({schemas, exceptions, files: {"app/seat.dart": "HoldSeatPayload()"}});
  assert.equal(named.areas.get(payload), "bookings");
  assert.deepEqual(named.problems, []);
  assert.match(run({schemas, exceptions, files: {"app/seat.dart": ""}}).problems[0], /no longer reads it/u);
  assert.match(run({schemas, exceptions}).problems[0], /no longer reads it/u);
});

test("a hand-named line nobody needs any more fails", () => {
  const {problems} = run({
    schemas: {[payload]: {title: "HoldSeatPayload"}},
    sources: {[inDomain("bookings")]: "HoldSeatPayload"},
    exceptions: {[payload]: {area: "bookings", readBy: "app/seat.dart"}},
    files: {"app/seat.dart": "HoldSeatPayload()"},
  });
  assert.equal(problems.length, 1);
  assert.match(problems[0], /remove its line/u);
});
