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

export const attributionProjectionDeps: AttributionProjectionDeps = {
  ...attributionProjectionPlatformDeps,
  rebuildContact: rebuildOrganizerContact,
};

export const onOrganizerContactEventEdgeInviteAttributed = onDocumentWritten(
  {document: "organizerContactEventEdges/{edgeId}", retry: true},
  async (event) => {
    await projectEventInviteAttributionEvent(event.params.edgeId,
      event.data?.before.data() as
        OrganizerContactEventEdgeDocument | undefined,
      sourceVersionOf(event.data?.after), attributionProjectionDeps);
  }
);
