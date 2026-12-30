import {createHash} from "node:crypto";
import * as admin from "firebase-admin";
import {FieldPath, Timestamp} from "firebase-admin/firestore";
import {FORM_EXPORT_LINK_MS, readOrganizerFormExport,
  requestOrganizerFormExportHandler} from
  "../../../../domain/forms/organizerFormExports";
import {listOrganizerFormResponsesHandler} from
  "../../../../domain/forms/organizerFormOperations";
import type {OrganizerFormResponseDocument, OrganizerFormVersionDocument} from
  "../../../../platform/generated/firestoreAdminTypes";
import {agentRateLimit, count, idInput, iso, isoMillis, memberRequest, only,
  pageLimit, text, type AgentReadContext, type AgentReadHandler, type Data} from
  "./readKit";
import {contactsGranted, hideContacts, personName, requireContacts} from
  "./readPeople";
import {AgentDoorRefusal} from "./refusal";
import {readRecordIfAny} from
  "../../../../platform/records/checkedReads";
import {validateOrganizerFormResponseDocument} from
  "../../../../platform/generated/validators/organizerFormResponseDocument";
import {validateOrganizerFormVersionDocument} from
  "../../../../platform/generated/validators/organizerFormVersionDocument";

// The organizer's forms and what people answered. Withdrawn answers never
// leave the server. Everything a guest wrote is returned as data only.

const DEFAULT_LIMIT = 25;
const MAX_LIMIT = 50;
/** The Host app's form list leaves archived forms out. */
const LISTED = ["draft", "paused", "published"];
/** How long an export begun before the hour turned is still the same one. */
const EXPORT_CARRY_MS = 10 * 60 * 1000;
const HOUR_MS = 60 * 60 * 1000;

type Version = OrganizerFormVersionDocument;
type Question =
  Version["definition"]["sections"][number]["questions"][number];
type Snapshot = OrganizerFormResponseDocument["answerSnapshots"][number];

export interface AgentFormDeps {
  storageBucket: () => ReturnType<ReturnType<typeof admin.storage>["bucket"]>;
}

const defaultDeps: AgentFormDeps = {
  storageBucket: () => admin.storage().bucket(),
};

const handlerDeps = (context: AgentReadContext, deps: AgentFormDeps) => ({
  firestore: () => context.db, storageBucket: deps.storageBucket,
  checkRateLimit: agentRateLimit,
  timestamp: () => Timestamp.fromDate(context.now)});

function decodeCursor(value: unknown): {updatedAt: number; id: string} | null {
  if (value === undefined) return null;
  try {
    const cursor = JSON.parse(Buffer.from(String(value), "base64url")
      .toString("utf8")) as Data;
    if (cursor.read === "forms.list" && Number.isInteger(cursor.updatedAt) &&
        typeof cursor.id === "string" && /^[^/]{1,180}$/u.test(cursor.id)) {
      return {updatedAt: cursor.updatedAt as number, id: cursor.id};
    }
  } catch {
    // Refused below, like any other cursor this read didn't make.
  }
  throw new AgentDoorRefusal("Send nextCursor from the previous page.");
}

/** The app's list (packages/catch_forms, HostFormSummaryReads). */
export const listForms: AgentReadHandler = async (context, input) => {
  only(input, ["limit", "cursor"]);
  const limit = pageLimit(input, DEFAULT_LIMIT, MAX_LIMIT);
  const cursor = decodeCursor(input.cursor);
  /* firestore-index: hostFormSummaries (
    organizerId:ASCENDING, status:ASCENDING, updatedAtMillis:DESCENDING,
    __name__:DESCENDING) */
  const query = context.db.collection("hostFormSummaries")
    .where("organizerId", "==", context.organizerId)
    .where("status", "in", LISTED)
    .orderBy("updatedAtMillis", "desc")
    .orderBy(FieldPath.documentId(), "desc");
  const from = cursor ? query.startAfter(cursor.updatedAt, cursor.id) : query;
  // One more than asked for says whether another page follows.
  const docs = (await from.limit(limit + 1).get()).docs;
  const page = docs.slice(0, limit);
  const last = page.at(-1);
  return {
    forms: page.map((doc) => {
      const data = doc.data();
      const row = data.row as Data;
      return {formId: doc.id, title: text(row.title), status: data.status,
        purpose: data.purpose, responseCount: count(row.submittedResponseCount),
        updatedAt: isoMillis(data.updatedAtMillis)};
    }),
    nextCursor: docs.length > page.length && last ?
      Buffer.from(JSON.stringify({read: "forms.list",
        updatedAt: last.data().updatedAtMillis, id: last.id}))
        .toString("base64url") : null,
  };
};

/** One of the connected organizer's forms, or a refusal. */
async function agentForm(context: AgentReadContext, input: Data):
  Promise<string> {
  const formId = idInput(input, "formId", "Name the form, from forms_list.");
  const form = (await context.db.collection("organizerForms").doc(formId)
    .get()).data();
  if (!form || form.organizerId !== context.organizerId) {
    throw new AgentDoorRefusal(
      "That form isn't one of this organizer's forms.");
  }
  return formId;
}

const CONTACT_FIELDS = new Set<string | null>(["phoneNumber", "email",
  "instagramHandle", "linkedinUrl"]);

/** A question whose definition is missing counts as contact details. */
const asksForContact = (question: Question | undefined, kind: string) =>
  !question || question.privacyClass === "contact" ||
  kind === "phone" || kind === "email" ||
  CONTACT_FIELDS.has(question.canonicalFieldId);

const TYPED = new Set(["shortText", "longText", "singleChoice", "multiChoice",
  "url"]);

function answerOf(snapshot: Snapshot, question: Question | undefined,
  granted: boolean): Snapshot["answer"] {
  const {answer, kind} = snapshot;
  if (!granted && asksForContact(question, kind)) return null;
  if (kind === "file" || kind === "signature") {
    return answer === null || answer === "" ||
      (Array.isArray(answer) && answer.length === 0) ? null : "Attached";
  }
  if (granted) return answer;
  // A number question can still be answered with a phone number.
  if (typeof answer === "number") {
    return Math.abs(answer) >= 1e6 ? null : answer;
  }
  if (!TYPED.has(kind)) return answer;
  if (Array.isArray(answer)) return answer.map(hideContacts);
  return typeof answer === "string" ? hideContacts(answer) : answer;
}

/**
 * The app's response list picks the page. Its rows leave out some answers and
 * stop at twelve, so the full ones come from the responses themselves, which
 * also drops any that was withdrawn since the list was read.
 */
export async function listFormResponses(context: AgentReadContext,
  input: Data, deps: AgentFormDeps = defaultDeps): Promise<Data> {
  only(input, ["formId", "limit", "cursor"]);
  const limit = pageLimit(input, DEFAULT_LIMIT, MAX_LIMIT);
  const formId = await agentForm(context, input);
  const {db, organizerId} = context;
  const list = await listOrganizerFormResponsesHandler(memberRequest(context, {
    organizerId, formId, versionId: null, statuses: ["submitted"],
    identityKinds: [], sourceLinkId: null, query: null, fromMillis: null,
    toMillis: null, cursor: input.cursor ?? null, limit}),
  handlerDeps(context, deps));
  const ids = list.items.map((item) => item.responseId);
  const responses = (ids.length === 0 ? [] : await db.getAll(...ids.map((id) =>
    db.collection("organizerFormResponses").doc(id))))
    .flatMap((snap) => {
      const data = readRecordIfAny(snap, validateOrganizerFormResponseDocument);
      return data && data.organizerId === organizerId &&
        data.formId === formId && data.status === "submitted" ?
        [{id: snap.id, data}] : [];
    });
  const versionIds = [...new Set(responses.map(({data}) => data.versionId))];
  const versions = versionIds.length === 0 ? [] : await db.getAll(
    ...versionIds.map((id) => db.collection("organizerFormVersions").doc(id)));
  const questions = new Map(versions.flatMap((snap) => {
    const version = readRecordIfAny(snap, validateOrganizerFormVersionDocument);
    return version && version.organizerId === organizerId &&
      version.formId === formId ? version.definition.sections
        .flatMap((section) => section.questions).map((question) =>
          [`${snap.id}/${question.questionId}`, question] as const) : [];
  }));
  const granted = contactsGranted(context);
  await context.meter.people(responses.length);
  return {
    responses: responses.map(({id, data}) => ({
      responseId: id,
      submittedAt: iso(data.submittedAt),
      name: personName(data.identity.displayName, granted),
      phone: granted ? data.identity.phoneE164 : null,
      email: granted ? data.identity.email : null,
      answers: data.answerSnapshots.map((snapshot) => ({
        question: snapshot.label,
        answer: answerOf(snapshot,
          questions.get(`${data.versionId}/${snapshot.questionId}`), granted),
        kind: snapshot.kind})),
    })),
    nextCursor: list.nextCursor,
    contactDetails: granted,
  };
}

/** When an answer to this form was last withdrawn, or 0. */
async function lastWithdrawal(context: AgentReadContext, formId: string):
  Promise<number> {
  /* firestore-index: organizerFormResponses (
    organizerId:ASCENDING, formId:ASCENDING, status:ASCENDING,
    withdrawnAt:DESCENDING) */
  const newest = await context.db.collection("organizerFormResponses")
    .where("organizerId", "==", context.organizerId)
    .where("formId", "==", formId).where("status", "==", "withdrawn")
    .orderBy("withdrawnAt", "desc").limit(1).get();
  const at = newest.docs[0]?.data().withdrawnAt;
  return at instanceof Timestamp ? at.toMillis() : 0;
}

/**
 * The app's own export, which a worker builds after the request. Asking again
 * within the hour finds the same export and reads it straight from its
 * document, so waiting for a file spends none of the member's export budget.
 * A withdrawal makes a new export, so no link is given to a file that still
 * holds the withdrawn answers.
 */
export async function exportFormResponses(context: AgentReadContext,
  input: Data, deps: AgentFormDeps = defaultDeps): Promise<Data> {
  only(input, ["formId", "format"]);
  const format = input.format ?? "csv";
  if (format !== "csv" && format !== "xlsx") {
    throw new AgentDoorRefusal("format is csv or xlsx.");
  }
  requireContacts(context);
  const formId = await agentForm(context, input);
  const {organizerId, memberUid} = context;
  const now = context.now.getTime();
  const withdrawal = await lastWithdrawal(context, formId);
  const requestIdAt = (millis: number) => "agent-" + createHash("sha256")
    .update([organizerId, memberUid, formId, format, withdrawal,
      Math.floor(millis / HOUR_MS)].join("\u001f")).digest("hex").slice(0, 48);
  const exportDeps = handlerDeps(context, deps);
  const existing = (millis: number, createdSinceMillis: number) =>
    readOrganizerFormExport({organizerId, formId, actorUid: memberUid,
      requestId: requestIdAt(millis), createdSinceMillis}, exportDeps);
  let result = await existing(now, 0);
  if (!result) {
    // An agent that began waiting before the hour turned keeps its file.
    const earlier = await existing(now - HOUR_MS, now - EXPORT_CARRY_MS);
    if (earlier && earlier.status !== "failed") result = earlier;
  }
  if (!result) {
    await context.meter.exportFile();
    result = await requestOrganizerFormExportHandler(memberRequest(context, {
      organizerId, formId, requestId: requestIdAt(now), format,
      statuses: ["submitted"], versionId: null, fromMillis: null,
      toMillis: null}), exportDeps);
  }
  const {status, downloadUrl} = result;
  const waiting = status === "pending" || status === "running";
  const nextHour = new Date((Math.floor(now / HOUR_MS) + 1) * HOUR_MS)
    .toISOString().slice(11, 16);
  return {
    status,
    format: result.format,
    rowCount: status === "completed" ? result.rowCount : null,
    downloadUrl,
    expiresAt: downloadUrl ? isoMillis(now + FORM_EXPORT_LINK_MS) : null,
    error: result.errorMessage,
    nextStep: waiting ?
      "The file isn't ready. Call again with the same input in a few seconds." :
      downloadUrl ? "Download the file before the link expires. Calling " +
        "again this hour gives a new link to the same file." :
        `No file was made. A new try can start at ${nextHour} UTC.`,
  };
}
