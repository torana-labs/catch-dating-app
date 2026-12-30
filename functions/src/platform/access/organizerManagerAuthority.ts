import {HttpsError} from "firebase-functions/v2/https";
import type {OrganizerDocument} from "../generated/firestoreAdminTypes";
import {organizerCan, type OrganizerNeed} from "./organizerPermissions";
import {readRecord} from
  "../records/checkedReads";
import {validateOrganizerDocument} from
  "../generated/validators/organizerDocument";

/**
 * Requires a place on the organizer's team and what the action [need]s, and
 * returns the organizer. Authority is the organiser's hostUserId, ownerUserId,
 * hostUserIds and hostPermissions, read in the caller's transaction. The
 * accessGrants/organizer__{organizerId}__{uid} documents security rules read
 * mirror exactly these fields, written in the same transaction by every
 * command that changes them (#2474 step 3), so both decide alike.
 */
export async function requireOrganizerAccess(params: {
  db: FirebaseFirestore.Firestore;
  organizerId: string;
  actorUid: string;
  need: OrganizerNeed;
  transaction?: FirebaseFirestore.Transaction;
}): Promise<OrganizerDocument> {
  const ref = params.db.collection("organizers").doc(params.organizerId);
  const organizerSnap = params.transaction ?
    await params.transaction.get(ref) : await ref.get();
  if (!organizerSnap.exists) {
    throw new HttpsError("not-found", "Organizer not found.");
  }
  const organizer =
    readRecord(organizerSnap, validateOrganizerDocument);
  assertOrganizerCan(organizer, params.actorUid, params.need);
  return organizer;
}

/** The same check without the organizer, for callers that only need a yes. */
export async function requireOrganizerManager(
  params: Parameters<typeof requireOrganizerAccess>[0]
): Promise<void> {
  await requireOrganizerAccess(params);
}

/** Throws unless the account is on the team and can do what is needed. */
export function assertOrganizerCan(organizer: OrganizerDocument,
  actorUid: string, need: OrganizerNeed): void {
  if (organizerCan(organizer, actorUid, need)) return;
  if (!organizerCan(organizer, actorUid, "member")) {
    throw new HttpsError(
      "permission-denied",
      "Only organizer owners and managers can access this organizer."
    );
  }
  throw new HttpsError(
    "permission-denied",
    need === "owner" ? "Only the organizer's owner can do this." :
      "Ask the organizer's owner to turn this on for you.",
    {reason: "organizer-permission", need}
  );
}
