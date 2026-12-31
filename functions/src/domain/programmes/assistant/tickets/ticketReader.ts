// Reads one ticket with the AI reader the backend already runs: the same
// model, monthly cap, spend log and Anthropic sign-in as the try-it imports
// (platform/commands/aiFallback). The file goes to the model once and is
// kept nowhere; the reading, which names passengers, is never cached.

import {defineBoolean} from "firebase-functions/params";
import {defaultAiFallbackDeps, executeAiRead, type AiFallbackDeps,
  type AiReadAttachment} from
  "../../../../platform/commands/aiFallback/runner";
import type {TicketReading} from "./ticketPlan";

/** Reading tickets needs its own yes, on top of the assistant's. */
export const programTicketReadingEnabled = defineBoolean(
  "PROGRAM_TICKET_READING_ENABLED", {default: false});

export const TICKET_PROMPT_VERSION = "program-ticket-v1";
/** One household's reads a day: a large family sends a ticket each. */
const HOUSEHOLD_DAILY_READS = 10;
const MAX_OUTPUT_TOKENS = 3_000;
/** The reserved worst case; a photo really costs well under a cent. */
const MAX_COST_MICROS = 700_000;

const text = (description: string) => ({type: "string", description});
const fields = (properties: Record<string, unknown>) => ({type: "object",
  additionalProperties: false, required: Object.keys(properties), properties});

export const TICKET_OUTPUT_SCHEMA = fields({
  document: {type: "string", enum: ["flightTicket", "other"]},
  booking: {type: "string", enum: ["confirmed", "cancelled", "unclear"]},
  flights: {type: "array", items: fields({
    flightNumber: text("Airline code and number, like AI610"),
    fromIata: text("Three-letter code of the departure airport"),
    toIata: text("Three-letter code of the arrival airport"),
    departureDate: text("Local date, YYYY-MM-DD"),
    departureTime: text("Local 24-hour time, HH:MM"),
    arrivalDate: text("Local date, YYYY-MM-DD"),
    arrivalTime: text("Local 24-hour time, HH:MM"),
  })},
  passengers: {type: "array", items: text("Name as printed")},
});

export const TICKET_PROMPT = [
  "The attached photo or PDF was sent by a wedding guest. Read it only if it is a flight ticket, booking confirmation, itinerary or boarding pass.",
  "For anything else, including an ID, a train or bus ticket or a photo of people, answer document \"other\", booking \"unclear\" and empty lists. Say nothing about what it shows.",
  "List every flight in order, with one entry for each take-off and landing, and every passenger once.",
  "Copy only what is printed. Leave a value as an empty string when it is missing or you cannot read it. Never work out a time, a date or a flight number.",
  "When only a city is printed, give its airport's code if the city has one airport; otherwise leave it empty.",
  "When a date has no year, use the first such date on or after today.",
  "Use booking \"cancelled\" when the document says the booking is cancelled, and \"unclear\" when it is on hold, waitlisted or unpaid.",
].join("\n");

export type TicketReadResult =
  | {status: "read"; reading: TicketReading; inputTokens: number;
    outputTokens: number; modelId: string}
  | {status: "off"}
  | {status: "refused"; budget: boolean; inputTokens: number;
    outputTokens: number};

/** Off when the switch, the AI reader or its Anthropic sign-in is off. */
export async function readTicket(input: {programId: string;
  householdId: string; today: string; file: AiReadAttachment},
deps: AiFallbackDeps = defaultAiFallbackDeps()): Promise<TicketReadResult> {
  const policy = await deps.policy();
  if (!policy) return {status: "off"};
  const outcome = await executeAiRead({
    // Hashed before it is stored; it only counts the household's reads.
    uid: `program-household:${input.programId}:${input.householdId}`,
    commandId: "programmes.read-ticket", task: "program-flight-ticket",
    promptVersion: TICKET_PROMPT_VERSION, prompt: TICKET_PROMPT,
    input: {today: input.today}, inputSchema: fields({today: text("Today")}),
    outputSchema: TICKET_OUTPUT_SCHEMA, maxOutputTokens: MAX_OUTPUT_TOKENS,
    maxCostMicros: MAX_COST_MICROS,
  }, deps, {modelId: policy.modelId, monthlyCapMicros: policy.monthlyCapMicros,
    perUidDailyReads: HOUSEHOLD_DAILY_READS},
  {useCache: false, attachment: input.file});
  const {inputTokens, outputTokens} = outcome.usage;
  return outcome.status === "read" ?
    {status: "read", reading: outcome.output as TicketReading, inputTokens,
      outputTokens, modelId: outcome.modelId} :
    {status: "refused", budget: outcome.reason !== "ai_unreadable",
      inputTokens, outputTokens};
}
