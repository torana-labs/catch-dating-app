import * as admin from "firebase-admin";
import {CallableRequest} from "firebase-functions/v2/https";
import {queueAccessApplicationErasure} from
  "../../../surfaces/admin/accessApplicationErasure";
import {queueTryItWorkspaceErasure} from
  "../../../surfaces/website/commands/tryItWorkspaceErasure";
import {releaseCrossPathsPairHold} from "../../../domain/connections/crossPaths/pairHolds";
import {endAccountHostMemberships} from
  "../../../domain/payments/hostMemberships/accountDeletion";
import {queueDeletedAccountBookingPayments} from
  "../../../domain/payments/bookingPayments";
import {
  queueHostProfileErasure,
  removeOrganizerHostIdentity,
} from "../../../domain/organizers/hostIdentityErasure";
import {
  queueInviteOwnerErasure,
  queueSentInviteErasure,
} from "../../../domain/events/inviteLinkErasure";
import {assertOwnerMayDeleteAccount, closeOwnedOrganizers,
  previewAccountDeletionHandler} from
  "../../../domain/organizers/closeOrganizer";
import {closeOrganizerSteps} from
  "../../organizers/wiring/closeOrganizer";
import {callable, callableWithSecrets, noPayload} from
  "../../../platform/callables/callable";
import {signedIn} from "../../../platform/callables/policies";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {
  accountDeletionPlatformDeps,
  requestAccountDeletionHandler,
  type AccountDeletionContextSteps,
} from "../../../domain/safety/accountDeletion";
import {removeNameFromContests} from
  "../../../domain/live/eventSuccess/contestNameErasure";
import {cancelBookingsBeforeDeletion, type DeletionBookingDeps} from
  "../../../domain/bookings/accountDeletionBookings";
import {cancelEventSignUpHandler, safetyCancelSignUpDeps} from
  "../../../domain/bookings/cancelEventSignUp";
import {cancelPaidEventAdmission} from
  "../../../domain/bookings/eventCheckout/eventPaymentCancellation";
import {leaveEventWaitlistHandler, safetyLeaveWaitlistDeps} from
  "../../../domain/bookings/joinEventWaitlist";
import {readPublicPaidAdmission} from
  "../../../domain/bookings/publicRegistration/admissionProof";
import {cancelPaidOfferForCancelledEvent} from
  "../../../domain/forms/offerPayments/offerPaymentCancellation";
import {publicPaymentLedger} from
  "../../../domain/payments/publicEventPayments";
import {razorpayKeySecret} from "../../../domain/payments/razorpay";
import {stripeSecretKey} from "../../../domain/payments/stripe";
import {guestRequest} from "../../../domain/safety/accountActionBookings";
import {deleteAccountEventParticipations} from "../../../domain/bookings/accountDeletionSeats";

const bookingDeps: DeletionBookingDeps = {
  cancelSignUp: (uid, eventId) => cancelEventSignUpHandler(
    guestRequest(uid, eventId), safetyCancelSignUpDeps),
  leaveWaitlist: (uid, eventId) => leaveEventWaitlistHandler(
    guestRequest(uid, eventId), safetyLeaveWaitlistDeps),
  cancelPaidAdmission: {
    publicEvent: (input) => cancelPaidEventAdmission({...input,
      ledger: publicPaymentLedger, readAdmission: readPublicPaidAdmission}),
    offer: cancelPaidOfferForCancelledEvent,
  },
};

export const accountDeletionContextSteps: AccountDeletionContextSteps = {
  cancelUpcomingBookings: (params) =>
    cancelBookingsBeforeDeletion(params, bookingDeps),
  deleteEventParticipations: deleteAccountEventParticipations,
  removeNameFromContests,
  releasePairHold: releaseCrossPathsPairHold,
  endHostMemberships: (uid) => endAccountHostMemberships(uid),
  queueBookingPayments: queueDeletedAccountBookingPayments,
  queueInviteOwnerErasure,
  queueSentInviteErasure,
  queueHostProfileErasure,
  closeOwnedOrganizers: (params) =>
    closeOwnedOrganizers(params, closeOrganizerSteps),
  removeOrganizerHostIdentity,
  queueAccessApplicationErasure,
  queueTryItWorkspaceErasure,
};

// Refunds of bookings paid to us start here. Each booking is cancelled on
// its own, so allow five minutes.
export const requestAccountDeletion = callableWithSecrets(
  [razorpayKeySecret, stripeSecretKey], {timeoutSeconds: 300}, {
    name: "requestAccountDeletion",
    policy: signedIn,
    input: noPayload,
    handler: (request) => requestAccountDeletionHandler(
      request as CallableRequest<null>, {
        ...accountDeletionPlatformDeps,
        contextSteps: accountDeletionContextSteps,
        assertMayAsk: (params) =>
          assertOwnerMayDeleteAccount(params, closeOrganizerSteps),
      }),
  });

export const previewAccountDeletion = callable({
  name: "previewAccountDeletion",
  policy: signedIn,
  input: noPayload,
  handler: (request) => previewAccountDeletionHandler(request, {
    db: () => admin.firestore(), now: Date.now, checkRateLimit,
    steps: closeOrganizerSteps}),
});
