import {requireMutableTravelLeg, validateTravelPartyMembership}
  from "./transport/travelPartyPolicy";
import * as admin from "firebase-admin";
import {HttpsError} from "firebase-functions/v2/https";
import {planImportedMembership} from
  "./workspaces/programMembershipPersistence";
import {nextRevision} from "../../platform/access/programAuthority";
import {planHouseholdMembership, type HouseholdMembershipChange} from
  "./programHouseholdMembership";
import {programGuestBackupPhone} from "./programGuestBackupPhone";
import {nextFlightRefreshAt} from "./transport/flightRefreshPolicy";
import {reconcileTravelLegState} from
  "./transport/travelLegState";
import type {
  ProgramGuestGroupDocument,
  ProgramHouseholdDocument, ProgramTravelLegDocument,
  ProgramTravelPartyDocument,
} from "../../platform/generated/firestoreAdminTypes";
import {
  buildManifestPlans, normalizeManifestFlightNumber,
} from "./programManifestPlan";

import {planWorkspaceFieldWrite, programGuestFieldContext,
  type ScopedProgramGuest, type ScopedProgramHousehold} from
  "./workspaces/workspaceFieldAuthority";

/** Materialize one transaction's plan using the documents it just read. */
export function buildManifestWrites(
  programId: string,
  organizerId: string,
  planned: ReturnType<typeof buildManifestPlans>,
  households: Map<string, ProgramHouseholdDocument>,
  parties: Map<string, ProgramTravelPartyDocument>,
  legs: Map<string, ProgramTravelLegDocument>,
  groups: Map<string, ProgramGuestGroupDocument>,
  now: FirebaseFirestore.Timestamp,
  source: {operationId: string; actorUid: string; rowIndices: number[]},
): Array<{path: string; data: object}> {
  const {plans, newHouseholds, newParties, newLabels, newGroups,
    newGroupMeta} = planned;
  const householdChanges: HouseholdMembershipChange[] = [];
  const partyMembers = new Map<string, Set<string>>();

  const writes: Array<{path: string; data: object}> = [];

  for (const plan of plans) {
    const row = plan.row;
    const existing = plan.existingGuest;
    if (existing && (existing.programId !== programId ||
        existing.organizerId !== organizerId)) {
      throw new HttpsError("failed-precondition",
        "Some of these guests aren’t in this program. Refresh and choose " +
          "them again.");
    }
    const context = programGuestFieldContext(programId, organizerId,
      plan.guestId, existing ?? {programId, organizerId});
    const fields = planWorkspaceFieldWrite({context,
      previous: (existing as ScopedProgramGuest | undefined) ??
        {displayName: null, phoneE164: null, email: null},
      supplied: {displayName: row.displayName.trim(),
        ...(row.phoneE164 === undefined ? {} : {phoneE164: row.phoneE164}),
        ...(row.email === undefined ? {} : {email: row.email})},
      source: {sourceKind: "manifestRow",
        sourceId: `${source.operationId}:${source.rowIndices[plan.index]}`,
        sourceVersion: 1, actorUid: source.actorUid,
        observedAtMillis: now.toMillis()}});
    for (const fact of fields.assertions) {
      writes.push({path: `workspaceFieldAssertions/${fact.id}`,
        data: fact.data});
    }
    const membership = planImportedMembership({guest: existing ?? {},
      programId, organizerId, guestId: plan.guestId, groupIds: plan.groupIds,
      operationId: source.operationId, rowIndex: source.rowIndices[plan.index],
      actorUid: source.actorUid, observedAtMillis: now.toMillis()});
    writes.push(...membership.writes);
    const guestDoc: ScopedProgramGuest = {
      ...existing,
      programId,
      organizerId,
      displayName: fields.values.displayName!,
      householdId: plan.householdId ?? existing?.householdId ?? null,
      contactId: existing?.contactId ?? null,
      phoneE164: fields.values.phoneE164,
      email: fields.values.email,
      ...programGuestBackupPhone(fields.values.phoneE164,
        row.backupPhoneE164, existing ?? undefined),
      fieldSelections: fields.fieldSelections,
      fieldConflicts: fields.fieldConflicts,
      externalReference: row.externalReference ||
        existing?.externalReference || null,
      groupIds: membership.projection.groupIds,
      membershipSelections: membership.projection.selections,
      membershipSuggestions: membership.projection.suggestions,
      invitationStatus: existing?.invitationStatus ?? "notInvited",
      rsvpStatus: existing?.rsvpStatus ?? "pending",
      source: existing?.source ?? "import",
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
      revision: nextRevision(existing?.revision, now),
    };
    writes.push({path: `programGuests/${plan.guestId}`, data: guestDoc});
    householdChanges.push({guestId: plan.guestId,
      previousHouseholdId: existing?.householdId ?? null,
      nextHouseholdId: guestDoc.householdId});
    const partyId = plan.partyId ?? plan.existingLeg?.partyId;
    if (partyId) {
      const members = partyMembers.get(partyId) ??
        new Set(parties.get(partyId)?.legIds ?? []);
      members.add(plan.legId!);
      partyMembers.set(partyId, members);
    }

    if (plan.legAction === "create" || plan.legAction === "update") {
      const existingLeg = plan.existingLeg;
      const legId = plan.legId!;
      const scheduled = row.scheduledArrivalAtMillis != null ?
        admin.firestore.Timestamp.fromMillis(row.scheduledArrivalAtMillis) :
        existingLeg?.scheduledArrivalAt ?? null;
      const legDoc: ProgramTravelLegDocument = {
        programId,
        organizerId,
        guestId: plan.guestId,
        partyId: plan.partyId ?? existingLeg?.partyId ?? null,
        kind: "inbound",
        flightNumber: row.flightNumber === undefined ?
          existingLeg?.flightNumber ?? null :
          normalizeManifestFlightNumber(row.flightNumber),
        carrierCode: existingLeg?.carrierCode ?? null,
        originIata: row.originIata === undefined ?
          existingLeg?.originIata ?? null : row.originIata,
        destinationIata: row.destinationIata === undefined ?
          existingLeg?.destinationIata ?? null : row.destinationIata,
        scheduledArrivalAt: scheduled,
        estimatedArrivalAt: existingLeg?.estimatedArrivalAt ?? null,
        actualArrivalAt: existingLeg?.actualArrivalAt ?? null,
        flightStatus: existingLeg?.flightStatus ??
          (row.flightNumber ? "scheduled" : "unknown"),
        flightInstanceId: existingLeg?.flightInstanceId ?? null,
        arrivalTerminal: existingLeg?.arrivalTerminal ?? null,
        flightRefreshedAt: existingLeg?.flightRefreshedAt ?? null,
        flightAlertSubscriptionId:
          existingLeg?.flightAlertSubscriptionId ?? null,
        flightNextRefreshAt: existingLeg ? existingLeg.flightNextRefreshAt :
          nextFlightRefreshAt(
            normalizeManifestFlightNumber(row.flightNumber),
            scheduled, now.toDate()),
        international: row.international === undefined ?
          existingLeg?.international ?? null : row.international,
        pickupPointId: plan.pickupPointId ??
          existingLeg?.pickupPointId ?? null,
        destinationHotelId: plan.hotelId ??
          existingLeg?.destinationHotelId ?? null,
        destinationLabel: row.destinationLabel === undefined ?
          existingLeg?.destinationLabel ?? null : row.destinationLabel,
        readiness: existingLeg?.readiness ?? "expected",
        readyAt: existingLeg?.readyAt ?? null,
        claimedByUid: existingLeg?.claimedByUid ?? null,
        claimedAt: existingLeg?.claimedAt ?? null,
        manualCurbAt: existingLeg?.manualCurbAt ?? null,
        manualCurbNote: existingLeg?.manualCurbNote ?? null,
        passengers: row.passengers ?? existingLeg?.passengers ?? 1,
        luggageUnits: row.luggageUnits ?? existingLeg?.luggageUnits ?? 0,
        requiredCapabilities: existingLeg?.requiredCapabilities ?? [],
        dedicatedVehicle: existingLeg?.dedicatedVehicle ?? false,
        source: existingLeg?.source ?? "import",
        createdAt: existingLeg?.createdAt ?? now,
        updatedAt: now,
        revision: nextRevision(existingLeg?.revision, now),
      };
      writes.push({path: `programTravelLegs/${legId}`,
        data: reconcileTravelLegState(existingLeg, legDoc, now.toDate()),
      });
    }
  }

  const nextHouseholds = new Map(households);
  for (const [normalizedLabel, householdId] of newHouseholds) {
    const label = newLabels.get(householdId) ?? normalizedLabel;
    const firstMember = plans.find((plan) =>
      plan.householdId === householdId);
    if (!firstMember) {
      throw new HttpsError("internal",
        "A new household must have an explicit manifest source row.");
    }
    const fields = planWorkspaceFieldWrite({context: {
      workspaceRef: {kind: "program", id: programId}, organizerId,
      relationshipRef: {kind: "programHousehold", id: householdId}},
    previous: {displayName: null, phoneE164: null, email: null},
    supplied: {displayName: firstMember.row.displayName.trim(),
      ...(firstMember.row.phoneE164 === undefined ? {} :
        {phoneE164: firstMember.row.phoneE164}),
      ...(firstMember.row.email === undefined ? {} :
        {email: firstMember.row.email})},
    source: {sourceKind: "manifestRow", sourceVersion: 1,
      sourceId: `${source.operationId}:${source.rowIndices[firstMember.index]}`,
      actorUid: source.actorUid, observedAtMillis: now.toMillis()}});
    for (const fact of fields.assertions) {
      writes.push({path: `workspaceFieldAssertions/${fact.id}`,
        data: fact.data});
    }
    const householdDoc: ScopedProgramHousehold = {
      programId,
      organizerId,
      label,
      primaryContactName: fields.values.displayName,
      primaryContactGuestId: firstMember.guestId ?? null,
      primaryPhoneE164: fields.values.phoneE164,
      primaryEmail: fields.values.email,
      fieldSelections: fields.fieldSelections,
      fieldConflicts: fields.fieldConflicts,
      memberGuestIds: [],
      deliveryPreference: "none",
      createdAt: now,
      updatedAt: now,
      revision: 1,
    };
    nextHouseholds.set(householdId, householdDoc);
  }
  const memberships = planHouseholdMembership(programId, organizerId,
    nextHouseholds, householdChanges);
  for (const [id, memberGuestIds] of memberships) {
    const existing = nextHouseholds.get(id)!;
    writes.push({path: `programHouseholds/${id}`,
      data: {...existing, memberGuestIds, updatedAt: now,
        revision: households.has(id) ?
          nextRevision(existing.revision, now) : existing.revision}});
  }
  for (const groupId of newGroups.values()) {
    const meta = newGroupMeta.get(groupId)!;
    const groupDoc: ProgramGuestGroupDocument = {
      programId,
      organizerId,
      label: meta.label,
      dimension: meta.dimension,
      sortOrder: 0,
      memberCount: 0,
      hotelId: null,
      createdAt: now,
      updatedAt: now,
      revision: 1,
    };
    writes.push({path: `programGuestGroups/${groupId}`, data: groupDoc});
  }
  for (const [normalizedLabel, partyId] of newParties) {
    const label = newLabels.get(partyId) ?? normalizedLabel;
    const members = partyMembers.get(partyId) ?? new Set<string>();
    const partyDoc: ProgramTravelPartyDocument = {
      programId,
      organizerId,
      label,
      legIds: [...members].sort(),
      dedicatedVehicle: false,
      createdAt: now,
      updatedAt: now,
      revision: 1,
    };
    writes.push({path: `programTravelParties/${partyId}`, data: partyDoc});
  }
  // Existing parties gain new journeys without losing old ones.
  for (const [partyId, members] of partyMembers) {
    if (!parties.has(partyId)) continue;
    const existing = parties.get(partyId)!;
    const merged = new Set<string>(existing.legIds);
    for (const legId of members) merged.add(legId);
    if (merged.size !== existing.legIds.length) {
      writes.push({
        path: `programTravelParties/${partyId}`,
        data: {...existing, legIds: [...merged].sort(),
          updatedAt: now, revision: nextRevision(existing.revision, now)},
      });
    }
  }

  const nextLegs = new Map(legs);
  const nextParties = new Map(parties);
  for (const write of writes) {
    if (write.path.startsWith("programTravelLegs/")) {
      nextLegs.set(write.path.split("/")[1],
        write.data as ProgramTravelLegDocument);
    }
    if (write.path.startsWith("programTravelParties/")) {
      nextParties.set(write.path.split("/")[1],
        write.data as ProgramTravelPartyDocument);
    }
  }
  for (const partyId of partyMembers.keys()) {
    const members = validateTravelPartyMembership(
      partyId, nextParties.get(partyId)!, nextLegs);
    members.forEach((leg) => requireMutableTravelLeg(leg.doc));
  }
  return writes;
}
