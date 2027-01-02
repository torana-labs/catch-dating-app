import {HttpsError} from "firebase-functions/v2/https";
import type {UpdatePrivateEventPreferencesCallablePayload} from
  "../../../platform/generated/updatePrivateEventPreferencesCallablePayload";
import {validateUpdatePrivateEventPreferencesCallablePayload} from
  "../../../platform/generated/validators/updatePrivateEventPreferencesInput";
import {validateResolvedEventPreferences} from
  "../../../platform/generated/validators/resolvedEventPreferences";
import {validateEventPaymentTerms} from
  "../../../platform/generated/validators/eventPaymentTerms";
import {
  canonicalJson, eventPaymentTermsFromPreferences, resolveEventPreferences,
  storedEventPaymentTerms,
} from "../../formats/eventSetupPreferences/resolve";
import {EventPreferenceError, EventPreferenceIntents,
  OrganizerEventDefaults, PreferenceIntent} from
  "../../formats/eventSetupPreferences/types";
import {projectManagerEventSetupDefaults} from
  "../../formats/eventSetupDefaults/service";
import {eventSetupDefaultsDependencies} from
  "../../formats/eventSetupDefaults/dependencies";
import {
  assertReceipt, authorizeSetupManager, hashRequest,
  ProgressiveSetupDependencies, ProgressiveSetupResult, receiptFor,
  requireRevision,
} from "./service";
import {stageEventSetupPreferences} from
  "../eventSetupPreferences";

/** Saves event preferences without changing existing offers or defaults. */
export async function updatePrivateEventPreferences(params: {
  actorUid: string;
  command: UpdatePrivateEventPreferencesCallablePayload;
  deps: ProgressiveSetupDependencies;
}): Promise<ProgressiveSetupResult> {
  const {actorUid, command, deps} = params;
  if (!actorUid) {
    throw new HttpsError("unauthenticated", "Sign in first.");
  }
  if (!validateUpdatePrivateEventPreferencesCallablePayload(command)) {
    throw new HttpsError("invalid-argument", "Invalid event preferences.");
  }
  if (command.expectedActorUid && command.expectedActorUid !== actorUid) {
    throw new HttpsError("permission-denied", "The signed-in account changed.");
  }
  const {db} = deps;
  const eventRef = db.collection("events").doc(command.eventId);
  const preferencesRef = db.collection("eventSetupPreferences")
    .doc(command.eventId);
  const receiptRef = receiptFor(db, actorUid, command.organizerId,
    command.requestId);
  const requestHash = hashRequest("preferences", command);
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
    if (!event || event.organizerId !== command.organizerId) {
      throw new HttpsError("not-found",
        "We couldn't find that event. It may have been removed.");
    }
    // Replays report the original commit, even after later edits/cancellation.
    if (receiptSnap.exists) {
      assertReceipt(receiptSnap.data()!, "preferences", actorUid,
        command.organizerId, requestHash, command.eventId);
      return {eventId: command.eventId,
        setupRevision: receiptSnap.data()!.appliedRevision, replayed: true};
    }
    if (event.publicationState !== "private" || event.status !== "active") {
      throw new HttpsError("failed-precondition",
        "Only active private event preferences can be edited here.");
    }
    const setupRevision = requireRevision(event);
    const saved = projectEventPreferences(preferencesSnap.data(),
      command.organizerId, command.eventId);
    const revision = saved?.revision ?? 0;
    if (revision >= 1_000_000_000) {
      throw new HttpsError("failed-precondition",
        "These event settings have reached their limit of changes. Contact " +
          "support.");
    }
    if (setupRevision !== command.expectedSetupRevision ||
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
      preferences = resolveEventPreferences({defaults,
        intents: withSavedOptionalIntents(command.intents as
          EventPreferenceIntents, saved?.preferences as
          Record<string, unknown> | undefined),
        reviewedDefaultsHash: command.reviewedDefaultsHash,
        // Terms are in the event's own currency, not the defaults' one.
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
    // Validate the exact persisted/read shape, not a permissive internal type.
    projectEventPreferences({organizerId: command.organizerId,
      eventId: command.eventId, revision: revision + 1,
      preferences, paymentTerms}, command.organizerId, command.eventId);
    stageEventSetupPreferences(tx, db, {organizerId: command.organizerId,
      eventId: command.eventId, revision: revision + 1, preferences,
      paymentTerms, updatedByUid: actorUid, updatedAt: deps.serverTimestamp()});
    tx.update(eventRef, {setupRevision: setupRevision + 1,
      updatedAt: deps.serverTimestamp()});
    tx.create(receiptRef, {operation: "preferences", actorUid,
      organizerId: command.organizerId, requestHash, eventId: command.eventId,
      appliedRevision: setupRevision + 1, createdAt: deps.serverTimestamp()});
    return {eventId: command.eventId, setupRevision: setupRevision + 1,
      replayed: false};
  });
}

/** Intents added after the first ten are optional. A command that leaves one
 * out (an older client, or a screen that edits other settings) keeps the
 * event's saved choice instead of resetting it; with none saved it inherits.
 */
export const optionalPreferenceIntents =
  ["bookingMode", "waitlistEnabled"] as const;

export function withSavedOptionalIntents(intents: EventPreferenceIntents,
  saved: Record<string, unknown> | undefined): EventPreferenceIntents {
  const next = {...intents} as Record<string, unknown>;
  for (const key of optionalPreferenceIntents) {
    if (next[key] !== undefined) continue;
    const field = saved?.[key] as {value?: unknown; source?: unknown} |
      undefined;
    if (!field) continue;
    const intent: PreferenceIntent<unknown> | undefined =
      field.source === "organizer" ? {mode: "inherit"} :
        field.source === "cleared" ? {mode: "clear"} :
          field.source === "event" && field.value !== null &&
            field.value !== undefined ? {mode: "set", value: field.value} :
            undefined;
    if (intent) next[key] = intent;
  }
  return next as unknown as EventPreferenceIntents;
}

/** Current-manager projection; never returns actor metadata or extra fields. */
export function projectEventPreferences(
  raw: FirebaseFirestore.DocumentData | undefined,
  organizerId: string, eventId: string
) {
  if (!raw) return null;
  // Terms saved before the payment link replaced the reusable page read in
  // the current shape; their preferences are unchanged.
  const paymentTerms = storedEventPaymentTerms(raw.paymentTerms) as
    FirebaseFirestore.DocumentData;
  if (raw.organizerId !== organizerId || raw.eventId !== eventId ||
      !Number.isSafeInteger(raw.revision) || raw.revision < 1 ||
      raw.revision > 1_000_000_000 ||
      !validateResolvedEventPreferences(raw.preferences) ||
      !validateEventPaymentTerms(paymentTerms) ||
      paymentTerms.revision !== raw.revision) {
    throw new HttpsError("failed-precondition",
      "These event settings couldn’t be read. Contact support.");
  }
  if (canonicalJson(eventPaymentTermsFromPreferences(raw.preferences,
    raw.revision)) !== canonicalJson(paymentTerms)) {
    throw new HttpsError("failed-precondition",
      "Event payment terms do not match the reviewed settings.");
  }
  return {revision: raw.revision as number, preferences: raw.preferences,
    paymentTerms};
}
