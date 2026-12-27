import {HttpsError} from "firebase-functions/v2/https";
import {approvalsOf} from "../../../platform/agentAccess/approvals";
import {
  recordDoorActivity, type ActivityOutcome,
} from "../../../platform/agentAccess/activity";
import type {McpSession, McpTool} from "../../../platform/agentAccess/mcp";
import {GatewayError} from "../../../domain/sales/salesAssistant/failures";
import {SALES_OAUTH_DOOR} from "../../../domain/sales/salesAssistant/oauth";
import {BRAND} from "../../../platform/generated/brand";
import type {AdminAgentTool} from "../../../platform/generated/adminActionCatalog";
import {
  askForApproval, nameIn, type AdminApprovalDeps,
} from "./approvals";
import {previewTool} from "./preview";
import {assertNoNumberSearch, redactContacts} from
  "../../../domain/sales/salesAssistant/redact";
import {
  agentError, agentRequest, fieldChoice, payloadFor, runTool, type Data,
} from "./run";
import {staffAgent, toolsOf, type StaffAgent} from "./staff";

// The Admin console's actions as agent tools (README.md). A look answers
// with contact details taken out. A do saves a private staff record. An ask
// changes nothing: it leaves a request for the staff member the agent acts
// for, who answers it in Admin.

export const APPROVALS_STATUS = "approvals_status";

export interface AdminSessionDeps extends AdminApprovalDeps {
  /** Counts the call against the delegation's limits, or refuses it. */
  charge(): Promise<void>;
  /** The app that asked, for the name shown on its requests. */
  oauthClientId: string;
}

/** Where the person answers what an agent asked for. */
export const approveUrl = (approvalId: string): string =>
  `${BRAND.web.adminOrigin}/requests/${encodeURIComponent(approvalId)}`;

const NOTE: Record<AdminAgentTool["rule"], string> = {
  look: "",
  do: " This saves at once, on a record only staff see.",
  ask: " This changes nothing by itself: it asks the person you act for, " +
    "and returns an approveUrl to give them.",
};

function toolFor(tool: AdminAgentTool): McpTool {
  const read = tool.rule === "look";
  return {name: tool.name, title: tool.title,
    description: `${tool.summary}${NOTE[tool.rule]}${
      tool.oneOf ? ` ${fieldChoice(tool.oneOf)}` : ""}`,
    inputSchema: tool.inputSchema,
    annotations: {readOnlyHint: read, destructiveHint: false,
      idempotentHint: read, openWorldHint: false}};
}

const STATUS_TOOL: McpTool = {
  name: APPROVALS_STATUS, title: "See what was approved",
  description: "Lists your newest requests and whether each one is " +
    "waiting, approved, declined or expired.",
  inputSchema: {type: "object", additionalProperties: false, properties: {}},
  annotations: {readOnlyHint: true, destructiveHint: false,
    idempotentHint: true, openWorldHint: false},
};

/** One assistant account's Admin tools, re-checked on every call. */
export function adminSession(deps: AdminSessionDeps, clientId: string):
  McpSession {
  const agent = async (): Promise<StaffAgent> => {
    const live = await staffAgent(deps, clientId);
    if (!live) {
      throw new GatewayError(403, "This assistant's access has ended.",
        "access_ended", "Ask the Admin Owner to renew it at Settings → " +
        "Assistants.");
    }
    return live;
  };
  const asks = (tools: AdminAgentTool[]) =>
    tools.some((tool) => tool.rule === "ask");

  const ask = async (tool: AdminAgentTool, input: Data, payload: Data,
    caller: StaffAgent): Promise<Data> => {
    const preview = await previewTool(deps, tool,
      agentRequest(caller.person, clientId), payload, nameIn(deps));
    const {view} = await askForApproval(deps, {connectionId: clientId,
      oauthClientId: deps.oauthClientId, organizerId: null,
      memberUid: caller.person.uid, commandId: tool.id, input, ...preview},
    tool, payload);
    return {approvalId: view.approvalId, status: view.status,
      summary: redactContacts(view.summary), approveBy: view.approveBy,
      approveUrl: approveUrl(view.approvalId),
      nextStep: "Give the person approveUrl. Nothing changes until they " +
        `approve it there. ${APPROVALS_STATUS} says what they decided.`};
  };

  const run = async (tool: AdminAgentTool, input: Data, caller: StaffAgent):
    Promise<{result: Data; outcome: ActivityOutcome}> => {
    if (tool.permission === "people.search") assertNoNumberSearch(input);
    const payload = payloadFor(tool, input);
    if (tool.rule === "ask") {
      return {result: await ask(tool, input, payload, caller),
        outcome: "asked"};
    }
    const answer = await runTool(deps.callables, tool,
      agentRequest(caller.person, clientId), payload);
    return {result: redactContacts(answer) as Data,
      outcome: tool.rule === "do" ? "saved" : "done"};
  };

  return {
    listTools: async () => {
      const tools = toolsOf(await agent());
      return [...tools.map(toolFor), ...(asks(tools) ? [STATUS_TOOL] : [])];
    },
    callTool: async (name, args) => {
      const caller = await agent();
      const tools = toolsOf(caller);
      if (name === APPROVALS_STATUS && asks(tools)) {
        await deps.charge();
        return {approvals: redactContacts(
          await approvalsOf(deps, clientId)) as Data[]};
      }
      const tool = tools.find((candidate) => candidate.name === name);
      if (!tool) return null;
      // First, so a refused agent that keeps calling can't fill the log.
      await deps.charge();
      let outcome: ActivityOutcome = "failed";
      let result: Data = {};
      let failure: unknown;
      try {
        ({result, outcome} = await run(tool, args, caller));
      } catch (error) {
        failure = error;
        if (error instanceof GatewayError || error instanceof HttpsError) {
          outcome = "refused";
        }
      }
      // Before the answer leaves: a call that can't be logged isn't answered.
      await recordDoorActivity(deps, SALES_OAUTH_DOOR, {
        connectionId: clientId, organizerId: null,
        memberUid: caller.person.uid, action: tool.id, scope: tool.permission,
        outcome, people: 0, files: 0});
      if (failure) throw agentError(failure);
      return result;
    },
  };
}
