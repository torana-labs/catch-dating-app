import * as admin from "firebase-admin";
import type {CallableRequest} from "firebase-functions/v2/https";
import {callableWithLimits} from "../../platform/callables/callable";
import {programTeam} from "../../platform/callables/policies";
import {requireAuth} from "../../platform/access/auth";
import type {ListProgramGuestDifferencesCallableResponse} from
  "../../platform/generated/listProgramGuestDifferencesCallableResponse";
import type {ProgramIdCallablePayload} from
  "../../platform/generated/programIdCallablePayload";
import {validateProgramIdCallablePayload} from
  "../../platform/generated/validators/programIdInput";
import {requireProgramAccess, requireProgramDuty} from
  "../../platform/access/programAuthority";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {
  type ScopedProgramGuest, type WorkspaceFieldAssertion,
  programGuestFieldContext, resolveWorkspaceFields, workspaceFieldAssertionId,
  workspaceFieldKeys,
} from "./workspaces/workspaceFieldAuthority";

const maxGuests = 100;
// More guests than one wedding has; a longer list says it is cut short.
const maxRead = 2000;

type Difference = ListProgramGuestDifferencesCallableResponse["guests"][number];
type Option = Difference["fields"][number]["options"][number];

interface GuestDifferencesDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
  now: () => FirebaseFirestore.Timestamp;
}

const defaultDeps: GuestDifferencesDeps = {
  firestore: () => admin.firestore(),
  checkRateLimit,
  now: () => admin.firestore.Timestamp.now(),
};

/**
 * The guests a later guest list described differently. An import keeps the
 * value in use and stores the other beside it; this lists both, so a planner
 * can say which is right. Values it can't trace to this guest are left out.
 */
export async function listProgramGuestDifferencesHandler(
  request: CallableRequest<unknown>,
  deps: GuestDifferencesDeps = defaultDeps,
): Promise<ListProgramGuestDifferencesCallableResponse> {
  const actorUid = requireAuth(request);
  const {programId} = validateCallableWithAjv<ProgramIdCallablePayload>(
    request, validateProgramIdCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "listProgramGuestDifferences", {
    maxRequests: 60, windowMs: 60 * 1000,
  });
  const {program} = await db.runTransaction(async (transaction) => {
    const access = await requireProgramAccess({
      db, programId, actorUid, now: deps.now(), transaction,
    });
    // The duty that settling a difference takes.
    requireProgramDuty(access, "programCoordinator");
    return access;
  });
  const snapshot = await db.collection("programGuests")
    .where("programId", "==", programId).limit(maxRead).get();
  const differing = snapshot.docs
    .map((document) => ({
      guestId: document.id, guest: document.data() as ScopedProgramGuest,
    }))
    .filter(({guest}) => guest.organizerId === program.organizerId &&
      workspaceFieldKeys.some((key) => guest.fieldConflicts?.[key]?.length))
    .sort((left, right) =>
      left.guest.displayName.localeCompare(right.guest.displayName) ||
      left.guestId.localeCompare(right.guestId));
  const guests = await Promise.all(differing.slice(0, maxGuests)
    .map(({guestId, guest}) =>
      guestDifference(db, {programId, guestId, guest})));
  return {
    programId,
    guests: guests.filter((guest) => guest !== null),
    truncated: differing.length > maxGuests || snapshot.size === maxRead,
  };
}

async function guestDifference(
  db: FirebaseFirestore.Firestore,
  {programId, guestId, guest}:
    {programId: string; guestId: string; guest: ScopedProgramGuest},
): Promise<Difference | null> {
  const loaded = new Map<string, WorkspaceFieldAssertion>();
  const {values, authority} = await resolveWorkspaceFields({
    context: programGuestFieldContext(
      programId, guest.organizerId, guestId, guest),
    projection: guest,
    load: async (id) => {
      const fact = (await db.collection("workspaceFieldAssertions")
        .doc(id).get()).data() as WorkspaceFieldAssertion | undefined;
      if (fact) loaded.set(id, fact);
      return fact;
    },
  });
  const fields: Difference["fields"] = [];
  for (const fieldKey of workspaceFieldKeys) {
    const state = authority[fieldKey];
    const current = state.assertionId && loaded.get(state.assertionId);
    if (!current || workspaceFieldAssertionId(current) !== state.assertionId) {
      continue;
    }
    const options: Option[] = [{
      assertionId: state.assertionId!, value: values[fieldKey],
      source: current.sourceKind, observedAtMillis: current.observedAtMillis,
      current: true,
    }];
    for (const other of [...state.alternatives].sort((left, right) =>
      right.observedAtMillis - left.observedAtMillis)) {
      if (options.some((option) => option.value === other.value)) continue;
      options.push({
        assertionId: other.assertionId, value: other.value,
        source: other.sourceKind, observedAtMillis: other.observedAtMillis,
        current: false,
      });
    }
    if (options.length > 1) fields.push({fieldKey, options});
  }
  return fields.length === 0 ? null : {
    guestId, displayName: guest.displayName, revision: guest.revision, fields,
  };
}

export const listProgramGuestDifferences = callableWithLimits(
  {timeoutSeconds: 60, maxInstances: 20},
  {
    name: "listProgramGuestDifferences",
    policy: programTeam,
    input: validateProgramIdCallablePayload,
    handler: (request) => listProgramGuestDifferencesHandler(request),
  },
);
