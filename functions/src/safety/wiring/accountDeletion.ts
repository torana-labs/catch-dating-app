import {CallableRequest} from "firebase-functions/v2/https";
import {queueAccessApplicationErasure} from
  "../../admin/accessApplicationErasure";
import {queueTryItWorkspaceErasure} from
  "../../commands/tryItWorkspaceErasure";
import {releaseCrossPathsPairHold} from "../../crossPaths/pairHolds";
import {endAccountHostMemberships} from
  "../../hostMemberships/accountDeletion";
import {queueDeletedAccountBookingPayments} from
  "../../payments/bookingPayments";
import {
  queueHostProfileErasure,
  removeOrganizerHostIdentity,
} from "../../domain/organizers/hostIdentityErasure";
import {
  queueInviteOwnerErasure,
  queueSentInviteErasure,
} from "../../domain/events/inviteLinkErasure";
import {callable, noPayload} from "../../platform/callables/callable";
import {signedIn} from "../../platform/callables/policies";
import {
  accountDeletionPlatformDeps,
  requestAccountDeletionHandler,
  type AccountDeletionContextSteps,
} from "../accountDeletion";
import {deleteAccountEventParticipations} from "../accountDeletionSeats";

export const accountDeletionContextSteps: AccountDeletionContextSteps = {
  deleteEventParticipations: deleteAccountEventParticipations,
  releasePairHold: releaseCrossPathsPairHold,
  endHostMemberships: (uid) => endAccountHostMemberships(uid),
  queueBookingPayments: queueDeletedAccountBookingPayments,
  queueInviteOwnerErasure,
  queueSentInviteErasure,
  queueHostProfileErasure,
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
    }),
});
