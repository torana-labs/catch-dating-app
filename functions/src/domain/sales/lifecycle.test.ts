import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {salesLifecycle} from "./lifecycle";

const at = (iso: string) => Timestamp.fromDate(new Date(iso));
const milestones = (patch: Record<string, unknown>) => ({milestones: {
  listedAt: null, claimRequestedAt: null, claimedAt: null,
  firstEventAt: null, firstPaidBookingAt: null, ...patch}});

test("the lifecycle is the furthest milestone the facts record", () => {
  assert.equal(salesLifecycle(undefined), null);
  assert.deepEqual(salesLifecycle(milestones({})),
    {stage: "listed", since: null});
  assert.deepEqual(salesLifecycle(milestones({
    listedAt: at("2026-11-01T00:00:00.000Z"),
    claimRequestedAt: at("2026-11-03T00:00:00.000Z")})),
  {stage: "claim_requested", since: "2026-11-03T00:00:00.000Z"});
  // A self-set-up organizer has no listing or request, only a claim.
  assert.deepEqual(salesLifecycle(milestones({
    claimedAt: at("2026-11-05T00:00:00.000Z")})),
  {stage: "claimed", since: "2026-11-05T00:00:00.000Z"});
  assert.deepEqual(salesLifecycle(milestones({
    claimedAt: at("2026-11-05T00:00:00.000Z"),
    firstEventAt: at("2026-11-20T00:00:00.000Z"),
    firstPaidBookingAt: at("2026-11-12T00:00:00.000Z")})),
  {stage: "paid_booking", since: "2026-11-12T00:00:00.000Z"});
});
