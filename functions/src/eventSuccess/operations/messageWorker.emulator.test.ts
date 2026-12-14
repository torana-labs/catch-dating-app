import {getEmulatorFirestore} from "../../shared/testing/emulatorFirestore";
import assert from "node:assert/strict";
import test from "node:test";
import {randomUUID} from "node:crypto";
import {deleteApp, initializeApp} from "firebase-admin/app";
import {Firestore} from "firebase-admin/firestore";
import {harness, worker, queuedStatus} from
  "./whatsappTestHarness";
import {EventMessageWorker} from "./messageWorker";
import type {VerifiedDeliveryReceipt} from "./deliveryReceipts";
import {newMessageRecord} from "./messageOutbox";
import {WHATSAPP_DISPATCHES} from "./whatsappSpend";
import {whatsappStatusCorrelation} from
  "../../platform/delivery/whatsappDeliveryProtocol";
import {WhatsappDeliveryStore} from "./whatsappDeliveryStore";

async function single(realDb?: Firestore, id = "test") {
  const h = await harness(realDb, id);
  const requests: string[] = [];
  const behavior = {waUnknown: false, waCredentialMissing: false};
  const whatsapp = worker(h, async (_, init) => {
    requests.push(init!.body as string);
    if (behavior.waUnknown) throw new Error("fixture-lost-response");
    return Response.json({messages: [{id: "wamid.fixture"}]});
  }, async () => {
    if (behavior.waCredentialMissing) throw new Error("fixture-unavailable");
    return "fixture-token";
  });
  const service = new EventMessageWorker(h.db, {whatsapp},
    () => h.clock.now);
  const dispatch = () => service.dispatch(h.messageId, h.link.linkId);
  const record = async () => (await h.outbox.get(h.messageId))!;
  const revokeWa = () => h.preferences.set(h.actor, {...h.scope,
    requestId: "wa-withdraw", expectedRevision: 1,
    decision: {kind: "revoke"}});
  // This is already normalized, trusted test evidence. Raw Meta failures do
  // not acquire a technical classification through this test helper.
  const receipt = async (state: VerifiedDeliveryReceipt["state"],
    ordinal = 1) => {
    const attempt = (await record()).attempts[ordinal - 1];
    assert.ok(attempt?.mode === "live");
    return h.outbox.recordReceipt(h.messageId, {attemptId: attempt.attemptId,
      ...attempt.binding, providerEventId: "fixture-" + ordinal + state.kind,
      receivedAt: h.clock.now, state});
  };
  const whatsappStatus = async (status: string,
    overrides: Record<string, unknown> = {}) => {
    const attemptId = (await record()).attempts[0].attemptId;
    const dispatch = (await h.read(WHATSAPP_DISPATCHES + "/" + attemptId))!;
    const eventId = await queuedStatus(h, whatsappStatusCorrelation(attemptId,
      String(dispatch.payloadHash)), status,
    {id: "wamid.fixture", ...overrides});
    return new WhatsappDeliveryStore(h.db, () => h.clock.now)
      .consumeQueued(eventId);
  };
  return {...h, whatsapp, requests, behavior, service, dispatch, record,
    revokeWa, receipt, whatsappStatus};
}

test("one channel history submits once and bounds a confirmed failure",
  async () => {
    const h = await single();
    const first = await Promise.all(Array.from({length: 8}, h.dispatch));
    assert.equal(first.filter((r) => r.kind === "submitted").length, 1);
    assert.equal(h.requests.length, 1);
    const reports = await Promise.all(Array.from({length: 8}, () =>
      h.whatsappStatus("failed", {errors: [{code: 131016}]})));
    assert.equal(reports.filter((r) => r.kind === "recorded" &&
      r.disposition === "applied").length, 1);
    assert.equal(reports.filter((r) => r.kind === "recorded" &&
      r.disposition === "duplicateOrOlder").length, 7);
    assert.deepEqual(await h.dispatch(), {kind: "waiting", decision: {
      kind: "wait", notBefore: h.clock.now + 1000, reason: "retryBackoff"}});
    h.clock.now += 1000;
    // One WhatsApp submission per message: a confirmed failure goes to the
    // host rather than a second send on the same route.
    assert.deepEqual(await h.dispatch(), {kind: "waiting", decision: {
      kind: "hostDecision", reason: "noEligibleRoute"}});
    assert.equal(h.requests.length, 1);
    assert.equal((await h.record()).attempts.length, 1);
    for (const path of h.budgetPaths) {
      assert.equal((await h.read(path))!.revision, 2);
      assert.ok(Number((await h.read(path))!.chargedMicros) > 0);
    }
  });

test("signed temporary failure recovers a lost submission without guessing",
  async () => {
    const h = await single();
    h.behavior.waUnknown = true;
    await h.dispatch();
    assert.equal((await h.record()).attempts[0].state.kind, "unknown");
    await h.whatsappStatus("failed", {errors: [{code: 130429}]});
    h.clock.now += 1000;
    await h.dispatch();
    assert.equal(h.requests.length, 1);
    const failure = (await h.record()).attempts[0].state;
    assert.ok(failure.kind === "failed");
    assert.equal(failure.classification, "technical");
    assert.equal(failure.providerMessageId, "wamid.fixture");
  });

test("unknown or accepted outcomes hold a retry after a channel disappears",
  async () => {
    for (const unknown of [false, true]) {
      const h = await single();
      h.behavior.waUnknown = unknown;
      await h.dispatch();
      h.clock.now += 121_000;
      h.behavior.waCredentialMissing = true;
      const result = await h.dispatch();
      assert.ok(result.kind === "waiting");
      assert.equal(result.decision.kind, "reconcile");
      assert.equal(h.requests.length, 1);
      assert.equal((await h.record()).attempts.length, 1);
    }
  });

test("preflight needs current WhatsApp consent and credentials",
  async () => {
    for (const condition of ["waWithdrawn", "credential"]) {
      const h = await single();
      if (condition === "waWithdrawn") await h.revokeWa();
      else h.behavior.waCredentialMissing = true;
      assert.deepEqual(await h.dispatch(), {kind: "waiting", decision: {
        kind: "hostDecision", reason: "noEligibleRoute"}}, condition);
      assert.equal(h.requests.length, 0, condition);
      assert.equal((await h.record()).attempts.length, 0, condition);
      for (const path of h.budgetPaths) {
        assert.equal((await h.read(path))!.revision, 1, condition);
      }
    }
  });

test("policy and recipient rejections require host resolution",
  async () => {
    for (const classification of
      ["policy", "suppressed", "invalidRecipient"] as const) {
      const h = await single();
      await h.dispatch();
      await h.receipt({kind: "failed", at: h.clock.now,
        providerMessageId: "wamid.fixture", classification,
        evidenceId: "fixture-reviewed-rejection"});
      h.clock.now += 2000;
      assert.deepEqual(await h.dispatch(), {kind: "waiting", decision: {
        kind: "hostDecision", reason: classification === "invalidRecipient" ?
          "recipientNeedsReview" : "policyRejected"}});
      assert.equal(h.requests.length, 1);
    }
  });

test("withdrawal before claim fences the reserved WhatsApp send",
  async () => {
    const h = await single();
    const service = new EventMessageWorker(h.db, {whatsapp: {
      prepareChannel: async (linkId) => {
        const channel = await h.whatsapp.prepareChannel(linkId);
        assert.ok(channel.kind === "ready");
        return {...channel, dispatchReserved: async (...args) => {
          await h.revokeWa();
          return channel.dispatchReserved(...args);
        }};
      }}}, () => h.clock.now);
    const result = await service.dispatch(h.messageId, h.link.linkId);
    assert.ok(result.kind === "withheld");
    assert.equal(result.reason, "authorityChanged");
    assert.equal(h.requests.length, 0);
    for (const path of h.budgetPaths) {
      assert.equal((await h.read(path))!.revision, 1);
    }
  });

test("rehearsal and closed messages cannot prepare live channel credentials",
  async () => {
    for (const mode of ["rehearsal", "closed"]) {
      const h = await single();
      let preparations = 0;
      const whatsapp = {prepareChannel: async () => {
        preparations++;
        throw new Error("Unexpected credential access");
      }};
      let messageId = h.messageId;
      if (mode === "rehearsal") {
        const intent = {...h.intent, context: {mode: "rehearsal" as const,
          rehearsalId: "practice", virtualEventId: h.intent.eventId,
          clockId: "virtual"}};
        const record = newMessageRecord(intent, h.clock.now);
        messageId = record.messageId;
        await h.write("eventAssistanceMessages/" + messageId, record);
      } else await h.outbox.close(messageId, 0, "cancelled");
      const service = new EventMessageWorker(h.db, {whatsapp},
        () => h.clock.now);
      const result = await service.dispatch(messageId, h.link.linkId);
      assert.deepEqual(result, mode === "rehearsal" ?
        {kind: "withheld", reason: "rehearsal"} :
        {kind: "waiting", decision: {kind: "stop", reason: "cancelled"}});
      assert.equal(preparations, 0);
    }
  });

test("Firestore arbitrates competing message workers and their budgets", {
  skip: !process.env.FIRESTORE_EMULATOR_HOST, timeout: 60_000,
}, async () => {
  assert.match(process.env.FIRESTORE_EMULATOR_HOST ?? "",
    /^(127\.0\.0\.1|localhost|\[::1\]):\d+$/);
  const id = randomUUID();
  const app = initializeApp({projectId: "demo-catch-rules"}, "channels-" + id);
  try {
    const h = await single(getEmulatorFirestore(app), id);
    const contend = () => Promise.all(Array.from({length: 8}, h.dispatch));
    assert.equal((await contend()).filter((r) =>
      r.kind === "submitted").length, 1);
    const reports = await Promise.all(Array.from({length: 8}, () =>
      h.whatsappStatus("failed", {errors: [{code: 131016}]})));
    assert.equal(reports.filter((r) => r.kind === "recorded" &&
      r.disposition === "applied").length, 1);
    assert.equal(reports.filter((r) => r.kind === "recorded" &&
      r.disposition === "duplicateOrOlder").length, 7);
    h.clock.now += 1000;
    assert.equal((await contend()).filter((r) =>
      r.kind === "submitted").length, 0);
    assert.equal(h.requests.length, 1);
    const record = await h.record();
    assert.equal(record.attempts.length, 1);
    assert.ok(await h.read(WHATSAPP_DISPATCHES + "/" +
      record.attempts[0].attemptId));
    for (const path of h.budgetPaths) {
      assert.equal((await h.read(path))!.revision, 2);
    }
  } finally {
    await deleteApp(app);
  }
});

test("a worker interrupted before claim recovers without a duplicate or debit",
  async () => {
    const h = await single();
    const interrupted = new EventMessageWorker(h.db, {whatsapp: {
      prepareChannel: async (linkId) => {
        const channel = await h.whatsapp.prepareChannel(linkId);
        assert.ok(channel.kind === "ready");
        return {...channel, dispatchReserved: async () => {
          throw new Error("fixture-worker-interrupted");
        }};
      }}}, () => h.clock.now);
    await assert.rejects(interrupted.dispatch(h.messageId, h.link.linkId),
      /fixture-worker-interrupted/);
    const first = (await h.record()).attempts[0];
    assert.equal(first.state.kind, "reserved");
    assert.equal(h.requests.length, 0);
    for (const path of h.budgetPaths) {
      assert.equal((await h.read(path))!.revision, 1);
    }
    h.clock.now = first.authorization.validUntil;
    assert.deepEqual(await h.dispatch(), {kind: "waiting", decision: {
      kind: "wait", notBefore: h.clock.now + 1000, reason: "retryBackoff"}});
    h.clock.now += 1000;
    const result = await h.dispatch();
    assert.ok(result.kind === "submitted");
    assert.equal(result.routeId, "organizerEventWhatsapp");
    assert.equal(h.requests.length, 1);
    const attempts = (await h.record()).attempts;
    assert.equal(attempts.length, 2);
    assert.notEqual(attempts[1].attemptId, first.attemptId);
    assert.deepEqual(attempts[0], {...first, state: {kind: "notDispatched",
      at: first.authorization.validUntil, reason: "reservationExpired"}});
    for (const path of h.budgetPaths) {
      assert.equal((await h.read(path))!.revision, 2);
    }
    await h.dispatch();
    assert.equal(h.requests.length, 1);
  });
