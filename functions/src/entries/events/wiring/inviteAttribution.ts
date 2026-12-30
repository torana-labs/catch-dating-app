import {onDocumentWritten} from "firebase-functions/v2/firestore";
import {rebuildOrganizerContact} from
  "../../../domain/audience/organizerAudienceProjection";
import type {OrganizerContactEventEdgeDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {sourceVersionOf} from "../../../platform/records/sourceVersion";
import {
  type AttributionProjectionDeps,
  attributionProjectionPlatformDeps,
  projectEventInviteAttributionEvent,
} from "../../../domain/events/eventInviteAttributionProjection";
import {docIfAny} from "../../../platform/callables/validation";

export const attributionProjectionDeps: AttributionProjectionDeps = {
  ...attributionProjectionPlatformDeps,
  rebuildContact: rebuildOrganizerContact,
};

export const onOrganizerContactEventEdgeInviteAttributed = onDocumentWritten(
  {document: "organizerContactEventEdges/{edgeId}", retry: true},
  async (event) => {
    await projectEventInviteAttributionEvent(event.params.edgeId,
      docIfAny<OrganizerContactEventEdgeDocument>(event.data?.before),
      sourceVersionOf(event.data?.after), attributionProjectionDeps);
  }
);
