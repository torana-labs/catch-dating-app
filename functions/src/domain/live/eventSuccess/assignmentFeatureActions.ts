import {createHash} from "node:crypto";
import * as admin from "firebase-admin";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import type {OrganizerFormVersionDocument as Version, EventAssignmentFeatureConsentDocument as Consent} from
  "../../../platform/generated/firestoreAdminTypes";
import type {
  ConfigureEventAssignmentFeaturesCallablePayload as ConfigInput} from
  "../../../platform/generated/configureEventAssignmentFeaturesCallablePayload";
import type {
  ConfigureEventAssignmentFeaturesCallableResponse as ConfigResult} from
  "../../../platform/generated/configureEventAssignmentFeaturesCallableResponse";
import type {
  PreviewEventAssignmentFeaturesCallablePayload as PreviewInput} from
  "../../../platform/generated/previewEventAssignmentFeaturesCallablePayload";
import type {
  PreviewEventAssignmentFeaturesCallableResponse as PreviewResult} from
  "../../../platform/generated/previewEventAssignmentFeaturesCallableResponse";
import type {
  ListEventAssignmentFeatureChoicesCallablePayload as ChoicesInput} from
  "../../../platform/generated/listEventAssignmentFeatureChoicesCallablePayload";
import type {
  ListEventAssignmentFeatureChoicesCallableResponse as ChoicesResult} from
  "../../../platform/generated/listEventAssignmentFeatureChoicesCallableResponse";
import type {
  SetEventAssignmentFeatureConsentCallablePayload as ConsentInput} from
  "../../../platform/generated/setEventAssignmentFeatureConsentCallablePayload";
import type {
  SetEventAssignmentFeatureConsentCallableResponse as ConsentResult} from
  "../../../platform/generated/setEventAssignmentFeatureConsentCallableResponse";
import {validateConfigureEventAssignmentFeaturesCallablePayload} from
  "../../../platform/generated/validators/configureEventAssignmentFeaturesInput";
import {validatePreviewEventAssignmentFeaturesCallablePayload} from
  "../../../platform/generated/validators/previewEventAssignmentFeaturesInput";
import {validateListEventAssignmentFeatureChoicesCallablePayload} from
  "../../../platform/generated/validators/listEventAssignmentFeatureChoicesInput";
import {validateSetEventAssignmentFeatureConsentCallablePayload} from
  "../../../platform/generated/validators/setEventAssignmentFeatureConsentInput";
import {requireAuth} from "../../../platform/access/auth";
import {eventOrganizerRef, canForEventOrganizer,
  requireEventOrganizer} from "../../../platform/access/eventOrganizers";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import {loadEventSuccessRoster,
  loadEventSuccessRosterParticipant} from "./eventSuccessRoster";
import {answerKey, assignmentFeatureConsentId,
  assignmentFeatureRuleMatchesVersion,
  authorizedAssignmentFeatureSnapshot, formNoticeDecision, isGroupingSource,
  loadAuthorizedAnswers,
  readAssignmentFeatureConsent} from "./assignmentFeatureConsent";
import {type AssignmentFeatureRule, type AssignmentFeatureValue,
  buildAssignmentFeatureScoringContext,
  normalizeAssignmentFeature,
  validateAssignmentFeatureRules} from "./assignmentFeatureScoring";
import {resolveEventSuccessResourceCapacity} from
  "../../formats/assignmentTopology";
import {draftFormVersion} from "../../forms/formNextVersion";
import {requireOneOnOneModes} from "./groupingPlan";
import {typedAnswerMatcher, unsortedTypedAnswers, type TypedAnswerOption,
  type UnsortedTypedAnswer} from "./typedAnswerGroups";
import {loadTypedAnswerSortings, sortingsFor, withTypedAnswerSortings,
  writeTypedAnswerSortings, type TypedAnswerSorting} from
  "./typedAnswerSortings";
import {eventManagers, recordOwner} from "../../../platform/callables/policies";
import {callableWithLimits} from "../../../platform/callables/callable";
import {readRecord, readRecords} from
  "../../../platform/records/checkedReads";
import {validateEventDocument} from
  "../../../platform/generated/validators/eventDocument";
import {validateEventSuccessPlanDocument} from
  "../../../platform/generated/validators/eventSuccessPlanDocument";
import {validateOrganizerFormDocument} from
  "../../../platform/generated/validators/organizerFormDocument";
import {validateOrganizerFormResponseDocument} from
  "../../../platform/generated/validators/organizerFormResponseDocument";
import {validateOrganizerFormVersionDocument} from
  "../../../platform/generated/validators/organizerFormVersionDocument";

interface Deps {
  db: () => FirebaseFirestore.Firestore;
  now: () => FirebaseFirestore.Timestamp;
  rateLimit: typeof checkRateLimit;
}
const defaults: Deps = {db: () => admin.firestore(),
  now: () => admin.firestore.Timestamp.now(), rateLimit: checkRateLimit};
const hash = (text: string) => createHash("sha256").update(text)
  .digest("hex");

/** Own-answer choices and old grants remain visible for withdrawal. */
export async function listEventAssignmentFeatureChoicesHandler(
  request: CallableRequest<unknown>, deps: Deps = defaults
): Promise<ChoicesResult> {
  const uid = requireAuth(request);
  const data = validateCallableWithAjv<ChoicesInput>(request,
    validateListEventAssignmentFeatureChoicesCallablePayload);
  const db = deps.db();
  await deps.rateLimit(db, uid, "listEventAssignmentFeatureChoices", {
    maxRequests: 30, windowMs: 60 * 1000,
  });
  const consentSnap = await db.collection("eventAssignmentFeatureConsents")
    .where("eventId", "==", data.eventId)
    .where("uid", "==", uid).limit(1001).get();
  if (consentSnap.size > 1000) {
    throw new HttpsError("failed-precondition",
      "Too many matching decisions to list safely.");
  }
  const decisions = new Map(consentSnap.docs.map((snap) => {
    const decision = readAssignmentFeatureConsent(snap);
    if (decision.eventId !== data.eventId || decision.uid !== uid ||
        snap.id !== assignmentFeatureConsentId(data.eventId, uid,
          decision.featureId)) throw unavailable();
    return [decision.featureId, decision];
  }));
  const refused = new Set([...decisions.values()].filter((decision) =>
    decision.status === "withdrawn").map((item) => answerKey(uid, item)));
  const choices: ChoicesResult["choices"] = [];
  const phone = request.auth?.token.phone_number;
  const isPhoneVerified = typeof phone === "string" &&
    /^\+[1-9][0-9]{6,14}$/u.test(phone);
  if (isPhoneVerified && await loadEventSuccessRosterParticipant(
    db, data.eventId, uid)) {
    const [eventSnap, planSnap] = await Promise.all([
      db.collection("events").doc(data.eventId).get(),
      db.collection("eventSuccessPlans").doc(data.eventId).get(),
    ]);
    if (eventSnap.exists && planSnap.exists) {
      const event = readRecord(eventSnap, validateEventDocument);
      const plan = readRecord(planSnap, validateEventSuccessPlanDocument);
      const organizerId = event.organizerId;
      const rules = withTypedAnswerSortings(validateAssignmentFeatureRules(
        plan.assignmentFeatureRules ?? []),
      await loadTypedAnswerSortings(db, data.eventId));
      if (plan.eventId === data.eventId &&
          plan.organizerId === event.organizerId &&
          event.status !== "cancelled") {
        const versionIds = [...new Set(rules.map((rule) =>
          rule.versionId))];
        const versionSnaps = await Promise.all(versionIds.map((id) =>
          db.collection("organizerFormVersions").doc(id).get()));
        const versions = new Map(readRecords(versionSnaps,
          validateOrganizerFormVersionDocument)
          .map(({snap, data}) => [snap.id, data]));
        const formIds = [...new Set(rules.map((rule) => rule.formId))];
        for (const formId of formIds) {
          const responses = await db.collection("organizerFormResponses")
            .where("formId", "==", formId)
            .where("respondentUid", "==", uid)
            .orderBy("submittedAt", "desc").limit(20).get();
          const latest = responses.docs.find((snap) =>
            snap.data().status === "submitted")?.id;
          for (const {snap: responseSnap, data: response} of readRecords(responses.docs,
            validateOrganizerFormResponseDocument)) {
            if (response.respondentUid !== uid ||
                response.identityKind !== "phoneVerified" ||
                response.identity.phoneE164 !== phone ||
                response.status !== "submitted" ||
                response.withdrawnAt !== null ||
                response.organizerId !== organizerId) continue;
            for (const rule of rules.filter((item) =>
              item.formId === formId &&
              item.versionId === response.versionId)) {
              const version = versions.get(rule.versionId);
              if (!version || !assignmentFeatureRuleMatchesVersion(rule,
                rule.versionId, version, organizerId)) continue;
              const candidate = {eventId: data.eventId, organizerId, uid,
                responseId: responseSnap.id, featureId: rule.featureId,
                formId: rule.formId, versionId: rule.versionId,
                questionId: rule.questionId,
                transformVersion: rule.transformVersion,
                purpose: "eventAssignmentMatching" as const,
                status: "granted" as const,
                receiptId: "preview"};
              const snapshot = authorizedAssignmentFeatureSnapshot({
                eventId: data.eventId, organizerId, uid, rule,
                decision: candidate, responseId: responseSnap.id,
                response, versionId: rule.versionId, version});
              if (!snapshot || !normalizeAssignmentFeature(rule, snapshot,
                {eventId: data.eventId, organizerId, uid})) continue;
              const question = version.definition.sections.flatMap((s) =>
                s.questions).find((q) => q.questionId === rule.questionId);
              if (!question) continue;
              const current = decisions.get(rule.featureId);
              // Only the latest response speaks for the guest.
              const allowed = responseSnap.id === latest &&
                !refused.has(answerKey(uid, rule)) &&
                formNoticeDecision({eventId: data.eventId, organizerId, uid,
                  rule, responseId: responseSnap.id, response, version});
              choices.push({featureId: rule.featureId,
                responseId: responseSnap.id, questionLabel: question.label,
                answerLabel: ownAnswerLabel(snapshot.value, [
                  ...question.options, ...typedGroupLabels(rule)]),
                status: current?.responseId === responseSnap.id ?
                  current.status : allowed && !current ?
                    "granted" : "notGranted",
                revision: current?.revision ?? 0, canGrant: true});
            }
          }
        }
      }
    }
  }
  for (const decision of decisions.values()) {
    if (choices.some((choice) => choice.featureId === decision.featureId &&
        choice.responseId === decision.responseId)) continue;
    choices.push({featureId: decision.featureId,
      responseId: decision.responseId, questionLabel: null,
      answerLabel: null, status: decision.status,
      revision: decision.revision, canGrant: false});
  }
  if (choices.length > 1000) throw unavailable();
  choices.sort((a, b) => a.featureId.localeCompare(b.featureId) ||
    a.responseId.localeCompare(b.responseId));
  return {eventId: data.eventId, choices};
}


/** The groups the organizer sorted typed answers into, as choices. */
const typedGroupLabels = (rule: AssignmentFeatureRule): TypedAnswerOption[] =>
  (rule.typedAnswerGroups ?? []).map(({groupId, label}) =>
    ({optionId: groupId, label}));

function ownAnswerLabel(
  value: AssignmentFeatureValue,
  options: readonly TypedAnswerOption[]
): string {
  const label = (id: string) => options.find((option) =>
    option.optionId === id)?.label ?? id;
  if (value.kind === "number") return String(value.value);
  if (value.kind === "set") {
    return value.optionIds.map(label).join(", ").slice(0, 500);
  }
  return label(value.optionId);
}

/** The plan fields a new set of form rules is saved as. */
export function assignmentFeaturePatch(rules: AssignmentFeatureRule[],
  revision: number, requestId: string) {
  return {assignmentFeatureRules: rules,
    assignmentFeatureRevision: revision + 1,
    assignmentFeatureRequestId: requestId,
    assignmentFeatureConfigHash: hash(JSON.stringify(rules))};
}

/** Replaces a plan's form rules in the caller's transaction. */
export function stageAssignmentFeatureRules(
  tx: FirebaseFirestore.Transaction,
  planRef: FirebaseFirestore.DocumentReference,
  {rules, revision, requestId, updatedAt}: {rules: AssignmentFeatureRule[];
    revision: number; requestId: string;
    updatedAt: FirebaseFirestore.Timestamp | FirebaseFirestore.FieldValue}
): void {
  tx.update(planRef, {...assignmentFeaturePatch(rules, revision, requestId),
    updatedAt});
}

/** Rules on an event no guest can see yet may read a form still in draft. */
async function addDraftVersions(
  db: FirebaseFirestore.Firestore,
  get: Parameters<typeof draftFormVersion>[0]["get"],
  rules: AssignmentFeatureRule[], versions: Map<string, Version>
): Promise<void> {
  const missing = new Map(rules.filter((rule) => !versions.has(rule.versionId))
    .map((rule) => [rule.versionId, rule.formId]));
  await Promise.all([...missing].map(async ([versionId, formId]) => {
    const version = await draftFormVersion({db, get, formId, versionId});
    if (version) versions.set(versionId, version);
  }));
}

/** What guests typed under "Other" that this rule cannot place yet. */
export function unsortedAnswersFor(
  rule: AssignmentFeatureRule, version: Version, typed: readonly string[]
): UnsortedTypedAnswer[] {
  const question = version.definition.sections.flatMap((section) =>
    section.questions).find((item) => item.questionId === rule.questionId);
  if (!question || rule.kind !== "category") return [];
  return unsortedTypedAnswers(typed, typedAnswerMatcher(question.options,
    rule.typedAnswerGroups ?? []));
}

/** The most typed answers one event's private record holds. */
const MAX_SORTED_ANSWERS = 500;

/**
 * The sorting these rules use: what the host sent, or what is saved when they
 * sent none. A host who can't read guests' answers can still change a rule,
 * which leaves its sorting alone, but can't try answers out to see who gave
 * them.
 */
function chosenSortings(
  rules: AssignmentFeatureRule[], sent: TypedAnswerSorting[] | undefined,
  saved: TypedAnswerSorting[], readsAnswers: boolean
): TypedAnswerSorting[] {
  if (sent && !readsAnswers) {
    throw new HttpsError("permission-denied",
      "You can't see guests' answers, so you can't sort them.");
  }
  const chosen = sortingsFor(rules, sent ?? saved);
  if (chosen.flatMap((item) => item.groups.flatMap((group) =>
    group.answers)).length > MAX_SORTED_ANSWERS) {
    throw new HttpsError("invalid-argument",
      `Sort at most ${MAX_SORTED_ANSWERS} typed answers for one event.`);
  }
  return chosen;
}

/** Manager preview returns a source catalog and aggregate coverage. */
export async function previewEventAssignmentFeaturesHandler(
  request: CallableRequest<unknown>, deps: Deps = defaults
): Promise<PreviewResult> {
  const uid = requireAuth(request);
  const data = validateCallableWithAjv<PreviewInput>(request,
    validatePreviewEventAssignmentFeaturesCallablePayload);
  const mapped = validateAssignmentFeatureRules(data.rules as
    AssignmentFeatureRule[]);
  const db = deps.db();
  await deps.rateLimit(db, uid, "previewEventAssignmentFeatures", {
    maxRequests: 30, windowMs: 60 * 1000,
  });
  const [eventSnap, planSnap] = await Promise.all([
    db.collection("events").doc(data.eventId).get(),
    db.collection("eventSuccessPlans").doc(data.eventId).get(),
  ]);
  if (!eventSnap.exists || !planSnap.exists) throw unavailable();
  const event = readRecord(eventSnap, validateEventDocument);
  const plan = readRecord(planSnap, validateEventSuccessPlanDocument);
  const organizerSnap = await eventOrganizerRef(db, event).get();
  const organizer = requireEventOrganizer(organizerSnap, event);
  if (!canForEventOrganizer(organizer, event, uid, ["events", "door"])) throw unavailable();
  if (plan.eventId !== data.eventId || plan.organizerId !== event.organizerId ||
      event.status === "cancelled") {
    throw new HttpsError("failed-precondition",
      "Structured matching preview is unavailable for this event.");
  }
  const savedRules = validateAssignmentFeatureRules(
    plan.assignmentFeatureRules ?? []);
  // Typed answers are form answers, so they need the same permission.
  const readsAnswers = canForEventOrganizer(organizer, event, uid, "guests");
  const saved = await loadTypedAnswerSortings(db, data.eventId);
  const rules = withTypedAnswerSortings(mapped,
    chosenSortings(mapped, data.typedAnswers, saved, readsAnswers));
  const organizerId = event.organizerId;
  const formIds = [...new Set([...(data.sourceFormIds ?? []),
    ...rules.map((rule) => rule.formId)])];
  if (formIds.length > 8) throw unavailable();
  const formSnaps = await Promise.all(formIds.map((id) =>
    db.collection("organizerForms").doc(id).get()));
  const forms = new Map(readRecords(formSnaps, validateOrganizerFormDocument)
    .map(({snap, data}) => [snap.id, data]));
  if (formIds.some((id) => forms.get(id)?.organizerId !== organizerId)) {
    throw unavailable();
  }
  const versionIds = [...new Set([...forms.values()]
    .map((form) => form.activeVersionId).filter((id): id is string =>
      typeof id === "string")
    .concat(rules.map((rule) => rule.versionId)))];
  if (versionIds.length > 8) throw unavailable();
  const versionSnaps = await Promise.all(versionIds.map((id) =>
    db.collection("organizerFormVersions").doc(id).get()));
  const versions = new Map(readRecords(versionSnaps,
    validateOrganizerFormVersionDocument)
    .map(({snap, data}) => [snap.id, data]));
  if (event.publicationState === "private") {
    await addDraftVersions(db, (ref) => ref.get(), rules, versions);
  }
  if (rules.some((rule) => {
    const version = versions.get(rule.versionId);
    return !version || !assignmentFeatureRuleMatchesVersion(rule,
      rule.versionId, version, organizerId);
  })) {
    throw new HttpsError("failed-precondition",
      "A matching rule no longer maps to a published custom question.");
  }
  const sources: PreviewResult["sources"] = [];
  for (const [formId, form] of forms) {
    for (const [versionId, version] of versions) {
      if (version.formId !== formId ||
          version.organizerId !== organizerId) continue;
      const questions = version.definition.sections.flatMap((section) =>
        section.questions).filter((question) =>
        isGroupingSource(question) &&
        question.options.length <= 40).map((question) => ({
        questionId: question.questionId, label: question.label,
        kind: question.kind as "singleChoice" | "multiChoice" | "number",
        allowsOther: question.allowsOther === true,
        minNumber: question.validation?.minNumber ?? null,
        maxNumber: question.validation?.maxNumber ?? null,
        options: question.options.map((option) => ({
          optionId: option.optionId, label: option.label,
        })),
      }));
      if (questions.length > 100) throw unavailable();
      sources.push({formId, formTitle: form.title, versionId,
        isActiveVersion: form.activeVersionId === versionId, questions});
    }
  }
  if (sources.length > 8) throw unavailable();
  const roster = await loadEventSuccessRoster(db, data.eventId, 1000);
  const eligibleUids = roster.filter((item) => item.status === "signedUp" ||
    item.status === "attended").map((item) => item.uid);
  if (eligibleUids.length > 1000) {
    throw new HttpsError("failed-precondition",
      "Structured matching preview supports up to 1000 roster members.");
  }
  const {snapshots, typedAnswers} = await loadAuthorizedAnswers({db,
    eventId: data.eventId, organizerId, eligibleUids, rules});
  const context = buildAssignmentFeatureScoringContext({
    eventId: data.eventId, organizerId, eligibleUids, rules, snapshots});
  const rows = rules.map((rule) => {
    const unsorted = unsortedAnswersFor(rule, versions.get(rule.versionId)!,
      typedAnswers.get(rule.featureId) ?? []);
    const unsortedGuestCount = unsorted.reduce((sum, item) =>
      sum + item.guestCount, 0);
    // A guest whose typed answer waits to be sorted has agreed all the same.
    const grantedCount = unsortedGuestCount + snapshots.filter((snapshot) =>
      snapshot.featureId === rule.featureId).length;
    const usableCount = [...context.valuesByUid.values()].filter((values) =>
      values.has(rule.featureId)).length;
    return {featureId: rule.featureId, kind: rule.kind, mode: rule.mode,
      weight: rule.weight, grantedCount, usableCount,
      missingCount: eligibleUids.length - usableCount,
      unsortedGuestCount,
      unsortedAnswers: readsAnswers ? unsorted.slice(0, 100) : null};
  });
  return {eventId: data.eventId,
    revision: plan.assignmentFeatureRevision ?? 0,
    rosterCount: eligibleUids.length,
    coverageBasis: "currentEventRoster", sources, rows, savedRules,
    savedTypedAnswers: readsAnswers ? sortingsFor(savedRules, saved) : null};
}

/** Host config validates source lineage and changes no participant grant. */
export async function configureEventAssignmentFeaturesHandler(
  request: CallableRequest<unknown>, deps: Deps = defaults
): Promise<ConfigResult> {
  const uid = requireAuth(request);
  const data = validateCallableWithAjv<ConfigInput>(request,
    validateConfigureEventAssignmentFeaturesCallablePayload);
  const rules = validateAssignmentFeatureRules(data.rules as
    AssignmentFeatureRule[]);
  const db = deps.db();
  await deps.rateLimit(db, uid, "configureEventAssignmentFeatures", {
    maxRequests: 20, windowMs: 60 * 60 * 1000,
  });
  const eventRef = db.collection("events").doc(data.eventId);
  const planRef = db.collection("eventSuccessPlans").doc(data.eventId);
  const digest = hash(JSON.stringify(rules));
  return db.runTransaction(async (tx) => {
    const [eventSnap, planSnap] = await Promise.all([
      tx.get(eventRef), tx.get(planRef),
    ]);
    if (!eventSnap.exists || !planSnap.exists) throw unavailable();
    const event = readRecord(eventSnap, validateEventDocument);
    const plan = readRecord(planSnap, validateEventSuccessPlanDocument);
    const organizerSnap = await tx.get(eventOrganizerRef(db, event));
    const organizer = requireEventOrganizer(organizerSnap, event);
    if (!canForEventOrganizer(organizer, event, uid, ["events", "door"])) throw unavailable();
    if (event.status === "cancelled" || plan.eventId !== data.eventId ||
        plan.organizerId !== event.organizerId || plan.status !== "setup") {
      throw new HttpsError("failed-precondition",
        "This event can’t use matching anymore. Refresh to see its latest " +
          "setup.");
    }
    requireOneOnOneModes(plan.structureConfig?.topology,
      resolveEventSuccessResourceCapacity(plan)?.seatsPerUnit,
      rules.map((rule) => rule.mode));
    const revision = plan.assignmentFeatureRevision ?? 0;
    const saved = await loadTypedAnswerSortings(db, data.eventId,
      (ref) => tx.get(ref));
    const sortings = chosenSortings(rules, data.typedAnswers, saved,
      canForEventOrganizer(organizer, event, uid, "guests"));
    if (plan.assignmentFeatureRequestId === data.requestId) {
      if (plan.assignmentFeatureConfigHash !== digest ||
          JSON.stringify(sortingsFor(rules, saved)) !==
            JSON.stringify(sortings)) throw unavailable();
      return {eventId: data.eventId, revision, replayed: true};
    }
    if (revision !== data.expectedRevision) {
      throw new HttpsError("aborted", "Assignment feature setup changed.");
    }
    const versionIds = [...new Set(rules.map((rule) => rule.versionId))];
    const versions = await Promise.all(versionIds.map((id) =>
      tx.get(db.collection("organizerFormVersions").doc(id))));
    const byVersion = new Map(versions.filter((snap) => snap.exists)
      .map((snap) => [snap.id, readRecord(snap,
        validateOrganizerFormVersionDocument)]));
    if (event.publicationState === "private") {
      await addDraftVersions(db, (ref) => tx.get(ref), rules, byVersion);
    }
    const organizerId = event.organizerId;
    if (withTypedAnswerSortings(rules, sortings).some((rule) => {
      const version = byVersion.get(rule.versionId);
      return !version || !assignmentFeatureRuleMatchesVersion(
        rule, rule.versionId, version, organizerId);
    })) {
      throw new HttpsError("failed-precondition",
        "A matching feature no longer maps to a published custom question.");
    }
    const nextRevision = revision + 1;
    stageAssignmentFeatureRules(tx, planRef, {rules, revision,
      requestId: data.requestId, updatedAt: deps.now()});
    if (saved.length > 0 || sortings.length > 0) {
      writeTypedAnswerSortings(tx, db, {eventId: data.eventId, organizerId,
        sortings, now: deps.now(),
        eventEndMillis: (event.endTime ?? deps.now()).toMillis()});
    }
    return {eventId: data.eventId, revision: nextRevision, replayed: false};
  });
}

/** Only the verified respondent can grant or withdraw this separate use. */
export async function setEventAssignmentFeatureConsentHandler(
  request: CallableRequest<unknown>, deps: Deps = defaults
): Promise<ConsentResult> {
  const uid = requireAuth(request);
  const data = validateCallableWithAjv<ConsentInput>(request,
    validateSetEventAssignmentFeatureConsentCallablePayload);
  const phone = request.auth?.token.phone_number;
  if (data.decision === "grant" &&
      (typeof phone !== "string" ||
        !/^\+[1-9][0-9]{6,14}$/u.test(phone))) {
    throw new HttpsError("failed-precondition", "Verify this phone first.");
  }
  const db = deps.db();
  await deps.rateLimit(db, uid, "setEventAssignmentFeatureConsent", {
    maxRequests: 10, windowMs: 60 * 60 * 1000,
  });
  if (data.decision === "grant" &&
      !await loadEventSuccessRosterParticipant(db, data.eventId, uid)) {
    throw unavailable();
  }
  const consentRef = db.collection("eventAssignmentFeatureConsents")
    .doc(assignmentFeatureConsentId(data.eventId, uid, data.featureId));
  return db.runTransaction(async (tx) => {
    const [eventSnap, planSnap, responseSnap, currentSnap, deleted] =
      await Promise.all([
        tx.get(db.collection("events").doc(data.eventId)),
        tx.get(db.collection("eventSuccessPlans").doc(data.eventId)),
        tx.get(db.collection("organizerFormResponses").doc(data.responseId)),
        tx.get(consentRef),
        tx.get(db.collection("deletedUsers").doc(uid)),
      ]);
    const previous = currentSnap.exists ?
      readAssignmentFeatureConsent(currentSnap) : null;
    const expectedStatus = data.decision === "grant" ? "granted" :
      "withdrawn";
    if (previous?.lastRequestId === data.requestId) {
      if (previous.responseId !== data.responseId ||
          previous.status !== expectedStatus) throw unavailable();
      return {eventId: data.eventId, featureId: data.featureId,
        status: previous.status, revision: previous.revision,
        receiptId: previous.receiptId, replayed: true};
    }
    const revision = previous?.revision ?? 0;
    if (revision !== data.expectedRevision) {
      throw new HttpsError("aborted", "Matching consent changed.");
    }
    const receiptId = "afcr_" + hash([data.eventId, uid,
      data.featureId, data.requestId].join("|")).slice(0, 48);
    // A yes the form gave has no record of its own until the guest changes
    // it, so taking it back writes the first one.
    const withdrawsFormYes = data.decision === "withdraw" && !previous;
    if (data.decision === "withdraw" && !withdrawsFormYes) {
      if (!previous || previous.eventId !== data.eventId ||
          previous.uid !== uid ||
          previous.featureId !== data.featureId ||
          previous.responseId !== data.responseId) throw unavailable();
      const next: Consent = {...previous, status: "withdrawn",
        receiptId, revision: revision + 1,
        lastRequestId: data.requestId, updatedAt: deps.now()};
      tx.set(consentRef, next);
      return {eventId: data.eventId, featureId: data.featureId,
        status: "withdrawn", revision: next.revision,
        receiptId, replayed: false};
    }
    if (!eventSnap.exists || !planSnap.exists ||
        !responseSnap.exists || deleted.exists) throw unavailable();
    const event = readRecord(eventSnap, validateEventDocument);
    const plan = readRecord(planSnap, validateEventSuccessPlanDocument);
    const response = readRecord(responseSnap,
      validateOrganizerFormResponseDocument);
    const organizerId = event.organizerId;
    if (plan.eventId !== data.eventId ||
        plan.organizerId !== event.organizerId ||
        event.status === "cancelled" || response.respondentUid !== uid ||
        (data.decision === "grant" &&
          response.identity.phoneE164 !== phone) ||
        response.status !== "submitted" || response.withdrawnAt !== null) {
      throw unavailable();
    }
    const [rule] = withTypedAnswerSortings(
      ((plan.assignmentFeatureRules ?? []) as AssignmentFeatureRule[])
        .filter((item) => item.featureId === data.featureId),
      await loadTypedAnswerSortings(db, data.eventId, (ref) => tx.get(ref)));
    if (!rule) throw unavailable();
    const source = rule;
    if (source.formId !== response.formId ||
        source.versionId !== response.versionId ||
        source.questionId === undefined ||
        (previous && (previous.eventId !== data.eventId ||
          previous.organizerId !== organizerId || previous.uid !== uid ||
          previous.featureId !== data.featureId))) throw unavailable();
    const versionSnap = await tx.get(db.collection("organizerFormVersions")
      .doc(source.versionId));
    if (!versionSnap.exists) throw unavailable();
    const version = readRecord(versionSnap,
      validateOrganizerFormVersionDocument);
    if (withdrawsFormYes && !formNoticeDecision({eventId: data.eventId,
      organizerId, uid, rule, responseId: data.responseId, response,
      version})) throw unavailable();
    const candidate = {eventId: data.eventId, organizerId, uid,
      responseId: data.responseId, featureId: data.featureId,
      formId: source.formId, versionId: source.versionId,
      questionId: source.questionId,
      transformVersion: source.transformVersion,
      purpose: "eventAssignmentMatching" as const,
      status: "granted" as const, receiptId};
    const snapshot = authorizedAssignmentFeatureSnapshot({
      eventId: data.eventId, organizerId, uid, rule,
      decision: candidate, responseId: data.responseId, response,
      versionId: rule.versionId, version});
    if (!assignmentFeatureRuleMatchesVersion(rule,
      rule.versionId, version, organizerId) || !snapshot ||
        !normalizeAssignmentFeature(rule, snapshot,
          {eventId: data.eventId, organizerId, uid})) throw unavailable();
    const now = deps.now();
    const next: Consent = {...candidate, status: expectedStatus,
      revision: revision + 1, lastRequestId: data.requestId,
      createdAt: previous?.createdAt ?? now, updatedAt: now};
    tx.set(consentRef, next);
    return {eventId: data.eventId, featureId: data.featureId,
      status: expectedStatus, revision: revision + 1,
      receiptId, replayed: false};
  });
}

function unavailable(): HttpsError {
  return new HttpsError("permission-denied",
    "This matching answer choice is unavailable.");
}

export const configureEventAssignmentFeatures = callableWithLimits(
  {timeoutSeconds: 30,
    maxInstances: 20},
  {
    name: "configureEventAssignmentFeatures",
    policy: eventManagers,
    input: validateConfigureEventAssignmentFeaturesCallablePayload,
    handler: (request) => configureEventAssignmentFeaturesHandler(request),
  },
);
export const listEventAssignmentFeatureChoices = callableWithLimits(
  {timeoutSeconds: 30,
    maxInstances: 20},
  {
    name: "listEventAssignmentFeatureChoices",
    policy: recordOwner,
    input: validateListEventAssignmentFeatureChoicesCallablePayload,
    handler: (request) => listEventAssignmentFeatureChoicesHandler(request),
  },
);
export const previewEventAssignmentFeatures = callableWithLimits(
  {timeoutSeconds: 30,
    maxInstances: 20},
  {
    name: "previewEventAssignmentFeatures",
    policy: eventManagers,
    input: validatePreviewEventAssignmentFeaturesCallablePayload,
    handler: (request) => previewEventAssignmentFeaturesHandler(request),
  },
);
export const setEventAssignmentFeatureConsent = callableWithLimits(
  {timeoutSeconds: 30,
    maxInstances: 20},
  {
    name: "setEventAssignmentFeatureConsent",
    policy: recordOwner,
    input: validateSetEventAssignmentFeatureConsentCallablePayload,
    handler: (request) => setEventAssignmentFeatureConsentHandler(request),
  },
);
