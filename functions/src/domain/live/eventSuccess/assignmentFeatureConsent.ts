import type {OrganizerFormResponseDocument as Response,
  OrganizerFormVersionDocument as Version,
  EventAssignmentFeatureConsentDocument as ConsentDoc} from
  "../../../platform/generated/firestoreAdminTypes";
import {createHash} from "node:crypto";
import {HttpsError} from "firebase-functions/v2/https";
import {isTypedAnswer} from "../../forms/formTypedAnswers";
import {canUseForGrouping, formGroupingUse} from
  "../../forms/formGroupingUse";
import {validateEventAssignmentFeatureConsentDocument} from
  "../../../platform/generated/validators/eventAssignmentFeatureConsentDocument";
import type {AssignmentFeatureRule, AssignmentFeatureValue,
  EventAssignmentFeatureSnapshot} from "./assignmentFeatureScoring";
import {validateAssignmentFeatureRules} from "./assignmentFeatureScoring";
import {typedAnswerMatcher, type TypedAnswerGroup, type TypedAnswerOption}
  from "./typedAnswerGroups";
import {readRecord} from
  "../../../platform/records/checkedReads";
import {validateOrganizerFormResponseDocument} from
  "../../../platform/generated/validators/organizerFormResponseDocument";
import {validateOrganizerFormVersionDocument} from
  "../../../platform/generated/validators/organizerFormVersionDocument";

/** A participant decision is bound to one event and one immutable answer. */
export interface AssignmentFeatureConsentDecision {
  eventId: string;
  organizerId: string;
  uid: string;
  responseId: string;
  featureId: string;
  formId: string;
  versionId: string;
  questionId: string;
  transformVersion: number;
  purpose: "eventAssignmentMatching";
  status: "granted" | "withdrawn";
  receiptId: string;
}

/** Stable event/subject/feature key; no answer material appears in paths. */
export function assignmentFeatureConsentId(
  eventId: string, uid: string, featureId: string
): string {
  return "afc_" + createHash("sha256").update(
    [eventId, uid, featureId].join("|"))
    .digest("hex").slice(0, 48);
}

/** Guests looked up at once, and the most answers read for them. */
const RESPONDENT_BATCH = 30;
const MAX_BATCH_RESPONSES = 600;
const MAX_REFUSALS = 2000;

/**
 * The guest's yes, as the form itself recorded it: the form said beside the
 * question that groups use the answer, and the guest left it that way or
 * ticked the question's own box. Null means the form gave no yes. It is
 * worked out from the response every time, so it can never outlive a change
 * to it, and a choice the guest makes for this event always comes first.
 */
export function formNoticeDecision(params: {
  eventId: string;
  organizerId: string;
  uid: string;
  rule: AssignmentFeatureRule;
  responseId: string;
  response: Response;
  version: Version;
}): AssignmentFeatureConsentDecision | null {
  const {eventId, organizerId, uid, rule, responseId, response,
    version} = params;
  if (response.versionId !== rule.versionId || formGroupingUse(
    version.definition, response, rule.questionId) !== "allowed") return null;
  return {eventId, organizerId, uid, responseId, featureId: rule.featureId,
    formId: rule.formId, versionId: rule.versionId,
    questionId: rule.questionId, transformVersion: rule.transformVersion,
    purpose: "eventAssignmentMatching", status: "granted",
    receiptId: "afcn_" + createHash("sha256").update(
      [responseId, rule.featureId].join("|")).digest("hex").slice(0, 48)};
}

/**
 * The latest response each guest sent to a form. Only the latest counts, so
 * someone who opts out when they answer again is out.
 */
async function loadLatestResponses(
  db: FirebaseFirestore.Firestore, formId: string, uids: string[]
): Promise<Map<string, {id: string; response: Response}>> {
  const batches: string[][] = [];
  for (let at = 0; at < uids.length; at += RESPONDENT_BATCH) {
    batches.push(uids.slice(at, at + RESPONDENT_BATCH));
  }
  const snaps = await Promise.all(batches.map((batch) =>
    db.collection("organizerFormResponses")
      .where("formId", "==", formId)
      .where("respondentUid", "in", batch)
      .orderBy("submittedAt", "desc")
      .limit(MAX_BATCH_RESPONSES + 1).get()));
  const latest = new Map<string, {id: string; response: Response}>();
  for (const snap of snaps) {
    if (snap.size > MAX_BATCH_RESPONSES) {
      throw new HttpsError("failed-precondition",
        "Too many form responses to group by safely.");
    }
    for (const doc of snap.docs) {
      const response = readRecord(doc, validateOrganizerFormResponseDocument);
      const uid = response.respondentUid;
      if (uid && response.status === "submitted" && !latest.has(uid)) {
        latest.set(uid, {id: doc.id, response});
      }
    }
  }
  return latest;
}

/** One guest's answer, whichever rule asks for it. */
export function answerKey(
  uid: string, source: Pick<ConsentDoc, "formId" | "questionId">
): string {
  return [uid, source.formId, source.questionId].join("|");
}

/**
 * The answers guests refused for this event. A no belongs to the answer, so
 * it outlives the rule: removing a rule and adding it again asks nobody anew.
 */
async function loadRefusedAnswers(
  db: FirebaseFirestore.Firestore, eventId: string,
  rules: AssignmentFeatureRule[]
): Promise<Set<string>> {
  const snap = await db.collection("eventAssignmentFeatureConsents")
    .where("eventId", "==", eventId)
    .where("questionId", "in", [...new Set(rules.map((rule) =>
      rule.questionId))])
    .where("status", "==", "withdrawn")
    .limit(MAX_REFUSALS + 1).get();
  if (snap.size > MAX_REFUSALS) {
    throw new HttpsError("failed-precondition",
      "Too many matching decisions to group by safely.");
  }
  return new Set(snap.docs.map((doc) => {
    const decision = readAssignmentFeatureConsent(doc);
    return answerKey(decision.uid, decision);
  }));
}

/** Host mappings must name an exact published answer guests may share. */
export function assignmentFeatureRuleMatchesVersion(
  rule: AssignmentFeatureRule,
  versionId: string,
  version: Version,
  organizerId: string
): boolean {
  if (versionId !== rule.versionId || version.formId !== rule.formId ||
      version.organizerId !== organizerId) return false;
  const question = version.definition.sections.flatMap((section) =>
    section.questions).find((item) => item.questionId === rule.questionId);
  if (!question || !isGroupingSource(question)) return false;
  if (rule.kind === "number") return question.kind === "number";
  if (rule.kind === "set" ? question.kind !== "multiChoice" :
    question.kind !== "singleChoice") return false;
  const typed = rule.typedAnswerGroups ?? [];
  if (typed.length > 0 && !typedGroupsFit(question.options, typed)) {
    return false;
  }
  const expected = [...new Set([
    ...question.options.map((option) => option.optionId),
    ...typed.map((group) => group.groupId)])].sort();
  const configured = [...(rule.optionIds ?? [])].sort();
  return expected.length > 0 && expected.length === configured.length &&
    expected.every((id, index) => id === configured[index]);
}

/** Whether these typed answer groups agree with the question's options. */
function typedGroupsFit(
  options: TypedAnswerOption[], groups: TypedAnswerGroup[]
): boolean {
  try {
    typedAnswerMatcher(options, groups);
    return true;
  } catch {
    return false;
  }
}

/** A question groups may use, once the guest has said yes to it. */
export function isGroupingSource(
  question: Version["definition"]["sections"][number]["questions"][number]
): boolean {
  return canUseForGrouping(question) &&
    (question.usedForGrouping === true ||
      question.privacyClass === "organizerCustom");
}

interface AnswerQuery {
  db: FirebaseFirestore.Firestore;
  eventId: string;
  organizerId: string;
  eligibleUids: string[];
  rules: AssignmentFeatureRule[];
}

/** Reads only the current answers these guests agreed to share. */
export async function loadAuthorizedAssignmentFeatures(
  params: AnswerQuery
): Promise<EventAssignmentFeatureSnapshot[]> {
  return (await loadAuthorizedAnswers(params)).snapshots;
}

/**
 * The same answers, with the ones guests typed under "Other" as written, by
 * rule. A typed answer appears only once its guest has agreed to its use.
 */
export async function loadAuthorizedAnswers(params: AnswerQuery): Promise<{
  snapshots: EventAssignmentFeatureSnapshot[];
  typedAnswers: Map<string, string[]>;
}> {
  const {db, eventId, organizerId} = params;
  const rules = validateAssignmentFeatureRules(params.rules);
  const typedAnswers = new Map<string, string[]>();
  if (rules.length === 0 || params.eligibleUids.length === 0) {
    return {snapshots: [], typedAnswers};
  }
  const eligible = new Set(params.eligibleUids);
  if (eligible.size > 1000) {
    throw new Error("Assignment feature pool exceeds supported cohort.");
  }
  const byFeature = new Map(rules.map((rule) => [rule.featureId, rule]));
  const selected: Array<{decision: AssignmentFeatureConsentDecision;
    rule: AssignmentFeatureRule}> = [];
  // Any choice made for this event, yes or no, comes before the form's.
  const decided = new Set<string>();
  const refs = [...eligible].flatMap((uid) => rules.map((rule) =>
    db.collection("eventAssignmentFeatureConsents").doc(
      assignmentFeatureConsentId(eventId, uid, rule.featureId))));
  for (let offset = 0; offset < refs.length; offset += 200) {
    const snaps = await db.getAll(...refs.slice(offset, offset + 200));
    for (const snap of snaps) {
      if (!snap.exists) continue;
      const decision = readAssignmentFeatureConsent(snap);
      const rule = byFeature.get(decision.featureId);
      if (!rule || !eligible.has(decision.uid) ||
          snap.id !== assignmentFeatureConsentId(
            eventId, decision.uid, decision.featureId)) {
        throw new Error("Assignment feature consent is inconsistent.");
      }
      decided.add(snap.id);
      if (decision.status === "granted") selected.push({decision, rule});
    }
  }
  const versionSnaps = await Promise.all([...new Set(rules.map((rule) =>
    rule.versionId))].map((id) => db.collection("organizerFormVersions")
    .doc(id).get()));
  const versions = new Map(versionSnaps.filter((snap) => snap.exists)
    .map((snap) => [snap.id, readRecord(snap,
      validateOrganizerFormVersionDocument)]));
  const responses = new Map<string, Response>();
  const refused = await loadRefusedAnswers(db, eventId, rules);
  await Promise.all([...new Set(rules.map((rule) => rule.formId))]
    .map(async (formId) => {
      const told = rules.filter((rule) => rule.formId === formId &&
        versions.get(rule.versionId)?.definition.sections.some((section) =>
          section.questions.some((question) => question.usedForGrouping &&
            question.questionId === rule.questionId)));
      const undecided = told.length === 0 ? [] : [...eligible].filter((uid) =>
        told.some((rule) => !decided.has(assignmentFeatureConsentId(
          eventId, uid, rule.featureId))));
      const latest = await loadLatestResponses(db, formId, undecided);
      for (const [uid, {id, response}] of latest) {
        for (const rule of told) {
          if (decided.has(assignmentFeatureConsentId(eventId, uid,
            rule.featureId)) || refused.has(answerKey(uid, rule))) continue;
          const decision = formNoticeDecision({eventId, organizerId, uid,
            rule, responseId: id, response,
            version: versions.get(rule.versionId)!});
          if (!decision) continue;
          responses.set(id, response);
          selected.push({decision, rule});
        }
      }
    }));
  const responseIds = [...new Set(selected.map((entry) =>
    entry.decision.responseId))].filter((id) => !responses.has(id));
  for (let offset = 0; offset < responseIds.length; offset += 200) {
    const refs = responseIds.slice(offset, offset + 200).map((id) =>
      db.collection("organizerFormResponses").doc(id));
    const snaps = await db.getAll(...refs);
    for (const snap of snaps) {
      if (snap.exists) {
        responses.set(snap.id, readRecord(snap,
          validateOrganizerFormResponseDocument));
      }
    }
  }
  const snapshots = selected.flatMap(({decision, rule}) => {
    const source = {eventId, organizerId, uid: decision.uid, rule, decision,
      responseId: decision.responseId,
      response: responses.get(decision.responseId) ?? null,
      versionId: rule.versionId,
      version: versions.get(rule.versionId) ?? null};
    const agreed = authorizedAnswer(source);
    if (agreed && isTypedAnswer(agreed.question, agreed.answer)) {
      typedAnswers.set(rule.featureId, [
        ...typedAnswers.get(rule.featureId) ?? [], agreed.answer]);
    }
    const snapshot = authorizedAssignmentFeatureSnapshot(source);
    return snapshot ? [snapshot] : [];
  });
  return {snapshots, typedAnswers};
}

/** Publication reads current decisions and source state in the write txn. */
export async function recheckAssignmentFeatureSnapshots(params: {
  tx: FirebaseFirestore.Transaction;
  db: FirebaseFirestore.Firestore;
  eventId: string;
  organizerId: string;
  rules: AssignmentFeatureRule[];
  snapshots: EventAssignmentFeatureSnapshot[];
}): Promise<void> {
  const {tx, db, eventId, organizerId, rules, snapshots} = params;
  if (snapshots.length === 0) return;
  const byFeature = new Map(rules.map((rule) => [rule.featureId, rule]));
  const source = await Promise.all(snapshots.map(async (snapshot) => {
    const consentSnap = await tx.get(db.collection(
      "eventAssignmentFeatureConsents").doc(assignmentFeatureConsentId(
      eventId, snapshot.uid, snapshot.featureId)));
    // No choice for this event means the form's own yes, checked below.
    return {snapshot, chosen: consentSnap.exists ?
      readAssignmentFeatureConsent(consentSnap) : null};
  }));
  const uniqueResponseIds = [...new Set(source.map((item) =>
    item.snapshot.responseId))];
  const uniqueVersionIds = [...new Set(source.map((item) =>
    item.snapshot.versionId))];
  const [responseSnaps, versionSnaps] = await Promise.all([
    Promise.all(uniqueResponseIds.map((id) =>
      tx.get(db.collection("organizerFormResponses").doc(id)))),
    Promise.all(uniqueVersionIds.map((id) =>
      tx.get(db.collection("organizerFormVersions").doc(id)))),
  ]);
  const responses = new Map(responseSnaps.filter((snap) => snap.exists)
    .map((snap) => [snap.id, readRecord(snap,
      validateOrganizerFormResponseDocument)]));
  const versions = new Map(versionSnaps.filter((snap) => snap.exists)
    .map((snap) => [snap.id, readRecord(snap,
      validateOrganizerFormVersionDocument)]));
  for (const {snapshot, chosen} of source) {
    const rule = byFeature.get(snapshot.featureId);
    const response = responses.get(snapshot.responseId);
    const version = versions.get(snapshot.versionId);
    const decision = chosen ?? (rule && response && version ?
      formNoticeDecision({eventId, organizerId, uid: snapshot.uid, rule,
        responseId: snapshot.responseId, response, version}) : null);
    if (!rule || !decision ||
        decision.receiptId !== snapshot.consentReceiptId) {
      throw changed();
    }
    const current = authorizedAssignmentFeatureSnapshot({eventId,
      organizerId, uid: snapshot.uid, rule, decision,
      responseId: decision.responseId,
      response: responses.get(decision.responseId) ?? null,
      versionId: rule.versionId,
      version: versions.get(rule.versionId) ?? null});
    if (!current || JSON.stringify(current) !== JSON.stringify(snapshot)) {
      throw changed();
    }
  }
}

function changed(): HttpsError {
  return new HttpsError("aborted",
    "A guest’s answers or permission changed while the groups were being " +
      "made. Make them again.");
}

/** Parse private consent with the generated contract before using pointers. */
export function readAssignmentFeatureConsent(
  snap: FirebaseFirestore.DocumentSnapshot
): ConsentDoc {
  const value = snap.data();
  if (!validateEventAssignmentFeatureConsentDocument(value)) {
    throw new HttpsError("failed-precondition",
      "A guest’s matching permission couldn’t be read. Contact support.");
  }
  return value as unknown as ConsentDoc;
}

interface AnswerSource {
  eventId: string;
  organizerId: string;
  uid: string;
  rule: AssignmentFeatureRule;
  decision: AssignmentFeatureConsentDecision | null;
  responseId: string;
  response: Response | null;
  versionId: string;
  version: Version | null;
}

/** Host rules and responses alone never grant answer use. */
export function authorizedAssignmentFeatureSnapshot(
  params: AnswerSource
): EventAssignmentFeatureSnapshot | null {
  const {eventId, organizerId, uid, rule, responseId} = params;
  const agreed = authorizedAnswer(params);
  const value = agreed &&
    answerFeatureValue(rule, agreed.question, agreed.answer);
  if (!agreed || !value) return null;
  return {eventId, organizerId, uid, featureId: rule.featureId,
    formId: rule.formId, versionId: rule.versionId,
    questionId: rule.questionId, transformVersion: rule.transformVersion,
    responseId, consentReceiptId: agreed.receiptId, value};
}

/** The question and the guest's answer, once the guest agreed to its use. */
function authorizedAnswer(params: AnswerSource): {
  question: Version["definition"]["sections"][number]["questions"][number];
  answer: Response["answers"][string] | undefined;
  receiptId: string;
} | null {
  const {eventId, organizerId, uid, rule, decision, responseId,
    response, versionId, version} = params;
  if (!decision || decision.purpose !== "eventAssignmentMatching" ||
      decision.status !== "granted" || !decision.receiptId ||
      decision.eventId !== eventId || decision.organizerId !== organizerId ||
      decision.uid !== uid || decision.responseId !== responseId ||
      decision.featureId !== rule.featureId ||
      decision.formId !== rule.formId ||
      decision.versionId !== rule.versionId ||
      decision.questionId !== rule.questionId ||
      decision.transformVersion !== rule.transformVersion ||
      !response || !version || versionId !== rule.versionId ||
      response.status !== "submitted" ||
      response.withdrawnAt !== null || response.respondentUid !== uid ||
      response.identityKind !== "phoneVerified" ||
      response.organizerId !== organizerId ||
      response.formId !== rule.formId ||
      response.versionId !== rule.versionId ||
      version.organizerId !== organizerId ||
      version.formId !== rule.formId) return null;

  const question = version.definition.sections.flatMap((section) =>
    section.questions).find((item) => item.questionId === rule.questionId);
  if (!question || !isGroupingSource(question)) return null;
  return {question, answer: response.answers[rule.questionId],
    receiptId: decision.receiptId};
}

function answerFeatureValue(
  rule: AssignmentFeatureRule,
  question: Version["definition"]["sections"][number]["questions"][number],
  answer: Response["answers"][string] | undefined
): AssignmentFeatureValue | null {
  if (rule.kind === "number") {
    return question.kind === "number" && typeof answer === "number" &&
      Number.isFinite(answer) ? {kind: "number", value: answer} : null;
  }
  if (rule.kind === "set") {
    if (question.kind !== "multiChoice" || !Array.isArray(answer) ||
        answer.length === 0) return null;
    const optionIds = answer.map((value) =>
      question.options.find((option) => option.value === value)?.optionId);
    return optionIds.every((id): id is string => typeof id === "string") ?
      {kind: "set", optionIds: optionIds as string[]} : null;
  }
  if (question.kind !== "singleChoice" || typeof answer !== "string") {
    return null;
  }
  const optionId = question.options.find((option) =>
    option.value === answer)?.optionId ??
    (rule.kind === "category" && rule.typedAnswerGroups?.length ?
      typedAnswerMatcher(question.options, rule.typedAnswerGroups)(answer) :
      null);
  return optionId ? {kind: rule.kind, optionId} : null;
}
