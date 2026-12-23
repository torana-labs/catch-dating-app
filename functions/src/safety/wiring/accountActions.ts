import {onCall} from "firebase-functions/v2/https";
import {onSchedule} from "firebase-functions/v2/scheduler";
import {cancelEventSignUpHandler, safetyCancelSignUpDeps} from
  "../../events/cancelEventSignUp";
import {leaveEventWaitlistHandler, safetyLeaveWaitlistDeps} from
  "../../events/joinEventWaitlist";
import {callable, callableWithLimits} from
  "../../platform/callables/callable";
import {appCheckCallableOptions} from "../../shared/callableOptions";
import {guestRequest} from "../accountActionBookings";
import {
  accountActionPlatformDeps,
  type AccountActionDeps,
  adminLiftAccountSafetyActionSpec,
  adminListAccountSafetyActionsSpec,
  adminTakeAccountSafetyActionSpec,
  expireAccountSafetyActionsNow,
} from "../accountActions";
import {
  type ReportingDeps,
  reportGuestEndpoint,
  reportingPlatformDeps,
  reportUserEndpoint,
} from "../reporting";
import {adminDecideSafetyAppealSpec, submitSafetyAppealHandler} from
  "../safetyAppeals";

const accountActionDeps: AccountActionDeps = {
  ...accountActionPlatformDeps,
  bookings: {
    cancelSignUp: (uid, eventId) => cancelEventSignUpHandler(
      guestRequest(uid, eventId), safetyCancelSignUpDeps),
    leaveWaitlist: (uid, eventId) => leaveEventWaitlistHandler(
      guestRequest(uid, eventId), safetyLeaveWaitlistDeps),
  },
};

const reportingDeps: ReportingDeps = {
  ...reportingPlatformDeps,
  accountActions: accountActionDeps,
};

// Suspensions and bans cancel every future booking, so allow five minutes.
export const adminTakeAccountSafetyAction = callableWithLimits(
  {timeoutSeconds: 300},
  adminTakeAccountSafetyActionSpec(accountActionDeps));

export const adminLiftAccountSafetyAction = callableWithLimits(
  {timeoutSeconds: 120},
  adminLiftAccountSafetyActionSpec(accountActionDeps));

export const adminListAccountSafetyActions = callable(
  adminListAccountSafetyActionsSpec(accountActionDeps));

export const adminDecideSafetyAppeal = callable(
  adminDecideSafetyAppealSpec(accountActionDeps));

export const submitSafetyAppeal = onCall(appCheckCallableOptions,
  (request) => submitSafetyAppealHandler(request, accountActionDeps));

export const expireAccountSafetyActions = onSchedule(
  {schedule: "every 15 minutes", timeZone: "UTC"},
  async () => {
    await expireAccountSafetyActionsNow(accountActionDeps);
  }
);

export const reportUser = onCall(appCheckCallableOptions,
  (request) => reportUserEndpoint(request, reportingDeps));

export const reportGuest = onCall(appCheckCallableOptions,
  (request) => reportGuestEndpoint(request, reportingDeps));
