// The model fallback for guest-list columns no converter recognised (owner
// decision, 18 Nov 2026): built and budgeted, switched off until the owner
// approves it. While it is off the command answers "map the columns
// yourself". Reads go through the shared try-it AI fallback
// (commands/aiFallback, #2062): its GuardedModelRunner, durable monthly cap
// and per-visitor daily limit, result cache and audit. Both this policy and
// the shared one must be on before a model sees anything.
//
// The model sees headers and one value shape per column, never a cell value
// (decision on #2061): the guarded runner's rules forbid sending a guest
// list to a model. Its proposal goes through proposeHostRosterMapping
// (hostRosterIntakeCore.ts), which validates it, and every field it chose
// is stored with origin modelProposal for the host to review.

import {proposeHostRosterMapping, type HostRosterMappingProposalProvider} from
  "../hostRosterIntakeCore";
import {columnShapes, type ColumnShape} from "./columnShapes";
import {runAiFallback, type AiFallbackDeps} from
  "../../../platform/commands/aiFallback/runner";
import {AI_FALLBACK_MODEL_ID} from
  "../../../platform/commands/aiFallback/policy";
import {BRAND} from "../../../platform/generated/brand";

export interface GuestMappingModelPolicy {
  schemaVersion: 1;
  policyVersion: string;
  provider: {
    enabled: boolean;
    modelId: string | null;
    promptVersion: string;
    policyGapId: string;
    decisionId: string | null;
  };
  budgets: {
    maxModelCallsPerProfilePerMonth: number;
    maxModelCallsPerMonth: number;
    maxInputTokensPerCall: number;
    maxOutputTokensPerCall: number;
    /** The ceiling for one call; the shared fallback refuses above it. */
    maxCostMicrosPerCall: number;
    maxCostMicrosPerMonth: number;
  };
}

/** Switching on is this and the decision below, in one change. */
export const GUEST_MAPPING_AI_ENABLED = false;
/** The owner's decision record, e.g. "issue-2061-comment-…". */
const GUEST_MAPPING_DECISION_ID: string | null = null;

/**
 * Prepared, waiting for the owner's yes (idea 52 of the website review). The
 * monthly limits are this read's own, under the shared fallback's: US$2 and
 * 500 files a month, 10 a month for one person. A read costs well under a
 * tenth of a cent; the per-call ceiling is what is set aside while it runs.
 */
export const GUEST_MAPPING_MODEL_POLICY: GuestMappingModelPolicy =
  Object.freeze({
    schemaVersion: 1,
    policyVersion: "guest-mapping-v1",
    provider: Object.freeze({
      enabled: GUEST_MAPPING_AI_ENABLED,
      modelId: AI_FALLBACK_MODEL_ID,
      promptVersion: "guest-column-mapping-v1",
      policyGapId: "guest_import_mapping_fallback_policy",
      decisionId: GUEST_MAPPING_DECISION_ID,
    }),
    budgets: Object.freeze({
      maxModelCallsPerProfilePerMonth: 10,
      maxModelCallsPerMonth: 500,
      maxInputTokensPerCall: 12_000,
      maxOutputTokensPerCall: 300,
      maxCostMicrosPerCall: 200_000,
      maxCostMicrosPerMonth: 2_000_000,
    }),
  }) as GuestMappingModelPolicy;

/** The part of GuardedModelRunner this fallback uses. */
export interface GuestMappingModelRunner {
  run(request: {
    task: string;
    promptVersion: string;
    input: unknown;
    outputSchema: Record<string, unknown>;
    estimatedInputTokens: number;
    maxOutputTokens: number;
    maxCostMicros: number;
    maxNetworkRequests: number;
  }): Promise<{output: unknown}>;
}

const SHAPES: readonly ColumnShape[] = ["empty", "phone-like", "email-like",
  "date-like", "number", "text"];
const MAPPABLE = ["displayName", "phone", "email", "externalReference",
  "arrivalGroup", "ticketType", "status"] as const;
/** What a past-sales report also needs from an export: money and city. */
const PAST_SALES_EXTRA = ["revenueAmount", "revenueCurrency", "city"] as const;

export type MappingField = typeof MAPPABLE[number] |
  typeof PAST_SALES_EXTRA[number];

/**
 * The two column-mapping reads. Both use one policy (the guest mapping
 * policy below) and the same inputs, headers and column shapes; past sales
 * may also choose the revenue, currency and city columns.
 */
export type MappingVariant = "guest" | "past_sales";

const VARIANTS: Record<MappingVariant, {task: string; promptVersion: string;
  fields: readonly MappingField[]}> = {
    guest: {task: "guest-column-mapping",
      promptVersion: "guest-column-mapping-v1", fields: MAPPABLE},
    past_sales: {task: "past-sales-column-mapping",
      promptVersion: "past-sales-column-mapping-v1",
      fields: [...MAPPABLE, ...PAST_SALES_EXTRA]},
  };

/** The output schema for a set of fields: a column index per field. */
function mappingOutputSchema(fields: readonly MappingField[]):
  Record<string, unknown> {
  return {
    type: "object",
    additionalProperties: false,
    required: ["mapping", "confidence"],
    properties: {
      mapping: {
        type: "object",
        additionalProperties: false,
        properties: Object.fromEntries(fields.map((field) =>
          [field, {type: "integer"}])),
      },
      confidence: {type: "number"},
    },
  };
}

/**
 * What the model must return: a column index per field it is sure of.
 * Anthropic structured outputs take no numeric ranges, so the index and
 * confidence bounds are checked by proposeHostRosterMapping instead.
 */
export const GUEST_MAPPING_OUTPUT_SCHEMA: Record<string, unknown> =
  mappingOutputSchema(MAPPABLE);

/**
 * The proposal provider for proposeHostRosterMapping, or null while the
 * policy is off (the host maps the columns). An enabled policy without the
 * owner's accepted decision, or without a bound runner, is refused.
 * @return {HostRosterMappingProposalProvider|null} The provider.
 */
export function guestMappingProposalProvider(params: {
  policy?: GuestMappingModelPolicy;
  runner?: GuestMappingModelRunner | null;
  variant?: MappingVariant;
} = {}): HostRosterMappingProposalProvider | null {
  const policy = params.policy ?? GUEST_MAPPING_MODEL_POLICY;
  const variant = VARIANTS[params.variant ?? "guest"];
  if (!policy.provider.enabled) return null;
  if (!policy.provider.decisionId || !policy.provider.modelId ||
      policy.budgets.maxModelCallsPerMonth < 1 ||
      policy.budgets.maxModelCallsPerProfilePerMonth < 1 ||
      policy.budgets.maxOutputTokensPerCall < 1 ||
      policy.budgets.maxCostMicrosPerCall < 1 ||
      policy.budgets.maxCostMicrosPerMonth <
        policy.budgets.maxCostMicrosPerCall || !params.runner) {
    throw new Error("guest_mapping_policy_not_ready");
  }
  const runner = params.runner;
  return {
    async propose({headers, sampleRows}) {
      // sampleRows carries one row of column shapes, never cell values.
      const shapes = sampleRows[0] ?? [];
      if (shapes.length !== headers.length ||
          shapes.some((shape) => !SHAPES.includes(shape as ColumnShape))) {
        throw new Error("Guest mapping input must be column shapes only.");
      }
      const {output} = await runner.run({
        task: variant.task,
        promptVersion: params.variant === "past_sales" ?
          variant.promptVersion : policy.provider.promptVersion,
        input: {headers, columnShapes: shapes},
        outputSchema: mappingOutputSchema(variant.fields),
        estimatedInputTokens: Math.min(policy.budgets.maxInputTokensPerCall,
          64 + headers.join(" ").length),
        maxOutputTokens: policy.budgets.maxOutputTokensPerCall,
        // One call's ceiling, never the month's budget.
        maxCostMicros: policy.budgets.maxCostMicrosPerCall,
        maxNetworkRequests: 1,
      });
      const proposal = output as {mapping: Record<string, number>;
        confidence: number};
      return {mapping: {...proposal.mapping},
        confidence: proposal.confidence};
    },
  };
}

const GUEST_MAPPING_PROMPT = "You map a guest-list spreadsheet's columns to " +
  `${BRAND.name} guest fields. You see only each column's header and the ` +
  "shape of its values (empty, phone-like, email-like, date-like, number, " +
  "text), never a value. Return the zero-based column index for each field " +
  "you are sure of and leave out any field you are not; displayName is the " +
  "guest's name. confidence is how sure you are of the whole mapping.";

const PAST_SALES_MAPPING_PROMPT = "You map a ticket-sales export's " +
  `columns to ${BRAND.name} fields for a past night's report. You see only ` +
  "each column's header and the shape of its values (empty, phone-like, " +
  "email-like, date-like, number, text), never a value. Return the " +
  "zero-based column index for each field you are sure of and leave out " +
  "any field you are not; displayName is the guest's name, revenueAmount " +
  "the amount paid, revenueCurrency the currency code and city the " +
  "guest's city. confidence is how sure you are of the whole mapping.";

const PROMPTS: Record<string, string> = {
  [VARIANTS.guest.task]: GUEST_MAPPING_PROMPT,
  [VARIANTS.past_sales.task]: PAST_SALES_MAPPING_PROMPT,
};

/** Closed input: headers and shapes only, no key a guest field could use. */
const GUEST_MAPPING_INPUT_SCHEMA: Record<string, unknown> = {
  type: "object",
  additionalProperties: false,
  required: ["headers", "columnShapes"],
  properties: {
    headers: {type: "array", maxItems: 40,
      items: {type: "string", maxLength: 120}},
    columnShapes: {type: "array", maxItems: 40,
      items: {type: "string", enum: [...SHAPES]}},
  },
};

/**
 * The fixed request the admin live test call sends (adminAiFallbackTestCall):
 * the real guest-mapping task, prompt and schemas over three fictional
 * headers and their shapes, so a passing test proves the path visitors use.
 * @return {object} The task, prompt version, prompt, input and schemas.
 */
export function guestMappingTestRequest(): {task: string;
  promptVersion: string; prompt: string; input: Record<string, unknown>;
  inputSchema: Record<string, unknown>;
  outputSchema: Record<string, unknown>} {
  return {task: VARIANTS.guest.task,
    promptVersion: VARIANTS.guest.promptVersion,
    prompt: GUEST_MAPPING_PROMPT,
    input: {headers: ["Name", "Mobile", "Ticket"],
      columnShapes: ["text", "phone-like", "text"]},
    inputSchema: GUEST_MAPPING_INPUT_SCHEMA,
    outputSchema: GUEST_MAPPING_OUTPUT_SCHEMA};
}

/**
 * The guest mapping runner over the shared AI fallback, for one visitor.
 * A refusal (cap, daily limit, unreadable) or the shared policy being off
 * throws, and the command asks the host to map the columns.
 * @return {GuestMappingModelRunner} The runner.
 */
export function aiFallbackGuestMappingRunner(params: {uid: string;
  commandId: string; deps?: () => AiFallbackDeps;
  policy?: GuestMappingModelPolicy}): GuestMappingModelRunner {
  const {budgets} = params.policy ?? GUEST_MAPPING_MODEL_POLICY;
  return {
    async run(request) {
      const result = await runAiFallback({uid: params.uid,
        commandId: params.commandId, task: request.task,
        promptVersion: request.promptVersion,
        prompt: PROMPTS[request.task] ?? GUEST_MAPPING_PROMPT,
        input: request.input as Record<string, unknown>,
        inputSchema: GUEST_MAPPING_INPUT_SCHEMA,
        outputSchema: request.outputSchema,
        maxOutputTokens: request.maxOutputTokens,
        maxCostMicros: request.maxCostMicros,
        // One limit for both variants: guest lists and past sales.
        limit: {key: "guest-mapping",
          monthlyCapMicros: budgets.maxCostMicrosPerMonth,
          monthlyReads: budgets.maxModelCallsPerMonth,
          perReaderMonthlyReads: budgets.maxModelCallsPerProfilePerMonth},
      }, params.deps?.());
      if (result.status === "read") return {output: result.output};
      throw new Error(result.status === "off" ? "ai_fallback_off" :
        result.reason);
    },
  };
}

/** What table.ts calls a column with no header. */
const UNNAMED = /^(?:column\s*\d+)?$/iu;

/**
 * Whether a file's first row is surely column names, so sending it sends no
 * guest's details (the published privacy line). A list kept with no header
 * row has its first guest there instead. It is surely names when no cell in
 * it is itself a phone number, an email, a date or a number, and at least one
 * named column holds those below it: in a list with no header row, that
 * column would start with one. A file of plain text only can't be told apart,
 * so it stays with the host.
 * @return {boolean} True when the headers may go to the model.
 */
export function headersAreNames(headers: readonly string[],
  shapes: readonly string[]): boolean {
  const plain = (shape: string) => shape === "text" || shape === "empty";
  return columnShapes([...headers], [[...headers]]).every(plain) &&
    headers.some((header, column) => !UNNAMED.test(header.trim()) &&
      !plain(shapes[column] ?? "empty"));
}

/**
 * A model mapping for a file no converter read, from headers and column
 * shapes: the fields the provider chose, minus any column the caller
 * reserved, or null when the proposal is unusable or names no guest
 * column. Shared by guests.import-list and sales.import-past.
 * @return {Promise<object|null>} The mapping and confidence.
 */
export async function modelColumnMapping(params: {
  provider: HostRosterMappingProposalProvider;
  headers: string[];
  shapes: readonly string[];
  reservedColumns: readonly number[];
  fields: readonly MappingField[];
}): Promise<{mapping: Partial<Record<MappingField, number>>;
  confidence: number} | null> {
  if (params.headers.length > 40 ||
      !headersAreNames(params.headers, params.shapes)) {
    return null;
  }
  const proposal = await proposeHostRosterMapping({
    headers: params.headers.map((header) => header.slice(0, 120)),
    sampleRows: [params.shapes.slice(0, params.headers.length)],
    deterministicMapping: {}, provider: params.provider,
  });
  const mapping: Partial<Record<MappingField, number>> = {};
  for (const field of params.fields) {
    const column = proposal.mapping[field];
    if (column !== undefined && !params.reservedColumns.includes(column)) {
      mapping[field] = column;
    }
  }
  return mapping.displayName === undefined ? null :
    {mapping, confidence: proposal.confidence};
}

/** The fields each variant may map, for callers filtering a proposal. */
export function mappingFields(variant: MappingVariant):
  readonly MappingField[] {
  return VARIANTS[variant].fields;
}
