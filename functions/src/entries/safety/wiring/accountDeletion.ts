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
import {assertOwnerMayDeleteAccount, closeOwnedOrganizers} from
  "../../../domain/organizers/closeOrganizer";
import {closeOrganizerSteps} from
  "../../organizers/wiring/closeOrganizer";
import {requireAuth} from "../../../platform/access/auth";
import {callable, noPayload} from "../../../platform/callables/callable";
import {signedIn} from "../../../platform/callables/policies";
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
  removeOrganizerHostIdentity: async (db, uid) => {
    // While the account still owns them.
    await closeOwnedOrganizers({db, uid, nowMillis: Date.now()},
      closeOrganizerSteps);
    await removeOrganizerHostIdentity(db, uid);
  },
  queueAccessApplicationErasure,
  queueTryItWorkspaceErasure,
};

export const requestAccountDeletion = callable({
  name: "requestAccountDeletion",
  policy: signedIn,
  input: noPayload,
  handler: async (request) => {
    // Asked of the person only: deletion itself never stops for it.
    await assertOwnerMayDeleteAccount({
      db: accountDeletionPlatformDeps.firestore(), uid: requireAuth(request),
      nowMillis: Date.now()}, closeOrganizerSteps);
    return requestAccountDeletionHandler(request as CallableRequest<null>, {
      ...accountDeletionPlatformDeps,
      contextSteps: accountDeletionContextSteps,
    });
  },
});
