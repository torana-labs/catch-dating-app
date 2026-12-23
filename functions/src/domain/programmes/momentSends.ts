import {
  canCloseProgramActivityRun,
  canRetryProgramActivityJournal,
  deliverProgramActivity,
  recoverProgramActivityJournals,
} from "../../programs/programActivityDelivery";
import {deliverProgramReminder} from
  "../../programs/programReminderDelivery";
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
