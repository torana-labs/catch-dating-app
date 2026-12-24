import {onCall} from "firebase-functions/v2/https";
import {requireActiveCrossPathsPairHold} from
  "../../domain/connections/pairHoldValidation";
import {preparePairPlan} from "../../domain/connections/pairPlanBooking";
import {appCheckCallableOptions} from "../../shared/callableOptions";
import {
  freeSignUpBookingDeps,
  type SignUpForFreeEventDeps,
  signUpForFreeEventHandler,
} from "../signUpForFreeEvent";

export const freeSignUpDeps: SignUpForFreeEventDeps = {
  ...freeSignUpBookingDeps,
  requirePairHold: requireActiveCrossPathsPairHold,
  preparePairPlan,
};

export const signUpForFreeEvent = onCall(appCheckCallableOptions, (request) =>
  signUpForFreeEventHandler(request, freeSignUpDeps)
);
