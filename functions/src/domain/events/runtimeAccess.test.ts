import assert from "node:assert/strict";
import test from "node:test";
import {eventRuntimeAccess, publishedRuntimeAccessPatch} from
  "./runtimeAccess";

test("a page that is off has no public id", () => {
  assert.deepEqual(eventRuntimeAccess({enabled: false, walkInPolicy: "deny"}),
    {enabled: false, publicRuntimeId: null, walkInPolicy: "deny",
      termsVersion: "event-runtime-v1"});
});

test("a first publish turns the page on and a saved choice is kept", () => {
  const patch = publishedRuntimeAccessPatch({});
  assert.equal(patch.runtimeAccess!.enabled, true);
  assert.equal(patch.runtimeAccess!.walkInPolicy, "deny");
  const off = eventRuntimeAccess({enabled: false, walkInPolicy: "deny"});
  assert.deepEqual(publishedRuntimeAccessPatch({runtimeAccess: off}), {});
});

test("an event ticketed elsewhere lets the host admit walk-ins", () => {
  const patch = publishedRuntimeAccessPatch({externalBooking: {} as never});
  assert.equal(patch.runtimeAccess!.walkInPolicy, "hostApproval");
});
