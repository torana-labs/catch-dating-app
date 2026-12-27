import * as admin from "firebase-admin";
import {onDocumentWritten} from "firebase-functions/v2/firestore";
import {
  reconcileProgramResourceView,
  reconcileProgramWorkSummary,
} from "./programWorkViews";
import type {ProgramResourceKind} from "./programWorkViews";
import {defineProjections} from "../../platform/dispatch/runtime";
import {isProgramEvent} from "../../platform/records/programEvents";

const options = {retry: true};

/**
 * A programme's title, zone, status, capabilities or vehicle classes.
 * Served by dispatchOrganizerPrograms (issue #2451); it re-reads its sources,
 * so a retry or a replay converges.
 */
export const programWorkSummaryProjections = defineProjections(
  "organizerPrograms", [{
    id: "programWorkSummary", kind: "projection",
    when: () => true,
    run: (change, ctx) => reconcileProgramWorkSummary(ctx.db,
      change.documentId),
  }]);

/**
 * Reconciles the view of the source that changed, and the old view when the
 * source moved to another programme.
 * @param {ProgramResourceKind} kind The kind of resource.
 * @param {string} resourceId The source document id.
 * @param {FirebaseFirestore.DocumentData|undefined} before Old source data.
 * @param {FirebaseFirestore.DocumentData|undefined} after New source data.
 * @return {Promise<void>} Resolves once the views match.
 */
async function reconcileResource(kind: ProgramResourceKind,
  resourceId: string, before: FirebaseFirestore.DocumentData | undefined,
  after: FirebaseFirestore.DocumentData | undefined): Promise<void> {
  const programIds = new Set([before?.programId, after?.programId].filter(
    (id): id is string => typeof id === "string" && id.length > 0));
  for (const programId of programIds) {
    await reconcileProgramResourceView(admin.firestore(), kind, resourceId,
      programId);
  }
}

export const onProgramPickupPointViewChanged = onDocumentWritten({
  ...options, document: "programPickupPoints/{pickupPointId}",
}, (event) => reconcileResource("pickupPoint", event.params.pickupPointId,
  event.data?.before.data(), event.data?.after.data()));

export const programFunctionViewProjections = defineProjections("events", [{
  id: "programFunctionViewChanged", kind: "projection",
  includeProgramEvents: true,
  when: ({before, after}) => isProgramEvent(after ?? before),
  run: ({documentId, before, after}) =>
    reconcileResource("function", documentId, before, after),
}]);

/**
 * Dispatcher specs (issue #2451). Each body re-reads its sources, so a
 * retry or a replay converges.
 */
export const programHotelsProjections = defineProjections("programHotels", [
  {
    id: "programHotelViewChanged", kind: "projection",
    when: () => true,
    run: async (change) => {
      const {before, after, documentId} = change;
      await reconcileResource("hotel", documentId,
        before, after);
    },
  },
]);
