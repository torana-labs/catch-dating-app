import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import {
  AGENT_APPROVALS, askForApproval as ask, decideApproval, viewOf,
  waitingApprovals, type ApprovalDoor, type ApprovalRequest, type ApprovalView,
  type DecisionResult,
} from "../../platform/agentAccess/approvals";
import {recordDoorActivity} from "../../platform/agentAccess/activity";
import {adminRolesFromToken} from "../../platform/adminAuth";
import {GatewayError} from "../../salesAssistant/failures";
import {SALES_OAUTH_DOOR} from "../../salesAssistant/oauth";
import {
  ADMIN_AGENT_PERMISSIONS, type AdminAgentTool,
} from "../../shared/generated/adminActionCatalog";
import {previewTool, rowsOf, type RequestRow} from "./preview";
import {payloadFor, runTool, type Callables, type Data} from "./run";
import {staffAgent, TOOLS_BY_ID, type GetStaffAccount} from "./staff";

// What the staff door adds to approvals (platform/agentAccess/approvals.ts).
// The agent asks, and the staff member it acts for answers in Admin. What
// runs is the same callable the Admin screen uses, called by that person
// with their own sign-in.

export interface AdminApprovalDeps {
  db: FirebaseFirestore.Firestore;
  now(): Date;
  getUser: GetStaffAccount;
  callables: Callables;
}

const toolOf = (commandId: unknown): AdminAgentTool | undefined =>
  TOOLS_BY_ID.get(String(commandId));

const permissionOf = (commandId: string): string =>
  toolOf(commandId)?.permission ?? "";

function approvalDoor(getUser: GetStaffAccount): ApprovalDoor {
  return {
    oauth: SALES_OAUTH_DOOR,
    forOrganizers: false,
    permissionOf,
    permissionsHeld: async ({db, now}, connectionId) =>
      (await staffAgent({db, now, getUser}, connectionId))?.permissions ??
        new Set(),
    record: (deps, data, outcome) =>
      recordDoorActivity(deps, SALES_OAUTH_DOOR, {
        connectionId: String(data.connectionId), organizerId: null,
        memberUid: String(data.memberUid), action: String(data.commandId),
        scope: permissionOf(String(data.commandId)), outcome,
        people: 0, files: 0}),
  };
}

export const askForApproval = (deps: AdminApprovalDeps,
  request: ApprovalRequest) => ask(deps, approvalDoor(deps.getUser), request,
  (message) => new GatewayError(429, message, "too_many_requests",
    "Ask the person to answer the requests that wait in Admin."));

/** A request as the person reviews it: the summary and every field sent. */
export interface AdminApprovalView extends ApprovalView {
  permission: string;
  /** Where the same change is made by hand. */
  guiPath: string;
  rows: RequestRow[];
}

const ROWS = 200;

function adminView(view: ApprovalView, input: unknown): AdminApprovalView {
  const tool = toolOf(view.commandId);
  return {...view, guiPath: tool?.guiPath ?? "/",
    permission: ADMIN_AGENT_PERMISSIONS.find((permission) =>
      permission.id === tool?.permission)?.title ?? "",
    rows: rowsOf(input).slice(0, ROWS)};
}

/** Agent requests that wait for this staff member. */
export async function listAdminApprovals(deps: AdminApprovalDeps,
  uid: string): Promise<{approvals: AdminApprovalView[]}> {
  const waiting = await waitingApprovals(deps, approvalDoor(deps.getUser), uid);
  return {approvals: waiting.map((data) =>
    adminView(viewOf(data, deps.now()), data.input))};
}

/** An organizer's public name, for a request's headline. */
export const organizerNameIn = (db: FirebaseFirestore.Firestore) =>
  async (organizerId: string): Promise<string | null> => {
    if (!organizerId || organizerId.includes("/")) return null;
    const name = (await db.collection("organizers").doc(organizerId).get())
      .data()?.name;
    return typeof name === "string" && name ? name : null;
  };

export type AdminDecision = {status: DecisionResult["status"];
  approval: AdminApprovalView};

/** The person's answer. `request` is their own signed-in Admin call. */
export async function decideAdminApproval(deps: AdminApprovalDeps,
  request: CallableRequest<unknown>, uid: string, input: {approvalId: string;
    decision: "approve" | "decline"; previewHash: string}):
  Promise<AdminDecision> {
  const result = await decideApproval(deps, approvalDoor(deps.getUser), uid,
    input, {
      mayApprove: async (data) => {
        const roles = adminRolesFromToken(request.auth?.token);
        return toolOf(data.commandId)?.roles.some((role) =>
          (roles as string[]).includes(role)) ?? false;
      },
      command: async (data, call) => {
        const tool = toolOf(data.commandId);
        if (!tool) throw new Error(`No tool for ${data.commandId}.`);
        const payload = payloadFor(tool, data.input as Data);
        // The record as it is now, so an older request never overwrites it.
        const fresh = await previewTool(deps.callables, tool, request, payload,
          organizerNameIn(deps.db));
        if (call.mode === "preview") return {status: "previewed", ...fresh};
        if (fresh.previewHash !== call.previewHash) {
          throw new HttpsError("failed-precondition",
            "This changed since the assistant asked.",
            {reason: "changed_since_preview"});
        }
        await runTool(deps.callables, tool, request, payload);
        return {status: "applied",
          summary: {headline: `Done: ${fresh.summary.headline}`.slice(0, 200),
            lines: []}};
      },
    });
  const stored = (await deps.db.collection(AGENT_APPROVALS)
    .doc(input.approvalId).get()).data();
  return {status: result.status,
    approval: adminView(result.approval, stored?.input ?? {})};
}
