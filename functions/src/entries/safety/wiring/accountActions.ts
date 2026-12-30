import {onSchedule} from "firebase-functions/v2/scheduler";
import {cancelEventSignUpHandler, safetyCancelSignUpDeps} from
  "../../../domain/bookings/cancelEventSignUp";
import {leaveEventWaitlistHandler, safetyLeaveWaitlistDeps} from
  "../../../domain/bookings/joinEventWaitlist";
import {callable, callableWithLimits} from
  "../../../platform/callables/callable";
import {reportEventHostPhotoEndpoint} from
  "../../../domain/events/eventPhotoReview";
import {guestRequest} from "../../../domain/safety/accountActionBookings";
import {
  accountActionPlatformDeps,
  type AccountActionDeps,
  adminLiftAccountSafetyActionSpec,
  adminListAccountSafetyActionsSpec,
  adminTakeAccountSafetyActionSpec,
  expireAccountSafetyActionsNow,
} from "../../../domain/safety/accountActions";
import {
  fileSafetyReport,
  type ReportingDeps,
  reportGuestEndpoint,
  reportingPlatformDeps,
  reportUserEndpoint,
} from "../../../domain/safety/reporting";
import {adminDecideSafetyAppealSpec, submitSafetyAppealHandler} from
  "../../../domain/safety/safetyAppeals";
import {eventTeam, signedIn} from "../../../platform/callables/policies";
import {validateSubmitSafetyAppealCallablePayload} from
  "../../../platform/generated/validators/submitSafetyAppealInput";
import {validateReportUserCallablePayload} from
  "../../../platform/generated/validators/reportUserInput";
import {validateReportGuestCallablePayload} from
  "../../../platform/generated/validators/reportGuestInput";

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

export const reportEventHostPhoto = reportEventHostPhotoEndpoint((input) =>
  fileSafetyReport(reportingDeps, input));
