import {readBefore} from
  "../../../platform/records/checkedReads";
import {onDocumentWritten} from "firebase-functions/v2/firestore";
import {rebuildOrganizerContact} from
  "../../../domain/audience/organizerAudienceProjection";
import {sourceVersionOf} from "../../../platform/records/sourceVersion";
import {
  type AttributionProjectionDeps,
  attributionProjectionPlatformDeps,
  projectEventInviteAttributionEvent,
} from "../../../domain/events/eventInviteAttributionProjection";
import {validateOrganizerContactEventEdgeDocument} from
  "../../../platform/generated/validators/organizerContactEventEdgeDocument";

export const attributionProjectionDeps: AttributionProjectionDeps = {
  ...attributionProjectionPlatformDeps,
  rebuildContact: rebuildOrganizerContact,
};

export const onOrganizerContactEventEdgeInviteAttributed = onDocumentWritten(
  {document: "organizerContactEventEdges/{edgeId}", retry: true},
  async (event) => {
    await projectEventInviteAttributionEvent(event.params.edgeId,
      readBefore(event.data?.before,
        validateOrganizerContactEventEdgeDocument),
      sourceVersionOf(event.data?.after), attributionProjectionDeps);
  }
);
