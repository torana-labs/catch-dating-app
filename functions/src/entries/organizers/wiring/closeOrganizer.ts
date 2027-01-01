import * as admin from "firebase-admin";
import {closeOrganizerHandler, type CloseOrganizerSteps} from
  "../../../domain/organizers/closeOrganizer";
import {countOrganizerChargedMembers, prepareStopMembershipSales} from
  "../../../domain/payments/hostMemberships/organizerClosing";
import {endToolsOnlyPlan} from
  "../../../domain/payments/money/organizerBillingPlan";
import {razorpayKeySecret} from "../../../domain/payments/razorpay";
import {callableWithSecrets} from "../../../platform/callables/callable";
import {organizerOwner} from "../../../platform/callables/policies";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {validateCloseOrganizerCallablePayload} from
  "../../../platform/generated/validators/closeOrganizerInput";

export const closeOrganizerSteps: CloseOrganizerSteps = {
  countChargedMembers: countOrganizerChargedMembers,
  prepareStopMemberships: prepareStopMembershipSales,
  endBillingPlan: (organizerId, ownerUid) =>
    endToolsOnlyPlan(organizerId, ownerUid),
};

// Ending an unpaid plan cancels its payment link, which needs the key.
export const closeOrganizer = callableWithSecrets([razorpayKeySecret], {}, {
  name: "closeOrganizer",
  policy: organizerOwner,
  input: validateCloseOrganizerCallablePayload,
  handler: (request) => closeOrganizerHandler(request, {
    db: () => admin.firestore(), now: Date.now, checkRateLimit,
    steps: closeOrganizerSteps}),
});
