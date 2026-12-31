import {runAssistanceTransaction as transact} from
  "../../../../platform/records/transactionCallback";
import {HttpsError} from "firebase-functions/v2/https";
import type {Firestore, Transaction} from "firebase-admin/firestore";
import {operationContentHash} from "../../../../platform/operations/durableActions";
import {organizerCan} from
  "../../../../platform/access/organizerPermissions";
import type {OrganizerDocument} from
  "../../../../platform/generated/firestoreAdminTypes";
import {validateEventDocument} from
  "../../../../platform/generated/validators/eventDocument";
import {validateOrganizerDocument} from
  "../../../../platform/generated/validators/organizerDocument";
import {validateSetEventAssistanceSettingCallablePayload} from
  "../../../../platform/generated/validators/setEventAssistanceSettingInput";
import {validateEventAssistanceSettingCallableResponse} from
  "../../../../platform/generated/validators/eventAssistanceSettingOutput";
import type {EventAssistanceSettingCallableResponse as Response} from
  "../../../../platform/generated/eventAssistanceSettingCallableResponse";
import {invalidSource} from "./groupProgressSource";
import {
  Setting, SettingScope, SETTINGS, SETTING_RECEIPT_COMMAND, Template,
  settingId, settingSource, suggestedTemplate, templateTargetsAreCurrent,
} from "./policySettings";
import {parseSetting, resolveSetting, readSettingState} from
  "./policySettingsReader";
import {platformSenders} from "./runtimeSenderSetup";
import {assistanceReceiptRef, isMillis, isRevision, replayAssistanceReceipt,
  writeAssistanceReceipt} from "./assistanceReceipts";

/** What a replay re-checks against the live setting. */
type SettingReceipt = {revision: number; createdAt: number};
const validReceipt = (r: Record<string, unknown>) => isRevision(r.revision) &&
  isMillis(r.createdAt);

/** Saves preferences; execution and provider authority remain separate. */
export class EventAssistanceSettingsStore {
  constructor(private readonly db: Firestore,
    private readonly clock: () => number = Date.now) {}

  /**
   * Trusted read for one actor. No client reaches it: managers listen to
   * hostEventAssistanceSettingViews; the suites use it as the oracle for
   * what a save checks. An unknown workflow kind fails the response
   * contract.
   */
  async get(actorUid: string, scope: Omit<SettingScope, "workflowKind"> &
    {workflowKind: string}): Promise<Response> {
    return transact(this.db, async (tx) =>
      response("read", await this.read(tx, actorUid, scope as SettingScope)));
  }

  async set(actorUid: string, input: unknown): Promise<Response> {
    if (!validateSetEventAssistanceSettingCallablePayload(input) ||
        (input.preference.kind === "configured" &&
          input.preference.template.kind !== input.workflowKind)) {
      throw new HttpsError("invalid-argument",
        "Invalid assistance preference.");
    }
    const requestHash = operationContentHash([actorUid, input]);
    const receiptRef = assistanceReceiptRef(this.db, SETTING_RECEIPT_COMMAND,
      operationContentHash([input.context, input.groupId, input.workflowKind,
        input.requestId]));
    return transact(this.db, async (tx) => {
      const state = await this.read(tx, actorUid, input);
      const stored = (await tx.get(receiptRef)).data();
      const now = this.clock();
      if (!Number.isSafeInteger(now) || now < state.now) throw invalidSource();
      state.now = now;
      const receipt = replayAssistanceReceipt<SettingReceipt>(stored, {
        command: SETTING_RECEIPT_COMMAND, requestHash, nowMillis: now,
      }, validReceipt, conflict);
      if (receipt !== null) {
        if (!state.own || receipt.revision > state.own.revision ||
            receipt.createdAt > now) throw conflict();
        return response("replayed", state, receipt.revision);
      }
      if (input.expectedRevision !== (state.own?.revision ?? 0) ||
          input.expectedSourceHash !== state.source.hash) throw conflict();
      if (input.preference.kind === "configured" &&
          input.preference.template.setting.kind === "enabled" &&
          !templateTargetsAreCurrent(input.preference.template,
            state.source.destinations.map((d) => d.target))) {
        throw new HttpsError("failed-precondition",
          "Choose joining destinations from the current event setup.");
      }
      const saved = state.own?.preference;
      const settled = async (at: number): Promise<Setting["preference"]> =>
        input.preference.kind !== "configured" ? input.preference :
          {...input.preference, template: await withPlatformSenders(this.db,
            tx, input.context, input.preference.template, at,
            saved?.kind === "configured" ? saved.template : null)};
      const preference = await settled(now);
      const own: Setting = {schemaVersion: 1, settingId: settingId(input),
        context: input.context, groupId: input.groupId,
        workflowKind: input.workflowKind,
        revision: (state.own?.revision ?? 0) + 1,
        preference, sourceHash: state.source.hash,
        updatedBy: actorUid, createdAt: state.own?.createdAt ?? now,
        updatedAt: now};
      parseSetting(own, input, now);
      const savedReceipt: SettingReceipt = {revision: own.revision,
        createdAt: now};
      if (!validReceipt(savedReceipt)) throw invalidSource();
      const result = response("applied", {...state, own}, own.revision);
      const committedAt = this.clock();
      if (!Number.isSafeInteger(committedAt) || committedAt < now) {
        throw conflict();
      }
      if (committedAt !== now &&
          operationContentHash(await settled(committedAt)) !==
            operationContentHash(preference)) throw conflict();
      tx.set(this.db.collection(SETTINGS).doc(own.settingId), own);
      writeAssistanceReceipt(tx, receiptRef, {command: SETTING_RECEIPT_COMMAND,
        requestHash, nowMillis: now, result: savedReceipt});
      return result;
    });
  }

  private async read(tx: Transaction, actorUid: string, scope: SettingScope) {
    const [eventSnap, organizerSnap] = await tx.getAll(
      this.db.collection("events").doc(scope.context.eventId),
      this.db.collection("organizers").doc(scope.context.organizerId));
    const event = eventSnap.data();
    const organizer = organizerSnap.data();
    if (!validateEventDocument(event) ||
        event.organizerId !== scope.context.organizerId ||
        !validateOrganizerDocument(organizer)) throw invalidSource();
    if (!organizerCan(organizer as unknown as OrganizerDocument,
      actorUid, ["events", "door"])) {
      throw new HttpsError("permission-denied",
        "Only organizer managers can configure assistance.");
    }
    return readSettingState(this.db, tx, scope, eventSnap, this.clock);
  }
}

/**
 * A notice with the message module's senders in its order; what the caller
 * sent for them is ignored.
 */
async function withPlatformSenders(db: Firestore, tx: Transaction,
  context: SettingScope["context"], template: Template, now: number,
  saved: Template | null): Promise<Template> {
  if (template.setting.kind !== "enabled" ||
      template.setting.authority !== "executeWithinPolicy" ||
      template.kind !== "planChangeCommunication" &&
        template.kind !== "postEventFollowUp") return template;
  const kept = saved?.kind === template.kind ?
    saved.config.delivery.routes : [];
  const [first, ...rest] = (await platformSenders(db, tx, context,
    template.kind === "planChangeCommunication" ? "planChanged" : "followUp",
    now, kept)).map(({routeId, senderId}) => ({routeId, senderId}));
  if (!first) {
    throw new HttpsError("failed-precondition",
      "No event message sender is ready yet.");
  }
  const routes: typeof template.config.delivery.routes = [first, ...rest];
  // The two kinds are copied apart so each keeps its own type.
  return template.kind === "planChangeCommunication" ?
    {...template, config: {...template.config,
      delivery: {...template.config.delivery, routes}}} :
    {...template, config: {...template.config,
      delivery: {...template.config.delivery, routes}}};
}

type State = {
  scope: SettingScope; now: number; own: Setting | null;
  parent: Setting | null;
  source: ReturnType<typeof settingSource>;
  parentSource: ReturnType<typeof settingSource>;
};
/**
 * The setting as a manager reviews it: own and inherited preference, the
 * resolved status and the current setup. It reads no clock, so the live
 * console's view stores it as is.
 */
export function settingView(state: State):
  Omit<Response["view"], "serverTime"> &
  {setup: NonNullable<Response["view"]["setup"]>} {
  const {scope, own, source} = state;
  const {selected, template, status} = resolveSetting(state);
  return {...scope, sourceHash: source.hash,
    ownRevision: own?.revision ?? 0, own,
    origin: !selected ? "none" : selected.groupId === "event:whole" ?
      "event" : "group", status,
    effective: status === "configured" || status === "disabled" ?
      template : null,
    suggested: suggestedTemplate(scope.workflowKind),
    setup: {eventEnd: source.endAt, destinations: source.destinations}};
}
function response(outcome: Response["outcome"], state: State,
  operationRevision: number | null = null): Response {
  const value: Response = {outcome, operationRevision,
    view: {...settingView(state), serverTime: state.now}};
  if (!validateEventAssistanceSettingCallableResponse(value)) {
    throw invalidSource();
  }
  return value;
}

function conflict(): HttpsError {
  return new HttpsError("aborted",
    "Assistance settings changed. Refresh and retry.");
}
