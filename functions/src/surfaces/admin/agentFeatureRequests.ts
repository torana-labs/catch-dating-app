import {FieldPath, type Timestamp} from "firebase-admin/firestore";
import {OAuthError} from "../../platform/agentAccess/oauth";
import type {AdminListAgentFeatureRequestsCallableResponse} from
  "../../platform/generated/adminListAgentFeatureRequestsCallableResponse";
import {readRecords} from
  "../../platform/records/checkedReads";
import {validateAgentFeatureRequestDocument} from
  "../../platform/generated/validators/agentFeatureRequestDocument";


// What organizers asked their agents for that no tool does, as the agents
// reported it (surfaces/website/commands/agentDoor/featureRequests.ts). The text comes from
// outside: show it only.

const PAGE = 25;

type FeatureRequestRow =
  AdminListAgentFeatureRequestsCallableResponse["requests"][number];

/** Every organizer's reports, newest first, for the Admin Owner. */
export async function listFeatureRequests(deps: {
  db: FirebaseFirestore.Firestore}, input: {cursor?: string}):
  Promise<AdminListAgentFeatureRequestsCallableResponse> {
  const reports = deps.db.collection("agentFeatureRequests");
  const newest = reports.orderBy("at", "desc")
    .orderBy(FieldPath.documentId(), "desc");
  const after = input.cursor ? await reports.doc(input.cursor).get() : null;
  if (after && !after.exists) {
    throw new OAuthError(400, "invalid_request", "Start from the first page.");
  }
  const found = (await (after ? newest.startAfter(after) : newest)
    .limit(PAGE + 1).get()).docs;
  const page = readRecords(found.slice(0, PAGE),
    validateAgentFeatureRequestDocument)
    .map(({data: record}) => record);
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
