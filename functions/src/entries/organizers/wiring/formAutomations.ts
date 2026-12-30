import {onDocumentWritten} from "firebase-functions/v2/firestore";
import {onSchedule} from "firebase-functions/v2/scheduler";
import {programMomentSends} from "../../../domain/programmes/momentSends";
import {dispatchMomentRun} from "../../../domain/messaging/moments/momentRunner";
import {buildMomentRunnerDeps} from "../../../domain/messaging/moments/momentWiring";
import type {
  OrganizerApplicationDocument,
  OrganizerContactEventEdgeDocument,
  OrganizerFormResponseDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {organizerContactIdentityKey} from "../../../domain/audience/organizerAudienceSecrets";
import {
  automateFormResponse,
  automationPlatformDeps,
  type AutomationRunDeps,
  dispatchOrganizerApplicationAutomations,
  dispatchOrganizerAttendanceAutomations,
  processDueOrganizerAutomations,
} from "../../../domain/messaging/organizerFormAutomations";
import {docIfAny} from "../../../platform/callables/validation";

export const automationRunDeps: AutomationRunDeps = {
  ...automationPlatformDeps,
  dispatchMomentRun: (runId) =>
    dispatchMomentRun(buildMomentRunnerDeps(programMomentSends), runId),
};

export const onOrganizerFormResponseAutomated = onDocumentWritten(
  {
    document: "organizerFormResponses/{responseId}",
    retry: true,
    timeoutSeconds: 300,
    maxInstances: 20,
    secrets: [organizerContactIdentityKey],
  },
  (event) =>
    automateFormResponse(
      event.params.responseId,
      docIfAny<OrganizerFormResponseDocument>(event.data?.before),
      docIfAny<OrganizerFormResponseDocument>(event.data?.after),
      automationRunDeps,
    ),
);

export const onOrganizerApplicationAutomated = onDocumentWritten(
  {
    document: "organizerApplications/{applicationId}",
    retry: true,
    timeoutSeconds: 300,
    maxInstances: 20,
    secrets: [organizerContactIdentityKey],
  },
  (event) =>
    dispatchOrganizerApplicationAutomations(
      event.params.applicationId,
      docIfAny<OrganizerApplicationDocument>(event.data?.before),
      docIfAny<OrganizerApplicationDocument>(event.data?.after),
      automationRunDeps,
    ),
);

export const onOrganizerAttendanceAutomated = onDocumentWritten(
  {
    document: "organizerContactEventEdges/{edgeId}",
    retry: true,
    timeoutSeconds: 300,
    maxInstances: 20,
    secrets: [organizerContactIdentityKey],
  },
  (event) =>
    dispatchOrganizerAttendanceAutomations(
      event.params.edgeId,
      docIfAny<OrganizerContactEventEdgeDocument>(event.data?.before),
      docIfAny<OrganizerContactEventEdgeDocument>(event.data?.after),
      automationRunDeps,
    ),
);

export const retryOrganizerAutomations = onSchedule(
  {
    schedule: "every 1 minutes",
    timeoutSeconds: 300,
    maxInstances: 1,
    secrets: [organizerContactIdentityKey],
  },
  () => processDueOrganizerAutomations(automationRunDeps),
);
