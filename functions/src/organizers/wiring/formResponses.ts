import {onCall} from "firebase-functions/v2/https";
import {prepareResponseSummaryRedaction} from
  "../../hostReadModels/responseSummaryRedaction";
import {appCheckCallableOptionsWithLimits} from
  "../../shared/callableOptions";
import {
  formResponsePlatformDeps,
  withdrawOrganizerFormResponseHandler,
} from "../organizerFormResponses";

const withdrawalCallableLimits = {timeoutSeconds: 60, maxInstances: 40};

export const withdrawOrganizerFormResponse = onCall(
  appCheckCallableOptionsWithLimits(withdrawalCallableLimits),
  (request) => withdrawOrganizerFormResponseHandler(request, {
    ...formResponsePlatformDeps,
    prepareSummaryRedaction: prepareResponseSummaryRedaction,
  })
);
