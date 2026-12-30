import {requireDoc} from "../../../platform/callables/validation";
import * as admin from "firebase-admin";
import {Timestamp} from "firebase-admin/firestore";
import {type CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {configureEventAssignmentFeaturesHandler,
  previewEventAssignmentFeaturesHandler} from
  "../../../domain/live/eventSuccess/assignmentFeatureActions";
import {sortTypedAnswersInto, typedAnswerKey, type TypedAnswerGroup} from
  "../../../domain/live/eventSuccess/typedAnswerGroups";
import {loadTypedAnswerQuestions, type TypedAnswerQuestion,
  type TypedAnswerQuestions} from
  "../../../domain/live/eventSuccess/typedAnswerQuestions";
import {type CallableSpec, callableWithLimits, runCallable} from
  "../../../platform/callables/callable";
import {type CallablePolicy, eventManagers, withPhone} from
  "../../../platform/callables/policies";
import {checkRateLimit as defaultCheckRateLimit, type RateLimitConfig} from
  "../../../platform/callables/rateLimit";
import {
  assertConfirmMatches, commandPreviewHash, commandReceiptDocumentId,
  commandReceiptKey, commandRequestHash, recordCommand, replayCommand,
  requirePhoneVerifiedCaller, type CommandSummary,
} from "../../../platform/commands/envelope";
import {BRAND} from "../../../platform/generated/brand";
import type {EventDocument, EventSuccessPlanDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import type {SortTypedAnswersCallablePayload as Payload} from
  "../../../platform/generated/sortTypedAnswersCallablePayload";
import type {SortTypedAnswersCallableResponse as Response} from
  "../../../platform/generated/sortTypedAnswersCallableResponse";
import {validateSortTypedAnswersCallablePayload} from
  "../../../platform/generated/validators/sortTypedAnswersInput";
import {eventTitleLabel} from "../../../platform/profiles/eventLabels";
import {readRecordIfAny} from
  "../../../platform/records/checkedReads";
import {validateEventSuccessPlanDocument} from
  "../../../platform/generated/validators/eventSuccessPlanDocument";

// Command groups.sort-answers (contracts/commands/catalog.json). An assistant
// suggests which typed "Other" answers mean the same thing. The summary lists
// every answer and where it goes, and a person approves that list. Reading,
// checking and saving are the Host app's own: previewEventAssignmentFeatures
// and configureEventAssignmentFeatures, run as the caller.
//
// Nothing here says how many guests gave an answer, or whether anyone did.

export const COMMAND_ID = "groups.sort-answers";
const MINUTE_MS = 60 * 1000;
/** What command_envelope.schema.json lets a summary hold. */
const MAX_LINES = 12;
const MAX_LINE = 300;

type Input = Payload["input"];
type Actor = {uid: string};

export interface SortTypedAnswersDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => Date;
  checkRateLimit: typeof defaultCheckRateLimit;
}

const defaultDeps: SortTypedAnswersDeps = {
  firestore: () => admin.firestore(),
  now: () => new Date(),
  checkRateLimit: defaultCheckRateLimit,
};

/** Checks the phone here; the app's own handlers check the manager. */
const verifiedManagers: CallablePolicy<Payload, Actor> = {
  name: withPhone(eventManagers).name,
  authorizeRequest: (request) =>
    ({uid: requirePhoneVerifiedCaller(request).uid}),
};

const spec = (deps: SortTypedAnswersDeps):
  CallableSpec<Payload, Actor, Response> => ({
  name: "sortTypedAnswers",
  policy: verifiedManagers,
  input: validateSortTypedAnswersCallablePayload,
  handle: async ({request, data, actor}) => {
    const db = deps.firestore();
    if (data.input.eventId.includes("/")) {
      throw new HttpsError("invalid-argument", "Event id is invalid.");
    }
    if (data.mode === "apply") requireApproval(data);
    // An agent's previews never use up the person's own allowance.
    const rateLimit = ((store: FirebaseFirestore.Firestore, uid: string,
      action: string, limit: RateLimitConfig) => deps.checkRateLimit(store,
      uid, data.surface === "agent" ? `agent_${action}` : action, limit)
    ) as typeof defaultCheckRateLimit;
    await rateLimit(db, actor.uid, "sortTypedAnswers",
      {maxRequests: 30, windowMs: MINUTE_MS});
    const run: Run = {db, uid: actor.uid, input: data.input, request,
      actions: {db: () => db, rateLimit,
        now: () => Timestamp.fromDate(deps.now())}};
    return data.mode === "preview" ? previewed(run, await evaluate(run)) :
      apply(run, data, deps.now().getTime());
  },
});

export function sortTypedAnswersHandler(request: CallableRequest<unknown>,
  deps: SortTypedAnswersDeps = defaultDeps): Promise<Response> {
  return runCallable(spec(deps), request);
}

export const sortTypedAnswers = callableWithLimits(
  {maxInstances: 5, timeoutSeconds: 60}, spec(defaultDeps));

/** Only a person, in our own screens, with the preview they read. */
function requireApproval(data: Payload): void {
  if (data.surface !== "website" && data.surface !== "catch_host") {
    throw new HttpsError("permission-denied",
      `Only the person you work for can approve this, in ${BRAND.name}. ` +
      "Nothing was changed.", {reason: "approval_required"});
  }
  if (!data.confirm) {
    throw new HttpsError("invalid-argument",
      "Review the sorting before you save it.", {reason: "confirm_required"});
  }
}

interface Run {
  db: FirebaseFirestore.Firestore;
  uid: string;
  input: Input;
  request: CallableRequest<unknown>;
  /** What the app's own handlers run with. */
  actions: NonNullable<
    Parameters<typeof previewEventAssignmentFeaturesHandler>[1]>;
}

interface Evaluation {
  event: EventDocument;
  rules: TypedAnswerQuestions["rules"];
  revision: number;
  /** Every question's sorting as it would be saved. */
  typedAnswers: Array<{featureId: string; groups: TypedAnswerGroup[]}>;
  summary: CommandSummary;
  reasons: string[];
  hash: string;
}

/** Works out what saving would do now, through the app's own preview. */
async function evaluate(run: Run): Promise<Evaluation> {
  const {db, uid, input} = run;
  const {eventId} = input;
  const preview = (data: object) => previewEventAssignmentFeaturesHandler(
    {...run.request, data} as CallableRequest<unknown>, run.actions);
  const {rules, revision, questions} =
    await loadTypedAnswerQuestions(preview, eventId);
  if (!questions) {
    throw new HttpsError("permission-denied",
      "You can't see guests' answers, so you can't sort them.");
  }
  // The preview above checked that the caller manages this event.
  const [eventSnap, planSnap] = await Promise.all([
    db.collection("events").doc(eventId).get(),
    db.collection("eventSuccessPlans").doc(eventId).get(),
  ]);
  const event = requireDoc<EventDocument>(eventSnap, "EventDocument");
  const plan = requireDoc<EventSuccessPlanDocument>(planSnap,
    "EventSuccessPlanDocument");

  const reasons = new Set<string>();
  if (plan.status !== "setup") reasons.add("groups_locked");
  const asked = new Map(input.questions.map((item) =>
    [item.featureId, item.groups]));
  if (asked.size !== input.questions.length ||
      [...asked.keys()].some((id) => !questions.some((item) =>
        item.featureId === id))) reasons.add("question_not_found");
  const typedAnswers = questions.map((question) => {
    try {
      return {featureId: question.featureId, groups: sortTypedAnswersInto(
        question.options, question.groups,
        asked.get(question.featureId) ?? [])};
    } catch {
      reasons.add("sorting_conflicts");
      return {featureId: question.featureId, groups: question.groups};
    }
  }).filter((item) => item.groups.length > 0);
  const before = questions.filter((item) => item.groups.length > 0)
    .map(({featureId, groups}) => ({featureId, groups}));
  if (reasons.size === 0 &&
      JSON.stringify(before) === JSON.stringify(typedAnswers)) {
    reasons.add("nothing_to_change");
  }
  const lines = sortingLines(input, questions);
  if (lines.length > MAX_LINES) reasons.add("too_much_at_once");
  // The app's own checks on the result, such as how much one event can hold.
  if (reasons.size === 0) await preview({eventId, rules, typedAnswers});
  const refused = [...reasons];
  return {event, rules, revision, typedAnswers, reasons: refused,
    summary: refused.length > 0 ? {
      headline: "We can't save this sorting.",
      lines: [...refused.map((reason) => REFUSALS[reason]),
        "Nothing was changed."],
    } : {headline: headline("Sort typed answers for", event), lines},
    hash: commandPreviewHash(COMMAND_ID, uid, input,
      {revision, typedAnswers, reasons: refused})};
}

const REFUSALS: Record<string, string> = {
  groups_locked: "This event has started, so its groups can't change this way.",
  question_not_found: "One of these isn't a question this event groups by " +
    "where guests can type their own answer.",
  sorting_conflicts: "An answer is in two places, or a group has no name. " +
    "Put each answer in one place.",
  nothing_to_change: "These answers are already sorted this way.",
  too_much_at_once: "That's too much to check at once. Sort fewer answers.",
};

const headline = (start: string, event: EventDocument) =>
  `${start} ${eventTitleLabel(event)}`.slice(0, 200);

/** Every answer and where it goes: exactly what the person approves. */
function sortingLines(input: Input,
  questions: readonly TypedAnswerQuestion[]): string[] {
  return [...input.questions.flatMap((item) => {
    const question = questions.find(({featureId}) =>
      featureId === item.featureId);
    return question ? [question.question, ...item.groups.flatMap((group) =>
      wrapped(`${shownName(question, group.name)}: `, group.answers.map((answer) =>
        `“${answer}”`)))] : [];
  }), "No message goes to guests. If you already made the groups, make them " +
    "again to use this."];
}

/** The choice or group with that name, or that it's a new one. */
function shownName({options, groups}: TypedAnswerQuestion,
  name: string): string {
  const same = ({label}: {label: string}) =>
    typedAnswerKey(label) === typedAnswerKey(name);
  return (options.find(same) ?? groups.find(same))?.label ??
    `New group ${name.trim()}`;
}

/** As many lines as the answers need; a line holds 300 characters. */
function wrapped(start: string, parts: string[]): string[] {
  const lines: string[] = [];
  let line = start + parts[0];
  for (const part of parts.slice(1)) {
    if (line.length + 2 + part.length > MAX_LINE) {
      lines.push(line);
      line = start + part;
    } else {
      line += `, ${part}`;
    }
  }
  // A long name and a long answer can still pass one line together.
  return [...lines, line].flatMap((item) => item.length <= MAX_LINE ? [item] :
    [item.slice(0, start.length).trim(), item.slice(start.length)]);
}

const answerCount = (input: Input) => input.questions.flatMap((question) =>
  question.groups.flatMap((group) => group.answers)).length;

function respond({input}: Run, evaluation: Evaluation,
  rest: Pick<Response, "status" | "summary" | "effects" | "receiptId">):
  Response {
  return {commandId: COMMAND_ID, previewHash: evaluation.hash, next: [],
    result: {eventId: input.eventId,
      eventName: eventTitleLabel(evaluation.event),
      organizerId: evaluation.event.organizerId,
      answerCount: answerCount(input), reasons: evaluation.reasons}, ...rest};
}

const previewed = (run: Run, evaluation: Evaluation): Response =>
  respond(run, evaluation, {
    status: evaluation.reasons.length > 0 ? "refused" : "previewed",
    summary: evaluation.summary, effects: [], receiptId: null});

async function apply(run: Run, data: Payload, nowMillis: number):
  Promise<Response> {
  const {db, uid, input} = run;
  const {idempotencyKey, confirm} = data;
  const receipt = {commandId: COMMAND_ID, uid, idempotencyKey, nowMillis,
    requestHash: commandRequestHash(COMMAND_ID, uid, input, confirm)};
  const replay = (tx: FirebaseFirestore.Transaction) =>
    replayCommand<Response>(tx, db, receipt);
  const replayed = await db.runTransaction(replay, {readOnly: true});
  if (replayed) return {...replayed.response, status: "replayed"};

  const evaluation = await evaluate(run);
  // The save and the receipt are two writes. A retry after a crash between
  // them finds its own save, which this request's id marks on the plan.
  const requestId = `sort_${commandReceiptKey(uid, idempotencyKey)}`;
  const plan = readRecordIfAny((await db.collection("eventSuccessPlans").doc(input.eventId)
    .get()),
  validateEventSuccessPlanDocument);
  if (plan?.assignmentFeatureRequestId !== requestId) {
    assertConfirmMatches(COMMAND_ID, confirm, evaluation.hash);
    if (evaluation.reasons.length > 0) return previewed(run, evaluation);
    await configureEventAssignmentFeaturesHandler({...run.request, data: {
      eventId: input.eventId, expectedRevision: evaluation.revision, requestId,
      rules: evaluation.rules, typedAnswers: evaluation.typedAnswers,
    }} as CallableRequest<unknown>, run.actions).catch((error) => {
      throw error instanceof HttpsError && error.code === "aborted" ?
        new HttpsError("aborted",
          "This changed since your preview. Review it again.",
          {reason: "changed_since_preview"}) : error;
    });
  }
  const count = answerCount(input);
  const label = `${count} typed ${count === 1 ? "answer" : "answers"} sorted`;
  const applied = respond(run, {...evaluation, reasons: [],
    hash: confirm!.previewHash}, {status: "applied",
    summary: {headline: headline(`${label} for`, evaluation.event), lines: [
      "Groups you make from now on use this."]},
    effects: [{kind: "typed_answers_sorted",
      ref: `eventSuccessPlans/${input.eventId}`, label}],
    receiptId: commandReceiptDocumentId(db, COMMAND_ID, uid, idempotencyKey)});
  return db.runTransaction(async (tx) => {
    const other = await replay(tx);
    if (other) return {...other.response, status: "replayed" as const};
    recordCommand(tx, db, {...receipt, response: applied});
    return applied;
  });
}
