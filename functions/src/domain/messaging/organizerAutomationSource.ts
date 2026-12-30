import type {
  OrganizerApplicationDocument,
  OrganizerFormAutomationRuleDocument,
  OrganizerFormResponseDocument,
} from "../../platform/generated/firestoreAdminTypes";
import {organizerContactOriginId} from "../../platform/contact/organizerContactOrigins";
import {
  genericFormApplicationId,
  organizerApplicationAccess,
  organizerApplicationContactId,
} from "../forms/organizerApplicationAccess";
import {staticAudienceMembers} from "../audience/organizerSavedAudienceMembership";
import {readRecordIfAny} from
  "../../platform/records/checkedReads";
import {validateEventDocument} from
  "../../platform/generated/validators/eventDocument";
import {validateOrganizerApplicationDocument} from
  "../../platform/generated/validators/organizerApplicationDocument";
import {validateOrganizerContactDocument} from
  "../../platform/generated/validators/organizerContactDocument";
import {validateOrganizerContactEventEdgeDocument} from
  "../../platform/generated/validators/organizerContactEventEdgeDocument";
import {validateOrganizerContactOriginDocument} from
  "../../platform/generated/validators/organizerContactOriginDocument";
import {validateOrganizerFormResponseDocument} from
  "../../platform/generated/validators/organizerFormResponseDocument";

export type OrganizerAutomationEventKind =
  | "submitted"
  | "withdrawn"
  | "applicationAccepted"
  | "eventAttended";
export interface OrganizerAutomationEvent {
  sourceId: string;
  kind: OrganizerAutomationEventKind;
  organizerId: string;
  formId: string | null;
  eventId: string | null;
  contactId: string | null;
  occurredAt: FirebaseFirestore.Timestamp;
  eventEndAt: FirebaseFirestore.Timestamp | null;
  response: OrganizerFormResponseDocument | null;
}

/** Reads the current authority, never a trigger's possibly stale snapshot. */
export async function readOrganizerAutomationEvent(
  db: FirebaseFirestore.Firestore,
  kind: OrganizerAutomationEventKind,
  sourceId: string,
): Promise<OrganizerAutomationEvent | null> {
  let result: OrganizerAutomationEvent;
  if (kind === "applicationAccepted") {
    const application = readRecordIfAny((
      await db.collection("organizerApplications").doc(sourceId).get()
    ),
    validateOrganizerApplicationDocument);
    if (!application || application.reviewStatus !== "approved") return null;
    const access = await organizerApplicationAccess({
      db,
      applicationId: sourceId,
      application,
    });
    if (access.accessState === "revokedParticipantGrant") return null;
    const contactId = await organizerApplicationContactId({
      db,
      applicationId: sourceId,
      application,
    });
    if (!contactId) return null;
    result = {
      sourceId,
      kind,
      organizerId: application.organizerId,
      formId: application.formId,
      eventId: null,
      contactId,
      occurredAt: application.reviewedAt ?? application.updatedAt,
      eventEndAt: null,
      response: null,
    };
  } else if (kind === "eventAttended") {
    const edge = readRecordIfAny((
      await db.collection("organizerContactEventEdges").doc(sourceId).get()
    ),
    validateOrganizerContactEventEdgeDocument);
    if (!edge?.checkedIn || edge.cancelled || !edge.checkedInAt) return null;
    const event = readRecordIfAny((
      await db.collection("events").doc(edge.eventId).get()
    ),
    validateEventDocument);
    const endAt = event?.endTime;
    if (
      !event || !endAt || !Number.isFinite(endAt.toMillis()) ||
      (event.organizerId) !== edge.organizerId ||
      event.status === "cancelled"
    ) {
      return null;
    }
    result = {
      sourceId,
      kind,
      organizerId: edge.organizerId,
      formId: null,
      eventId: edge.eventId,
      contactId: edge.contactId,
      occurredAt: edge.checkedInAt,
      eventEndAt: endAt,
      response: null,
    };
  } else {
    const response = readRecordIfAny((
      await db.collection("organizerFormResponses").doc(sourceId).get()
    ),
    validateOrganizerFormResponseDocument);
    if (!response || response.status !== kind) return null;
    const form = (
      await db.collection("organizerForms").doc(response.formId).get()
    ).data();
    if (!form || form.organizerId !== response.organizerId) return null;
    const origin = readRecordIfAny((
      await db
        .collection("organizerContactOrigins")
        .doc(
          organizerContactOriginId({
            organizerId: response.organizerId,
            sourceKind: "hostForm",
            sourceEntityKind: "hostFormResponse",
            sourceEntityId: sourceId,
          }),
        )
        .get()
    ),
    validateOrganizerContactOriginDocument);
    result = {
      sourceId,
      kind,
      organizerId: response.organizerId,
      formId: response.formId,
      eventId: null,
      contactId:
        origin?.organizerId === response.organizerId ?
          origin.currentContactId :
          null,
      occurredAt:
        kind === "withdrawn" ?
          (response.withdrawnAt ?? response.submittedAt) :
          response.submittedAt,
      eventEndAt: null,
      response,
    };
  }
  if (result.contactId) {
    const members = await staticAudienceMembers(
      db,
      result.organizerId,
      [result.contactId],
      false,
    );
    result.contactId = [...members][0] ?? null;
  }
  if (
    !result.contactId &&
    (kind === "eventAttended" || kind === "applicationAccepted")
  ) {
    return null;
  }
  return result;
}

/**
 * The transactional twin of `readOrganizerAutomationEvent`. The delivery
 * claim runs inside a Firestore transaction, so every authority document —
 * response, edge, event, application, origin, and the merge chain — is read
 * through the transaction. Identical accept/reject logic; unavailable or
 * cross-organizer inputs return null instead of throwing.
 */
export async function readOrganizerAutomationEventTx(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  kind: OrganizerAutomationEventKind,
  sourceId: string,
): Promise<OrganizerAutomationEvent | null> {
  const get = (collection: string, id: string) =>
    tx.get(db.collection(collection).doc(id));
  let result: OrganizerAutomationEvent;
  if (kind === "applicationAccepted") {
    const application = readRecordIfAny((
      await get("organizerApplications", sourceId)
    ),
    validateOrganizerApplicationDocument);
    if (!application || application.reviewStatus !== "approved") return null;
    const access = await organizerApplicationAccess({
      db,
      applicationId: sourceId,
      application,
      transaction: tx,
    });
    if (access.accessState === "revokedParticipantGrant") return null;
    const contactId = await organizerApplicationContactIdTx({
      tx,
      db,
      applicationId: sourceId,
      application,
    });
    if (!contactId) return null;
    result = {
      sourceId,
      kind,
      organizerId: application.organizerId,
      formId: application.formId,
      eventId: null,
      contactId,
      occurredAt: application.reviewedAt ?? application.updatedAt,
      eventEndAt: null,
      response: null,
    };
  } else if (kind === "eventAttended") {
    const edge = readRecordIfAny((
      await get("organizerContactEventEdges", sourceId)
    ),
    validateOrganizerContactEventEdgeDocument);
    if (!edge?.checkedIn || edge.cancelled || !edge.checkedInAt) return null;
    const event = readRecordIfAny((
      await get("events", edge.eventId)
    ),
    validateEventDocument);
    const endAt = event?.endTime;
    if (
      !event || !endAt || !Number.isFinite(endAt.toMillis()) ||
      (event.organizerId) !== edge.organizerId ||
      event.status === "cancelled"
    ) {
      return null;
    }
    result = {
      sourceId,
      kind,
      organizerId: edge.organizerId,
      formId: null,
      eventId: edge.eventId,
      contactId: edge.contactId,
      occurredAt: edge.checkedInAt,
      eventEndAt: endAt,
      response: null,
    };
  } else {
    const response = readRecordIfAny((
      await get("organizerFormResponses", sourceId)
    ),
    validateOrganizerFormResponseDocument);
    if (!response || response.status !== kind) return null;
    const form = (await get("organizerForms", response.formId)).data();
    if (!form || form.organizerId !== response.organizerId) return null;
    const origin = readRecordIfAny((
      await get(
        "organizerContactOrigins",
        organizerContactOriginId({
          organizerId: response.organizerId,
          sourceKind: "hostForm",
          sourceEntityKind: "hostFormResponse",
          sourceEntityId: sourceId,
        }),
      )
    ),
    validateOrganizerContactOriginDocument);
    result = {
      sourceId,
      kind,
      organizerId: response.organizerId,
      formId: response.formId,
      eventId: null,
      contactId:
        origin?.organizerId === response.organizerId ?
          origin.currentContactId :
          null,
      occurredAt:
        kind === "withdrawn" ?
          (response.withdrawnAt ?? response.submittedAt) :
          response.submittedAt,
      eventEndAt: null,
      response,
    };
  }
  if (result.contactId) {
    result.contactId = await resolveAutomationContactTx(
      tx,
      db,
      result.organizerId,
      result.contactId,
    );
  }
  if (
    !result.contactId &&
    (kind === "eventAttended" || kind === "applicationAccepted")
  ) {
    return null;
  }
  return result;
}

/** `organizerApplicationContactId` inside a transaction. */
async function organizerApplicationContactIdTx(params: {
  tx: FirebaseFirestore.Transaction;
  db: FirebaseFirestore.Firestore;
  applicationId: string;
  application: OrganizerApplicationDocument;
}): Promise<string | null> {
  const generic = params.application.source.kind === "native" &&
    params.applicationId ===
      genericFormApplicationId(params.application.latestResponseId);
  const origin = readRecordIfAny((
    await params.tx.get(
      params.db.collection("organizerContactOrigins").doc(
        organizerContactOriginId({
          organizerId: params.application.organizerId,
          sourceKind: "hostForm",
          sourceEntityKind: generic ?
            "hostFormResponse" : "hostApplicationResponse",
          sourceEntityId: params.application.latestResponseId,
        }),
      ),
    )
  ),
  validateOrganizerContactOriginDocument);
  return origin?.organizerId === params.application.organizerId ?
    origin.currentContactId : params.application.contactId;
}

/**
 * Merge-chain resolution inside a transaction: follows
 * `mergedIntoContactId` hops (bounded at 10) and returns the live contact
 * id only when the terminal contact is available — the same rule
 * `resolveStaticAudienceSelection` applies without batch reads.
 */
async function resolveAutomationContactTx(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  organizerId: string,
  contactId: string,
): Promise<string | null> {
  let current = contactId;
  const seen = new Set<string>();
  for (let hop = 0; hop < 10; hop += 1) {
    if (seen.has(current)) return null; // merge cycle — fail closed
    seen.add(current);
    const snap = await tx.get(db.collection("organizerContacts").doc(current));
    const contact = readRecordIfAny(snap,
      validateOrganizerContactDocument);
    if (!contact || contact.organizerId !== organizerId) return null;
    if (contact.mergedIntoContactId) {
      current = contact.mergedIntoContactId;
      continue;
    }
    if (contact.deletedAt || contact.hiddenAt ||
        contact.identityState === "merged") {
      return null;
    }
    return current;
  }
  return null;
}

export function organizerAutomationDueMillis(
  event: OrganizerAutomationEvent,
  rule: OrganizerFormAutomationRuleDocument,
): number {
  return (
    Math.max(event.occurredAt.toMillis(), event.eventEndAt?.toMillis() ?? 0) +
    (rule.delayMinutes ?? 0) * 60000
  );
}
