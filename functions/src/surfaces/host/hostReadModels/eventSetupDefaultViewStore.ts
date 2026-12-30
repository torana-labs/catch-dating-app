import * as admin from "firebase-admin";
import {logger} from "firebase-functions";
import type {
  HostEventSetupDefaultViewDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {
  EventSetupDefaultsDependencies,
  projectManagerEventSetupDefaults,
} from "../../../domain/formats/eventSetupDefaults/service";
import {eventSetupDefaultsDependencies} from
  "../../../domain/formats/eventSetupDefaults/dependencies";
import {appManagerEventSetupDefaults} from
  "../../../domain/formats/eventSetupDefaults/appDefaultsView";
import {
  defaultCollectionMethods,
  OrganizerCollectionMethods,
  parseCollectionMethods,
} from "../../../domain/formats/eventSetupDefaults/collectionMethods";
import {SourceInvalidError, stage} from "./support/sourceInvalid";
import {planViewWrite, ViewOutcome} from "./support/viewWrite";
import {readCopy, readRecord} from
  "../../../platform/records/checkedReads";
import {validateHostEventSetupDefaultViewDocument} from
  "../../../platform/generated/validators/hostEventSetupDefaultViewDocument";
import {validateOrganizerDocument} from
  "../../../platform/generated/validators/organizerDocument";

export const eventSetupDefaultViewsCollection = "hostEventSetupDefaultViews";

export type EventSetupDefaultViewOutcome = ViewOutcome;

export interface EventSetupDefaultViewStoreDeps {
  now: () => FirebaseFirestore.Timestamp;
  /** The same preference policy the defaults commands bind. */
  defaults: (db: FirebaseFirestore.Firestore) =>
    Pick<EventSetupDefaultsDependencies, "validateAndHashPreferences">;
}

const defaultDeps: EventSetupDefaultViewStoreDeps = {
  now: () => admin.firestore.Timestamp.now(),
  defaults: eventSetupDefaultsDependencies,
};

type ManagerDefaults = NonNullable<HostEventSetupDefaultViewDocument["view"]>;

/**
 * The previous document's view and collection methods, kept when the source
 * is invalid. A view written before collectionMethods moved beside it is
 * stripped the same way; its methods come from that view's preferences, else
 * all off, the way the projection reads documents without them.
 */
function keptView(previous: HostEventSetupDefaultViewDocument | null): {
  view: ManagerDefaults | null;
  collectionMethods: OrganizerCollectionMethods | null;
} {
  const view = previous?.view ?? null;
  if (view === null) return {view: null, collectionMethods: null};
  const legacy = (view.preferences as Record<string, unknown>)
    .collectionMethods;
  const collectionMethods =
    parseCollectionMethods(previous?.collectionMethods) ??
    parseCollectionMethods(legacy) ?? defaultCollectionMethods();
  // Rebuilt through the app copy, so a kept view carries what a fresh one
  // would: no collectionMethods, and the page older Host builds show while
  // the link is on.
  const kept = appManagerEventSetupDefaults({...view,
    preferences: {...view.preferences, collectionMethods}} as
    Parameters<typeof appManagerEventSetupDefaults>[0]);
  return {view: kept as ManagerDefaults, collectionMethods};
}

/**
 * Re-evaluates hostEventSetupDefaultViews/{organizerId} from the organizer
 * and its organizerEventSetupDefaults document in one transaction, with the
 * projection and hashes the defaults commands are fenced by. Writes only
 * when the projection changed. An invalid source from the projection
 * records sourceCoverage invalidSource and keeps the previous view, so a
 * trigger never retries forever on it; any other error throws, so the
 * trigger retries. An organizer that is gone has no view.
 */
export async function reconcileEventSetupDefaultView(
  db: FirebaseFirestore.Firestore,
  organizerId: string,
  deps: EventSetupDefaultViewStoreDeps = defaultDeps
): Promise<EventSetupDefaultViewOutcome> {
  const outcome = await db.runTransaction(async (tx):
    Promise<EventSetupDefaultViewOutcome> => {
    const viewRef = db.collection(eventSetupDefaultViewsCollection)
      .doc(organizerId);
    const [organizerSnap, defaultsSnap, viewSnap] = await Promise.all([
      tx.get(db.collection("organizers").doc(organizerId)),
      tx.get(db.collection("organizerEventSetupDefaults").doc(organizerId)),
      tx.get(viewRef),
    ]);
    if (!organizerSnap.exists) {
      if (viewSnap.exists) tx.delete(viewRef);
      return {kind: "removed", existed: viewSnap.exists};
    }
    const previous = viewSnap.exists ?
      readCopy(viewSnap,
        validateHostEventSetupDefaultViewDocument) : null;
    const raw = defaultsSnap.data();
    let view: ManagerDefaults | null;
    let collectionMethods: OrganizerCollectionMethods | null;
    let invalid: SourceInvalidError | null = null;
    try {
      // The defaults document owns every preference; without one only the
      // organizer's legacy hostDefaults can be malformed.
      const source = raw === undefined ? "organizers" :
        "organizerEventSetupDefaults";
      const projected = stage(source, () => projectManagerEventSetupDefaults(
        organizerId, readRecord(organizerSnap,
          validateOrganizerDocument), raw,
        {...deps.defaults(db), db,
          serverTimestamp: admin.firestore.FieldValue.serverTimestamp}));
      // Published Host apps refuse preference keys they do not know, so
      // view.preferences leaves collectionMethods out and the document
      // carries them beside the view. A view written before this differs,
      // so its next evaluation rewrites it.
      view = appManagerEventSetupDefaults(projected) as ManagerDefaults;
      collectionMethods = projected.preferences.collectionMethods ??
        defaultCollectionMethods();
    } catch (error) {
      if (!(error instanceof SourceInvalidError)) throw error;
      invalid = error;
      ({view, collectionMethods} = keptView(previous));
    }
    const next = {
      sourceCoverage: invalid === null ? "complete" as const :
        "invalidSource" as const,
      incompleteSource: invalid?.source ?? null,
      view,
      ...(collectionMethods === null ? {} : {collectionMethods}),
    };
    const plan = planViewWrite(previous, {schemaVersion: 1 as const,
      organizerId, ...next}, deps.now());
    if (!plan.unchanged) tx.set(viewRef, plan.document);
    if (invalid !== null) {
      return {kind: "invalidSource", source: invalid.source,
        detail: invalid.detail, revision: plan.revision,
        written: !plan.unchanged};
    }
    return plan.unchanged ? {kind: "unchanged", revision: plan.revision} :
      {kind: "complete", revision: plan.revision};
  });
  // Logged once per committed evaluation, not once per transaction attempt.
  if (outcome.kind === "invalidSource") {
    logger.error("Host event setup defaults view read an invalid source.", {
      organizerId,
      source: outcome.source,
      detail: outcome.detail,
    });
  }
  return outcome;
}

export interface EventSetupDefaultViewBackfillReport {
  viewExists: boolean;
  outcome: EventSetupDefaultViewOutcome | null;
}

/** Explicit organizer scope. Without apply it only reports current state. */
export async function backfillEventSetupDefaultView(
  db: FirebaseFirestore.Firestore,
  organizerId: string,
  apply: boolean
): Promise<EventSetupDefaultViewBackfillReport> {
  const outcome = apply ?
    await reconcileEventSetupDefaultView(db, organizerId) : null;
  const view = await db.collection(eventSetupDefaultViewsCollection)
    .doc(organizerId).get();
  return {viewExists: view.exists, outcome};
}
