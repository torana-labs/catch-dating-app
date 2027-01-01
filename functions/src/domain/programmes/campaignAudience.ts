import {HttpsError} from "firebase-functions/v2/https";
import {programWhatsappPermission} from
  "../messaging/programWhatsappPermission";
import type {
  FunctionGuestRowLike,
  FunctionLike,
} from "./programRsvp/functionInvitation";
import {
  type ProgramSelectionResolution,
  resolveProgramSelection,
  type SelectionGuest,
} from "./programRsvp/programSelection";
import type {
  OrganizerProgramDocument,
  ProgramFunctionGuestDocument,
  ProgramGuestDocument,
  ProgramHouseholdDocument,
} from "../../platform/generated/firestoreAdminTypes";
import {readProgramGuestFields} from
  "./workspaces/workspaceFieldAuthority";
import type {ProgramAudienceRecipient, ReadProgramAudience} from
  "../messaging/programAudience";
import {programFunctionOf} from "../../platform/records/programEvents";

/** A guest's phone as the organizer may see it. */
export async function readProgramGuestPhone(params: {
  db: FirebaseFirestore.Firestore;
  tx?: FirebaseFirestore.Transaction;
  programId: string;
  organizerId: string;
  guestId: string;
  guest: ProgramGuestDocument;
}): Promise<string | null> {
  return (await readProgramGuestFields({...params, fields: ["phoneE164"],
    includeAlternatives: false})).values.phoneE164;
}

/**
 * Resolves recipientSource=programSelection audiences: program guests
 * invited to the selected functions whose per-function RSVP matches,
 * deduped per household when requested, with each household's explicit
 * messaging consent. Unreachable identities come back without a phone, so
 * a preview shows the gap instead of silently dropping it.
 */
export const readProgramAudience: ReadProgramAudience = async (params) => {
  const programId = params.source?.kind === "programSelection" ?
    params.source.programId ?? null : null;
  if (programId === null) {
    throw new HttpsError("failed-precondition",
      "Choose the program this message is for.");
  }
  const getQuery = (query: FirebaseFirestore.Query) =>
    params.tx ? params.tx.get(query) : query.get();
  const programRef = params.db.collection("organizerPrograms").doc(programId);
  const [programSnap, functionsSnap, guestsSnap, rowsSnap,
    householdsSnap] = await Promise.all([
    params.tx ? params.tx.get(programRef) : programRef.get(),
    getQuery(params.db.collection("events")
      .where("programId", "==", programId)),
    getQuery(params.db.collection("programGuests")
      .where("programId", "==", programId)),
    getQuery(params.db.collection("programFunctionGuests")
      .where("programId", "==", programId)),
    getQuery(params.db.collection("programHouseholds")
      .where("programId", "==", programId)),
  ]);
  const program = programSnap.data() as OrganizerProgramDocument | undefined;
  if (!program || program.organizerId !== params.organizerId) {
    throw new HttpsError("failed-precondition",
      "Program not found for this organizer.");
  }
  const functions = new Map<string, FunctionLike>();
  for (const doc of functionsSnap.docs) {
    const fn = programFunctionOf(doc.data());
    if (fn?.programId !== programId ||
        fn.organizerId !== params.organizerId) {
      throw new HttpsError("failed-precondition",
        "Some of these guests aren’t in this program. Refresh and choose " +
          "them again.");
    }
    functions.set(doc.id, {
      functionId: doc.id,
      status: fn.status,
      invitationMode: fn.invitationMode ?? "allGuests",
    });
  }
  const guests: SelectionGuest[] = [];
  for (const doc of guestsSnap.docs) {
    const guest = doc.data() as ProgramGuestDocument;
    guests.push({
      guestId: doc.id,
      householdId: guest.householdId,
      phoneE164: await readProgramGuestPhone({db: params.db, tx: params.tx,
        programId, organizerId: params.organizerId, guestId: doc.id, guest}),
      invitationStatus: guest.invitationStatus,
    });
  }
  const rows: FunctionGuestRowLike[] = [];
  for (const doc of rowsSnap.docs) {
    const row = doc.data() as ProgramFunctionGuestDocument;
    if (row.programId !== programId ||
        row.organizerId !== params.organizerId) {
      throw new HttpsError("failed-precondition",
        "Some of these guests aren’t in this program. Refresh and choose " +
          "them again.");
    }
    rows.push({
      functionId: row.functionId,
      guestId: row.guestId,
      invited: row.invited,
      rsvpStatus: row.rsvpStatus,
      attendanceStatus: row.attendanceStatus,
    });
  }
  const unconfirmed = (consent: ProgramAudienceRecipient["messagingConsent"]) =>
    programWhatsappPermission(consent, program) === "unconfirmed";
  const consentByHousehold = new Map<string,
    ProgramAudienceRecipient["messagingConsent"]>();
  for (const doc of householdsSnap.docs) {
    const household = doc.data() as ProgramHouseholdDocument;
    if (household.programId !== programId ||
        household.organizerId !== params.organizerId) {
      throw new HttpsError("failed-precondition",
        "Some of these guests aren’t in this program. Refresh and choose " +
          "them again.");
    }
    consentByHousehold.set(doc.id, household.messagingConsent ? {
      granted: household.messagingConsent.granted,
      grantedAt: household.messagingConsent.grantedAt,
      source: household.messagingConsent.source,
    } : null);
  }
  const resolution: ProgramSelectionResolution =
    resolveProgramSelection({
      functionIds: params.source?.functionIds?.length ?
        [...params.source.functionIds] : null,
      rsvpStatuses: params.source?.rsvpStatuses?.length ?
        [...params.source.rsvpStatuses] :
        ["pending", "attending", "maybe", "declined"],
      householdDedupe: params.source?.householdDedupe ?? true,
    }, functions, guests, rows);
  return [
    ...resolution.recipients.map((recipient): ProgramAudienceRecipient => {
      const messagingConsent = recipient.householdId === null ? null :
        consentByHousehold.get(recipient.householdId) ?? null;
      return {
        programId,
        recipientKey: recipient.recipientKey,
        guestIds: recipient.guestIds,
        householdId: recipient.householdId,
        endpointGuestId: recipient.endpointGuestId,
        phoneE164: recipient.phoneE164,
        messagingConsent,
        unconfirmed: unconfirmed(messagingConsent),
      };
    }),
    ...resolution.noPhoneRecipients.map((unreachable):
      ProgramAudienceRecipient => ({
      programId,
      recipientKey: unreachable.recipientKey,
      guestIds: unreachable.guestIds,
      householdId: unreachable.recipientKey.startsWith("household:") ?
        unreachable.recipientKey.slice("household:".length) : null,
      endpointGuestId: unreachable.guestIds[0],
      phoneE164: null,
      messagingConsent: null,
      unconfirmed: unconfirmed(null),
    })),
  ];
};
