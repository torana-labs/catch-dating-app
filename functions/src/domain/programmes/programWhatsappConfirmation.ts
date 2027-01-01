import {createHash} from "node:crypto";
import type {CallableRequest} from "firebase-functions/v2/https";
import {requireAuth} from "../../platform/access/auth";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import type {OrganizerProgramDocument} from
  "../../platform/generated/firestoreAdminTypes";
import type {ProgramMutationCallableResponse} from
  "../../platform/generated/programMutationCallableResponse";
import {validateConfirmProgramWhatsappCallablePayload} from
  "../../platform/generated/validators/confirmProgramWhatsappInput";
import {organizerManagers} from "../../platform/callables/policies";
import {callableWithLimits} from "../../platform/callables/callable";
import {programAdministrationDeadline} from "./programStaffPolicy";
import {requireProgramMutable} from "../../platform/access/programAuthority";
import {defaultProgramDeps, type ProgramDeps, requireActiveProgramAccount,
  requireProgramSetupAccess} from "./programs";

/**
 * What the host is asked, by version: one for a wedding, one for a company
 * event. The app shows the words and sends the version; the program keeps
 * their hash. Never change a version that was offered: add one, and list it
 * in confirm_program_whatsapp_payload.
 */
const CONFIRMATION_WORDS = {
  "wedding-whatsapp-v1": [
    "Did these families agree to hear from you on WhatsApp?",
    "WhatsApp asks for a yes before a business writes to someone. Confirm " +
      "once for this wedding. Anyone can still say no, and then we stop.",
    "They agreed"],
  "company-whatsapp-v1": [
    "Did these people agree to hear from you on WhatsApp?",
    "WhatsApp asks for a yes before a business writes to someone. Confirm " +
      "once for this event. Anyone can still say no, and then we stop.",
    "They agreed"],
} as const;

type Confirmation = NonNullable<
  OrganizerProgramDocument["whatsappConfirmation"]>;

/**
 * Records that the host says these families agreed to hear from them on
 * WhatsApp: who said so, when, and the words they saw. The first time counts;
 * saying it again changes nothing. It never answers for a household: one that
 * says no stays off.
 */
export async function confirmProgramWhatsappHandler(
  request: CallableRequest<unknown>,
  deps: ProgramDeps = defaultProgramDeps
): Promise<ProgramMutationCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv(request,
    validateConfirmProgramWhatsappCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "confirmProgramWhatsapp", {
    maxRequests: 30, windowMs: 60 * 1000,
  });
  const ref = db.collection("organizerPrograms").doc(data.programId);
  return db.runTransaction(async (tx) => {
    await requireActiveProgramAccount({db, actorUid, transaction: tx});
    const now = deps.now();
    const {program, administration} = await requireProgramSetupAccess({
      db, programId: data.programId, actorUid, transaction: tx, now});
    const entity = {entityId: data.programId, revision: program.revision};
    if (program.whatsappConfirmation?.confirmedAt) {
      return {...entity, alreadyApplied: true};
    }
    requireProgramMutable(program);
    if (administration !== null) {
      programAdministrationDeadline(administration, now.toMillis());
    }
    const whatsappConfirmation: Confirmation = {
      required: program.whatsappConfirmation?.required === true,
      confirmedAt: now, confirmedByUid: actorUid,
      termsVersion: data.termsVersion,
      copyHash: createHash("sha256").update([data.termsVersion,
        ...CONFIRMATION_WORDS[data.termsVersion]].join("|")).digest("hex")};
    // The revision guards what a host edits, and this changes none of it.
    tx.update(ref, {whatsappConfirmation, updatedAt: now});
    return {...entity, alreadyApplied: false};
  });
}

export const confirmProgramWhatsapp = callableWithLimits(
  {timeoutSeconds: 60, maxInstances: 20},
  {
    name: "confirmProgramWhatsapp",
    policy: organizerManagers,
    input: validateConfirmProgramWhatsappCallablePayload,
    handler: (request) => confirmProgramWhatsappHandler(request),
  },
);
