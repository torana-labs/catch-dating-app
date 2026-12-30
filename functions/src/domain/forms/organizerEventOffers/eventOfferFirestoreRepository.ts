import {createHash} from "node:crypto";
import type {EventPaymentTerms} from
  "../../formats/eventSetupPreferences/types";
import {eventOwnCurrency, eventPaymentTermsHash,
  validateEventPaymentTerms} from
  "../../formats/eventSetupPreferences/resolve";
import {HttpsError} from "firebase-functions/v2/https";
import type {
  EventDocument, OrganizerApplicationDocument,
  OrganizerContactDocument, OrganizerContactOriginDocument,
  OrganizerFormResponseDocument, OrganizerFormVersionDocument,
  OrganizerFormConversionReceiptDocument,
  OrganizerContactChannelStateDocument, OrganizerDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {contactPermissionRef, contactPermissionStatus,
  readContactPermission} from "../../../platform/contact/contactPermissions";
import {organizerContactChannelStateId} from
  "../../audience/contactChannelState";
import {hashEndpoint} from "../../../platform/delivery/endpointHash";
import {whatsappStopId} from "../../../platform/contact/organizerWhatsappStops";
import {resolveIndividualCommunicationPlan} from
  "../../audience/organizerCommunicationPlan";
import {projectEventPreferences} from
  "../../events/progressiveSetup/preferences";
import {eventSourceRevision} from "../../events/eventSourceRevision";
import {requireOrganizerManager} from
  "../../../platform/access/organizerManagerAuthority";
import {organizerContactOriginId} from
  "../../../platform/contact/organizerContactOrigins";
import {organizerApplicationAccess, genericFormApplicationId} from
  "../organizerApplicationAccess";
import {formConversionReceiptId} from
  "../organizerFormAdmissionIdentity";
import {EventOffer, OfferActionReceipt, OfferDomainError, eventOfferId} from
  "./eventOfferDomain";
import {
  OfferApplication, OfferAuditEntry, OfferBatchReceipt,
  OfferBatchReceiptLookup, OfferBatchReceiptRecord, OfferContact,
  OfferEvent, OfferOrigin, OfferRepository, OfferSourceState,
  OfferTransaction,
} from "./eventOfferService";
import {
  classifyCommandReceiptData,
  commandReceiptRef,
  writeCommandReceipt,
} from "../../../platform/records/commandReceipts";
import {organizerCountry, parseCollectionMethods} from
  "../../formats/eventSetupDefaults/collectionMethods";
import type {AttestedPayment} from
  "../../payments/attestedPayments/attestedPayment";
import {readAttestedPaymentIn, writeAttestedPaymentIn} from
  "../../payments/attestedPayments/attestedPaymentStore";
import {readRecord, readRecordIfAny} from
  "../../../platform/records/checkedReads";
import {validateEventDocument} from
  "../../../platform/generated/validators/eventDocument";
import {validateOrganizerContactOriginDocument} from
  "../../../platform/generated/validators/organizerContactOriginDocument";

/**
 * Server-only storage adapter, intentionally not registered as a callable.
 * New collection contracts, rules/indexes, rate limits and API schemas must
 * be reviewed with the shared-contract owner before endpoint registration.
 * The new collections remain client-denied by the Firestore default rule.
 */
const collections = {
  offers: "organizerEventOffers",
  audit: "organizerEventOfferAudits",
} as const;

/**
 * Replay receipts live in commandReceipts. Every offer action, including the
 * draft and offer steps a batch commit derives, shares the mutateEventOffer
 * command; a whole batch has its own commitEventOffers receipt. The ids are
 * already SHA-256 digests of offer or organizer plus request ID.
 */
export const OFFER_ACTION_RECEIPT_COMMAND = "mutateEventOffer";
export const OFFER_BATCH_RECEIPT_COMMAND = "commitEventOffers";

export function offerActionReceiptRef(db: FirebaseFirestore.Firestore,
  offerId: string, requestId: string): FirebaseFirestore.DocumentReference {
  return commandReceiptRef(db, OFFER_ACTION_RECEIPT_COMMAND,
    key(offerId, requestId));
}

export function offerBatchReceiptRef(db: FirebaseFirestore.Firestore,
  organizerId: string, requestId: string
): FirebaseFirestore.DocumentReference {
  return commandReceiptRef(db, OFFER_BATCH_RECEIPT_COMMAND,
    key(organizerId, requestId));
}

/** The stored result of one batch commit, bounded by the 25-row batch. */
export function offerBatchReceiptResult(
  results: OfferBatchReceipt["results"]
): Record<string, unknown> {
  return {results: results.map(({offerId, revision, generation}) =>
    ({offerId, revision, generation}))};
}

function key(...parts: string[]): string {
  return createHash("sha256").update(parts.join("\u001f"))
    .digest("hex");
}

function object(value: unknown): value is Record<string, unknown> {
  return value !== null && typeof value === "object" &&
    !Array.isArray(value);
}

export function parseStoredEventOffer(value: unknown, id: string): EventOffer {
  if (!object(value) || value.offerId !== id ||
      typeof value.organizerId !== "string" ||
      typeof value.eventId !== "string" ||
      typeof value.contactId !== "string" ||
      typeof value.applicationId !== "string" ||
      !["application", "formResponse"].includes(
        String(value.sourceKind ?? "application")) ||
      !["draft", "offered", "withdrawn", "expired"].includes(
        String(value.status)) ||
      !Number.isSafeInteger(value.generation) ||
      Number(value.generation) < 1 ||
      !Number.isSafeInteger(value.revision) ||
      Number(value.revision) < 1 ||
      !Number.isSafeInteger(value.expiresAtMillis) ||
      !object(value.paymentSnapshot) ||
      !Number.isSafeInteger(value.paymentSnapshot.eventPaymentRevision) ||
      Number(value.paymentSnapshot.eventPaymentRevision) < 1 ||
      typeof value.paymentSnapshot.eventPaymentHash !== "string" ||
      !/^[a-f0-9]{64}$/u.test(value.paymentSnapshot.eventPaymentHash) ||
      !Number.isSafeInteger(value.paymentSnapshot.expectedAmountMinor) ||
      Number(value.paymentSnapshot.expectedAmountMinor) < 0 ||
      !["manualInstructions", "reusablePage", "personalRequest",
        "catchCheckout", null].includes(
        value.paymentSnapshot.collectionMode as string | null) ||
      !(value.paymentSnapshot.currency === null ||
        typeof value.paymentSnapshot.currency === "string") ||
      (Number(value.paymentSnapshot.expectedAmountMinor) > 0 &&
        (typeof value.paymentSnapshot.currency !== "string" ||
          value.paymentSnapshot.currency.length !== 3)) ||
      !(value.paymentSnapshot.reusablePaymentPageUrl === null ||
        typeof value.paymentSnapshot.reusablePaymentPageUrl === "string") ||
      !(value.paymentSnapshot.paymentInstructions === null ||
        typeof value.paymentSnapshot.paymentInstructions === "string") ||
      !(value.paymentSnapshot.messageTemplate === null ||
        typeof value.paymentSnapshot.messageTemplate === "string") ||
      !(value.paymentSnapshot.personalPaymentLink === null ||
        typeof value.paymentSnapshot.personalPaymentLink === "string") ||
      value.paymentSnapshot.personalPaymentLink !==
        value.organizerPaymentLink ||
      (value.paymentSnapshot.collectionMode !== "personalRequest" &&
        value.paymentSnapshot.personalPaymentLink !== null) ||
      (value.paymentSnapshot.collectionMode === "personalRequest" &&
        value.paymentSnapshot.personalPaymentLink === null) ||
      value.paymentSnapshot.expiresAtMillis !== value.expiresAtMillis ||
      !Number.isSafeInteger(value.createdAtMillis) ||
      !Number.isSafeInteger(value.updatedAtMillis) ||
      !(value.offeredAtMillis === null ||
        Number.isSafeInteger(value.offeredAtMillis)) ||
      !(value.organizerPaymentLink === null ||
        typeof value.organizerPaymentLink === "string") ||
      !object(value.manualPayment) ||
      !["none", "evidenceSubmitted", "hostAttestedReceived",
        "rejected"].includes(String(value.manualPayment.status)) ||
      !(value.manualPayment.evidenceReference === null ||
        typeof value.manualPayment.evidenceReference === "string") ||
      !(value.manualPayment.evidenceRecordedAtMillis === null ||
        Number.isSafeInteger(value.manualPayment.evidenceRecordedAtMillis)) ||
      !(value.manualPayment.reviewedByUid === null ||
        typeof value.manualPayment.reviewedByUid === "string") ||
      !(value.manualPayment.reviewedAtMillis === null ||
        Number.isSafeInteger(value.manualPayment.reviewedAtMillis)) ||
      !(value.manualPayment.reviewNote === null ||
        typeof value.manualPayment.reviewNote === "string") ||
      typeof value.manualPayment.bankReceiptChecked !== "boolean" ||
      !(value.manualPayment.attestedAmountMinor === null ||
        (Number.isSafeInteger(value.manualPayment.attestedAmountMinor) &&
          Number(value.manualPayment.attestedAmountMinor) >= 0)) ||
      !(value.manualPayment.attestedCurrency === null ||
        typeof value.manualPayment.attestedCurrency === "string") ||
      !(value.manualPayment.attestedEventPaymentRevision === null ||
        (Number.isSafeInteger(
          value.manualPayment.attestedEventPaymentRevision) &&
          Number(value.manualPayment.attestedEventPaymentRevision) > 0)) ||
      !(value.manualPayment.attestedEventPaymentHash === null ||
        (typeof value.manualPayment.attestedEventPaymentHash === "string" &&
          /^[a-f0-9]{64}$/u.test(
            value.manualPayment.attestedEventPaymentHash))) ||
      (value.status === "offered" && value.offeredAtMillis === null) ||
      (value.status === "draft" && value.offeredAtMillis !== null) ||
      (value.manualPayment.status === "none" &&
        (value.manualPayment.evidenceReference !== null ||
          value.manualPayment.evidenceRecordedAtMillis !== null ||
          value.manualPayment.reviewedByUid !== null ||
          value.manualPayment.reviewedAtMillis !== null)) ||
      (value.manualPayment.status !== "none" &&
        (value.offeredAtMillis === null ||
          value.manualPayment.evidenceReference === null ||
          value.manualPayment.evidenceRecordedAtMillis === null)) ||
      (value.manualPayment.status === "hostAttestedReceived" &&
        value.manualPayment.bankReceiptChecked !== true) ||
      (["hostAttestedReceived", "rejected"].includes(
        String(value.manualPayment.status)) &&
        (value.manualPayment.reviewedByUid === null ||
          value.manualPayment.reviewedAtMillis === null ||
          typeof value.manualPayment.reviewNote !== "string" ||
          value.manualPayment.reviewNote.trim().length < 3)) ||
      (value.manualPayment.status === "hostAttestedReceived" &&
        (value.manualPayment.attestedAmountMinor !==
          value.paymentSnapshot.expectedAmountMinor ||
          value.manualPayment.attestedCurrency !==
            value.paymentSnapshot.currency ||
          value.manualPayment.attestedEventPaymentRevision !==
            value.paymentSnapshot.eventPaymentRevision ||
          value.manualPayment.attestedEventPaymentHash !==
            value.paymentSnapshot.eventPaymentHash))) {
    throw new OfferDomainError("conflict", "Stored offer is malformed.");
  }
  try {
    if (eventOfferId({organizerId: value.organizerId as string,
      eventId: value.eventId as string,
      contactId: value.contactId as string}) !== id) {
      throw new Error("identity mismatch");
    }
  } catch {
    throw new OfferDomainError("conflict", "Stored offer identity changed.");
  }
  return value as unknown as EventOffer;
}

function storedActionReceipt(value: unknown, offerId: string,
  requestId: string, requestHash: string): OfferActionReceipt {
  if (!object(value) ||
      !Number.isSafeInteger(value.resultingGeneration) ||
      Number(value.resultingGeneration) < 1 ||
      !Number.isSafeInteger(value.resultingRevision) ||
      Number(value.resultingRevision) < 1) {
    throw new OfferDomainError("conflict",
      "Stored action receipt is malformed.");
  }
  return {offerId, requestId, requestHash,
    resultingGeneration: Number(value.resultingGeneration),
    resultingRevision: Number(value.resultingRevision)};
}

function storedBatchResults(value: unknown): OfferBatchReceipt["results"] {
  if (!object(value) || !Array.isArray(value.results) ||
      !value.results.every((row) => object(row) &&
        typeof row.offerId === "string" &&
        Number.isSafeInteger(row.revision) &&
        Number(row.revision) > 0 &&
        Number.isSafeInteger(row.generation) &&
        Number(row.generation) > 0)) {
    throw new OfferDomainError("conflict",
      "Stored batch receipt is malformed.");
  }
  return value.results.map((row) => ({offerId: String(row.offerId),
    revision: Number(row.revision), generation: Number(row.generation)}));
}

export class FirestoreEventOfferRepository implements OfferRepository {
  constructor(private readonly db: FirebaseFirestore.Firestore,
    private readonly serverClock: () => number = Date.now) {}

  transaction<T>(callback: (tx: OfferTransaction) => Promise<T>): Promise<T> {
    return this.db.runTransaction(async (firestoreTx) => {
      const applications = new Map<string, OrganizerApplicationDocument>();
      const formResponses = new Map<string, OrganizerFormResponseDocument>();
      const pendingOffers = new Map<string, EventOffer>();
      const actionReceipts: OfferActionReceipt[] = [];
      const batchReceipts: OfferBatchReceiptRecord[] = [];
      const audits: OfferAuditEntry[] = [];
      // Attested payment ids read in this attempt, and whether each held a
      // record; writes wait until the callback's reads are done.
      const attestedReads = new Map<string, boolean>();
      const pendingAttested = new Map<string, AttestedPayment>();
      const read = async (collection: string, id: string) =>
        (await firestoreTx.get(this.db.collection(collection).doc(id)))
          .data();
      const readRef = async (ref: FirebaseFirestore.DocumentReference) =>
        (await firestoreTx.get(ref)).data();
      const readPreferences = async (eventId: string) => {
        const data = await read("eventSetupPreferences", eventId);
        if (!data) return null;
        if (!object(data) || data.eventId !== eventId ||
              typeof data.organizerId !== "string") {
          throw new OfferDomainError("conflict",
            "Stored event payment terms are malformed.");
        }
        const event = await read("events", eventId) as
            EventDocument | undefined;
        if (!event || data.organizerId !==
            (event.organizerId)) {
          throw new OfferDomainError("conflict",
            "Event payment terms have a foreign organizer.");
        }
        try {
          const projected = projectEventPreferences(data,
            data.organizerId, eventId);
          if (!projected) throw new Error("missing preferences");
          const terms = projected.paymentTerms as EventPaymentTerms;
          validateEventPaymentTerms(terms);
          eventPaymentTermsHash(terms);
          return projected;
        } catch {
          throw new OfferDomainError("conflict",
            "Stored event payment terms are invalid.");
        }
      };
      const tx: OfferTransaction = {
        nowMillis: () => this.serverClock(),
        managerAuthorized: async (organizerId, actorUid) => {
          try {
            await requireOrganizerManager({db: this.db, organizerId,
              actorUid, transaction: firestoreTx, need: "guests"});
            return true;
          } catch (error) {
            if (error instanceof HttpsError &&
                ["permission-denied", "not-found"].includes(error.code)) {
              return false;
            }
            throw error;
          }
        },
        application: async (applicationId, sourceKind):
          Promise<OfferApplication | null> => {
          if (sourceKind === "formResponse") {
            const response = await read("organizerFormResponses",
              applicationId) as OrganizerFormResponseDocument | undefined;
            if (!response) return null;
            const version = await read("organizerFormVersions",
              response.versionId) as OrganizerFormVersionDocument | undefined;
            const conversion = await read("organizerFormConversionReceipts",
              formConversionReceiptId(applicationId, "crmContact")) as
              OrganizerFormConversionReceiptDocument | undefined;
            if (!version || response.status !== "submitted" ||
                !["registration", "intake"].includes(
                  version.definition.purpose) ||
                version.organizerId !== response.organizerId ||
                version.formId !== response.formId ||
                !conversion || conversion.status !== "completed" ||
                conversion.kind !== "crmContact" ||
                conversion.organizerId !== response.organizerId ||
                conversion.formId !== response.formId ||
                conversion.responseId !== applicationId ||
                !conversion.resultId ||
                !["organizer", "event", "campaign"].includes(
                  version.definition.defaultTargetKind)) {
              return null;
            }
            formResponses.set(applicationId, response);
            return {sourceKind, organizerId: response.organizerId,
              applicationId, contactId: null,
              latestResponseId: applicationId,
              conversionContactId: conversion.resultId,
              conversionStatus: conversion.status,
              reviewStatus: response.status,
              revision: version.version,
              targetKind: version.definition.defaultTargetKind,
              targetId: version.definition.defaultTargetId};
          }
          const data = await read("organizerApplications", applicationId) as
            OrganizerApplicationDocument | undefined;
          if (!data) return null;
          if (typeof data.organizerId !== "string" ||
              typeof data.latestResponseId !== "string" ||
              !Number.isSafeInteger(data.revision) ||
              !["organizer", "event", "campaign"].includes(
                data.targetKind)) {
            throw new OfferDomainError("conflict",
              "Stored application is malformed.");
          }
          applications.set(applicationId, data);
          return {sourceKind, organizerId: data.organizerId, applicationId,
            contactId: data.contactId, latestResponseId: data.latestResponseId,
            reviewStatus: data.reviewStatus, revision: data.revision,
            targetKind: data.targetKind, targetId: data.targetId};
        },
        sourceState: async (applicationId): Promise<OfferSourceState> => {
          if (formResponses.has(applicationId)) {
            return "submittedFormResponse";
          }
          const application = applications.get(applicationId);
          if (!application) {
            throw new OfferDomainError("conflict",
              "Application must be read before its source.");
          }
          const access = await organizerApplicationAccess({db: this.db,
            applicationId, application, transaction: firestoreTx});
          return access.accessState;
        },
        contact: async (contactId): Promise<OfferContact | null> => {
          const data = await read("organizerContacts", contactId) as
            OrganizerContactDocument | undefined;
          if (!data) return null;
          if (typeof data.organizerId !== "string" ||
              !Number.isSafeInteger(data.revision)) {
            throw new OfferDomainError("conflict",
              "Stored CRM contact is malformed.");
          }
          return {organizerId: data.organizerId, contactId,
            deleted: data.deletedAt !== null,
            hidden: data.hiddenAt != null,
            mergedIntoContactId: data.mergedIntoContactId,
            revision: data.revision};
        },
        origin: async (applicationId, responseId):
          Promise<OfferOrigin | null> => {
          const application = applications.get(applicationId);
          const form = formResponses.get(applicationId);
          if (!application && !form ||
              application && application.latestResponseId !== responseId ||
              form && applicationId !== responseId) {
            return null;
          }
          const generic = !!form || application!.source.kind === "native" &&
            applicationId === genericFormApplicationId(responseId);
          const id = organizerContactOriginId({
            organizerId: form?.organizerId ?? application!.organizerId,
            sourceKind: "hostForm",
            sourceEntityKind: generic ? "hostFormResponse" :
              "hostApplicationResponse", sourceEntityId: responseId,
          });
          const data = await read("organizerContactOrigins", id) as
            OrganizerContactOriginDocument | undefined;
          if (!data) return null;
          if (typeof data.currentContactId !== "string" ||
              data.sourceEntityId !== responseId) {
            throw new OfferDomainError("conflict",
              "Stored CRM origin is malformed.");
          }
          return {organizerId: data.organizerId,
            sourceResponseId: data.sourceEntityId,
            currentContactId: data.currentContactId,
            originContactId: data.originContactId};
        },
        event: async (eventId): Promise<OfferEvent | null> => {
          const eventSnap = await firestoreTx.get(
            this.db.collection("events").doc(eventId));
          const data = readRecordIfAny(eventSnap,
            validateEventDocument);
          if (!data) return null;
          let sourceRevision: number | null = null;
          try {
            sourceRevision = eventSourceRevision(data);
          } catch {
            // Reported below with every other malformed event field.
          }
          const startsAtMillis = data.startTime?.toMillis();
          if (!Number.isSafeInteger(startsAtMillis) ||
              startsAtMillis! <= 0 ||
              typeof data.organizerId !== "string" ||
              data.organizerId !== undefined &&
                data.organizerId !== data.organizerId ||
              !["active", "cancelled"].includes(data.status) ||
              !Number.isSafeInteger(sourceRevision) ||
              sourceRevision! < 1) {
            throw new OfferDomainError("conflict",
              "Stored event is malformed.");
          }
          return {organizerId: data.organizerId,
            eventId, startsAtMillis: startsAtMillis!,
            cancelled: data.status === "cancelled",
            sourceRevision: sourceRevision!,
            // New offers ask for the event's own currency.
            currency: eventOwnCurrency(data)};
        },
        eventPaymentTerms: async (eventId) =>
          (await readPreferences(eventId))?.paymentTerms ?? null,
        eventPreferences: readPreferences,
        handoffPresentation: async (offer) => {
          const [eventData, contactData] = await Promise.all([
            read("events", offer.eventId),
            read("organizerContacts", offer.contactId),
          ]);
          const event = eventData as EventDocument | undefined;
          const contact = contactData as OrganizerContactDocument | undefined;
          if (!event || !contact ||
              (event.organizerId) !== offer.organizerId ||
              contact.organizerId !== offer.organizerId) {
            throw new OfferDomainError("denied",
              "Offer event or contact is unavailable.");
          }
          const phone = contact.phoneE164;
          const sender = {kind: "organizer" as const,
            organizerId: offer.organizerId};
          const [permissionData, channelData, stopData] = await Promise.all([
            contact.linkedUid ? readRef(contactPermissionRef(this.db,
              contact.linkedUid, sender)) : Promise.resolve(undefined),
            read("organizerContactChannelStates",
              organizerContactChannelStateId(offer.organizerId,
                offer.contactId)),
            phone ? read("organizerWhatsappEndpointStops",
              whatsappStopId(offer.organizerId, hashEndpoint(phone))) :
              Promise.resolve(undefined),
          ]);
          const permission = readContactPermission(permissionData, sender);
          const channel = channelData as
            OrganizerContactChannelStateDocument | undefined;
          if (permissionData && !permission) {
            throw new OfferDomainError("conflict",
              "Stored contact permission has a foreign owner.");
          }
          if (channel && (channel.organizerId !== offer.organizerId ||
              channel.contactId !== offer.contactId)) {
            throw new OfferDomainError("conflict",
              "Stored contact channel has a foreign owner.");
          }
          const purposeStatus = contactPermissionStatus(permission,
            "whatsapp:eventOperations", phone);
          const optedOut = contact.whatsappStatus === "optedOut" ||
            purposeStatus === "optedOut";
          const suppressed = channel?.adminSuppressed === true ||
            channel?.suppressionStatus !== undefined &&
              channel.suppressionStatus !== "none" ||
            !!phone && channel?.endpointHash !== undefined &&
              channel.endpointHash !== hashEndpoint(phone) ||
            !!stopData;
          const plan = resolveIndividualCommunicationPlan({
            contactId: offer.contactId,
            displayName: contact.displayNameOverride?.trim() ||
              contact.displayName,
            linkedUid: contact.linkedUid,
            identityState: contact.identityState === "merged" ?
              "ambiguous" : contact.identityState,
            ambiguousCandidateCount:
              contact.ambiguousCandidateContactIds?.length ?? 0,
            phoneE164: phone,
            email: contact.email ?? null,
            whatsappStatus: optedOut ? "optedOut" : contact.whatsappStatus,
            whatsappAdminSuppressed: suppressed,
          });
          const handoff = plan.routes.find((route) =>
            route.routeId === "personalWhatsappHandoff");
          return {event: {eventId: offer.eventId,
            title: event.name ?? "", startsAtMillis:
              event.startTime?.toMillis() ?? 0,
            timeZone: event.eventTimezone ?? "",
            lifecycle: event.status === "cancelled" ? "canceled" as const :
              "current" as const},
          recipient: {contactId: offer.contactId,
            displayName: contact.displayNameOverride?.trim() ||
              contact.displayName,
            phoneE164: phone,
            whatsappPermission: optedOut ?
              "optedOut" as const :
              handoff?.availability === "available" ?
                "available" as const : "unavailable" as const,
            sourceCurrent: true,
            contactCurrent: contact.deletedAt === null &&
              contact.hiddenAt == null &&
              contact.mergedIntoContactId === null &&
              contact.identityState !== "merged" &&
              contact.identityState !== "ambiguous"}};
        },
        offer: async (offerId) => {
          const data = await read(collections.offers, offerId);
          return data ? parseStoredEventOffer(data, offerId) : null;
        },
        actionReceipt: async (offerId, requestId) => {
          const data = await readRef(
            offerActionReceiptRef(this.db, offerId, requestId));
          // The domain compares the action hash and fences the stored
          // revision against the live offer; this read only drops a receipt
          // past expiresAt, so it classifies against the stored hash.
          const storedHash = object(data) &&
            typeof data.requestHash === "string" ? data.requestHash : "";
          const lookup = classifyCommandReceiptData(data, {
            command: OFFER_ACTION_RECEIPT_COMMAND, requestHash: storedHash,
            nowMillis: this.serverClock()});
          if (lookup.kind === "none") return null;
          return storedActionReceipt(lookup.kind === "replay" ?
            lookup.result : undefined, offerId, requestId, storedHash);
        },
        batchReceipt: async (organizerId, requestId,
          requestHash): Promise<OfferBatchReceiptLookup> => {
          const data = await readRef(
            offerBatchReceiptRef(this.db, organizerId, requestId));
          const lookup = classifyCommandReceiptData(data, {
            command: OFFER_BATCH_RECEIPT_COMMAND, requestHash,
            nowMillis: this.serverClock()});
          if (lookup.kind !== "replay") return lookup;
          return {kind: "replay", results: storedBatchResults(lookup.result)};
        },
        hasMergedContactOffer: async (organizerId, eventId,
          canonicalContactId) => {
          const query = this.db.collection("organizerContactOrigins")
            .where("organizerId", "==", organizerId)
            .where("currentContactId", "==", canonicalContactId)
            .limit(51);
          const origins = await firestoreTx.get(query);
          if (origins.size > 50) {
            throw new OfferDomainError("conflict",
              "Too many CRM origins; reconcile before offering.");
          }
          for (const doc of origins.docs) {
            const origin = readRecord(doc,
              validateOrganizerContactOriginDocument);
            if (origin.organizerId !== organizerId ||
                origin.currentContactId !== canonicalContactId ||
                typeof origin.originContactId !== "string") {
              throw new OfferDomainError("conflict",
                "Stored CRM origin is malformed.");
            }
            const priorId = eventOfferId({organizerId, eventId,
              contactId: origin.originContactId});
            if (priorId !== eventOfferId({organizerId, eventId,
              contactId: canonicalContactId}) &&
                await firestoreTx.get(this.db.collection(collections.offers)
                  .doc(priorId)).then((snapshot) => snapshot.exists)) {
              return true;
            }
          }
          return false;
        },
        organizerPaymentSetup: async (organizerId) => {
          const [organizer, defaults] = await Promise.all([
            read("organizers", organizerId),
            read("organizerEventSetupDefaults", organizerId),
          ]);
          const eventSetup = object(defaults) &&
            defaults.organizerId === organizerId &&
            object(defaults.eventSetup) ? defaults.eventSetup : null;
          const methods = eventSetup === null ? null :
            parseCollectionMethods(eventSetup.collectionMethods);
          return {countryIsoCode: organizer ?
            organizerCountry(organizer as OrganizerDocument) : null,
          defaultTransferRail: methods?.localTransfer.rail ?? null};
        },
        attestedPayment: async (paymentId) => {
          const stored = await readAttestedPaymentIn(this.db, firestoreTx,
            paymentId);
          attestedReads.set(paymentId, stored !== null);
          return stored;
        },
        putOffer: (offer) => {
          pendingOffers.set(offer.offerId, offer);
        },
        putAttestedPayment: (paymentId, payment) => {
          if (!attestedReads.has(paymentId)) {
            throw new Error("Read an attested payment before writing it.");
          }
          pendingAttested.set(paymentId, payment);
        },
        createActionReceipt: (receipt) => {
          actionReceipts.push(receipt);
        },
        createBatchReceipt: (receipt) => {
          batchReceipts.push(receipt);
        },
        appendAudit: (entry) => {
          audits.push(entry);
        },
      };
      const result = await callback(tx);
      // The service has completed all reads. Collapse draft->offered writes
      // to one final document while retaining both immutable action receipts.
      for (const offer of pendingOffers.values()) {
        firestoreTx.set(this.db.collection(collections.offers)
          .doc(offer.offerId), offer);
      }
      const nowMillis = this.serverClock();
      for (const receipt of actionReceipts) {
        writeCommandReceipt(firestoreTx, offerActionReceiptRef(this.db,
          receipt.offerId, receipt.requestId), {
          command: OFFER_ACTION_RECEIPT_COMMAND, retention: "request",
          requestHash: receipt.requestHash,
          result: {resultingGeneration: receipt.resultingGeneration,
            resultingRevision: receipt.resultingRevision},
          nowMillis});
      }
      for (const receipt of batchReceipts) {
        writeCommandReceipt(firestoreTx, offerBatchReceiptRef(this.db,
          receipt.organizerId, receipt.requestId), {
          command: OFFER_BATCH_RECEIPT_COMMAND, retention: "request",
          requestHash: receipt.requestHash,
          result: offerBatchReceiptResult(receipt.results), nowMillis});
      }
      for (const entry of audits) {
        firestoreTx.create(this.db.collection(collections.audit)
          .doc(key(entry.offerId, entry.requestId)), entry);
      }
      for (const [paymentId, payment] of pendingAttested) {
        writeAttestedPaymentIn(this.db, firestoreTx, paymentId, payment,
          attestedReads.get(paymentId) === true);
      }
      return result;
    });
  }
}
