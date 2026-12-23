import {onCall} from "firebase-functions/v2/https";
import {prepareResponseSummaryRedaction} from
  "../../hostReadModels/responseSummaryRedaction";
import {appCheckCallableOptionsWithLimits} from
  "../../shared/callableOptions";
import {
  formResponsePlatformDeps,
  publicCallableLimits,
  withdrawOrganizerFormResponseHandler,
} from "../organizerFormResponses";

export const withdrawOrganizerFormResponse = onCall(
  appCheckCallableOptionsWithLimits(publicCallableLimits),
  (request) => withdrawOrganizerFormResponseHandler(request, {
    ...formResponsePlatformDeps,
    prepareSummaryRedaction: prepareResponseSummaryRedaction,
  })
);
