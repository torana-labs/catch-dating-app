import {strict as assert} from "node:assert";
import {describe, it} from "node:test";
import {CustomHostnameProviderError} from "./cloudflareSaas";
import {asUser, cnameTarget, domainWorld, hostname} from
  "./customDomainsTestFixtures";
import {suspendCustomDomain} from "./domainRegistry";
import {
  checkOrganizerDomainHandler, getOrganizerDomainHandler,
  removeOrganizerDomainHandler, requestOrganizerDomainHandler,
} from "./ownerDomains";

const organizerId = "organizer-1";

function owner(kit: ReturnType<typeof domainWorld>, uid = "owner-1") {
  const fence = () => ({organizerId, hostname,
    generation: kit.record()!.generation});
  return {
    get: () => getOrganizerDomainHandler(asUser(uid, {organizerId}), kit.deps),
    request: (name = "example-events.test") => requestOrganizerDomainHandler(
      asUser(uid, {organizerId, hostname: name}), kit.deps),
    check: () => checkOrganizerDomainHandler(asUser(uid, fence()), kit.deps),
    remove: () => removeOrganizerDomainHandler(asUser(uid, fence()), kit.deps),
  };
}

describe("an organizer's own web address", () => {
  it("goes from asked for to live, and names what is missing", async () => {
    const kit = domainWorld();
    const me = owner(kit);
    assert.deepEqual(await me.get(), {organizerId, role: "owner",
      canManage: true, manageBlockedReason: "none", domain: null});

    const asked = await me.request();
    assert.equal(asked.domain?.hostname, hostname);
    assert.equal(asked.domain?.status, "pendingDns");
    assert.ok(asked.domain?.dnsInstructions.some((item) =>
      item.type === "CNAME" && item.value === cnameTarget));
    // Asking again shows the same one instead of failing.
    assert.equal((await me.request()).domain?.generation, 1);

    assert.equal((await me.check()).domain?.problemCode, "dnsTxtMissing");
    kit.world.dns = "elsewhere";
    assert.equal((await me.check()).domain?.problemCode, "dnsCnameMismatch");

    kit.world.dns = "record";
    const started = await me.check();
    assert.equal(started.domain?.status, "provisioning");
    assert.equal(started.domain?.liveUrl, null);
    kit.world.provider = {status: "active", ssl: "pending_issuance",
      errors: ["CAA records block issuance"]};
    assert.equal((await me.check()).domain?.problemCode, "caaBlocked");
    kit.world.provider = {status: "active", ssl: "active", errors: []};
    const live = await me.check();
    assert.equal(live.domain?.status, "active");
    assert.equal(live.domain?.liveUrl, `https://${hostname}/`);

    const removed = await me.remove();
    assert.equal(removed.domain?.status, "removed");
    assert.equal((await me.get()).domain, null);
  });

  it("waits out a provider outage and stops on a refusal", async () => {
    const kit = domainWorld();
    const me = owner(kit);
    await me.request();
    kit.world.dns = "record";
    kit.world.providerFailure =
      new CustomHostnameProviderError("unavailable", "down");
    assert.equal((await me.check()).domain?.status, "verified");
    kit.world.providerFailure =
      new CustomHostnameProviderError("refused", "no");
    const failed = await me.check();
    assert.equal(failed.domain?.status, "failed");
    assert.equal(failed.domain?.problemCode, "providerError");
    // Checking again after a failure starts over by itself.
    kit.world.providerFailure = null;
    assert.equal((await me.check()).domain?.status, "provisioning");
  });

  it("is the owner's to change, and only for a claimed organizer",
    async () => {
      const kit = domainWorld();
      kit.changeOrganizer("organizer-1",
        {hostUserIds: ["owner-1", "host-1"]});
      const host = owner(kit, "host-1");
      const seen = await host.get();
      assert.equal(seen.role, "manager");
      assert.equal(seen.manageBlockedReason, "notOwner");
      await assert.rejects(host.request(), /Only the organizer's owner/u);
      await assert.rejects(owner(kit, "stranger").get(), /can access/u);
      kit.changeOrganizer("organizer-1",
        {ownership: {state: "programmatic", ownerUserId: null,
          primaryHostUserId: null, hostUserIds: [], claimedAt: null,
          claimedByUid: null}});
      await assert.rejects(owner(kit).request(), /Claim your organizer page/u);
    });

  it("explains every refusal in plain words", async () => {
    const kit = domainWorld();
    const me = owner(kit);
    await assert.rejects(me.request("not an address"), /like www/u);
    await me.request();
    await assert.rejects(me.request("other-events.test"),
      /already have a web address/u);
    await assert.rejects(requestOrganizerDomainHandler(asUser("owner-2",
      {organizerId: "organizer-2", hostname}), kit.deps),
    /Another organizer is already using/u);
    await assert.rejects(checkOrganizerDomainHandler(asUser("owner-1",
      {organizerId, hostname, generation: 9}), kit.deps), /changed since/u);
    await assert.rejects(checkOrganizerDomainHandler(asUser("owner-2",
      {organizerId: "organizer-2", hostname, generation: 1}), kit.deps),
    /changed since/u);
  });

  it("can't be removed and added again to escape a suspension", async () => {
    const kit = domainWorld();
    const me = owner(kit);
    await me.request();
    await suspendCustomDomain(kit.db, {fence: kit.record()!, byUid: "staff-1",
      reason: "Reported"}, kit.world.nowMillis);
    await assert.rejects(me.remove(), /paused this address/u);
    assert.equal((await me.check()).domain?.problemCode, "suspended");
  });

  it("switched off, shows and removes but starts nothing", async () => {
    const kit = domainWorld();
    const me = owner(kit);
    await me.request();
    kit.world.on = false;
    assert.equal((await me.get()).manageBlockedReason, "featureDisabled");
    await assert.rejects(me.check(), /aren't available yet/u);
    assert.equal((await me.remove()).domain?.status, "removed");
    await assert.rejects(me.request(), /aren't available yet/u);
  });
});
