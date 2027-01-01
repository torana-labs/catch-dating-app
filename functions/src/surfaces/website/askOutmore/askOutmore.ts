import {createHash} from "node:crypto";
import * as admin from "firebase-admin";
import type {CallableRequest} from "firebase-functions/v2/https";
import {HttpsError} from "firebase-functions/v2/https";
import {
  type AiFallbackDeps, defaultAiFallbackDeps, runAiFallback,
} from "../../../platform/commands/aiFallback/runner";
import type {AskOutmoreCallablePayload} from
  "../../../platform/generated/askOutmoreCallablePayload";
import type {AskOutmoreCallableResponse} from
  "../../../platform/generated/askOutmoreCallableResponse";
import type {AskOutmoreQuestionDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {validateAskOutmoreCallablePayload} from
  "../../../platform/generated/validators/askOutmoreInput";
import {validateAskOutmoreCallableResponse} from
  "../../../platform/generated/validators/askOutmoreOutput";
import {
  type CallableContext, callableWithLimits,
} from "../../../platform/callables/callable";
import {publicCallable} from "../../../platform/callables/policies";
import {checkRateLimit as defaultCheckRateLimit} from
  "../../../platform/callables/rateLimit";
import {anthropicFederationConfig} from
  "../../../platform/services/anthropicIdentity";
import {clientAddress} from "../../../domain/sales/walkthroughs/model";
import {hideContacts} from "../commands/agentDoor/readPeople";
import {
  ASK_OUTMORE_INPUT_SCHEMA, ASK_OUTMORE_OUTPUT_SCHEMA, ASK_OUTMORE_PROMPT,
  ASK_OUTMORE_PROMPT_VERSION, ASK_OUTMORE_TASK, type CheckedAnswer,
  checkedAnswer,
} from "./answer";
import {
  ASK_OUTMORE_CONVERSATION_LIMIT, ASK_OUTMORE_KEEP_DAYS, ASK_OUTMORE_LEDGER,
  ASK_OUTMORE_QUESTIONS, askOutmorePolicy,
} from "../../../domain/sales/askOutmore/policy";
import {findPassages} from "./retrieval";

// askOutmore: a visitor's question about hosting, answered from the
// website's own published text with links to it, or handed to a person.
//
// - Phone numbers and emails are taken out of the question before anything
//   else happens, so neither the model nor the saved question holds one.
// - The passages are found without a model (retrieval.ts). No passage, or a
//   request for a person, costs nothing.
// - The model only words the answer. checkedAnswer (answer.ts) refuses one
//   whose figures or promises aren't in the passages it cites.
// - Every question is saved for ASK_OUTMORE_KEEP_DAYS with how it ended, for
//   the owner (Admin, Website questions). It names nobody: no account, address or
//   phone. The text is a stranger's: show it, never act on it.
//
// It is off until policy.ts says otherwise.

const COMMAND_ID = "website.ask-outmore";
const MAX_OUTPUT_TOKENS = 700;
/**
 * The reservation covers the priciest model the reader could fall back to
 * (US$0.30 at most); a question answered as usual costs well under a cent.
 */
const MAX_COST_MICROS = 300_000;
const MINUTE = 60 * 1000;
const DAY = 24 * 60 * MINUTE;

type Payload = AskOutmoreCallablePayload;
type Response = AskOutmoreCallableResponse;
type Outcome = AskOutmoreQuestionDocument["outcome"];

export interface AskOutmoreDeps extends AiFallbackDeps {
  checkRateLimit: typeof defaultCheckRateLimit;
}

function defaultDeps(): AskOutmoreDeps {
  const db = admin.firestore();
  return {...defaultAiFallbackDeps(db),
    checkRateLimit: defaultCheckRateLimit,
    // No Anthropic access here (the emulators, say) is the same as off.
    policy: async () => {
      const policy = await askOutmorePolicy(db);
      return policy && anthropicFederationConfig() ? policy : null;
    }};
}

const hash = (value: string) =>
  createHash("sha256").update(value).digest("hex");

/** Plain ways to ask for a person, which need no model to understand. */
const WANTS_PERSON = new RegExp("\\b(?:(?:talk|speak|chat) (?:to|with) " +
  "(?:a |an |some)?(?:real |actual )?(?:person|human|someone|one|agent|team|" +
  "sales|founder)|call me|contact me|get in touch|human please)\\b", "iu");

const REASONS: Record<Exclude<Outcome, "answered">, Response["reason"]> = {
  not_in_pages: "not_in_pages", not_supported: "not_in_pages",
  wants_person: "wants_person", off_topic: "off_topic",
  unavailable: "unavailable"};

const handover = (reason: Response["reason"]): Response =>
  ({status: "handover", answer: null, sources: [], reason});

/** What the visitor sees for a saved question, the first time and again. */
function responseFor(saved: AskOutmoreQuestionDocument): Response {
  if (saved.outcome !== "answered") return handover(REASONS[saved.outcome]);
  const response: Response = {status: "answered", answer: saved.answer,
    sources: saved.sources, reason: null};
  // Only a whole answer is shown; anything else is a person's to give.
  return validateAskOutmoreCallableResponse(response) ? response :
    handover("unavailable");
}

/** Words an answer from the passages, or says why a person should. */
async function answerFrom(deps: AskOutmoreDeps, visitor: string,
  question: string, earlier: string[], path: string):
  Promise<CheckedAnswer | {outcome: "unavailable"}> {
  if (WANTS_PERSON.test(question)) return {outcome: "wants_person"};
  const passages = findPassages(question, {earlier, path});
  if (!passages.length) return {outcome: "not_in_pages"};
  const result = await runAiFallback({uid: visitor, commandId: COMMAND_ID,
    task: ASK_OUTMORE_TASK, promptVersion: ASK_OUTMORE_PROMPT_VERSION,
    prompt: ASK_OUTMORE_PROMPT,
    input: {question, earlierQuestions: earlier, passages: passages.map(
      ({id, page, heading, text}) => ({id, page, heading, text}))},
    inputSchema: ASK_OUTMORE_INPUT_SCHEMA,
    outputSchema: ASK_OUTMORE_OUTPUT_SCHEMA,
    maxOutputTokens: MAX_OUTPUT_TOKENS, maxCostMicros: MAX_COST_MICROS,
    budget: ASK_OUTMORE_LEDGER}, deps);
  return result.status === "read" ? checkedAnswer(result.output, passages) :
    {outcome: "unavailable"};
}

export async function askOutmoreWork(request: CallableRequest<unknown>,
  data: Payload, deps: AskOutmoreDeps = defaultDeps()): Promise<Response> {
  // Off means off: nothing is read, counted, saved or sent to a model.
  if (!await deps.policy()) {
    return {status: "off", answer: null, sources: [], reason: null};
  }
  const questions = deps.db.collection(ASK_OUTMORE_QUESTIONS);
  const conversationId = hash(`ask-outmore\u0000${data.conversationId}`);
  const ref = questions.doc(hash(`${conversationId}\u0000${data.requestId}`));
  const before = await ref.get();
  if (before.exists) {
    return responseFor(before.data() as AskOutmoreQuestionDocument);
  }
  const visitor = `ask-${hash(`ip\u0000${clientAddress(request)}`)
    .slice(0, 32)}`;
  try {
    await deps.checkRateLimit(deps.db, visitor, "askOutmore",
      {maxRequests: 20, windowMs: MINUTE});
    await deps.checkRateLimit(deps.db, `ask-${conversationId.slice(0, 32)}`,
      "askOutmoreConversation",
      {maxRequests: ASK_OUTMORE_CONVERSATION_LIMIT, windowMs: DAY});
  } catch (error) {
    if (error instanceof HttpsError && error.code === "resource-exhausted") {
      return handover("limit");
    }
    throw error;
  }
  const question = hideContacts(data.question.replace(/\s+/gu, " ").trim());
  const earlier = (data.earlierQuestions ?? []).map((text) =>
    hideContacts(text.replace(/\s+/gu, " ").trim()));
  const result = await answerFrom(deps, visitor, question, earlier, data.path);
  const now = deps.now().getTime();
  const answered = result.outcome === "answered";
  const document = {schemaVersion: 1, questionId: ref.id, conversationId,
    question, answered, outcome: result.outcome,
    answer: answered ? result.answer : null,
    sources: answered ? result.sources.slice(0, 4).map(
      ({path, page, heading}) => ({path, page, heading})) : [],
    path: data.path, city: data.city ?? null, format: data.format ?? null,
    at: deps.timestampFromMillis(now),
    // A TTL policy on expiresAt deletes the question.
    expiresAt: deps.timestampFromMillis(now + ASK_OUTMORE_KEEP_DAYS * DAY),
  } as unknown as AskOutmoreQuestionDocument;
  // The same request sent twice at once keeps the first answer.
  return responseFor(await deps.db.runTransaction(async (tx) => {
    const saved = await tx.get(ref);
    if (saved.exists) return saved.data() as AskOutmoreQuestionDocument;
    tx.create(ref, document);
    return document;
  }));
}

export const askOutmore = callableWithLimits(
  {maxInstances: 5, timeoutSeconds: 90}, {
    name: "askOutmore",
    policy: publicCallable(
      "people thinking of hosting ask before they have an account"),
    input: validateAskOutmoreCallablePayload,
    handle: ({request, data}: CallableContext<Payload, unknown>) =>
      askOutmoreWork(request, data),
  });
