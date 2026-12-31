import {httpsCallable} from "../../../shared/api/httpsCallable";
import {loadAdminCallableValidators} from
  "../../../generated/validators/adminCallableValidators";
import type {AdminListAskOutmoreQuestionsCallablePayload} from
  "../../../generated/contracts/adminListAskOutmoreQuestionsCallablePayload";
import type {AdminListAskOutmoreQuestionsCallableResponse} from
  "../../../generated/contracts/adminListAskOutmoreQuestionsCallableResponse";
import {dataMode} from "../../../shared/api/dataMode";
import {functions} from "../../../shared/api/firebaseFunctions";

export type AskOutmorePage = AdminListAskOutmoreQuestionsCallableResponse;
export type AskOutmoreQuestion = AskOutmorePage["questions"][number];
export type AskOutmoreShow = AdminListAskOutmoreQuestionsCallablePayload["show"];

const name = "adminListAskOutmoreQuestions";

/** What people asked on the website, newest first, a page at a time. */
export async function listAskOutmoreQuestions(show: AskOutmoreShow, cursor: string | null): Promise<AskOutmorePage> {
  if (dataMode() === "sample") return sampleAskOutmorePage(show);
  const payload: AdminListAskOutmoreQuestionsCallablePayload = cursor ? {show, cursor} : {show};
  const {validateAdminCallableRequest, validateAdminCallableResponse} = await loadAdminCallableValidators(name);
  validateAdminCallableRequest(name, payload);
  const result = await httpsCallable<typeof payload, AskOutmorePage>(functions, name)(payload);
  validateAdminCallableResponse(name, result.data);
  return result.data;
}

// Sample mode: made-up questions.
const sample: AskOutmoreQuestion[] = [
  {questionId: "a".repeat(64), question: "Do you rent out buzzers for a quiz?", outcome: "not_in_pages", answer: null, sources: [],
    path: "/host/quiz-nights/", city: "mumbai", format: "quiz-nights", at: "2026-12-30T11:20:00.000Z"},
  {questionId: "b".repeat(64), question: "Can I pay the fee once a year?", outcome: "not_supported", answer: null, sources: [],
    path: "/pricing/", city: null, format: null, at: "2026-12-30T09:05:00.000Z"},
  {questionId: "c".repeat(64), question: "Is there a cap on the fee?", outcome: "answered", answer: "Yes. The fee stops at ₹10,000 a month.",
    sources: [{path: "/pricing/#cap", page: "Pricing", heading: "Sell more, pay a smaller share."}],
    path: "/pricing/", city: "pune", format: "supper-clubs", at: "2026-12-29T16:40:00.000Z"},
  {questionId: "d".repeat(64), question: "Can someone call me at [hidden]?", outcome: "wants_person", answer: null, sources: [],
    path: "/host/", city: null, format: null, at: "2026-12-29T08:10:00.000Z"},
];

export function sampleAskOutmorePage(show: AskOutmoreShow): AskOutmorePage {
  return {questions: sample.filter(({outcome}) => show === "all" || (outcome === "answered") === (show === "answered")),
    nextCursor: null, on: true, month: {key: "2026-12", spentMicros: 412_000, capMicros: 20_000_000}};
}
