import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {staffTimestampMillis} from "../../platform/access/eventOperatorAuthority";
import {householdRsvpSecret} from "./programRsvp/householdRsvp";
import {requireValid} from "./programAssets";
import {programGuestBrandingField} from "./programBranding";
import {computeStakeholderCounts, countFoodNeeds} from
  "./programStakeholderCounts";
import {loadStakeholderRows} from "./stakeholderCountsView";
import {defaultWebLinkDeps, verifyWebLinkOrThrow, type WebLinkDeps} from
  "./programWebLinks";
import type {GetProgramFamilyViewCallablePayload} from
  "../../platform/generated/getProgramFamilyViewCallablePayload";
import type {ProgramRoomBlockDocument} from
  "../../platform/generated/firestoreAdminTypes";
import type {ProgramFamilyViewCallableResponse} from
  "../../platform/generated/programFamilyViewCallableResponse";
import {validateGetProgramFamilyViewCallablePayload} from
  "../../platform/generated/validators/getProgramFamilyViewInput";
import {validateProgramFamilyViewCallableResponse} from
  "../../platform/generated/validators/programFamilyViewOutput";
import {linkHolder} from "../../platform/callables/policies";
import {callableWithSecrets} from "../../platform/callables/callable";

// The family's view-only page (RbHostProgramShare on the web) through a
// family link the planner shares. It is the in-app stakeholder view's
// counts (`getProgramStakeholderCounts`) with the function names and the
// programme's branding: who is coming to what, heads per function and
// food needs for the caterer, how many held hotel rooms are given to guests,
// and how many households have still to reply. No guest or household names,
// phone numbers, room numbers or notes leave the server.

// The most room blocks one programme may hold; more fails closed.
const ROOM_BLOCK_LIMIT = 500;

/** Rooms held and rooms given to guests across every hotel, or nothing when
 *  the programme holds no rooms. */
async function readRoomTotals(db: FirebaseFirestore.Firestore,
  programId: string, organizerId: unknown):
  Promise<Pick<ProgramFamilyViewCallableResponse, "rooms">> {
  const snap = await db.collection("programRoomBlocks")
    .where("programId", "==", programId).limit(ROOM_BLOCK_LIMIT + 1).get();
  if (snap.size > ROOM_BLOCK_LIMIT) {
    throw new HttpsError("resource-exhausted",
      "This program has more room blocks than this page can count.");
  }
  let held = 0;
  let assigned = 0;
  for (const doc of snap.docs) {
    const block = doc.data() as ProgramRoomBlockDocument;
    if (block.organizerId !== organizerId) continue;
    held += block.totalRooms;
    assigned += block.assignedCount;
  }
  return held === 0 ? {} : {rooms: {held, assigned}};
}

/** The family's counts through their link; no sign-in. */
export async function getProgramFamilyViewHandler(
  request: CallableRequest<unknown>,
  deps: WebLinkDeps = defaultWebLinkDeps,
): Promise<ProgramFamilyViewCallableResponse> {
  const data = validateCallableWithAjv<GetProgramFamilyViewCallablePayload>(
    request, validateGetProgramFamilyViewCallablePayload);
  const link = verifyWebLinkOrThrow(data.token, "family", deps);
  const db = deps.firestore();
  await deps.checkRateLimit(db, `family:${link.programId}`,
    "getProgramFamilyView", {maxRequests: 120, windowMs: 60 * 1000});
  const program = (await db.collection("organizerPrograms")
    .doc(link.programId).get()).data() as Record<string, unknown> |
    undefined;
  if (!program || program.status === "archived" || program.anonymizedAt ||
      link.subjectId !== link.programId) {
    throw new HttpsError("not-found", "This page is no longer available.");
  }
  const [rows, rooms] = await Promise.all([
    loadStakeholderRows(db, link.programId),
    readRoomTotals(db, link.programId, program.organizerId),
  ]);
  const counts = computeStakeholderCounts(rows);
  const replied = new Set(rows.guests.flatMap((guest) =>
    guest.householdId !== null && guest.invitationStatus === "responded" ?
      [guest.householdId] : []));
  const households = new Set(rows.households.map((row) => row.householdId));
  const functions = counts.functions.flatMap((fn) => {
    const doc = rows.functionDocs.get(fn.functionId);
    if (!doc || fn.status === "cancelled" ||
        doc.organizerId !== program.organizerId) {
      return [];
    }
    return [{
      functionId: fn.functionId,
      name: doc.name,
      startsAtMillis: staffTimestampMillis(doc.startsAt),
      venueName: doc.venueName ?? null,
      invitedCount: fn.invitedCount,
      rsvpAttending: fn.rsvpAttending,
      rsvpMaybe: fn.rsvpMaybe,
      rsvpPending: fn.rsvpPending,
      expectedHeads: fn.expectedHeads,
    }];
  }).sort((a, b) => a.startsAtMillis - b.startsAtMillis ||
    a.functionId.localeCompare(b.functionId));
  return requireValid(validateProgramFamilyViewCallableResponse, {
    programId: link.programId,
    programTitle: String(program.title ?? ""),
    timezone: String(program.timezone ?? "UTC"),
    startsAtMillis: staffTimestampMillis(program.startsAt),
    endsAtMillis: staffTimestampMillis(program.endsAt),
    serverTimeMillis: deps.now().toMillis(),
    guestCount: counts.guestCount,
    householdCount: counts.householdCount,
    householdsRepliedCount:
      [...replied].filter((id) => households.has(id)).length,
    functions,
    foodNeeds: countFoodNeeds(rows),
    ...rooms,
    ...programGuestBrandingField(program),
    expiresAtMillis: link.expiresAtMillis,
  }, "family view");
}

export const getProgramFamilyView = callableWithSecrets(
  [householdRsvpSecret],
  {timeoutSeconds: 60, maxInstances: 20},
  {
    name: "getProgramFamilyView",
    policy: linkHolder("family link"),
    input: validateGetProgramFamilyViewCallablePayload,
    handler: (request) => getProgramFamilyViewHandler(request),
  },
);
