import {runAssistanceTransaction as transact} from
  "../../../../platform/records/transactionCallback";
import {HttpsError} from "firebase-functions/v2/https";
import type {Firestore, Transaction} from "firebase-admin/firestore";
import {operationContentHash} from "../../../../platform/operations/durableActions";
import {organizerCan} from
  "../../../../platform/access/organizerPermissions";
import type {OrganizerDocument} from
  "../../../../platform/generated/firestoreAdminTypes";
import {validateOrganizerDocument} from
  "../../../../platform/generated/validators/organizerDocument";
import {validateGetEventAssistanceRuntimeConfigCallablePayload} from
  "../../../../platform/generated/validators/getEventAssistanceRuntimeConfigInput";
import {validateSetEventAssistanceRuntimeConfigCallablePayload} from
  "../../../../platform/generated/validators/setEventAssistanceRuntimeConfigInput";
import {validateEventAssistanceRuntimeConfigCallableResponse} from
  "../../../../platform/generated/validators/eventAssistanceRuntimeConfigOutput";
import type {EventAssistanceRuntimeConfigCallableResponse as Response} from
  "../../../../platform/generated/eventAssistanceRuntimeConfigCallableResponse";
import {invalidSource} from "./groupProgressSource";
import {platformSenders, readRuntimeSenderSetup} from "./runtimeSenderSetup";
import {prepareRosterWorkEnqueue, runtimeRosterInput} from
  "./rosterWorkEnqueue";
import {RuntimeConfiguration, RuntimeContext, RUNTIME_CONFIGS, RUNTIME_CONFIG_RECEIPT_COMMAND,
  parseRuntimeConfig, runtimeConfigId, runtimeConfigSource,
  runtimeConfigStatus, validRuntimeOptions} from "./runtimeConfigRecords";
import {assistanceReceiptRef, isDigest, isMillis, isRevision,
  replayAssistanceReceipt, writeAssistanceReceipt} from "./assistanceReceipts";

/** What a replay re-checks against the live runtime configuration. */
type RuntimeConfigReceipt = {revision: number; createdAt: number;
  sourceGeneration: string};
const validReceipt = (r: Record<string, unknown>) => isRevision(r.revision) &&
  isMillis(r.createdAt) && isDigest(r.sourceGeneration);

/** Saves permission and its roster job; never infers participation or sends. */
export class EventAssistanceRuntimeConfigStore {
  constructor(private readonly db: Firestore,
    private readonly clock: () => number = Date.now) {}

  async get(actorUid: string, input: unknown): Promise<Response> {
    if (!validateGetEventAssistanceRuntimeConfigCallablePayload(input)) {
      throw new HttpsError("invalid-argument", "Invalid automation scope.");
    }
    return transact(this.db, async (tx) => {
      const state = await this.read(tx, actorUid, input.context);
      const senderSetup = await readRuntimeSenderSetup(this.db, tx,
        input.context, state.now, input.senderCursors,
        state.record?.configuration?.options.routes);
      return response("read", state, null, senderSetup);
    });
  }

  async set(actorUid: string, input: unknown): Promise<Response> {
    if (!validateSetEventAssistanceRuntimeConfigCallablePayload(input) ||
        input.command.kind === "configure" &&
        !validRuntimeOptions(input.command.configuration)) {
      throw new HttpsError("invalid-argument", "Invalid automation setup.");
    }
    const requestHash = operationContentHash([actorUid, input]);
    const receiptRef = assistanceReceiptRef(this.db,
      RUNTIME_CONFIG_RECEIPT_COMMAND, operationContentHash([
        input.context, input.requestId]));
    return transact(this.db, async (tx) => {
      const state = await this.read(tx, actorUid, input.context);
      const stored = (await tx.get(receiptRef)).data();
      const now = this.clock();
      if (!Number.isSafeInteger(now) || now < state.now) throw invalidSource();
      state.now = now;
      const receipt = replayAssistanceReceipt<RuntimeConfigReceipt>(stored, {
        command: RUNTIME_CONFIG_RECEIPT_COMMAND, requestHash, nowMillis: now,
      }, validReceipt, conflict);
      if (receipt !== null) {
        if (!state.record ||
            receipt.sourceGeneration !== state.source.generation ||
            receipt.revision > state.record.revision ||
            receipt.createdAt > now) throw conflict();
        return response("replayed", state, receipt.revision);
      }
      if (input.expectedRevision !== (state.record?.revision ?? 0) ||
          input.expectedSourceHash !== state.source.hash) throw conflict();
      const command = input.command;
      const saved = state.record?.configuration ?? null;
      if (command.kind === "configure" && (state.source.closed ||
          command.configuration.expiresAt <= now ||
          command.configuration.expiresAt > state.source.eventEnd ||
          now >= state.source.eventEnd)) {
        throw new HttpsError("failed-precondition",
          "Automation must end within the current open event.");
      }
      // The message module picks the senders and their order. The published
      // messages and each retry are checked against what is saved here. The
      // senders an older app sends are accepted and ignored.
      const configured = async (at: number): Promise<RuntimeConfiguration> => {
        if (command.kind !== "configure") throw invalidSource();
        const senders = await platformSenders(this.db, tx, input.context,
          "joiningUpdate", at, saved?.options.routes);
        const [first, ...rest] = senders.map(({routeId, senderId}) =>
          ({routeId, senderId}));
        if (!first) {
          throw new HttpsError("failed-precondition",
            "No event message sender is ready yet.");
        }
        return {...command.configuration, options: {
          ...command.configuration.options, routes: [first, ...rest]}};
      };
      const configuration = command.kind === "configure" ?
        await configured(now) : saved;
      const record = parseRuntimeConfig({schemaVersion: 1,
        runtimeId: runtimeConfigId(input.context), context: input.context,
        workflowKind: "lateJoin", revision: (state.record?.revision ?? 0) + 1,
        status: command.kind === "configure" ? "enabled" : "paused",
        configuration, sourceHash: state.source.hash,
        sourceGeneration: state.source.generation, updatedBy: actorUid,
        createdAt: state.record?.createdAt ?? now, updatedAt: now},
      input.context, now);
      const savedReceipt: RuntimeConfigReceipt = {
        sourceGeneration: state.source.generation, revision: record.revision,
        createdAt: now};
      if (!validReceipt(savedReceipt)) throw invalidSource();
      // An app that sent its own order expects it back from "applied". Older
      // ones take "replayed" as saved, and show what the server holds.
      const sameOrder = command.kind !== "configure" ||
        !command.configuration.options.routes ||
        operationContentHash(command.configuration) ===
          operationContentHash(configuration);
      const result = response(sameOrder ? "applied" : "replayed",
        {...state, record}, record.revision);
      const roster = command.kind === "configure" ?
        await prepareRosterWorkEnqueue(this.db, tx, runtimeRosterInput(record),
          now) : null;
      const committedAt = this.clock();
      if (committedAt < now || (roster &&
          committedAt >= record.configuration!.expiresAt)) throw conflict();
      if (committedAt !== now && command.kind === "configure" &&
          operationContentHash(await configured(committedAt)) !==
            operationContentHash(configuration)) throw conflict();
      tx.set(this.db.collection(RUNTIME_CONFIGS).doc(record.runtimeId), record);
      writeAssistanceReceipt(tx, receiptRef, {
        command: RUNTIME_CONFIG_RECEIPT_COMMAND, requestHash, nowMillis: now,
        result: savedReceipt});
      roster?.commit();
      return result;
    });
  }

  private async read(tx: Transaction, actorUid: string,
    context: RuntimeContext) {
    const organizerSnap = await tx.get(this.db.collection("organizers")
      .doc(context.organizerId));
    const organizer = organizerSnap.data();
    if (!validateOrganizerDocument(organizer)) throw invalidSource();
    if (!organizerCan(organizer as unknown as OrganizerDocument,
      actorUid, ["events", "door"])) {
      throw new HttpsError("permission-denied",
        "Only organizer managers can configure event automation.");
    }
    return readRuntimeConfigState(this.db, tx, context, this.clock);
  }
}

/** The event, plan and saved automation; callers authorize separately. */
export async function readRuntimeConfigState(db: Firestore, tx: Transaction,
  context: RuntimeContext, clock: () => number): Promise<RuntimeState> {
  const [eventSnap, planSnap, recordSnap] = await tx.getAll(
    db.collection("events").doc(context.eventId),
    db.collection("eventSuccessPlans").doc(context.eventId),
    db.collection(RUNTIME_CONFIGS).doc(runtimeConfigId(context)));
  const now = clock();
  const source = runtimeConfigSource(context, eventSnap, planSnap, now);
  const record = recordSnap.exists ?
    parseRuntimeConfig(recordSnap.data(), context, now) : null;
  return {context, source, record, now};
}

export type RuntimeState = {
  context: RuntimeContext; now: number;
  source: ReturnType<typeof runtimeConfigSource>;
  record: ReturnType<typeof parseRuntimeConfig> | null;
};
type State = RuntimeState;

/** The automation as a manager reviews it at the state's time. */
export function runtimeView(state: State):
  Omit<Response["view"], "serverTime" | "senderSetup"> {
  return {context: state.context, sourceHash: state.source.hash,
    revision: state.record?.revision ?? 0, runtime: state.record,
    status: runtimeConfigStatus(state.record, state.source, state.now),
    canConfigure: !state.source.closed && state.now < state.source.eventEnd,
    eventEnd: state.source.eventEnd};
}
function response(outcome: Response["outcome"], state: State,
  operationRevision: number | null = null,
  senderSetup?: Response["view"]["senderSetup"]): Response {
  const value: Response = {outcome, operationRevision, view: {
    ...runtimeView(state), serverTime: state.now,
    ...(senderSetup ? {senderSetup} : {})}};
  if (!validateEventAssistanceRuntimeConfigCallableResponse(value)) {
    throw invalidSource();
  }
  return value;
}
function conflict(): HttpsError {
  return new HttpsError("aborted",
    "Automation setup changed. Refresh and retry.");
}
