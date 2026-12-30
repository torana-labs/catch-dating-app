import {requireActiveCrossPathsPairHold} from
  "../../../domain/connections/pairHoldValidation";
import {preparePairPlan} from "../../../domain/connections/pairPlanBooking";
import {
  freeSignUpBookingDeps,
  type SignUpForFreeEventDeps,
  signUpForFreeEventHandler,
} from "../../../domain/bookings/signUpForFreeEvent";
import {eligibleGuests} from "../../../platform/callables/policies";
import {validateEventBookingCallablePayload} from
  "../../../platform/generated/validators/eventBookingInput";
import {callable} from "../../../platform/callables/callable";

export const freeSignUpDeps: SignUpForFreeEventDeps = {
  ...freeSignUpBookingDeps,
  requirePairHold: requireActiveCrossPathsPairHold,
  preparePairPlan,
};

export const signUpForFreeEvent = callable({
  name: "signUpForFreeEvent",
  policy: eligibleGuests,
  input: validateEventBookingCallablePayload,
  handler: (request) => signUpForFreeEventHandler(request, freeSignUpDeps),
});
