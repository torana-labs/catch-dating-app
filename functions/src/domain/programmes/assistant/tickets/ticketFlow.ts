// A guest's ticket, from the photo to the travel list: read it, ask the
// guest, and save the flights only after a plain yes. Whatever is not a
// clear ticket for this household goes to the planner, as every photo and
// file did before.

import * as admin from "firebase-admin";
import {logger} from "firebase-functions/v2";
import {AI_FALLBACK_MODEL_ID} from
  "../../../../platform/commands/aiFallback/policy";
import {FactSourceError} from "../factsSource";
import type {FactPackInput} from "../facts";
import type {AssistantLanguage, EscalationReason} from "../policy";
import {completeRun, recordRun, type RunOutcome} from "../budget";
import {budgetDay, type ProgramAssistantRun} from "../runs";
import type {MessageView, ThreadView} from "../settings";
import {addAsk, answeredAsks, dropAsks, saveAsks} from "./ticketAsks";
import {fetchTicketFile, isTicketFile} from "./ticketFile";
import {planTicket} from "./ticketPlan";
import {programTicketReadingEnabled, readTicket, TICKET_PROMPT_VERSION} from
  "./ticketReader";
import {ticketAnswer, ticketQuestion, ticketSaved} from "./ticketWords";

export interface TicketDeps {
  enabled: () => boolean;
  fetchFile: (db: FirebaseFirestore.Firestore, ref: {organizerId: string;
    connectionId: string; mediaId: string; mimeType: string}) =>
    ReturnType<typeof fetchTicketFile>;
  read: (input: Parameters<typeof readTicket>[0]) =>
    ReturnType<typeof readTicket>;
}

export const defaultTicketDeps = (): TicketDeps => ({
  enabled: () => programTicketReadingEnabled.value() === true,
  fetchFile: (db, ref) => fetchTicketFile(db, ref),
  read: (input) => readTicket(input),
});

export interface TicketMessage {
  db: FirebaseFirestore.Firestore;
  message: MessageView;
  thread: ThreadView;
  program: {organizerId: string; timezone: string};
  base: ProgramAssistantRun;
  language: AssistantLanguage;
  loadFacts: () => Promise<FactPackInput>;
  /** One reply per run: the run id is its idempotency key. */
  reply: (text: string) => Promise<void>;
  nowMillis: () => number;
}

export type TicketResult =
  | {kind: "answered"}
  | {kind: "duplicate"}
  | {kind: "passedOn"; reason: EscalationReason; holding: boolean};

const NOTHING_USED = {inputTokens: 0, outputTokens: 0};

/** Handles a ticket or its yes or no; null for any other message. */
export async function handleTicket(input: TicketMessage,
  deps: TicketDeps): Promise<TicketResult | null> {
  const {db, message, thread} = input;
  const answer = message.kind === "text" ? ticketAnswer(message.text) : null;
  const file = message.kind === "mediaRef" && message.file &&
    isTicketFile(message.file.mimeType) ? message.file : null;
  const asks = answer ? await answeredAsks(db, thread,
    message.createdAtMillis, input.nowMillis()) : [];
  if (!file && !asks.length) return null;

  const claimed = await recordRun(db, {...input.base, status: "intent",
    ...(file ? {model: AI_FALLBACK_MODEL_ID,
      promptVersion: TICKET_PROMPT_VERSION} : {})});
  const started = input.nowMillis();
  // The read is paid from the AI reader's own ledger, so nothing is drawn
  // from the wedding's daily tokens; the counts are kept for the audit row.
  const settle = async (status: "answered" | "escalated",
    reason: EscalationReason | null, used: Pick<RunOutcome, "inputTokens" |
      "outputTokens"> = NOTHING_USED) => {
    await completeRun(db, input.base.runId, {status, reason, ...used,
      attempts: file ? 1 : 0, providerStatus: null,
      latencyMillis: input.nowMillis() - started, consumedTokens: 0},
    input.nowMillis());
  };
  const pass = async (reason: EscalationReason, used = NOTHING_USED,
    holding = true): Promise<TicketResult> => {
    await settle("escalated", reason, used);
    return {kind: "passedOn", reason, holding};
  };
  if (!claimed.created) {
    if (claimed.run.status !== "intent") return {kind: "duplicate"};
    // An earlier attempt stopped part-way and may have replied already.
    return pass("uncertainRetry", NOTHING_USED, false);
  }
  const answered = async (used = NOTHING_USED): Promise<TicketResult> => {
    await settle("answered", null, used);
    return {kind: "answered"};
  };
  const warn = (step: string, error: unknown) =>
    logger.warn("Ticket step failed", {runId: input.base.runId, step,
      error: error instanceof Error ? error.name : "unknown"});

  if (!file) {
    if (answer === "no") {
      await dropAsks(db, thread, asks, input.nowMillis());
      return pass("media");
    }
    try {
      await saveAsks(db, thread, asks,
        admin.firestore.Timestamp.fromMillis(input.nowMillis()));
    } catch (error) {
      // A journey that already left, or a guest who moved household.
      warn("save", error);
      return pass("changeRequest");
    }
    try {
      await input.reply(ticketSaved(input.language));
    } catch (error) {
      // Saved all the same; the planner sees the guest had no reply.
      warn("reply", error);
      return pass("providerError", NOTHING_USED, false);
    }
    return answered();
  }

  let facts: FactPackInput;
  try {
    facts = await input.loadFacts();
  } catch (error) {
    if (!(error instanceof FactSourceError)) throw error;
    return pass("factsUnavailable");
  }
  const {startsAtMillis, endsAtMillis} = facts.program;
  if (!thread.connectionId || startsAtMillis === null ||
      endsAtMillis === null) return pass("media");
  let result: Awaited<ReturnType<TicketDeps["read"]>>;
  try {
    const content = await deps.fetchFile(db, {
      organizerId: input.program.organizerId,
      connectionId: thread.connectionId, ...file});
    result = await deps.read({programId: thread.programId,
      householdId: thread.householdId, file: content,
      today: budgetDay(input.nowMillis(), input.program.timezone)});
  } catch (error) {
    warn("read", error);
    return pass("media");
  }
  if (result.status === "off") return pass("media");
  const used = {inputTokens: result.inputTokens,
    outputTokens: result.outputTokens};
  if (result.status === "refused") {
    return pass(result.budget ? "budgetExhausted" : "media", used);
  }
  const plan = planTicket(result.reading, {
    timezone: input.program.timezone, startsAtMillis, endsAtMillis,
    members: facts.members, airports: await pickupAirports(db, thread.programId)},
  input.nowMillis());
  if (plan.kind === "pass") return pass("media", used);
  const names = new Map(facts.members.map((member) =>
    [member.guestId, member.displayName]));
  await addAsk(db, thread, input.base.runId, plan.flights, input.nowMillis());
  try {
    await input.reply(ticketQuestion(input.language, plan.flights, names,
      input.program.timezone, plan.unmatched));
  } catch (error) {
    // The question may or may not have arrived. Its ask stays: a yes only
    // counts when the question is on record as sent.
    warn("ask", error);
    return pass("providerError", used, false);
  }
  return answered(used);
}

async function pickupAirports(db: FirebaseFirestore.Firestore,
  programId: string): Promise<string[]> {
  const snap = await db.collection("programPickupPoints")
    .where("programId", "==", programId).limit(100).get();
  return snap.docs.flatMap((doc) => {
    const {iataCode, active} = doc.data();
    return typeof iataCode === "string" && active !== false ? [iataCode] : [];
  });
}
