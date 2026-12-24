import {CallableRequest, onCall} from "firebase-functions/v2/https";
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
import {appCheckCallableOptions} from "../../shared/callableOptions";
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

export const requestAccountDeletion = onCall(appCheckCallableOptions,
  (request) => requestAccountDeletionHandler(
    request as CallableRequest<null>, {
      ...accountDeletionPlatformDeps,
      contextSteps: accountDeletionContextSteps,
    }));
