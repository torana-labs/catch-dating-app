import {prepareResponseSummaryRedaction} from
  "../../hostReadModels/responseSummaryRedaction";
import {
  formResponsePlatformDeps,
  withdrawOrganizerFormResponseHandler,
} from "../organizerFormResponses";
import {linkHolder} from "../../platform/callables/policies";
import {validateWithdrawOrganizerFormResponseCallablePayload} from
  "../../shared/generated/validators/withdrawOrganizerFormResponseInput";
import {callableWithLimits} from "../../platform/callables/callable";

const withdrawalCallableLimits = {timeoutSeconds: 60, maxInstances: 40};

export const withdrawOrganizerFormResponse = callableWithLimits(
  withdrawalCallableLimits,
  {
    name: "withdrawOrganizerFormResponse",
    policy: linkHolder("form draft or response link"),
    input: validateWithdrawOrganizerFormResponseCallablePayload,
    handler: (request) => withdrawOrganizerFormResponseHandler(request, {
      ...formResponsePlatformDeps,
      prepareSummaryRedaction: prepareResponseSummaryRedaction,
    }),
  },
);
