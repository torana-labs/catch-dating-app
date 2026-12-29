import {strict as assert} from "node:assert";
import {describe, it} from "node:test";
import {FAILED_CHECKS_BEFORE_LAPSE} from "./advanceDomain";
import {CustomHostnameProviderError} from "./cloudflareSaas";
import {asUser, domainWorld, hostname} from "./customDomainsTestFixtures";
import {LAPSE_GRACE_MS, PENDING_LEASE_MS} from "./domainPolicy";
import {probeCustomDomain, suspendCustomDomain} from "./domainRegistry";
import {requestOrganizerDomainHandler} from "./ownerDomains";
import {reconcileCustomDomainsOnce} from "./reconcileDomains";

const hour = 60 * 60 * 1000;

async function liveKit() {
  const kit = domainWorld();
  await requestOrganizerDomainHandler(asUser("owner-1",
    {organizerId: "organizer-1", hostname}), kit.deps);
  const run = (laterMillis = hour) => {
    kit.world.nowMillis += laterMillis;
    return reconcileCustomDomainsOnce(kit.advance);
  };
  kit.world.dns = "record";
  kit.world.provider = {status: "active", ssl: "active", errors: []};
  await run();
  assert.equal(kit.record()?.status, "active");
  return {...kit, run};
}

describe("the scheduled web address check", () => {
  it("rechecks a live address hourly, not every run", async () => {
    const {run, record} = await liveKit();
    const checkedAt = record()!.lastCheckedAtMillis;
    assert.equal((await run(60_000)).checked, 0);
    assert.equal(record()!.lastCheckedAtMillis, checkedAt);
    assert.equal((await run()).checked, 1);
  });

  it("stops an address only after repeated failures, and brings it back",
    async () => {
      const {run, record, world} = await liveKit();
      world.dns = "elsewhere";
      for (let failed = 1; failed < FAILED_CHECKS_BEFORE_LAPSE; failed++) {
        await run();
        assert.equal(record()?.status, "active");
      }
      await run();
      assert.equal(record()?.status, "lapsed");
      world.dns = "record";
      await run();
      assert.equal(record()?.status, "active");
      assert.equal(record()?.consecutiveProbeFailures, 0);
    });

  it("removes an address after its grace, then the provider's entry",
    async () => {
      const {run, record, world} = await liveKit();
      world.dns = "none";
      for (let i = 0; i < FAILED_CHECKS_BEFORE_LAPSE; i++) await run();
      assert.equal(record()?.status, "lapsed");
      world.nowMillis += LAPSE_GRACE_MS;
      const summary = await run();
      assert.equal(record()?.status, "removed");
      assert.equal(summary.cleaned, 1);
      assert.deepEqual(world.removedAtProvider, ["provider-entry-1"]);
      assert.equal(record()?.providerHostnameId, null);
      assert.equal((await run()).cleaned, 0);
    });

  it("never blames the organizer for an outage of ours", async () => {
    const {run, record, world} = await liveKit();
    world.dns = "down";
    for (let i = 0; i < 5; i++) await run();
    world.dns = "record";
    world.providerFailure =
      new CustomHostnameProviderError("unavailable", "down");
    for (let i = 0; i < 5; i++) await run();
    assert.equal(record()?.status, "active");
    assert.equal(record()?.consecutiveProbeFailures, 0);
  });

  it("removes the address of an archived organizer", async () => {
    const {run, record, changeOrganizer} = await liveKit();
    changeOrganizer("organizer-1", {archived: true});
    assert.equal((await run()).removed, 1);
    assert.equal(record()?.status, "removed");
    assert.equal(record()?.history.at(-1)?.actor, "lifecycle");
  });

  it("leaves a suspended address to staff", async () => {
    const {run, record, changeOrganizer, db, world} = await liveKit();
    await suspendCustomDomain(db, {fence: record()!, byUid: "staff-1",
      reason: "Reported"}, world.nowMillis);
    changeOrganizer("organizer-1", {archived: true});
    await run();
    assert.equal(record()?.status, "suspended");
  });

  it("ends a wait nobody finished", async () => {
    const kit = domainWorld();
    await requestOrganizerDomainHandler(asUser("owner-1",
      {organizerId: "organizer-1", hostname}), kit.deps);
    kit.world.nowMillis += PENDING_LEASE_MS;
    await reconcileCustomDomainsOnce(kit.advance);
    assert.equal(kit.record()?.status, "expired");
  });
});

describe("reading DNS", () => {
  const code = (value: string) => Object.assign(new Error(value),
    {code: value});
  const none = async () => {
    throw code("ENODATA");
  };
  it("tells a missing record from a resolver that failed", async () => {
    const missing = await probeCustomDomain(hostname,
      {txt: none, cname: none, address: none});
    assert.deepEqual([missing?.txtValues, missing?.cnameTarget,
      missing?.hiddenByProxy], [[], null, false]);
    const proxied = await probeCustomDomain(hostname, {txt: none, cname: none,
      address: async () => ["192.0.2.1"]});
    assert.equal(proxied?.hiddenByProxy, true);
    assert.equal(await probeCustomDomain(hostname, {txt: async () => {
      throw code("ESERVFAIL");
    }, cname: none, address: none}), null);
  });
});
