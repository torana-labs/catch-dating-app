import {planManualMembership} from "./workspaces/programMembershipPersistence";
import * as admin from "firebase-admin";
import {householdContactGuestId, householdMemberIds, planHouseholdMembership}
  from "./programHouseholdMembership";
import {applyGroupMembershipWrites, readProgramGuestGroups} from
  "./programGuestGroups";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../platform/access/auth";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {
  assertRevision,
  assertProgramGuestDirectoryCurrent,
  dutyAssignments,
  programProjectionExpiresAt,
  nextRevision,
  requireProgramAccess,
  requireProgramMutable,
  requireProgramDuty,
  requireProgramGuestDirectoryAccess,
} from "../../platform/access/programAuthority";
import type {
  ProgramGuestDocument,
  ProgramHouseholdDocument,
} from "../../platform/generated/firestoreAdminTypes";
import type {UpsertProgramGuestCallablePayload} from
  "../../platform/generated/upsertProgramGuestCallablePayload";
import type {UpsertProgramHouseholdCallablePayload} from
  "../../platform/generated/upsertProgramHouseholdCallablePayload";
import type {ProgramIdCallablePayload} from
  "../../platform/generated/programIdCallablePayload";
import {programGuestBackupPhone} from "./programGuestBackupPhone";
import {programSaveOnce} from "./programSaveOnce";
import type {ProgramGuestListCallableResponse} from
  "../../platform/generated/programGuestListCallableResponse";
import type {ProgramMutationCallableResponse} from
  "../../platform/generated/programMutationCallableResponse";
import {
  validateUpsertProgramGuestCallablePayload,
} from "../../platform/generated/validators/upsertProgramGuestInput";
import {
  validateUpsertProgramHouseholdCallablePayload,
} from "../../platform/generated/validators/upsertProgramHouseholdInput";
import {
  validateProgramIdCallablePayload,
} from "../../platform/generated/validators/programIdInput";

import {
  permittedFieldPointers, planWorkspaceFieldWrite, programGuestFieldContext,
  readProgramGuestFields, readProgramHouseholdFields, readWorkspaceFieldChoices,
  type ScopedProgramGuest, type ScopedProgramHousehold,
  type WorkspaceFieldSelections,
} from "./workspaces/workspaceFieldAuthority";
import {programTeam} from "../../platform/callables/policies";
import {callableWithLimits} from "../../platform/callables/callable";

interface ProgramGuestDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
  now: () => FirebaseFirestore.Timestamp;
}

const defaultDeps: ProgramGuestDeps = {
  firestore: () => admin.firestore(),
  checkRateLimit,
  now: () => admin.firestore.Timestamp.now(),
};

const guestCallableLimits = {timeoutSeconds: 60, maxInstances: 20};

/** Plans a household's contact details, with the evidence for each one. */
async function planHouseholdContact(params: {
  db: FirebaseFirestore.Firestore;
  tx: FirebaseFirestore.Transaction;
  programId: string;
  organizerId: string;
  householdId: string;
  existing: ScopedProgramHousehold | undefined;
  supplied: Parameters<typeof planWorkspaceFieldWrite>[0]["supplied"];
  choices?: WorkspaceFieldSelections;
  actorUid: string;
  now: FirebaseFirestore.Timestamp;
}) {
  const {db, tx, programId, organizerId, householdId, existing, now} = params;
  const context = programGuestFieldContext(programId, organizerId, householdId,
    existing ?? {programId, organizerId});
  context.relationshipRef.kind = "programHousehold";
  const previous = {displayName: existing?.primaryContactName ?? null,
    phoneE164: existing?.primaryPhoneE164 ?? null,
    email: existing?.primaryEmail ?? null,
    fieldSelections: existing?.fieldSelections,
    fieldConflicts: existing?.fieldConflicts};
  const pointers = existing ? permittedFieldPointers(previous,
    await readProgramHouseholdFields({db, tx, programId, organizerId,
      householdId, household: existing})) : {};
  const choices = await readWorkspaceFieldChoices({db, tx,
    choices: params.choices});
  return planWorkspaceFieldWrite({context,
    previous: {...previous, ...pointers}, supplied: params.supplied, choices,
    source: {sourceKind: "manualEntry", sourceId: householdId,
      sourceVersion: nextRevision(existing?.revision, now),
      actorUid: params.actorUid, observedAtMillis: now.toMillis()}});
}

export async function upsertProgramGuestHandler(
  request: CallableRequest<unknown>,
  deps: ProgramGuestDeps = defaultDeps
): Promise<ProgramMutationCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<UpsertProgramGuestCallablePayload &
    {fieldChoices?: WorkspaceFieldSelections}>(
      request, validateUpsertProgramGuestCallablePayload, normalizePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "upsertProgramGuest", {
    maxRequests: 60, windowMs: 60 * 1000,
  });
  const once = programSaveOnce({db, command: "upsertProgramGuest", actorUid,
    data, existingId: data.guestId, now: deps.now});
  const ref = data.guestId ?
    db.collection("programGuests").doc(data.guestId) :
    db.collection("programGuests").doc();
  return db.runTransaction(async (tx) => {
    const access = await requireProgramAccess({
      db, programId: data.programId, actorUid, now: deps.now(), transaction: tx,
    });
    requireProgramMutable(access.program);
    requireProgramDuty(access, "programCoordinator");
    const saved = await once.saved(tx);
    if (saved) return saved;
    const snap = await tx.get(ref);
    const existing = snap.data() as ScopedProgramGuest | undefined;
    if (snap.exists &&
        existing!.programId !== data.programId) {
      throw new HttpsError("not-found",
        "We couldn't find that guest. They may have been removed.");
    }
    assertRevision(existing?.revision ?? 0, snap.exists ?
      data.expectedRevision : undefined);
    if (!snap.exists && data.expectedRevision !== undefined) {
      throw new HttpsError(
        "failed-precondition", "Guest does not exist yet.");
    }
    if (existing && existing.organizerId !== access.program.organizerId) {
      throw new HttpsError("aborted", "Guest ownership changed.");
    }
    if (!existing && data.displayName === undefined) {
      throw new HttpsError("invalid-argument", "A new guest needs a name.");
    }
    const now = deps.now();
    const nextGroupIds = data.groupIds === undefined ?
      [...(existing?.groupIds ?? [])] : [...new Set(data.groupIds)].sort();
    const groups = await readProgramGuestGroups(db, tx, data.programId,
      access.program.organizerId,
      [...new Set([...(existing?.groupIds ?? []), ...nextGroupIds])]);
    for (const id of nextGroupIds) {
      if (!groups.has(id)) {
        throw new HttpsError("invalid-argument",
          "Unknown guest group for this program.");
      }
    }
    const context = programGuestFieldContext(data.programId,
      access.program.organizerId, ref.id,
      existing ?? {programId: data.programId,
        organizerId: access.program.organizerId});
    const previous = existing ?? {displayName: null, phoneE164: null,
      email: null};
    const pointers = existing ? permittedFieldPointers(previous,
      await readProgramGuestFields({db, tx, programId: data.programId,
        organizerId: access.program.organizerId, guestId: ref.id,
        guest: existing})) : {};
    const choices = await readWorkspaceFieldChoices({db, tx,
      choices: data.fieldChoices});
    const revision = nextRevision(existing?.revision, now);
    const fields = planWorkspaceFieldWrite({context,
      previous: {...previous, ...pointers}, supplied: {
        ...(data.displayName === undefined ? {} :
          {displayName: data.displayName}),
        ...(data.phoneE164 === undefined ? {} : {phoneE164: data.phoneE164}),
        ...(data.email === undefined ? {} : {email: data.email}),
      }, choices, source: {sourceKind: "manualEntry", sourceId: ref.id,
        sourceVersion: revision, actorUid, observedAtMillis: now.toMillis()}});
    const membership = data.groupIds === undefined ? null :
      await planManualMembership({db, tx, guest: existing ?? {},
        programId: data.programId, organizerId: access.program.organizerId,
        guestId: ref.id, groupIds: nextGroupIds,
        currentRevision: existing?.revision ?? 1, nextRevision: revision,
        actorUid, observedAtMillis: now.toMillis()});
    const document: ScopedProgramGuest = {
      ...existing,
      programId: data.programId,
      organizerId: access.program.organizerId,
      displayName: fields.values.displayName!,
      householdId: data.householdId === undefined ?
        existing?.householdId ?? null : data.householdId,
      contactId: existing?.contactId ?? null,
      phoneE164: fields.values.phoneE164,
      email: fields.values.email,
      ...programGuestBackupPhone(fields.values.phoneE164,
        data.backupPhoneE164, existing),
      fieldSelections: fields.fieldSelections,
      fieldConflicts: fields.fieldConflicts,
      externalReference: data.externalReference === undefined ?
        existing?.externalReference ?? null : data.externalReference,
      groupIds: membership?.projection.groupIds ?? nextGroupIds,
      ...(membership ? {
        membershipSelections: membership.projection.selections,
        membershipSuggestions: membership.projection.suggestions,
      } : {}),
      invitationStatus: existing?.invitationStatus ?? "notInvited",
      rsvpStatus: data.rsvpStatus ?? existing?.rsvpStatus ?? "pending",
      source: existing?.source ?? "manual",
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
      revision,
    };
    const households = await readHouseholds(db, tx,
      [existing?.householdId, document.householdId]);
    const memberships = planHouseholdMembership(data.programId,
      access.program.organizerId, households, [{guestId: ref.id,
        previousHouseholdId: existing?.householdId ?? null,
        nextHouseholdId: document.householdId}]);
    // The household keeps a copy of its contact's details, so its link and
    // messages must follow when that member's details change.
    const home = document.householdId === (existing?.householdId ?? null) &&
      document.householdId ? households.get(document.householdId) : undefined;
    const contact = home && document.householdId &&
      householdContactGuestId(home) === ref.id &&
      (home.primaryContactName !== document.displayName ||
        home.primaryPhoneE164 !== document.phoneE164 ||
        home.primaryEmail !== document.email) ?
      {id: document.householdId, household: home,
        fields: await planHouseholdContact({db, tx, programId: data.programId,
          organizerId: access.program.organizerId,
          householdId: document.householdId, existing: home, actorUid, now,
          supplied: {displayName: document.displayName,
            phoneE164: document.phoneE164, email: document.email}})} : null;
    const expiry = programProjectionExpiresAt(access,
      dutyAssignments(access, "programCoordinator").filter((d) =>
        d.expiresAtMillis > deps.now().toMillis()));
    if (expiry !== null && expiry <= deps.now().toMillis()) {
      throw new HttpsError("permission-denied", "Guest duty expired.");
    }
    for (const [id, memberGuestIds] of memberships) {
      tx.update(db.collection("programHouseholds").doc(id), {memberGuestIds,
        updatedAt: now, revision: nextRevision(households.get(id)!.revision,
          now)});
    }
    applyGroupMembershipWrites(db, tx, groups, existing?.groupIds ?? [],
      document.groupIds, now);
    if (contact) {
      tx.update(db.collection("programHouseholds").doc(contact.id), {
        primaryContactName: contact.fields.values.displayName,
        primaryPhoneE164: contact.fields.values.phoneE164,
        primaryEmail: contact.fields.values.email,
        fieldSelections: contact.fields.fieldSelections,
        fieldConflicts: contact.fields.fieldConflicts,
        updatedAt: now,
        revision: nextRevision(contact.household.revision, now)});
    }
    for (const assertion of [...fields.assertions,
      ...contact?.fields.assertions ?? []]) {
      tx.create(db.collection("workspaceFieldAssertions").doc(assertion.id),
        assertion.data);
    }
    for (const decision of [...fields.decisions,
      ...contact?.fields.decisions ?? []]) {
      tx.create(db.collection("workspaceFieldDecisions").doc(decision.id),
        decision.data);
    }
    for (const write of membership?.writes ?? []) {
      tx.create(db.doc(write.path), write.data);
    }
    tx.set(ref, document);
    once.remember(tx, {entityId: ref.id, revision: document.revision});
    return {entityId: ref.id, revision: document.revision,
      alreadyApplied: false};
  });
}

export async function upsertProgramHouseholdHandler(
  request: CallableRequest<unknown>,
  deps: ProgramGuestDeps = defaultDeps
): Promise<ProgramMutationCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<UpsertProgramHouseholdCallablePayload &
    {fieldChoices?: WorkspaceFieldSelections}>(
      request, validateUpsertProgramHouseholdCallablePayload, normalizePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "upsertProgramHousehold", {
    maxRequests: 60, windowMs: 60 * 1000,
  });
  const once = programSaveOnce({db, command: "upsertProgramHousehold", actorUid,
    data, existingId: data.householdId, now: deps.now});
  const ref = data.householdId ?
    db.collection("programHouseholds").doc(data.householdId) :
    db.collection("programHouseholds").doc();
  return db.runTransaction(async (tx) => {
    const access = await requireProgramAccess({
      db, programId: data.programId, actorUid, now: deps.now(), transaction: tx,
    });
    requireProgramMutable(access.program);
    requireProgramDuty(access, "programCoordinator");
    const saved = await once.saved(tx);
    if (saved) return saved;
    const snap = await tx.get(ref);
    const existing = snap.data() as ScopedProgramHousehold | undefined;
    if (existing && (existing.programId !== data.programId ||
        existing.organizerId !== access.program.organizerId)) {
      throw new HttpsError("not-found",
        "We couldn't find that household. It may have been removed.");
    }
    if (!existing && data.expectedRevision !== undefined) {
      throw new HttpsError("failed-precondition",
        "Household does not exist yet.");
    }
    assertRevision(existing?.revision ?? 0, data.expectedRevision);
    if (existing) householdMemberIds(existing);
    const selected = new Set(data.memberGuestIds);
    const guestIds = [...new Set([
      ...(existing?.memberGuestIds ?? []), ...selected])];
    const guestSnaps = await Promise.all(guestIds.map((id) =>
      tx.get(db.collection("programGuests").doc(id))));
    const guests = new Map<string, ProgramGuestDocument>();
    for (const guestSnap of guestSnaps) {
      const guest = guestSnap.data() as ProgramGuestDocument | undefined;
      if (!guest || guest.programId !== data.programId ||
          guest.organizerId !== access.program.organizerId) {
        throw new HttpsError("failed-precondition",
          "This household’s guest list has a mistake. Contact support.");
      }
      if (!selected.has(guestSnap.id) && guest.householdId !== ref.id) {
        throw new HttpsError("failed-precondition",
          "This household’s guest list has a mistake. Contact support.");
      }
      guests.set(guestSnap.id, guest);
    }
    // A member chosen as the contact brings their own details. A contact who
    // left the household is dropped, and only their typed name stays.
    const contactGuestId = data.primaryContactGuestId ??
      (data.primaryContactGuestId === undefined &&
        data.primaryContactName === undefined &&
        existing?.primaryContactGuestId &&
        selected.has(existing.primaryContactGuestId) ?
        existing.primaryContactGuestId : null);
    if (contactGuestId && !selected.has(contactGuestId)) {
      throw new HttpsError("invalid-argument",
        "The household's contact must be one of its members.");
    }
    if (!existing && !contactGuestId && !data.primaryContactName) {
      throw new HttpsError("invalid-argument",
        "A new household needs a contact.");
    }
    const contact = data.primaryContactGuestId ?
      (await readProgramGuestFields({db, tx, programId: data.programId,
        organizerId: access.program.organizerId,
        guestId: data.primaryContactGuestId,
        guest: guests.get(data.primaryContactGuestId) as ScopedProgramGuest,
        includeAlternatives: false})).values : null;
    if (contact && !contact.displayName) {
      throw new HttpsError("failed-precondition",
        "This guest's name is not available.");
    }
    const households = await readHouseholds(db, tx,
      [...guests.values()].map((guest) => guest.householdId)
        .filter((id) => id !== ref.id));
    const now = deps.now();
    const fields = await planHouseholdContact({db, tx,
      programId: data.programId, organizerId: access.program.organizerId,
      householdId: ref.id, existing, choices: data.fieldChoices, actorUid, now,
      supplied: contact ?? {
        ...(data.primaryContactName === undefined ? {} :
          {displayName: data.primaryContactName}),
        ...(data.primaryPhoneE164 === undefined ? {} :
          {phoneE164: data.primaryPhoneE164}),
        ...(data.primaryEmail === undefined ? {} : {email: data.primaryEmail}),
      }});
    const document: ScopedProgramHousehold = {
      ...existing,
      programId: data.programId,
      organizerId: access.program.organizerId,
      label: data.label,
      primaryContactName: fields.values.displayName,
      primaryContactGuestId: contactGuestId,
      primaryPhoneE164: fields.values.phoneE164,
      primaryEmail: fields.values.email,
      fieldSelections: fields.fieldSelections,
      fieldConflicts: fields.fieldConflicts,
      memberGuestIds: existing?.memberGuestIds ?? [],
      deliveryPreference: data.deliveryPreference ??
        existing?.deliveryPreference ?? "none",
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
      revision: nextRevision(existing?.revision, now),
    };
    households.set(ref.id, document);
    const memberships = planHouseholdMembership(data.programId,
      access.program.organizerId, households, [...guests].map(([id, guest]) =>
        ({guestId: id, previousHouseholdId: guest.householdId,
          nextHouseholdId: selected.has(id) ? ref.id : null})));
    document.memberGuestIds = memberships.get(ref.id) ??
      document.memberGuestIds;
    const committedAtMillis = deps.now().toMillis();
    const expiry = programProjectionExpiresAt(access,
      dutyAssignments(access, "programCoordinator").filter((assignment) =>
        assignment.expiresAtMillis > committedAtMillis));
    if (expiry !== null && expiry <= committedAtMillis) {
      throw new HttpsError("permission-denied", "Household duty expired.");
    }
    for (const assertion of fields.assertions) {
      tx.create(db.collection("workspaceFieldAssertions").doc(assertion.id),
        assertion.data);
    }
    for (const decision of fields.decisions) {
      tx.create(db.collection("workspaceFieldDecisions").doc(decision.id),
        decision.data);
    }
    tx.set(ref, document);
    once.remember(tx, {entityId: ref.id, revision: document.revision});
    for (const [id, memberGuestIds] of memberships) {
      if (id === ref.id) continue;
      tx.update(db.collection("programHouseholds").doc(id), {memberGuestIds,
        updatedAt: now, revision: nextRevision(households.get(id)!.revision,
          now)});
    }
    for (const [id, guest] of guests) {
      const householdId = selected.has(id) ? ref.id : null;
      if (guest.householdId === householdId) continue;
      tx.update(db.collection("programGuests").doc(id), {householdId,
        updatedAt: now, revision: nextRevision(guest.revision, now)});
    }
    return {entityId: ref.id, revision: document.revision,
      alreadyApplied: false};
  });
}

export async function listProgramHouseholdsHandler(
  request: CallableRequest<unknown>,
  deps: ProgramGuestDeps = defaultDeps
): Promise<ProgramGuestListCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<ProgramIdCallablePayload>(
    request, validateProgramIdCallablePayload, normalizePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "listProgramHouseholds", {
    maxRequests: 60, windowMs: 60 * 1000,
  });
  return db.runTransaction(async (tx) => {
    const access = await requireProgramAccess({
      db, programId: data.programId, actorUid, now: deps.now(), transaction: tx,
    });
    requireProgramGuestDirectoryAccess(access);
    const snap = await tx.get(db.collection("programHouseholds")
      .where("programId", "==", data.programId)
      .limit(501));
    if (snap.size > 500) {
      throw new HttpsError("resource-exhausted",
        "This program has more than 500 households, which is the most it " +
          "can show.");
    }
    assertProgramGuestDirectoryCurrent(access, deps.now().toMillis());
    return {
      programId: data.programId,
      guests: [],
      functionGuests: [],
      groups: [],
      households: snap.docs.map((doc) => {
        const household = doc.data() as ProgramHouseholdDocument;
        if (household.organizerId !== access.program.organizerId) {
          throw new HttpsError("failed-precondition",
            "This household isn’t in this program any more. Refresh and try " +
              "again.");
        }
        return {
          householdId: doc.id,
          label: household.label,
          memberGuestIds: household.memberGuestIds,
          contactGuestId: householdContactGuestId(household),
          revision: household.revision,
        };
      }),
      nextCursor: null,
    };
  });
}

async function readHouseholds(
  db: FirebaseFirestore.Firestore,
  tx: FirebaseFirestore.Transaction,
  ids: Array<string | null | undefined>,
): Promise<Map<string, ProgramHouseholdDocument>> {
  const unique = [...new Set(ids.filter((id): id is string => !!id))];
  const snaps = await Promise.all(unique.map((id) =>
    tx.get(db.collection("programHouseholds").doc(id))));
  return new Map(snaps.filter((snap) => snap.exists).map((snap) =>
    [snap.id, snap.data() as ProgramHouseholdDocument]));
}

function normalizePayload(value: unknown): unknown {
  if (!value || typeof value !== "object" || Array.isArray(value)) {
    return value;
  }
  const input = value as Record<string, unknown>;
  const trimmed = {...input};
  for (const key of ["programId", "guestId", "householdId", "displayName",
    "label", "primaryContactName", "primaryContactGuestId", "cursor"]) {
    if (typeof trimmed[key] === "string") {
      trimmed[key] = (trimmed[key] as string).trim();
    }
  }
  return trimmed;
}

export const upsertProgramGuest = callableWithLimits(guestCallableLimits, {
  name: "upsertProgramGuest",
  policy: programTeam,
  input: validateUpsertProgramGuestCallablePayload,
  handler: (request) => upsertProgramGuestHandler(request),
});
export const upsertProgramHousehold = callableWithLimits(guestCallableLimits, {
  name: "upsertProgramHousehold",
  policy: programTeam,
  input: validateUpsertProgramHouseholdCallablePayload,
  handler: (request) => upsertProgramHouseholdHandler(request),
});
export const listProgramHouseholds = callableWithLimits(guestCallableLimits, {
  name: "listProgramHouseholds",
  policy: programTeam,
  input: validateProgramIdCallablePayload,
  handler: (request) => listProgramHouseholdsHandler(request),
});
