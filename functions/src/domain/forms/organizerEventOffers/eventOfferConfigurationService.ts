import type {PreviewEventOfferPreferencesCallableResponse} from
  "../../../platform/generated/previewEventOfferPreferencesCallableResponse";
import {createHash} from "crypto";
import {HttpsError} from "firebase-functions/v2/https";
import {validateEventDocument} from
  "../../../platform/generated/validators/eventDocument";
import {eventSourceRevision} from "../../events/eventSourceRevision";
import {canonicalJson, eventPaymentTermsFromPreferences,
  resolveEventPreferences} from
  "../../formats/eventSetupPreferences/resolve";
import {EventPreferenceError,
  OrganizerEventDefaults} from "../../formats/eventSetupPreferences/types";
import {projectEventPreferences} from
  "../../events/progressiveSetup/preferences";
import {authorizeSetupManager} from "../../events/progressiveSetup/service";
import {projectManagerEventSetupDefaults} from
  "../../formats/eventSetupDefaults/service";
import {eventSetupDefaultsDependencies} from
  "../../formats/eventSetupDefaults/dependencies";

import type {ConfigureEventOfferPreferencesCallablePayload} from
  "../../../platform/generated/configureEventOfferPreferencesCallablePayload";
import {validateConfigureEventOfferPreferencesCallablePayload} from
  "../../../platform/generated/validators/configureEventOfferPreferencesInput";
import {
  classifyCommandReceipt,
  commandReceiptRef,
  commandRequestHash,
  writeCommandReceipt,
} from "../../../platform/records/commandReceipts";
import {stageEventSetupPreferences} from
  "../../events/eventSetupPreferences";
import {isProgramEvent} from "../../../platform/records/programEvents";

export type ConfigureEventOfferPreferencesCommand =
  ConfigureEventOfferPreferencesCallablePayload;

export interface EventOfferConfigurationDependencies {
  db: FirebaseFirestore.Firestore;
  serverTimestamp: () => FirebaseFirestore.FieldValue;
  nowMillis: () => number;
}

const receiptCommand = "configureEventOfferPreferences";

export interface EventOfferConfigurationResult {
  eventId: string;
  preferencesRevision: number;
  replayed: boolean;
}

const ID = /^[A-Za-z0-9][A-Za-z0-9_-]{0,119}$/;
function validateCommand(command: ConfigureEventOfferPreferencesCommand) {
  if (!validateConfigureEventOfferPreferencesCallablePayload(command)) {
    throw new HttpsError("invalid-argument", "Invalid event offer settings.");
  }
}

/** An event with more offers than this is reviewed without the counts. */
const OFFERS_COUNTED = 1000;

/**
 * Who already has an offer when its terms are about to change: the guests who
 * keep the terms they were offered, and the drafts that new terms make stale.
 * An expired offer, and one the host says is paid, is neither.
 */
async function countExistingOffers(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore, {organizerId, eventId}:
    {organizerId: string; eventId: string}, nowMillis: number,
): Promise<PreviewEventOfferPreferencesCallableResponse["existingOffers"]> {
  const offers = await tx.get(db.collection("organizerEventOffers")
    .where("organizerId", "==", organizerId).where("eventId", "==", eventId)
    .select("status", "expiresAtMillis", "manualPayment.status")
    .limit(OFFERS_COUNTED + 1));
  if (offers.size > OFFERS_COUNTED) return undefined;
  const open = offers.docs.map((offer) => offer.data())
    .filter((offer) => offer.expiresAtMillis > nowMillis);
  return {
    offered: open.filter((offer) => offer.status === "offered" &&
      offer.manualPayment?.status !== "hostAttestedReceived").length,
    drafts: open.filter((offer) => offer.status === "draft").length,
  };
}

function digest(value: unknown): string {
  return createHash("sha256").update(canonicalJson(value)).digest("hex");
}

interface ConfigurationParams {
  actorUid: string;
  command: ConfigureEventOfferPreferencesCommand;
  deps: EventOfferConfigurationDependencies;
}

/** Uses the same authoritative resolution for review and commit. */
export function configureEventOfferPreferences(params: ConfigurationParams & {
  previewOnly: true;
}): Promise<PreviewEventOfferPreferencesCallableResponse>;
export function configureEventOfferPreferences(params: ConfigurationParams & {
  previewOnly?: false;
}): Promise<EventOfferConfigurationResult>;
export async function configureEventOfferPreferences(params:
  ConfigurationParams & {previewOnly?: boolean}
): Promise<EventOfferConfigurationResult |
  PreviewEventOfferPreferencesCallableResponse> {
  const {actorUid, deps} = params;
  const {countExistingOffers: countOffers, ...command} = params.command;
  if (!ID.test(actorUid)) {
    throw new HttpsError("unauthenticated", "Sign in first.");
  }
  validateCommand(params.command);
  if (command.expectedActorUid && command.expectedActorUid !== actorUid) {
    throw new HttpsError("permission-denied", "The signed-in account changed.");
  }
  const {db} = deps;
  const receiptId = digest(["event-offer-configuration-v1", actorUid,
    command.organizerId, command.requestId]);
  const requestHash = commandRequestHash(actorUid, command);
  const eventRef = db.collection("events").doc(command.eventId);
  const preferencesRef = db.collection("eventSetupPreferences")
    .doc(command.eventId);
  // receiptId is already a SHA-256 digest, so no uid sits in the document id.
  const receiptRef = commandReceiptRef(db, receiptCommand, receiptId);
  return db.runTransaction(async (tx) => {
    const [organizerSnap, deletedSnap, eventSnap, defaultsSnap,
      preferencesSnap, receiptSnap] = await Promise.all([
      tx.get(db.collection("organizers").doc(command.organizerId)),
      tx.get(db.collection("deletedUsers").doc(actorUid)),
      tx.get(eventRef),
      tx.get(db.collection("organizerEventSetupDefaults")
        .doc(command.organizerId)),
      tx.get(preferencesRef), tx.get(receiptRef),
    ]);
    const organizer = authorizeSetupManager(organizerSnap, deletedSnap,
      actorUid);
    const event = eventSnap.data();
    if (!event || isProgramEvent(event) ||
        event.organizerId !== command.organizerId ||
        event.organizerId !== undefined &&
        event.organizerId !== command.organizerId) {
      throw new HttpsError("not-found",
        "We couldn't find that event. It may have been removed.");
    }
    if (!validateEventDocument(event)) {
      throw new HttpsError("failed-precondition",
        "This event couldn’t be read. Contact support.");
    }
    // The receipt check stays ahead of the revision fences, so an exact
    // retry replays even after later settings moved the revision on.
    const lookup = classifyCommandReceipt<{
      appliedPreferencesRevision?: number;
    }>(receiptSnap, {command: receiptCommand, requestHash,
      nowMillis: deps.nowMillis()});
    if (lookup.kind !== "none") {
      if (params.previewOnly) {
        throw new HttpsError("already-exists",
          "This settings request is already committed. Reload settings.");
      }
      const applied = lookup.kind === "replay" ?
        lookup.result?.appliedPreferencesRevision : undefined;
      if (typeof applied !== "number" || !Number.isSafeInteger(applied) ||
          applied < 1) {
        throw new HttpsError("already-exists",
          "This was already saved with different details. Refresh and try " +
            "again.");
      }
      return {eventId: command.eventId, preferencesRevision: applied,
        replayed: true};
    }
    if (event.status !== "active") {
      throw new HttpsError("failed-precondition",
        "This event was canceled, so you can't change its offers.");
    }
    const currentSourceRevision = eventSourceRevision(event);
    const saved = projectEventPreferences(preferencesSnap.data(),
      command.organizerId, command.eventId);
    const revision = saved?.revision ?? 0;
    if (revision >= 1_000_000_000) {
      throw new HttpsError("failed-precondition",
        "These event settings have reached their limit of changes. Contact " +
          "support.");
    }
    if (currentSourceRevision !== command.expectedEventSourceRevision ||
        revision !== command.expectedPreferencesRevision) {
      throw new HttpsError("aborted", "Event settings changed. Reload them.",
        {reason: "event-preferences-review-stale",
          requestId: command.requestId, eventId: command.eventId,
          organizerId: command.organizerId});
    }
    const projected = projectManagerEventSetupDefaults(command.organizerId,
      organizer, defaultsSnap.data(), eventSetupDefaultsDependencies(db));
    const hostDefaults = organizer.hostDefaults as
      Record<string, unknown> | undefined;
    const defaults: OrganizerEventDefaults = {
      revision: projected.preferencesRevision,
      ...(projected.timezone === null ? {} : {timezone: projected.timezone}),
      ...(hostDefaults?.eventPolicy ? {eventPolicy:
        hostDefaults.eventPolicy as
          OrganizerEventDefaults["eventPolicy"]} : {}),
      eventSetup: projected.preferences,
    };
    let preferences;
    try {
      // Terms are in the event's own currency, not the one in the defaults.
      preferences = resolveEventPreferences({defaults, intents: command.intents,
        reviewedDefaultsHash: command.reviewedDefaultsHash,
        event: {eventId: command.eventId, currency: event.currency,
          eventMarketId: event.eventMarketId,
          discoveryMarketId: event.discoveryMarketId}});
    } catch (error) {
      if (error instanceof EventPreferenceError) {
        throw new HttpsError(error.code === "stale" ? "aborted" :
          "invalid-argument", error.message, error.code === "stale" ?
          {reason: "event-preferences-review-stale",
            requestId: command.requestId, eventId: command.eventId,
            organizerId: command.organizerId} : undefined);
      }
      throw error;
    }
    const paymentTerms = eventPaymentTermsFromPreferences(preferences,
      revision + 1);
    const candidate = projectEventPreferences({organizerId: command.organizerId,
      eventId: command.eventId, revision: revision + 1,
      preferences, paymentTerms}, command.organizerId, command.eventId);
    if (!candidate) throw new HttpsError("internal", "Missing candidate.");
    if (params.previewOnly) {
      const existingOffers = countOffers ? await countExistingOffers(
        tx, db, command, deps.nowMillis()) : undefined;
      return {organizerId: command.organizerId, eventId: command.eventId,
        requestId: command.requestId,
        eventSourceRevision: currentSourceRevision, current: saved,
        candidate,
        existingOffersKeepOriginalTerms: true,
        ...(existingOffers ? {existingOffers} : {})};
    }
    stageEventSetupPreferences(tx, db, {organizerId: command.organizerId,
      eventId: command.eventId, revision: revision + 1, preferences,
      paymentTerms, updatedByUid: actorUid, updatedAt: deps.serverTimestamp()});
    writeCommandReceipt(tx, receiptRef, {command: receiptCommand,
      retention: "request", requestHash,
      result: {appliedPreferencesRevision: revision + 1},
      nowMillis: deps.nowMillis()});
    return {eventId: command.eventId, preferencesRevision: revision + 1,
      replayed: false};
  });
}
