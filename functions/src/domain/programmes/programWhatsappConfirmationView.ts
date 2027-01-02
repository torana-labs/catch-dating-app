import type {OrganizerProgramDocument} from
  "../../platform/generated/firestoreAdminTypes";

/** What the host's app reads: whether to ask, and whether someone did. */
export function programWhatsappConfirmationView(
  program: Pick<OrganizerProgramDocument, "whatsappConfirmation">):
  {required: boolean; confirmedAtMillis: number | null} {
  const stored = program.whatsappConfirmation;
  return {required: stored?.required === true,
    confirmedAtMillis: stored?.confirmedAt?.toMillis() ?? null};
}
