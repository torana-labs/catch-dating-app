import * as logger from "firebase-functions/logger";
import {HttpsError} from "firebase-functions/v2/https";
import {liveDelegation} from "./access";
import {ASSISTANT_ACTIONS, READ_ACTIONS} from "./actions";
import {actionSchema} from "./actionSchemas";
import {assistantFailure} from "./failures";
import {
  assertPayload, chargeBudget, createSalesAssistantAuthorization,
  delegatedPrincipal, GatewayError, type AssistantGatewayDeps,
  type DelegatedScope,
} from "./gateway";
import {
  handleMcp as handleDoorMcp, type McpDoor, type McpTool,
} from "../platform/agentAccess/mcp";
import type {
  AccessGrant, DoorRequest, DoorResponse,
} from "../platform/agentAccess/oauth";
import {SALES_OAUTH_DOOR} from "./oauth";

// The Sales MCP door: the same delegated Sales actions as the HTTP API, as
// MCP tools. The protocol and the OAuth server are shared by every agent
// door (platform/agentAccess). An access token names one assistant client;
// each request resolves that client's live delegation and runs every check
// the HTTP API runs.

const TOOL_DESCRIPTIONS: Record<string, string> = {
  "hosts.search": "Find Sales hosts by name, exact Instagram handle " +
    "(query @handle or a profile link), city or deal stage, a page at a " +
    "time. Search before you add a host.",
  "hosts.get": "Read one host with organizerId, or up to 10 at once with " +
    "organizerIds: its Sales account, what its import said, deals, tasks, " +
    "history, which channels each person has, and its holds, each with what " +
    "clears it. People's addresses are never included.",
  "hosts.add": "Add an organizer you found as a private host, by its " +
    "public name, city, and Instagram handle or website. It is matched " +
    "against every known host and the do-not-contact list first, so the " +
    "answer may be exists, or needs_person when it could be several hosts.",
  "hosts.settleDuplicate": "Say that a host looks like the same organizer " +
    "as another one: decision flag, the other host's ID and why. An " +
    "employee decides whether to merge them.",
  "hosts.update": "Update a host's summary or next action. An employee " +
    "sets everything else.",
  "contacts.list": "List the people at a host and which channels each has.",
  "contacts.upsert": "Add a person to a host, or correct their role, " +
    "without any address. An employee adds and reviews how to reach them.",
  "leads.list": "List imported leads that wait for missing details, with " +
    "their public details and what each still needs.",
  "leads.complete": "Add the missing city, Instagram handle or website to " +
    "a waiting lead. It then becomes a host, or joins the one it matches.",
  "tasks.list": "List Sales tasks across hosts, soonest due first. Use " +
    "status open and dueBefore for what is due.",
  "opportunities.list": "List deals across hosts, by stage or owner.",
  "fields.list": "List the private Sales fields this delegation may set.",
  "receipts.get": "Read the receipt of an earlier write by its requestId.",
  "outreach.status": "Start here. Today's new conversations against the " +
    "daily limit, the messages you have in hand with their text, what waits " +
    "and why it is held, with counts by reason, and what to do next. It " +
    "also gives the Owner's templates, evidenceRules (what evidence has to " +
    "show, and the labels to send it with), foundingPlaces by city, and " +
    "server.version, to quote in a problem report.",
  "activities.log": "Log what happened with a host. A message you sent " +
    "outside the queue is type outreach_sent_manual, with channel and " +
    "attestation sent_elsewhere_by_actor: it moves the deal, opens a " +
    "follow-up and, if it opened a conversation today, counts toward the " +
    "daily limit. Log past days with their real occurredAt. A host's reply " +
    "is type reply, and needs an earlier message on record. Never log a " +
    "message from the queue; report it with outreach_confirm.",
  "tasks.upsert": "Create or update a Sales task.",
  "opportunities.upsert": "Create or update a deal.",
  "fields.create": "Create a private Sales field.",
  "fields.setValue": "Set a private Sales field on a host.",
  "evidence.propose": "Propose research evidence for a Sales employee " +
    "to review.",
  "outreach.propose": "Prepare a host's first message in one call: the " +
    "evidence, labeled as evidenceRules in outreach_status asks, the " +
    "person, the organizer's public handle if none is on record or the " +
    "saved one is wrong, your opening line, and the Owner's templates for " +
    "the rest. It answers waiting, or not_ready with everything still " +
    "missing, and then nothing is saved. A warning doesn't stop it. The " +
    "Owner approves it once, and it joins the outreach queue. One call per " +
    "host; a new one replaces the one waiting.",
  "outreach.next": "Lease the next approved messages to send. Each comes " +
    "with its recipient and exact text; send it exactly as written, then " +
    "report it with outreach_confirm before the lease ends.",
  "outreach.confirm": "Report whether a leased message was sent. Report " +
    "late rather than never: an unreported message is held, and its " +
    "organizer with it, until you or an employee settle it. Only employees " +
    "may use send_again.",
  "drafting.catalog": "Read a host's accepted evidence with its IDs, the " +
    "evidence still waiting for review, and its approved clauses. The " +
    "Owner's templates come with outreach_status.",
  "drafting.saveClause": "For follow-ups; a first message goes through " +
    "outreach_propose. Save a clause for a host. Your own wording is " +
    "saved for an employee to approve; a clause that repeats an Owner " +
    "template word for word, with its templateId, is approved by it.",
  "drafting.generate": "Ask for a draft built only from a host's approved " +
    "clauses. An employee reviews the exact text before it can be sent.",
  "drafting.job": "Read the draft a drafting_generate request made.",
  "drafting.drafts": "List proposed messages and drafts, and what became " +
    "of them: waiting for approval, approved, sent, or rejected with the " +
    "reason.",
  "demos.capability": "Read the demo gate: the evidenceRevision a " +
    "blueprint must carry and the reviewed form templates.",
  "demos.blueprint": "Read one of a host's demo blueprints.",
  "demos.saveBlueprint": "Save a draft demo blueprint for a host: the " +
    "preview copy, the form review, field mappings and a setup plan. To " +
    "rebuild the host's own form, give setupPlan {mode: imported, form} " +
    "with every question as you read it; questions native forms can't " +
    "hold are refused. The Admin Owner reviews every draft before any " +
    "invitation; reviewed blueprints are read-only to you.",
};

const WRITE_NOTE = " Writes need a requestId you choose (8 to 96 letters, " +
  "digits, dots, colons, underscores or hyphens); send the same one again " +
  "to retry safely.";

export function toolName(action: string): string {
  return action.replace(/\./gu, "_");
}

function actionFor(name: unknown): string | null {
  if (typeof name !== "string") return null;
  return ASSISTANT_ACTIONS.find((action) => toolName(action) === name) ?? null;
}

function isRead(action: string): boolean {
  return READ_ACTIONS.includes(action as typeof READ_ACTIONS[number]);
}

/** The MCP tools one delegation may call. */
export function toolsFor(allowedActions: readonly string[]): McpTool[] {
  return ASSISTANT_ACTIONS.filter((action) => allowedActions.includes(action))
    .map((action) => {
      const read = isRead(action);
      return {
        name: toolName(action),
        title: action,
        description: `${TOOL_DESCRIPTIONS[action] ?? action}${read ? "" :
          WRITE_NOTE}`,
        inputSchema: actionSchema(action),
        annotations: {readOnlyHint: read, destructiveHint: false,
          idempotentHint: !read, openWorldHint: false},
      };
    });
}

/** A refusal the assistant can parse: what happened, and what to do. */
function message(error: unknown): string {
  const {code, message: text, remedy} = assistantFailure(error);
  return JSON.stringify({code, message: text, remedy});
}

export type McpDeps = AssistantGatewayDeps & {allowedHosts?: readonly string[]};

/** What kept a message from being ready: the codes, never the content. */
function logNotReady(action: string, result: unknown): void {
  const {status, problems} = (result ?? {}) as
    {status?: unknown; problems?: Array<{code: string}>};
  if (status === "not_ready") {
    logger.info("Sales assistant message not ready", {action,
      codes: (problems ?? []).map(({code}) => code)});
  }
}

/** The Sales door: one assistant client's live delegation, as MCP tools. */
export function salesMcpDoor(deps: McpDeps): McpDoor {
  return {
    oauth: SALES_OAUTH_DOOR,
    serverInfo: {name: "sales-assistant", title: "Sales assistant"},
    instructions: "Sales tools for one assistant account. You act under " +
      "a delegation the Owner issued: only its actions and hosts are " +
      "available, and every write is recorded under your account. " +
      "Before sending: find a host with hosts_search, or add one with " +
      "hosts_add; read it with hosts_get, and the Owner's templates and " +
      "evidence rules with outreach_status; then send its evidence and " +
      "first message together with outreach_propose. The Owner approves " +
      "every message in Admin. Sending: call outreach_status, " +
      "then outreach_next, send each message exactly as written to its " +
      "recipient, then call outreach_confirm, and log replies with " +
      "activities_log. A refusal is JSON with a code, a message and a " +
      "remedy.",
    describeError: message,
    refusalCode: (error) => error instanceof GatewayError ||
      (error instanceof HttpsError && error.code !== "internal") ?
      assistantFailure(error).code : null,
    open: (grant, current) => salesSession(deps, grant, current),
  };
}

function salesSession(deps: McpDeps, grant: AccessGrant,
  current: () => Promise<AccessGrant | null>) {
  const clientId = String(grant.subject.clientId);
  // The client's current uid, re-read for every check: a revoked token or a
  // deactivated client stops a call even mid-flight.
  const identity = async (): Promise<string> => {
    const live = await current();
    const client = live ? (await deps.db.collection("assistantClients")
      .doc(clientId).get()).data() : null;
    if (!live || live.subject.clientId !== clientId || !client ||
        client.active !== true || typeof client.authUid !== "string") {
      throw new GatewayError(403, "Client identity changed.");
    }
    return client.authUid;
  };
  const scope = async (action: string | null): Promise<DelegatedScope> => {
    const clientUid = await identity();
    const live = await liveDelegation(deps.db, clientId, deps.now());
    if (!live) {
      throw new GatewayError(403, "This assistant's access has ended. Ask " +
        "the Admin Owner to renew it at Settings → Assistants.");
    }
    return delegatedPrincipal(deps, {clientId, clientUid,
      delegationId: live.id}, action);
  };
  return {
    listTools: async () => toolsFor((await scope(null)).principal
      .allowedActions),
    callTool: async (name: string, payload: Record<string, unknown>) => {
      const action = actionFor(name);
      if (!action) return null;
      const delegated = await scope(action);
      assertPayload(action, payload, delegated.principal);
      await chargeBudget(deps.db, delegated.principal, delegated, deps.now());
      const authorization = createSalesAssistantAuthorization(deps, identity);
      const result = isRead(action) ?
        await deps.executeRead(deps.db, delegated.principal, action, payload,
          authorization) :
        await deps.executeAction(deps.db, delegated.principal, action,
          payload, deps.now(), authorization);
      if (isRead(action)) {
        await authorization.authorizeRead(deps.db, delegated.principal,
          action, typeof payload.organizerId === "string" ?
            payload.organizerId : null);
      }
      logNotReady(action, result);
      return result && typeof result === "object" && !Array.isArray(result) ?
        result as Record<string, unknown> : {result};
    },
  };
}

/** Serves POST /mcp for the Sales door. Returns false for any other path. */
export function handleMcp(req: DoorRequest, res: DoorResponse,
  deps: McpDeps): Promise<boolean> {
  return handleDoorMcp(req, res, {db: deps.db, now: deps.now,
    allowedHosts: deps.allowedHosts}, salesMcpDoor(deps));
}
