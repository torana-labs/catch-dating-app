import {isDeepStrictEqual} from "node:util";
import type {
  HostDirectorySummaryDocument,
  HostContactSummaryDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {organizerContactChannelStateId} from
  "../../../domain/audience/contactChannelState";
import {projectContactSummary} from "./contactSummary";
import {stageWithReducedCopies} from "./reducedCopies";
import {readRecordIfAny} from
  "../../../platform/records/checkedReads";
import {validateOrganizerAudienceSummaryDocument} from
  "../../../platform/generated/validators/organizerAudienceSummaryDocument";
import {validateOrganizerContactChannelStateDocument} from
  "../../../platform/generated/validators/organizerContactChannelStateDocument";
import {validateOrganizerContactDocument} from
  "../../../platform/generated/validators/organizerContactDocument";
import {validateOrganizerContactTagVocabularyDocument} from
  "../../../platform/generated/validators/organizerContactTagVocabularyDocument";
import {validateOrganizerContactTraitDocument} from
  "../../../platform/generated/validators/organizerContactTraitDocument";
import {validateHostContactSummaryDocument} from
  "../../../platform/generated/validators/hostContactSummaryDocument";
import {validateHostDirectorySummaryDocument} from
  "../../../platform/generated/validators/hostDirectorySummaryDocument";

type Directory = HostDirectorySummaryDocument;
type View = HostContactSummaryDocument;

export function emptyDirectory(organizerId: string): Directory {
  return {organizerId, contactSummaryVersion: 0, segmentCounts: {},
    manualTagVocabulary: [], sourceCoverage: "partial", projectionVersion: 1,
    summary: {organizerId, contactCount: 0, pastAttendeeCount: 0,
      repeatAttendeeCount: 0, advocateCount: 0, highImpactAdvocateCount: 0,
      linkedAccountCount: 0, importedContactCount: 0, whatsappOptInCount: 0,
      smsOptInCount: 0, truncated: false, readiness: {
        inApp: "currentEventOnly", whatsapp: "providerSetupRequired",
        sms: "providerAndDltSetupRequired"}}};
}

/** Counts change only with the transaction's previous and next view. */
export function adjustDirectory(directory: Directory,
  previous: View | undefined, next: View | null): Directory {
  const result: Directory = JSON.parse(JSON.stringify(directory));
  for (const [view, delta] of [[previous, -1], [next, 1]] as const) {
    if (!view || view.organizerId !== directory.organizerId) continue;
    const summary = result.summary;
    summary.contactCount += delta;
    summary.linkedAccountCount += view.linkedAccount ? delta : 0;
    summary.importedContactCount += view.importedContact ? delta : 0;
    summary.whatsappOptInCount += view.row.whatsappStatus === "optedIn" ?
      delta : 0;
    summary.smsOptInCount += view.row.smsStatus === "optedIn" ? delta : 0;
    for (const segment of view.row.segmentIds) {
      result.segmentCounts[segment] =
        (result.segmentCounts[segment] ?? 0) + delta;
    }
  }
  const counts = result.segmentCounts;
  result.summary.pastAttendeeCount = counts.past_attendee ?? 0;
  result.summary.repeatAttendeeCount = counts.repeat_attendee ?? 0;
  result.summary.advocateCount = counts.advocate ?? 0;
  result.summary.highImpactAdvocateCount = counts.high_impact_advocate ?? 0;
  return result;
}

/** Current reads prevent delayed events from resurrecting removed PII. */
export async function reconcileContactSummary(
  db: FirebaseFirestore.Firestore, contactId: string
): Promise<void> {
  await db.runTransaction(async (tx) => {
    const viewRef = db.collection("hostContactSummaries").doc(contactId);
    const [contactSnap, traitsSnap, oldSnap] = await tx.getAll(
      db.collection("organizerContacts").doc(contactId),
      db.collection("organizerContactTraits").doc(contactId), viewRef);
    const contact = readRecordIfAny(contactSnap,
      validateOrganizerContactDocument);
    const traits = readRecordIfAny(traitsSnap,
      validateOrganizerContactTraitDocument);
    const old = readRecordIfAny(oldSnap,
      validateHostContactSummaryDocument);
    const organizerIds = [...new Set([contact?.organizerId, old?.organizerId]
      .filter((id): id is string => Boolean(id)))];
    if (!organizerIds.length) return;
    const sources = await Promise.all(organizerIds.map(async (organizerId) => {
      const [directory, vocabulary, authority, coverage] = await tx.getAll(
        db.collection("hostDirectorySummaries").doc(organizerId),
        db.collection("organizerContactTagVocabularies").doc(organizerId),
        db.collection("organizers").doc(organizerId),
        db.collection("organizerAudienceSummaries").doc(organizerId));
      return {organizerId, directory: readRecordIfAny(directory,
        validateHostDirectorySummaryDocument),
      vocabulary: readRecordIfAny(vocabulary,
        validateOrganizerContactTagVocabularyDocument),
      exists: authority.exists, coverage: readRecordIfAny(coverage,
        validateOrganizerAudienceSummaryDocument)};
    }));
    const current = sources.find((item) =>
      item.organizerId === contact?.organizerId);
    const channel = contact ? readRecordIfAny((await tx.get(db
      .collection("organizerContactChannelStates")
      .doc(organizerContactChannelStateId(contact.organizerId, contactId)))),
    validateOrganizerContactChannelStateDocument) : undefined;
    const tags = current?.vocabulary?.organizerId === contact?.organizerId ?
      (current?.vocabulary?.tags ?? []).map(({tagId, label}) =>
        ({tagId, label})) : [];
    const next = current?.exists ? projectContactSummary({contactId,
      contact, traits, channel, tags: new Map(tags.map((tag) =>
        [tag.tagId, tag]))}) : null;
    if (isDeepStrictEqual(old ?? null, next)) return;
    for (const source of sources) {
      const directory = adjustDirectory(source.directory ??
        emptyDirectory(source.organizerId), old, next);
      if (source.vocabulary?.organizerId === source.organizerId) {
        directory.manualTagVocabulary = source.vocabulary.tags
          .map(({tagId, label}) => ({tagId, label}));
      }
      directory.sourceCoverage = source.coverage?.sourceCoverage === "exact" ?
        "exact" : "partial";
      directory.projectionVersion = source.coverage?.projectionVersion ?? 1;
      directory.summary.truncated = directory.sourceCoverage !== "exact";
      if (!isDeepStrictEqual(source.directory ?? null, directory)) {
        tx.set(db.collection("hostDirectorySummaries").doc(source.organizerId),
          directory);
      }
    }
    if (next || old) {
      stageWithReducedCopies(tx, db, "hostContactSummaries", contactId, next);
    }
  });
}
