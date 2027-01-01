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
import {callable, noPayload} from "../../../platform/callables/callable";
import {signedIn} from "../../../platform/callables/policies";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {
  accountDeletionPlatformDeps,
  requestAccountDeletionHandler,
  type AccountDeletionContextSteps,
} from "../../../domain/safety/accountDeletion";
import {removeNameFromContests} from
  "../../../domain/live/eventSuccess/contestNameErasure";
import {deleteAccountEventParticipations} from "../../../domain/bookings/accountDeletionSeats";

export const accountDeletionContextSteps: AccountDeletionContextSteps = {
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

export const requestAccountDeletion = callable({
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
