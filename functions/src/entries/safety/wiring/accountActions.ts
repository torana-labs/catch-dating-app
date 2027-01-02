import {onSchedule} from "firebase-functions/v2/scheduler";
import {callable, callableWithLimits} from
  "../../../platform/callables/callable";
import {defaultEventHostPhotoDeps} from
  "../../../domain/events/eventHostPhotos";
import {reportEventHostPhotoHandler} from
  "../../../domain/events/eventPhotoReview";
import {
  adminLiftAccountSafetyActionSpec,
  adminListAccountSafetyActionsSpec,
  adminTakeAccountSafetyActionSpec,
  expireAccountSafetyActionsNow,
} from "../../../domain/safety/accountActions";
import {
  fileSafetyReport,
  reportGuestEndpoint,
  reportUserEndpoint,
} from "../../../domain/safety/reporting";
import {adminDecideSafetyAppealSpec, submitSafetyAppealHandler} from
  "../../../domain/safety/safetyAppeals";
import {eventTeam, signedIn, signedInWithin} from
  "../../../platform/callables/policies";
import {validateReportEventHostPhotoCallablePayload} from
  "../../../platform/generated/validators/reportEventHostPhotoInput";
import {validateSubmitSafetyAppealCallablePayload} from
  "../../../platform/generated/validators/submitSafetyAppealInput";
import {validateReportUserCallablePayload} from
  "../../../platform/generated/validators/reportUserInput";
import {validateReportGuestCallablePayload} from
  "../../../platform/generated/validators/reportGuestInput";
import {accountActionDeps, reportingDeps} from "./reportingDeps";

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

export const reportEventHostPhoto = callable({
  name: "reportEventHostPhoto",
  policy: signedInWithin(
    "only checked-in guests and the event's managers see its photos"),
  input: validateReportEventHostPhotoCallablePayload,
  handler: (request) => reportEventHostPhotoHandler(request, {
    ...defaultEventHostPhotoDeps,
    fileReport: (input) => fileSafetyReport(reportingDeps, input),
  }),
});
