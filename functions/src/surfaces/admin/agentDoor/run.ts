import Ajv, {type ValidateFunction} from "ajv";
import addFormats from "ajv-formats";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import {salesErrorDetails} from "../../../domain/sales/errors";
import {GatewayError} from "../../../domain/sales/salesAssistant/failures";
import {inputProblems} from "../../../platform/callables/inputProblems";
import type {AdminAgentTool} from "../../../platform/generated/adminActionCatalog";
import type {AdminCallable} from "./callables";
import {assertNoPlaceholder, redactContacts} from "../../../domain/sales/salesAssistant/redact";
import type {StaffPerson} from "./staff";

// Runs one Admin action for an agent, or for the person who approved it,
// through the same callable the Admin screens use: its role check, its
// validation, its rate limit and its audit entry all apply.

export type Data = Record<string, unknown>;
export type Callables = Record<string, () => Promise<AdminCallable>>;

const ajv = new Ajv({strict: false, allErrors: true});
addFormats(ajv);
const validators = new Map<string, ValidateFunction>();

function validatorFor(tool: AdminAgentTool): ValidateFunction {
  let validate = validators.get(tool.id);
  if (!validate) {
    validate = ajv.compile(tool.inputSchema);
    validators.set(tool.id, validate);
  }
  return validate;
}

/** The sets of fields a tool takes, when it takes one of several. */
export const fieldChoice = (sets: readonly (readonly string[])[]): string =>
  `Send one of these sets of fields: ${
    sets.map((fields) => fields.join(", ")).join("; or ")}.`;

/** The callable's whole payload, from what the agent sent. */
export function payloadFor(tool: AdminAgentTool, input: Data): Data {
  const validate = validatorFor(tool);
  if (!validate(input)) {
    throw new GatewayError(400,
      `Fix the input: ${inputProblems(validate.errors)}.`);
  }
  if (tool.oneOf && !tool.oneOf.some((fields) =>
    fields.every((field) => field in input))) {
    throw new GatewayError(400, fieldChoice(tool.oneOf));
  }
  if (tool.rule !== "look") assertNoPlaceholder(input);
  return {...Object.fromEntries(tool.nulls.map((key) => [key, null])),
    ...input, ...tool.fill};
}

/**
 * The request an agent's call makes: signed in as the staff member, with
 * the roles they have now. It carries no App Check token and says which
 * assistant made it, so nothing mistakes it for the person's own browser.
 */
export function agentRequest(person: StaffPerson, clientId: string):
  CallableRequest<unknown> {
  return {auth: {uid: person.uid, token: {uid: person.uid,
    ...Object.fromEntries(person.roles.map((role) => [role, true])),
    auth_time: person.authTime, assistantClientId: clientId}},
  data: null, rawRequest: {headers: {}}, acceptsStreaming: false,
  } as unknown as CallableRequest<unknown>;
}

/** What the agent can do about a callable's refusal. */
const REMEDY: Partial<Record<HttpsError["code"], [number, string]>> = {
  "invalid-argument": [400, "Check the input against the tool's schema."],
  "permission-denied": [403,
    "This person's Admin role doesn't allow it. Ask them who can."],
  "not-found": [404, "Search for the record again; its id may be wrong."],
  "already-exists": [409, "Read the record: this was done already."],
  "aborted": [409, "The record changed. Read it again, then retry."],
  "failed-precondition": [409, "Read the record again. It changed, or it " +
    "isn't ready for this."],
  "resource-exhausted": [429, "Wait a minute before the next call."],
};

export async function runTool(callables: Callables, tool: AdminAgentTool,
  request: CallableRequest<unknown>, payload: Data): Promise<Data> {
  const load = callables[tool.callable];
  if (!load) throw new Error(`No callable for ${tool.id}.`);
  const answer = await (await load()).run({...request, data: payload});
  return answer && typeof answer === "object" && !Array.isArray(answer) ?
    answer as Data : {result: answer ?? null};
}

/**
 * A callable's refusal in words an agent can act on. A refusal that says what
 * to do itself keeps its own code and remedy.
 */
export function agentError(error: unknown): unknown {
  if (!(error instanceof HttpsError)) return error;
  const known = REMEDY[error.code];
  if (!known) return error;
  const own = salesErrorDetails(error);
  return new GatewayError(known[0], String(redactContacts(error.message)),
    own?.code, own ? String(redactContacts(own.remedy)) : known[1]);
}
