import {cancelEventSignUpHandler, safetyCancelSignUpDeps} from
  "../../../domain/bookings/cancelEventSignUp";
import {leaveEventWaitlistHandler, safetyLeaveWaitlistDeps} from
  "../../../domain/bookings/joinEventWaitlist";
import {guestRequest} from "../../../domain/safety/accountActionBookings";
import {accountActionPlatformDeps, type AccountActionDeps} from
  "../../../domain/safety/accountActions";
import {type ReportingDeps, reportingPlatformDeps} from
  "../../../domain/safety/reporting";

// What a report, or a step against an account, may set in motion.

export const accountActionDeps: AccountActionDeps = {
  ...accountActionPlatformDeps,
  bookings: {
    cancelSignUp: (uid, eventId) => cancelEventSignUpHandler(
      guestRequest(uid, eventId), safetyCancelSignUpDeps),
    leaveWaitlist: (uid, eventId) => leaveEventWaitlistHandler(
      guestRequest(uid, eventId), safetyLeaveWaitlistDeps),
  },
};

export const reportingDeps: ReportingDeps = {
  ...reportingPlatformDeps,
  accountActions: accountActionDeps,
};
