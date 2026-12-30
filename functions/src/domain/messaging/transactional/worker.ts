import type {Firestore, Transaction} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import type {DeliveryCoreFacts} from "../../../platform/delivery/deliveryCore";
import {
  FirestoreDeliveryOutbox,
  runDeliveryTransaction,
} from "../../../platform/delivery/firestoreDeliveryOutbox";
import {operationContentHash as hash} from "../../../platform/operations/durableActions";
import {hashEndpoint} from "../../../platform/delivery/endpointHash";
import {billingNoticeSettingsPath} from "../../payments/money/billNotices";
import {validateBillingNoticeSettingsDocument} from
  "../../../platform/generated/validators/billingNoticeSettingsDocument";
import {
  catchWithdrewAllWhatsapp,
  contactPermissionRef,
  readContactPermission,
} from "../../../platform/contact/contactPermissions";
import {CATCH_ENDPOINT_STOPS} from "../catchMessaging/whatsappEndpointStops";
import {channelRefusal} from "../../../platform/messaging/channelRefusal";
import {stoppedChannels} from "../../../platform/messaging/stop";
import {catchEndpointHash, catchStopId} from
  "../catchMessaging/whatsappReply";
import {
  adapter,
  messages,
  parseMessage,
  type Attempt,
  type Binding,
  type Context,
  type Intent,
  type Message,
} from "./model";
import {bridgeConfig, type BridgeConfig} from "./config";
import {
  defaultChannels,
  loadAccountContact,
  submitEmail,
  submitWhatsapp,
  type Channels,
  type EmailSettings,
  type Submission,
} from "./channels";
import {chargeAcceptedSends} from "../messageCharges/chargeAcceptedSends";
import {messageTypes} from "./messageTypes";
import type {LoadAccountContact, RenderedMessage} from "./registry";

type Outbox = FirestoreDeliveryOutbox<Context, Binding, Intent, Attempt,
  Message>;

/** What the facts were when a route was chosen; a claim needs the same. */
interface Snapshot {
  content: RenderedMessage;
  endpoint: string;
  email: EmailSettings | null;
  whatsapp: {wabaId: string; phoneNumberId: string} | null;
}

/**
 * done: nothing is left to do (sent, refused, expired, or no route).
 * retry: look again at dueAt.
 */
export interface Outcome {
  status: "done" | "retry";
  reason: string;
  dueAt: number | null;
}

export interface WorkerDeps {
  config: () => BridgeConfig;
  channels: Channels;
  account: LoadAccountContact;
  now: () => number;
}

const defaultDeps: WorkerDeps = {
  config: bridgeConfig,
  channels: defaultChannels,
  account: loadAccountContact,
  now: Date.now,
};

const RETRY_MS = 60_000;
const [settingsCollection, settingsId] = billingNoticeSettingsPath.split("/");
const SWEEP_LIMIT = 20;

/**
 * Delivers transactional messages: one lane per outbox record, at most once
 * per lane. A claimed send whose answer is lost stays unknown and is never
 * repeated; a send the provider never received or deferred is retried
 * within the message's lifetime.
 */
export class TransactionalMessageWorker {
  private readonly deps: WorkerDeps;
  constructor(private readonly db: Firestore, deps: Partial<WorkerDeps> = {}) {
    this.deps = {...defaultDeps, ...deps};
  }

  async process(messageId: string): Promise<Outcome> {
    const snap = await this.db.collection(messages).doc(messageId).get();
    if (!snap.exists) return {status: "done", reason: "missing", dueAt: null};
    let outcome: Outcome;
    try {
      outcome = await this.dispatch(messageId, parseMessage(snap.data()));
    } catch (error) {
      // Nothing was sent unrecorded: a claim is recorded before any send.
      // Back off so one failing message never holds the sweep's page.
      logger.warn("Transactional message work failed; it will be retried.",
        {messageId,
          error: error instanceof Error ? error.message : String(error)});
      outcome = {status: "retry", reason: "workerError",
        dueAt: this.deps.now() + 5 * RETRY_MS};
    }
    if (snap.data()?.intent?.lane === "whatsapp") {
      outcome = await this.charge(messageId, outcome,
        Number(snap.data()?.intent?.expiresAt) || 0);
    }
    await this.schedule(messageId, outcome.status === "retry" ?
      outcome.dueAt ?? this.deps.now() + RETRY_MS : null);
    return outcome;
  }

  /**
   * Notes who pays for the message once WhatsApp has accepted it. A failure
   * only asks the sweep to look again: an accepted send is never repeated,
   * so looking again can note the charge and nothing else. After the
   * message's lifetime it looks once a day.
   */
  private async charge(messageId: string, outcome: Outcome,
    expiresAt: number): Promise<Outcome> {
    const now = this.deps.now();
    try {
      await chargeAcceptedSends(this.db, messageId, (input) =>
        messageTypes[input.context.messageType].billedTo(input), now);
      return outcome;
    } catch (error) {
      logger.error("A message charge was not noted; it will be retried.",
        {messageId,
          error: error instanceof Error ? error.message : String(error)});
      return outcome.status === "retry" ? outcome :
        {status: "retry", reason: "chargeNotNoted",
          dueAt: now + (now < expiresAt ? 5 : 24 * 60) * RETRY_MS};
    }
  }

  /** Every message the sweep is due to look at, a page at a time. */
  async processDue(): Promise<number> {
    const rows = await this.db.collection(messages)
      .where("dueAtMillis", "<=", this.deps.now())
      .orderBy("dueAtMillis")
      .limit(SWEEP_LIMIT)
      .get();
    const results = await Promise.allSettled(rows.docs
      .filter((row) => row.data().source === "transactionalMessage")
      .map((row) => this.process(row.id)));
    if (results.some((result) => result.status === "rejected")) {
      throw new Error("Transactional message work needs retry");
    }
    return results.length;
  }

  private async dispatch(messageId: string, message: Message): Promise<Outcome> {
    const config = this.deps.config();
    // A stop holds the message without using up an attempt; past its
    // lifetime it goes on to end as expired.
    const {lane, expiresAt} = message.intent;
    if (this.deps.now() < expiresAt &&
        (await stoppedChannels(this.db, this.deps.now())).has(lane)) {
      return {status: "retry", reason: "channelStopped",
        dueAt: Math.min(expiresAt, this.deps.now() + 5 * RETRY_MS)};
    }
    let snapshot: Snapshot | null = null;
    const outbox: Outbox = new FirestoreDeliveryOutbox(this.db, adapter,
      async (tx, intent, at) => {
        const result = await this.readFacts(tx, intent, at, config);
        snapshot = result.snapshot;
        return result.facts;
      }, this.deps.now);
    const reserved = await outbox.reserve(messageId);
    const decision = reserved.decision;
    const done = (reason: string): Outcome =>
      ({status: "done", reason, dueAt: null});
    if (decision.kind === "delivered") return done("delivered");
    if (decision.kind === "stop") return done(decision.reason);
    if (decision.kind === "hostDecision") return done(decision.reason);
    if (decision.kind === "wait") {
      return {status: "retry", reason: "retryBackoff",
        dueAt: decision.notBefore};
    }
    if (decision.kind === "refreshFacts") {
      return {status: "retry", reason: decision.reason, dueAt: null};
    }
    if (decision.kind === "reconcile") {
      const open = reserved.record.attempts.filter((a) =>
        decision.attemptIds.includes(a.attemptId));
      // A reservation never claimed is released when it expires; a claimed
      // or accepted send is never repeated.
      return open.every((a) => a.state.kind === "reserved") ?
        {status: "retry", reason: "reservationPending",
          dueAt: Math.max(...open.map((a) => a.authorization.validUntil))} :
        done(open.some((a) => a.state.kind === "accepted") ?
          "providerAccepted" : "providerUnknown");
    }
    const source = snapshot as Snapshot | null;
    const attempt = reserved.record.attempts.at(-1);
    if (!source || !attempt) {
      return {status: "retry", reason: "sourceUnavailable", dueAt: null};
    }
    const frozen = hash(source);
    const claim = await outbox.claimLiveDispatch<Snapshot>(messageId,
      attempt.attemptId, async (_tx, _record, live, at) => {
        const current = snapshot as Snapshot | null;
        if (!current || hash(current) !== frozen ||
            !live.binding.recipientEndpointId.endsWith(":" +
              hashEndpoint(current.endpoint))) {
          return {kind: "withheld"};
        }
        return {kind: "ready", value: current,
          validUntil: Math.min(at + 30_000,
            reserved.record.intent.expiresAt),
          commit: () => undefined};
      });
    if (claim.kind === "withheld") {
      return {status: "retry", reason: claim.reason, dueAt: null};
    }
    const route = claim.permit.attempt.binding.routeId;
    const resource = claim.resource;
    const type = claim.permit.intent.context.messageType;
    let result: Submission;
    try {
      result = route === "catchEmail" ?
        await submitEmail({channels: this.deps.channels, type,
          settings: resource.email!, content: resource.content.email!,
          to: resource.endpoint, idempotencyKey: claim.permit.intent.intentId,
          deadline: claim.permit.validUntil}) :
        await submitWhatsapp({channels: this.deps.channels, type,
          scope: resource.whatsapp!, content: resource.content.whatsapp!,
          to: resource.endpoint});
    } catch {
      return done("providerUnknown");
    }
    if (result.kind === "unknown") return done("providerUnknown");
    if (result.kind === "notSent" &&
        this.deps.now() >= claim.permit.validUntil) {
      await outbox.recordExpiredBeforeSend(claim.permit);
      return {status: "retry", reason: "permitExpired", dueAt: null};
    }
    const at = this.deps.now();
    const state = result.kind === "accepted" ?
      {kind: "accepted" as const, at,
        providerMessageId: result.providerMessageId} :
      {kind: "failed" as const, at, providerMessageId: null,
        classification: result.kind === "notSent" ? "technical" :
          result.classification,
        evidenceId: "transactional-submission:" + attempt.attemptId};
    await outbox.recordReceipt(messageId, {
      attemptId: attempt.attemptId,
      ...claim.permit.attempt.binding,
      providerEventId: "transactional-submission:" +
        hash([attempt.attemptId, state]),
      receivedAt: at,
      state,
    });
    if (state.kind === "accepted") return done("providerAccepted");
    return state.classification === "technical" ?
      {status: "retry", reason: "providerRejected", dueAt: null} :
      done("providerRefused");
  }

  private async readFacts(tx: Transaction, intent: Intent, now: number,
    config: BridgeConfig): Promise<{facts: DeliveryCoreFacts<Binding>;
      snapshot: Snapshot | null}> {
    const stop = (reason: string) => ({
      facts: {gate: {kind: "stop" as const, reason}, routes: []},
      snapshot: null,
    });
    const context = intent.context;
    const definition = messageTypes[context.messageType];
    const routeId = intent.permittedRoutes[0];
    const [resolved, settingsSnap] = await Promise.all([
      definition.resolve({db: this.db, tx, context, now,
        account: this.deps.account}),
      routeId === "catchEmail" ?
        tx.get(this.db.collection(settingsCollection).doc(settingsId)) :
        null,
    ]);
    if (resolved.kind === "stop") return stop(resolved.reason);
    const enabled = config.lanes[context.messageType][intent.lane];
    const validUntil = Math.min(now + 30_000, intent.expiresAt);
    const blocked = (reason: string) => ({
      facts: {
        gate: {kind: "allow" as const, checkedAt: now, validUntil,
          instructionRevision: 1},
        routes: [{routeId, state: {kind: "blocked" as const, reason}}],
      },
      snapshot: null,
    });
    if (!enabled) return blocked("laneOff");
    if (!definition.lanes.includes(intent.lane) ||
        !resolved.content[intent.lane]) {
      return blocked("laneNotRendered");
    }
    let snapshot: Snapshot;
    let senderId: string;
    let bindingRevision: number;
    if (routeId === "catchEmail") {
      const data = settingsSnap?.data();
      const settings = validateBillingNoticeSettingsDocument(data) ?
        data : null;
      const email = settings?.email ?? null;
      const to = resolved.recipient.email;
      if (!settings || !email) return blocked("senderUnavailable");
      if (!to) return blocked("noAddress");
      snapshot = {content: resolved.content, endpoint: to, email,
        whatsapp: null};
      senderId = "email:" + hash(email.accountId).slice(0, 32);
      bindingRevision = settings.updatedAtMillis;
    } else {
      const scope = config.catchWhatsapp;
      const to = resolved.recipient.phoneE164;
      if (!scope) return blocked("senderUnavailable");
      if (!to) return blocked("noAddress");
      const sender = {kind: "catch" as const};
      const [stopSnap, permissionSnap] = await Promise.all([
        tx.get(this.db.collection(CATCH_ENDPOINT_STOPS)
          .doc(catchStopId(scope, catchEndpointHash(to)))),
        context.uid ?
          tx.get(contactPermissionRef(this.db, context.uid, sender)) : null,
      ]);
      // A receipt is a service message: it honors STOP to the platform's
      // number and a withdrawal of all its WhatsApp, not marketing choices.
      const permission = permissionSnap ?
        readContactPermission(permissionSnap.data(), sender) : null;
      const stopped = stopSnap.exists || (permission !== null &&
        await catchWithdrewAllWhatsapp((ref) => tx.get(ref), this.db,
          permission));
      const refusal = channelRefusal(context.messageType, "whatsapp", {
        phoneE164: to, reachable: true,
        permission: stopped ? "stopped" : "unknown"});
      // config.lanes has already applied what the row leaves switched off.
      if (refusal && refusal !== "switchedOff") {
        return blocked(refusal === "stopped" ? "recipientStopped" : refusal);
      }
      snapshot = {content: resolved.content, endpoint: to, email: null,
        whatsapp: scope};
      senderId = "catch:" + scope.phoneNumberId;
      bindingRevision = 1;
    }
    const permissionRevision = hash([snapshot, senderId, bindingRevision]);
    return {
      facts: {
        gate: {kind: "allow", checkedAt: now, validUntil,
          instructionRevision: 1},
        routes: [{routeId, state: {kind: "eligible", checkedAt: now,
          validUntil, permissionRevision, candidate: {mode: "live", binding: {
            routeId, senderId, bindingRevision,
            recipientEndpointId: intent.lane + ":" +
              hashEndpoint(snapshot.endpoint),
            fallbackOwner: "catch",
          }}}}],
      },
      snapshot,
    };
  }

  /** Records when the sweep should look again; null when done. */
  private async schedule(messageId: string, dueAt: number | null) {
    const ref = this.db.collection(messages).doc(messageId);
    await runDeliveryTransaction(this.db, async (tx) => {
      const current = parseMessage((await tx.get(ref)).data());
      if (current.dueAtMillis === dueAt) return;
      tx.set(ref, parseMessage({...current, dueAtMillis: dueAt}));
    });
  }
}
