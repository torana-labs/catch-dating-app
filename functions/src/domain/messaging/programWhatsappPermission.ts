import type {OrganizerProgramDocument, ProgramHouseholdDocument} from
  "../../platform/generated/firestoreAdminTypes";
import type {Permission} from "../../platform/messaging/chooser";

/**
 * Whether a program's WhatsApp messages may go to one of its households. The
 * household's own answer decides, and a no always stops. For one that hasn't
 * answered, the host confirms once that these families agreed to hear from
 * them; until then its messages are "unconfirmed" and wait. Every sender asks
 * here: planned messages, announcements and reminders.
 *
 * Only a program that requires it waits. Programs made before hosts could be
 * asked don't, so nothing they planned stops on its own.
 */
export function programWhatsappPermission(
  answer: Pick<NonNullable<ProgramHouseholdDocument["messagingConsent"]>,
    "granted"> | null | undefined,
  program: Pick<OrganizerProgramDocument, "whatsappConfirmation"> | undefined,
): Permission | "unconfirmed" {
  if (answer) return answer.granted ? "granted" : "stopped";
  const confirmation = program?.whatsappConfirmation;
  return confirmation?.required && !confirmation.confirmedAt ?
    "unconfirmed" : "unknown";
}
