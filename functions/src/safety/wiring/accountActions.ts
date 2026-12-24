import {onSchedule} from "firebase-functions/v2/scheduler";
import {cancelEventSignUpHandler, safetyCancelSignUpDeps} from
  "../../events/cancelEventSignUp";
import {leaveEventWaitlistHandler, safetyLeaveWaitlistDeps} from
  "../../events/joinEventWaitlist";
import {callable, callableWithLimits} from
  "../../platform/callables/callable";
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
import {eventTeam, signedIn} from "../../platform/callables/policies";
import {validateSubmitSafetyAppealCallablePayload} from
  "../../shared/generated/validators/submitSafetyAppealInput";
import {validateReportUserCallablePayload} from
  "../../shared/generated/validators/reportUserInput";
import {validateReportGuestCallablePayload} from
  "../../shared/generated/validators/reportGuestInput";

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

export const submitSafetyAppeal = callable({
  name: "submitSafetyAppeal",
  policy: signedIn,
  input: validateSubmitSafetyAppealCallablePayload,
  handler: (request) => submitSafetyAppealHandler(request, accountActionDeps),
});

export const expireAccountSafetyActions = onSchedule(
  {schedule: "every 15 minutes", timeZone: "UTC"},
  async () => {
    await expireAccountSafetyActionsNow(accountActionDeps);
  }
);

export const reportUser = callable({
  name: "reportUser",
  policy: signedIn,
  input: validateReportUserCallablePayload,
  handler: (request) => reportUserEndpoint(request, reportingDeps),
});

export const reportGuest = callable({
  name: "reportGuest",
  policy: eventTeam,
  input: validateReportGuestCallablePayload,
  handler: (request) => reportGuestEndpoint(request, reportingDeps),
});
