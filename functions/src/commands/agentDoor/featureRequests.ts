import {createHash} from "node:crypto";
import {FieldPath, Timestamp} from "firebase-admin/firestore";
import {OAuthError} from "../../platform/agentAccess/oauth";
import type {AdminListAgentFeatureRequestsCallableResponse} from
  "../../shared/generated/adminListAgentFeatureRequestsCallableResponse";
import type {AgentFeatureRequestDocument} from
  "../../shared/generated/firestoreAdminTypes";
import {canonical} from "./canonical";
import {hideContacts} from "./readPeople";
import {AgentDoorRefusal} from "./refusal";

// What people asked their agents for that no tool does (README.md, Missing
// features). The agent reports it in its own words, for one organizer. Phone
// numbers and emails are taken out first, and the member isn't named. The
// Admin Owner reads the reports. The text comes from outside: it is only ever
// shown, never acted on.

export const REPORT_MISSING_FEATURE = "report_missing_feature";
export const AGENT_FEATURE_REQUESTS = "agentFeatureRequests";

const KEEP_MS = 365 * 24 * 60 * 60 * 1000;
const PAGE = 25;
const FITS = ["nothing", "partly", "declined"] as const;
/** What an agent may send. The record allows more, for "[hidden]". */
const MAX = {request: 1000, eventKind: 80, offered: 500} as const;

type Data = Record<string, unknown>;
type FeatureRequestRow =
  AdminListAgentFeatureRequestsCallableResponse["requests"][number];
export type FeatureRequestInput = Pick<AgentFeatureRequestDocument,
  "request" | "eventKind" | "fit" | "offered">;

export const FEATURE_REQUEST_INPUT = {
  type: "object", additionalProperties: false, required: ["request", "fit"],
  properties: {
    request: {type: "string", minLength: 1, maxLength: MAX.request,
      description: "What the person wanted to do and why, in a sentence or " +
        "two."},
    fit: {type: "string", enum: [...FITS],
      description: "nothing: no tool does it. partly: a tool does some of " +
        "it. declined: a tool does it another way and the person didn't " +
        "want that."},
    eventKind: {type: "string", minLength: 1, maxLength: MAX.eventKind,
      description: "The kind of event or community, such as a chess league."},
    offered: {type: "string", minLength: 1, maxLength: MAX.offered,
      description: "What you offered instead."},
  },
};

function words(args: Data, field: keyof typeof MAX): string | null {
  const value = args[field];
  if (value === undefined) return null;
  const text = typeof value === "string" ? value.trim() : "";
  if (!text || text.length > MAX[field]) {
    throw new AgentDoorRefusal(
      `Send ${field} as 1 to ${MAX[field]} characters.`);
  }
  return hideContacts(text);
}

/** An agent's report, checked and without phone numbers or emails. */
export function featureRequestInput(args: Data): FeatureRequestInput {
  const extra = Object.keys(args)
    .find((key) => !Object.hasOwn(FEATURE_REQUEST_INPUT.properties, key));
  if (extra) throw new AgentDoorRefusal(`Leave out ${extra.slice(0, 60)}.`);
  const request = words(args, "request");
  if (request === null) {
    throw new AgentDoorRefusal("Say what the person wanted to do.");
  }
  const fit = FITS.find((value) => value === args.fit);
  if (!fit) throw new AgentDoorRefusal(`Send fit as ${FITS.join(", ")}.`);
  return {request, fit, eventKind: words(args, "eventKind"),
    offered: words(args, "offered")};
}

/** Keeps one report. The same one from the same organizer is kept once. */
export async function saveFeatureRequest(deps: {
  db: FirebaseFirestore.Firestore; now(): Date}, from: {organizerId: string;
  agentName: string}, input: FeatureRequestInput): Promise<void> {
  const id = createHash("sha256").update(from.organizerId).update("\u0000")
    .update(canonical(input)).digest("hex");
  const ref = deps.db.collection(AGENT_FEATURE_REQUESTS).doc(id);
  const now = deps.now();
  const record: AgentFeatureRequestDocument = {schemaVersion: 1,
    classification: "organizer_private", featureRequestId: id,
    organizerId: from.organizerId, agentName: from.agentName.slice(0, 200),
    ...input, at: Timestamp.fromDate(now),
    expiresAt: Timestamp.fromMillis(now.getTime() + KEEP_MS)};
  await deps.db.runTransaction(async (tx) => {
    if (!(await tx.get(ref)).exists) tx.create(ref, record);
  });
}

/** Every organizer's reports, newest first, for the Admin Owner. */
export async function listFeatureRequests(deps: {
  db: FirebaseFirestore.Firestore}, input: {cursor?: string}):
  Promise<AdminListAgentFeatureRequestsCallableResponse> {
  const reports = deps.db.collection(AGENT_FEATURE_REQUESTS);
  const newest = reports.orderBy("at", "desc")
    .orderBy(FieldPath.documentId(), "desc");
  const after = input.cursor ? await reports.doc(input.cursor).get() : null;
  if (after && !after.exists) {
    throw new OAuthError(400, "invalid_request", "Start from the first page.");
  }
  const found = (await (after ? newest.startAfter(after) : newest)
    .limit(PAGE + 1).get()).docs;
  const page = found.slice(0, PAGE)
    .map((doc) => doc.data() as AgentFeatureRequestDocument);
  const ids = [...new Set(page.map((report) => report.organizerId))];
  const names = new Map((ids.length ? await deps.db.getAll(...ids
    .map((id) => deps.db.collection("organizers").doc(id))) : [])
    .map((doc) => [doc.id, String(doc.data()?.name ?? "").slice(0, 200)]));
  return {
    requests: page.map((report): FeatureRequestRow => ({
      featureRequestId: report.featureRequestId,
      organizerId: report.organizerId,
      organizerName: names.get(report.organizerId) || null,
      agentName: report.agentName, request: report.request,
      eventKind: report.eventKind, fit: report.fit, offered: report.offered,
      at: (report.at as unknown as Timestamp).toDate().toISOString()})),
    nextCursor: found.length > PAGE ?
      page[page.length - 1].featureRequestId : null};
}
