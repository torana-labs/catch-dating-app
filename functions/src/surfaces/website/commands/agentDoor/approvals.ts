import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {
  answerWaiting, askForApproval as ask, decideApproval, viewOf, waitingApprovals,
  type ApprovalDoor, type ApprovalRequest, type ApprovalView,
  type DecisionResult,
} from "../../../../platform/agentAccess/approvals";
import {clientBlocked, type OAuthDeps} from
  "../../../../platform/agentAccess/oauth";
import {AGENT_COMMAND_TOOLS, type AgentCommandTool} from
  "../../../../platform/generated/agentCommandTools";
import {requireLiveOrganizer, type AccountOf} from "./access";
import {recordActivity} from "./activity";
import {AGENT_OAUTH_DOOR, agentSubject} from "./door";
import type {CommandHandler} from "./mcp";
import {agentScopeAllowed} from
  "../../../../platform/access/organizerPermissions";
import {AgentDoorRefusal} from "./refusal";

// What the organizer door adds to approvals (platform/agentAccess/
// approvals.ts). An agent may preview a command that reaches guests, and ask
// for it. The preview is the command's own, and what runs is the command's
// own handler with that preview's hash, so a guest list or an event that
// changed since stops it.

export {APPROVAL_HOURS, approvalsOf} from
  "../../../../platform/agentAccess/approvals";
export type {ApprovalView, DecisionResult};

/** The tool a request came from: its own command, or its approval's. */
const toolFor = (commandId: unknown): AgentCommandTool | undefined =>
  AGENT_COMMAND_TOOLS.find((tool) => tool.commandId === commandId ||
    tool.approval?.commandId === commandId);

/**
 * What asking for this tool's approval runs: the tool's own command when it
 * reaches guests, the command a person approves its draft with, or null when
 * nothing about it needs a person.
 */
export function approvalTool(tool: AgentCommandTool): AgentCommandTool | null {
  if (tool.effect !== "draft") return tool;
  return tool.approval ? {...tool, ...tool.approval} : null;
}

/** The scope a request needs, by the command it asks for. */
const scopeOf = (commandId: string): string => toolFor(commandId)?.scope ?? "";

/**
 * What the agent that asked may still do: the scopes on the one refresh token
 * that still works, as in connections.ts. None once it is disconnected or
 * its app is blocked.
 */
async function scopesHeld(deps: OAuthDeps, connectionId: string):
  Promise<ReadonlySet<string>> {
  const live = await deps.db.collection(AGENT_OAUTH_DOOR.collections.grants)
    .where("familyId", "==", connectionId).where("kind", "==", "refresh")
    .where("revoked", "==", false).where("used", "==", false).limit(10).get();
  const grant = live.docs.map((doc) => doc.data()).find((data) =>
    data.expiresAt instanceof Timestamp &&
    data.expiresAt.toMillis() > deps.now().getTime());
  if (!grant || await clientBlocked(deps, AGENT_OAUTH_DOOR,
    grant.oauthClientId)) return new Set();
  return new Set((agentSubject(grant)?.scope ?? "").split(" "));
}

const APPROVE_PLAN = "event.approve-plan";

/** The event whose plan a request would approve, whole, on its own page. */
export const plannedEvent = (data: Record<string, unknown>):
  string | undefined => {
  const eventId = (data.input as Record<string, unknown> | undefined)?.eventId;
  return data.commandId === APPROVE_PLAN && typeof eventId === "string" ?
    eventId : undefined;
};

export const ORGANIZER_APPROVALS: ApprovalDoor = {
  oauth: AGENT_OAUTH_DOOR,
  forOrganizers: true,
  permissionOf: scopeOf,
  permissionsHeld: scopesHeld,
  eventOf: plannedEvent,
  record: (deps, data, outcome) => recordActivity(deps, {
    connectionId: String(data.connectionId),
    organizerId: String(data.organizerId), memberUid: String(data.memberUid),
    action: String(data.commandId), scope: scopeOf(String(data.commandId)),
    outcome, people: 0, files: 0}),
};

/** Stores what the agent asked for, or refreshes the request that waits. */
export const askForApproval = (deps: OAuthDeps, request: ApprovalRequest) =>
  ask(deps, ORGANIZER_APPROVALS, request,
    (message) => new AgentDoorRefusal(message));

/** Requests waiting for this person, across the organizers they manage. */
export async function listAgentApprovals(deps: OAuthDeps, uid: string):
  Promise<{approvals: ApprovalView[]}> {
  const waiting = await waitingApprovals(deps, ORGANIZER_APPROVALS, uid);
  return {approvals: waiting.map((data) => viewOf(data, deps.now(), ORGANIZER_APPROVALS))};
}

/** The person approved this event's plan on its own page. */
export const answerPlanRequests = (deps: OAuthDeps, uid: string,
  {organizerId, eventId}: {organizerId: string; eventId: string}) =>
  answerWaiting(deps, ORGANIZER_APPROVALS, uid, (data) =>
    data.organizerId === organizerId && plannedEvent(data) === eventId);

export interface DecideDeps extends OAuthDeps {
  accountOf: AccountOf;
  handlers: Readonly<Record<string, CommandHandler>>;
}

/**
 * The person's answer. `request` is their own signed-in call, and the
 * command runs as them.
 */
export function decideAgentApproval(deps: DecideDeps,
  request: CallableRequest<unknown>, uid: string, input: {approvalId: string;
    decision: "approve" | "decline"; previewHash: string;
    surface: "website" | "catch_host"}): Promise<DecisionResult> {
  return decideApproval(deps, ORGANIZER_APPROVALS, uid, input, {
    mayApprove: async (data) => {
      try {
        const organizer = await requireLiveOrganizer(deps.db,
          String(data.organizerId), uid);
        // What an agent asked for goes when it may no longer ask for it.
        const tool = toolFor(data.commandId);
        if (tool && ![tool.scope, ...tool.alsoNeeds].every((scope) =>
          agentScopeAllowed(organizer, uid, scope))) return false;
      } catch (error) {
        if (error instanceof AgentDoorRefusal) return false;
        throw error;
      }
      return !(await deps.accountOf(uid)).disabled;
    },
    command: async (data, call) => {
      const tool = toolFor(data.commandId);
      const runs = tool && approvalTool(tool);
      const handler = runs && deps.handlers[runs.callable];
      if (!handler) throw new Error(`No handler for ${data.commandId}.`);
      return await handler({...request, data: {mode: call.mode,
        idempotencyKey: data.approvalId, surface: input.surface,
        input: data.input, ...(call.mode === "apply" ? {confirm: {
          commandId: data.commandId, previewHash: call.previewHash}} : {}),
      }} as CallableRequest<unknown>) as {status: string};
    },
  });
}
