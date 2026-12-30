import assert from "node:assert/strict";
import test from "node:test";
import * as admin from "firebase-admin";
import {CampaignDeliveryWorker} from "./campaignDeliveryWorker";
import {dispatchDueOrganizerCampaigns} from "./organizerCampaignDispatcher";
import {FakeFirestore, type FakeData} from "../../platform/testing/programFirestore";
import {readProgramGuestPhone} from "../programmes/campaignAudience";

const T0 = 1_800_000_000_000;
const PASS_MILLIS = 5 * 60 * 1000;

function stamp(millis: number) {
  return admin.firestore.Timestamp.fromMillis(millis);
}

/** A blocked campaign as finishDispatch leaves it: no lease, old updatedAt. */
function blockedCampaign(updatedAtMillis: number): FakeData {
  return {
    organizerId: "org-1",
    status: "blocked",
    templateVariables: {},
    scheduledAt: null,
    revision: 3,
    leaseOwner: null,
    leaseExpiresAt: null,
    dispatchedAt: stamp(T0 - 60 * 60 * 1000),
    completedAt: null,
    updatedAt: stamp(updatedAtMillis),
  };
}

function recipient(campaignId: string, status: string, extra: FakeData = {}) {
  return {campaignId, organizerId: "org-1", status, ...extra};
}

/**
 * A row the worker keeps withholding: still `sending` behind a live lease,
 * so every pass leaves it alone and the campaign stays blocked.
 */
function withheldRow(campaignId: string): FakeData {
  return recipient(campaignId, "sending", {
    leaseExpiresAt: stamp(T0 + 365 * 24 * 60 * 60 * 1000),
  });
}

function schedulerDeps(db: FakeFirestore, clock: {millis: number}) {
  return {
    firestore: () => db as unknown as FirebaseFirestore.Firestore,
    checkRateLimit: async () => undefined,
    tokenStore: {accessBound: async () => "test-token"} as never,
    readProgramGuestPhone,
    provider: () => ({
      sendTemplate: async () => {
        throw new Error("No row in these fixtures may reach the provider.");
      },
    }) as never,
    now: () => stamp(clock.millis),
  };
}

function campaign(db: FakeFirestore, id: string): FakeData {
  return db.getDoc(`organizerCampaigns/${id}`)!;
}

test("drained blocked campaigns settle so an eleventh is reached", async () => {
  const seed: Record<string, FakeData> = {};
  // Ten blocked campaigns whose rows all reached a terminal status after
  // their last pass. They are older and sort first, so before the fix they
  // filled every blocked slot on every pass.
  for (let i = 0; i < 10; i++) {
    const id = `blocked-${String(i).padStart(2, "0")}`;
    seed[`organizerCampaigns/${id}`] = blockedCampaign(T0 - 60_000 + i);
    seed[`organizerCampaignRecipients/${id}-r1`] =
      recipient(id, i === 0 ? "failed" : "delivered");
  }
  seed["organizerCampaigns/blocked-10"] = blockedCampaign(T0 - 1_000);
  seed["organizerCampaignRecipients/blocked-10-r1"] =
    withheldRow("blocked-10");
  const db = new FakeFirestore(seed);
  const clock = {millis: T0};

  await dispatchDueOrganizerCampaigns(schedulerDeps(db, clock));

  assert.equal(campaign(db, "blocked-00").status, "partiallyFailed");
  for (let i = 1; i < 10; i++) {
    const settled = campaign(db, `blocked-0${i}`);
    assert.equal(settled.status, "completed");
    assert.equal(timestampOf(settled.completedAt), T0);
  }
  assert.equal(campaign(db, "blocked-10").revision, 3,
    "the eleventh waits one pass behind the ten older campaigns");

  clock.millis += PASS_MILLIS;
  await dispatchDueOrganizerCampaigns(schedulerDeps(db, clock));

  const eleventh = campaign(db, "blocked-10");
  assert.equal(eleventh.status, "blocked");
  assert.equal(eleventh.revision, 5, "claimed then re-blocked by a pass");
  assert.equal(timestampOf(eleventh.updatedAt), clock.millis);
});

test("persistently withheld blocked campaigns rotate through the page",
  async () => {
    const seed: Record<string, FakeData> = {};
    const ids = Array.from({length: 11},
      (_, i) => `blocked-${String(i).padStart(2, "0")}`);
    ids.forEach((id, i) => {
      seed[`organizerCampaigns/${id}`] = blockedCampaign(T0 - 60_000 + i);
      seed[`organizerCampaignRecipients/${id}-r1`] = withheldRow(id);
    });
    const db = new FakeFirestore(seed);
    const clock = {millis: T0};

    await dispatchDueOrganizerCampaigns(schedulerDeps(db, clock));
    assert.deepEqual(
      ids.filter((id) => campaign(db, id).revision !== 3),
      ids.slice(0, 10),
      "first pass takes the ten oldest",
    );

    clock.millis += PASS_MILLIS;
    await dispatchDueOrganizerCampaigns(schedulerDeps(db, clock));
    const secondPass = ids.filter((id) =>
      timestampOf(campaign(db, id).updatedAt) === clock.millis);
    assert.ok(secondPass.includes("blocked-10"),
      "the campaign left out of the first pass leads the second");
    assert.equal(secondPass.length, 10);
    for (const id of ids) {
      assert.equal(campaign(db, id).status, "blocked");
      assert.ok((campaign(db, id).revision as number) > 3,
        `${id} was examined within two passes`);
    }
  });

test("a drained campaign claimed mid-settle keeps the new claim",
  async () => {
    const db = new FakeFirestore({
      "organizerCampaigns/busy": blockedCampaign(T0 - 60_000),
      "organizerCampaignRecipients/busy-r1": recipient("busy", "delivered"),
    });
    let claimed = false;
    // A manual dispatch claims the campaign between the page read and the
    // settle commit; the settle transaction retries and must stand down.
    db.beforeCommit = async () => {
      if (claimed) return;
      claimed = true;
      db.updateDoc("organizerCampaigns/busy", {
        status: "resolving",
        leaseOwner: "campaign-other",
        leaseExpiresAt: stamp(T0 + 60_000),
        revision: 4,
      });
    };
    await dispatchDueOrganizerCampaigns(schedulerDeps(db, {millis: T0}));
    const busy = campaign(db, "busy");
    assert.equal(busy.status, "resolving");
    assert.equal(busy.leaseOwner, "campaign-other");
    assert.equal(busy.revision, 4);
  });

function timestampOf(value: unknown): number {
  return (value as admin.firestore.Timestamp).toMillis();
}

test("a campaign at night waits for each person's morning", async () => {
  const night = Date.parse("2026-12-10T22:30:00+05:30");
  const db = new FakeFirestore({
    "organizerCampaigns/night": {...blockedCampaign(night),
      status: "scheduled", scheduledAt: stamp(night)},
    "organizerCampaignRecipients/night-r1": recipient("night", "pending",
      {endpointE164: "+919812345678"}),
  });
  const clock = {millis: night};
  await dispatchDueOrganizerCampaigns(schedulerDeps(db, clock));
  const held = campaign(db, "night");
  assert.equal(held.status, "scheduled", "the host sees it is still to come");
  const resumesAt = timestampOf(held.scheduledAt);
  assert.ok(resumesAt >= Date.parse("2026-12-11T08:00:00+05:30") &&
    resumesAt <= Date.parse("2026-12-11T08:15:00+05:30"));
  assert.equal(db.getDoc("organizerCampaignRecipients/night-r1")!.status,
    "pending");

  clock.millis = night + PASS_MILLIS;
  await dispatchDueOrganizerCampaigns(schedulerDeps(db, clock));
  assert.equal(campaign(db, "night").revision, held.revision,
    "nothing runs again before morning");

  clock.millis = resumesAt;
  await dispatchDueOrganizerCampaigns(schedulerDeps(db, clock));
  assert.notEqual(campaign(db, "night").status, "scheduled",
    "in the morning it is sent like any other");
});

test("people asleep never hold up people who are awake", async () => {
  // 7 pm in Mumbai is after 11 pm everywhere in Australia, where it is
  // 8 am last in Brisbane.
  const at = Date.parse("2026-12-10T19:00:00+05:30");
  const row = (endpointE164: string) =>
    recipient("wide", "pending", {endpointE164});
  const seed: Record<string, FakeData> = {
    "organizerCampaigns/wide": {...blockedCampaign(at),
      status: "scheduled", scheduledAt: stamp(at)},
  };
  // 150 people asleep come before 130 who are awake.
  for (let i = 0; i < 150; i++) {
    seed[`organizerCampaignRecipients/a-${String(i).padStart(3, "0")}`] =
      row("+61412345678");
  }
  for (let i = 0; i < 130; i++) {
    seed[`organizerCampaignRecipients/b-${String(i).padStart(3, "0")}`] =
      row("+919812345678");
  }
  const db = new FakeFirestore(seed);
  const reached = new Set<string>();
  const deps = schedulerDeps(db, {millis: at});
  const enqueue = CampaignDeliveryWorker.prototype.enqueueRecipient;
  const dispatch = CampaignDeliveryWorker.prototype.dispatch;
  CampaignDeliveryWorker.prototype.enqueueRecipient = async ({recipientId: id}) => {
    reached.add(id);
    db.updateDoc(`organizerCampaignRecipients/${id}`, {status: "accepted"});
    return id;
  };
  CampaignDeliveryWorker.prototype.dispatch = async () => ({}) as never;
  try {
    await dispatchDueOrganizerCampaigns(deps);
    assert.equal(reached.size, 100, "one run sends to a page of people");
    assert.ok([...reached].every((id) => id.startsWith("b-")));
    assert.equal(campaign(db, "wide").status, "blocked",
      "30 people are awake, so it carries on before any morning");

    await dispatchDueOrganizerCampaigns(deps);
    assert.equal(reached.size, 130);
    const held = campaign(db, "wide");
    assert.equal(held.status, "scheduled", "everyone left is asleep");
    const resumesAt = timestampOf(held.scheduledAt);
    assert.ok(resumesAt >= Date.parse("2026-12-11T08:00:00+10:00") &&
      resumesAt <= Date.parse("2026-12-11T08:15:00+10:00"));
  } finally {
    CampaignDeliveryWorker.prototype.enqueueRecipient = enqueue;
    CampaignDeliveryWorker.prototype.dispatch = dispatch;
  }
});
