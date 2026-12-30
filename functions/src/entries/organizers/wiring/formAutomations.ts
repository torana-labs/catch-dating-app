import {onDocumentWritten} from "firebase-functions/v2/firestore";
import {onSchedule} from "firebase-functions/v2/scheduler";
import {programMomentSends} from "../../../domain/programmes/momentSends";
import {dispatchMomentRun} from "../../../domain/messaging/moments/momentRunner";
import {buildMomentRunnerDeps} from "../../../domain/messaging/moments/momentWiring";
import {organizerContactIdentityKey} from "../../../domain/audience/organizerAudienceSecrets";
import {
  automateFormResponse,
  automationPlatformDeps,
  type AutomationRunDeps,
  dispatchOrganizerApplicationAutomations,
  dispatchOrganizerAttendanceAutomations,
  processDueOrganizerAutomations,
} from "../../../domain/messaging/organizerFormAutomations";
import {readRecordIfAny} from
  "../../../platform/records/checkedReads";
import {validateOrganizerApplicationDocument} from
  "../../../platform/generated/validators/organizerApplicationDocument";
import {validateOrganizerContactEventEdgeDocument} from
  "../../../platform/generated/validators/organizerContactEventEdgeDocument";
import {validateOrganizerFormResponseDocument} from
  "../../../platform/generated/validators/organizerFormResponseDocument";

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
      readRecordIfAny(event.data?.before,
        validateOrganizerFormResponseDocument),
      readRecordIfAny(event.data?.after,
        validateOrganizerFormResponseDocument),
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
      readRecordIfAny(event.data?.before,
        validateOrganizerApplicationDocument),
      readRecordIfAny(event.data?.after,
        validateOrganizerApplicationDocument),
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
      readRecordIfAny(event.data?.before,
        validateOrganizerContactEventEdgeDocument),
      readRecordIfAny(event.data?.after,
        validateOrganizerContactEventEdgeDocument),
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
