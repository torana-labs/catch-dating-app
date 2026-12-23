import {httpsCallable} from "firebase/functions";
import type {AdminDecideAssistantRequestCallablePayload} from
  "../../generated/contracts/adminDecideAssistantRequestCallablePayload";
import type {AdminDecideAssistantRequestCallableResponse} from
  "../../generated/contracts/adminDecideAssistantRequestCallableResponse";
import type {AdminListAssistantRequestsCallableResponse} from
  "../../generated/contracts/adminListAssistantRequestsCallableResponse";
import {loadAdminCallableValidators} from "../../generated/validators/adminCallableValidators";
import {dataMode} from "./dataMode";
import {functions} from "./firebaseFunctions";

/** One thing an assistant prepared, as its person reviews it. */
export type AssistantRequest = AdminListAssistantRequestsCallableResponse["approvals"][number];
export type AssistantRequestDecision = AdminDecideAssistantRequestCallablePayload;
export type AssistantRequestAnswer = AdminDecideAssistantRequestCallableResponse;

async function call<Request extends object, Response>(name: string, payload: Request): Promise<Response> {
  const {validateAdminCallableRequest, validateAdminCallableResponse} = await loadAdminCallableValidators(name);
  validateAdminCallableRequest(name, payload);
  const result = await httpsCallable<Request, Response>(functions, name)(payload);
  validateAdminCallableResponse(name, result.data);
  return result.data;
}

const hours = (count: number) => new Date(Date.now() + count * 3_600_000).toISOString();

export const sampleRequests = (): AssistantRequest[] => [
  {approvalId: `ap_${"a".repeat(24)}`, organizerId: null, agentName: "Example Assistant", commandId: "organizers.update",
    status: "pending", previewHash: "a".repeat(64), permission: "Correct records", guiPath: "/organizers",
    summary: {headline: "Correction to one organizer: Quayside Supper Club", lines: ["Description is now A supper club."]},
    rows: [{label: "Organizer", value: "sample-organizer-1"},
      {label: "Description", value: "A supper on the first Friday of each month, for up to 14 people."},
      {label: "Reason", value: "The page left out how often they meet."}],
    requestedAt: hours(-2), approveBy: hours(22)},
  {approvalId: `ap_${"b".repeat(24)}`, organizerId: null, agentName: "Example Assistant", commandId: "finance.manage-organizer-bills:remind",
    status: "pending", previewHash: "b".repeat(64), permission: "Bills", guiPath: "/money",
    summary: {headline: "Reminder about one bill", lines: []},
    rows: [{label: "Bill", value: "sample-bill-7"}, {label: "Expected revision", value: "3"}],
    requestedAt: hours(-5), approveBy: hours(19)},
];

let samples = sampleRequests();

export async function listAssistantRequests(): Promise<AssistantRequest[]> {
  if (dataMode() === "sample") return structuredClone(samples);
  return (await call<object, AdminListAssistantRequestsCallableResponse>("adminListAssistantRequests", {})).approvals;
}

export async function decideAssistantRequest(input: AssistantRequestDecision): Promise<AssistantRequestAnswer> {
  if (dataMode() !== "sample") return call("adminDecideAssistantRequest", input);
  const approval = samples.find((row) => row.approvalId === input.approvalId);
  if (!approval) throw new Error("This request isn't waiting for your approval any more.");
  samples = samples.filter((row) => row !== approval);
  const status = input.decision === "approve" ? "approved" : "declined";
  return {status, approval: {...approval, status}};
}
