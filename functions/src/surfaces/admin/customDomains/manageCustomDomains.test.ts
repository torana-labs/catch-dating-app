import {strict as assert} from "node:assert";
import {describe, it} from "node:test";
import type {CallableRequest} from "firebase-functions/v2/https";
import {asUser, cnameTarget, domainWorld} from
  "../../../domain/organizers/customDomains/customDomainsTestFixtures";
import type {CustomDomainRecord} from
  "../../../domain/organizers/customDomains/domainPolicy";
import {getOrganizerDomainHandler} from
  "../../../domain/organizers/customDomains/ownerDomains";
import {reserveCustomDomain} from
  "../../../domain/organizers/customDomains/domainRegistry";
import {adminManageCustomDomainsHandler} from "./manageCustomDomains";

// The screening holds a name that asks for payments.
const held = "www.sunday-payments.test";

async function kit() {
  const {db, store, world, deps} = domainWorld();
  await reserveCustomDomain(db, {hostname: held, provider: "cloudflareSaas",
    expectedCname: cnameTarget, actor: {kind: "owner", uid: "owner-1"},
    target: {kind: "organizerPage", organizerId: "organizer-1"}},
  world.nowMillis);
  await reserveCustomDomain(db, {hostname: "www.other-events.test",
    provider: "cloudflareSaas", expectedCname: cnameTarget,
    actor: {kind: "owner", uid: "owner-2"},
    target: {kind: "organizerPage", organizerId: "organizer-2"}},
  world.nowMillis + 1);
  const call = (action: string, extra: Record<string, unknown> = {},
    claims: Record<string, unknown> = {support: true}) =>
    adminManageCustomDomainsHandler({data: {action, hostname: null,
      generation: null, note: null, ...extra},
    auth: {uid: "staff-1", token: claims}} as unknown as
      CallableRequest<unknown>, {db: () => db, now: () => world.nowMillis,
      serverTimestamp: () => "now" as never,
      checkRateLimit: async () => undefined});
  const record = () => store.get(`customDomains/${held}`) as
    unknown as CustomDomainRecord;
  const audits = () => store.children("adminAuditLogs").map(([, data]) => data);
  return {call, record, audits, deps};
}

describe("staff and organizers' web addresses", () => {
  it("lists what waits on staff first, with the organizer's name",
    async () => {
      const {call} = await kit();
      const {domains} = await call("list");
      assert.deepEqual(domains.map((item) => [item.hostname,
        item.organizerName, item.reviewState]), [
        [held, "Example Events", "held"],
        ["www.other-events.test", "Other Events", "none"]]);
      assert.ok(domains[0].reviewReason);
    });

  it("approves, suspends and lifts, each with an audit entry", async () => {
    const {call, record, audits, deps} = await kit();
    const target = {hostname: held, generation: 1};
    await call("approve", target);
    assert.equal(record().review.state, "approved");
    await assert.rejects(call("suspend", target), /Say why/u);
    const suspended = await call("suspend", {...target, note: "Reported"});
    assert.equal(suspended.domains.find((item) => item.hostname === held)
      ?.suspensionReason, "Reported");
    const owner = await getOrganizerDomainHandler(asUser("owner-1",
      {organizerId: "organizer-1"}), deps);
    // The owner learns that it is paused, never staff's words.
    assert.equal(owner.domain?.problemCode, "suspended");
    assert.doesNotMatch(JSON.stringify(owner), /Reported|staff-1/u);
    await call("unsuspend", {...target, note: "Sorted out"});
    assert.equal(record().status, "pendingDns");
    assert.deepEqual(audits().map((entry) => entry.action),
      Array(3).fill("adminManageCustomDomains"));
  });

  it("refuses a name that no page can use, and says so", async () => {
    const {call, audits} = await kit();
    // All fit the contract's pattern; none can hold a page.
    for (const hostname of ["aa.aa.aa", "www.example.localhost",
      "example.co.uk"]) {
      for (const action of ["approve", "suspend", "unsuspend"]) {
        await assert.rejects(call(action,
          {hostname, generation: 1, note: "Checked"}),
        {code: "invalid-argument", message: /can't be used for a page/u});
      }
    }
    assert.equal(audits().length, 0);
  });

  it("refuses a stale decision and anyone without the role", async () => {
    const {call, audits} = await kit();
    await assert.rejects(call("suspend",
      {hostname: held, generation: 2, note: "Late"}), /Reload the list/u);
    await assert.rejects(call("list", {}, {salesStaff: true}),
      {code: "permission-denied"});
    assert.equal(audits().length, 0);
  });
});
