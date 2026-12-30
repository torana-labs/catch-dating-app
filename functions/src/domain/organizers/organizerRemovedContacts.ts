import * as admin from "firebase-admin";
import type {CallableRequest} from "firebase-functions/v2/https";
import {organizerManagers} from "../../platform/callables/policies";
import {callableWithLimits} from "../../platform/callables/callable";
import {requireAuth} from "../../platform/access/auth";
import type {ListRemovedOrganizerContactsCallablePayload} from
  "../../platform/generated/listRemovedOrganizerContactsCallablePayload";
import type {ListRemovedOrganizerContactsCallableResponse} from
  "../../platform/generated/listRemovedOrganizerContactsCallableResponse";
import {validateListRemovedOrganizerContactsCallablePayload} from
  "../../platform/generated/validators/listRemovedOrganizerContactsInput";
import {requireOrganizerManager} from "../../platform/access/organizerManagerAuthority";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {readRecords} from
  "../../platform/records/checkedReads";
import {validateOrganizerContactDocument} from
  "../../platform/generated/validators/organizerContactDocument";

const maxRemovedPeople = 100;

interface RemovedContactsDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
}

const defaultDeps: RemovedContactsDeps = {
  firestore: () => admin.firestore(), checkRateLimit,
};

/**
 * The people a manager removed from People. Contact documents hold identity
 * evidence no client reads, so this returns only a name, when they were
 * removed and the revision `mutateOrganizerContact` needs to restore them.
 */
export async function listRemovedOrganizerContactsHandler(
  request: CallableRequest<unknown>,
  deps: RemovedContactsDeps = defaultDeps
): Promise<ListRemovedOrganizerContactsCallableResponse> {
  const actorUid = requireAuth(request);
  const {organizerId} =
    validateCallableWithAjv<ListRemovedOrganizerContactsCallablePayload>(
      request, validateListRemovedOrganizerContactsCallablePayload
    );
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "listRemovedOrganizerContacts",
    {maxRequests: 60, windowMs: 60 * 1000});
  await requireOrganizerManager({db, organizerId, actorUid, need: "guests"});
  const snapshot = await db.collection("organizerContacts")
    .where("organizerId", "==", organizerId)
    .where("hiddenAt", ">", admin.firestore.Timestamp.fromMillis(0))
    .orderBy("hiddenAt", "desc")
    .limit(maxRemovedPeople + 1)
    .get();
  const people = readRecords(snapshot.docs.slice(0, maxRemovedPeople),
    validateOrganizerContactDocument)
    .map(({snap: document, data: record}) => ({
      contactId: document.id,
      contact: record,
    }))
    // Deleted and merged records cannot come back to People.
    .filter(({contact}) => contact.deletedAt === null &&
      contact.identityState !== "merged" && contact.hiddenAt != null)
    .map(({contactId, contact}) => ({
      contactId,
      displayName: contact.displayNameOverride?.trim() ||
        contact.displayName?.trim() || null,
      removedAtMillis: contact.hiddenAt!.toMillis(),
      revision: contact.revision,
    }));
  return {
    organizerId, people, truncated: snapshot.docs.length > maxRemovedPeople,
  };
}

export const listRemovedOrganizerContacts = callableWithLimits(
  {timeoutSeconds: 60, maxInstances: 20},
  {
    name: "listRemovedOrganizerContacts",
    policy: organizerManagers,
    input: validateListRemovedOrganizerContactsCallablePayload,
    handler: (request) => listRemovedOrganizerContactsHandler(request),
  },
);
