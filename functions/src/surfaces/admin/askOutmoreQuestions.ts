import * as admin from "firebase-admin";
import {FieldPath, type Timestamp} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import type {AdminContext} from "../../platform/access/adminAuth";
import {callable} from "../../platform/callables/callable";
import {adminRoles} from "../../platform/callables/policies";
import {AI_FALLBACK_USAGE, monthKeyOf} from
  "../../platform/commands/aiFallback/ledger";
import type {AdminListAskOutmoreQuestionsCallablePayload} from
  "../../platform/generated/adminListAskOutmoreQuestionsCallablePayload";
import type {AdminListAskOutmoreQuestionsCallableResponse} from
  "../../platform/generated/adminListAskOutmoreQuestionsCallableResponse";
import type {AskOutmoreQuestionDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {validateAdminListAskOutmoreQuestionsCallablePayload} from
  "../../platform/generated/validators/adminListAskOutmoreQuestionsInput";
import {validateAdminListAskOutmoreQuestionsCallableResponse} from
  "../../platform/generated/validators/adminListAskOutmoreQuestionsOutput";
import {
  ASK_OUTMORE_LEDGER, ASK_OUTMORE_POLICY, ASK_OUTMORE_QUESTIONS,
  askOutmorePolicy,
} from "../../domain/sales/askOutmore/policy";

// What people asked askOutmore on the website, for the owner: the questions
// the pages don't answer say what to write next. The text comes from
// strangers: show it only.

const PAGE = 25;

type Payload = AdminListAskOutmoreQuestionsCallablePayload;
type Result = AdminListAskOutmoreQuestionsCallableResponse;

/** Newest first, a page at a time, with this month's spend. */
export async function listAskOutmoreQuestions(deps: {
  db: FirebaseFirestore.Firestore; now(): Date}, input: Payload):
  Promise<Result> {
  const questions = deps.db.collection(ASK_OUTMORE_QUESTIONS);
  const chosen = input.show === "all" ? questions :
    questions.where("answered", "==", input.show === "answered");
  const newest = chosen.orderBy("at", "desc")
    .orderBy(FieldPath.documentId(), "desc");
  const after = input.cursor ? await questions.doc(input.cursor).get() : null;
  if (after && !after.exists) {
    throw new HttpsError("failed-precondition", "Start from the first page.");
  }
  const month = monthKeyOf(deps.now());
  const [found, usage, policy] = await Promise.all([
    (after ? newest.startAfter(after) : newest).limit(PAGE + 1).get(),
    deps.db.collection(AI_FALLBACK_USAGE)
      .doc(`${ASK_OUTMORE_LEDGER}-${month}`).get(),
    askOutmorePolicy(deps.db)]);
  const page = found.docs.slice(0, PAGE)
    .map((doc) => doc.data() as AskOutmoreQuestionDocument);
  const result: Result = {
    questions: page.map((item) => ({questionId: item.questionId,
      question: item.question, outcome: item.outcome, answer: item.answer,
      sources: item.sources, path: item.path, city: item.city,
      format: item.format,
      at: (item.at as unknown as Timestamp).toDate().toISOString()})),
    nextCursor: found.docs.length > PAGE ?
      page[page.length - 1].questionId : null,
    on: policy !== null,
    month: {key: month,
      spentMicros: Number(usage.data()?.spentMicros ?? 0),
      capMicros: policy?.monthlyCapMicros ??
        ASK_OUTMORE_POLICY.monthlyCapMicros}};
  if (!validateAdminListAskOutmoreQuestionsCallableResponse(result)) {
    throw new HttpsError("internal", "The questions could not be read.");
  }
  return result;
}

export const adminListAskOutmoreQuestions = callable<Payload, AdminContext,
  Result>({
    name: "adminListAskOutmoreQuestions",
    policy: adminRoles(["admin", "adminOwner"]),
    input: validateAdminListAskOutmoreQuestionsCallablePayload,
    handle: ({data}) => listAskOutmoreQuestions(
      {db: admin.firestore(), now: () => new Date()}, data),
  });
