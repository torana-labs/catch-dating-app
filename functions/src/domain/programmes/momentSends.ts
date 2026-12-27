import {
  canCloseProgramActivityRun,
  canRetryProgramActivityJournal,
  deliverProgramActivity,
  recoverProgramActivityJournals,
} from "./programActivityDelivery";
import {deliverProgramReminder} from
  "./programReminderDelivery";
import type {ProgramMomentSends} from "../messaging/programMomentSends";

/** Programmes' durable guest reminders and staff activity, for moments. */
export const programMomentSends: ProgramMomentSends = {
  deliverReminder: deliverProgramReminder,
  deliverActivity: deliverProgramActivity,
  journals: {
    recover: recoverProgramActivityJournals,
    canClose: canCloseProgramActivityRun,
    canRetry: canRetryProgramActivityJournal,
  },
};
