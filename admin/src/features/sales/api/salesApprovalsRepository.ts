import {httpsCallable} from "../../../shared/api/httpsCallable";
import {loadAdminCallableValidators} from "../../../generated/validators/adminCallableValidators";
import {dataMode} from "../../../shared/api/dataMode";
import {functions} from "../../../shared/api/firebaseFunctions";
import type {SalesLinkNotice} from "../model/salesIntelligenceTypes";

async function call<Request, Response>(name: string, payload: Request): Promise<Response> {
  const {validateAdminCallableRequest, validateAdminCallableResponse} = await loadAdminCallableValidators(name);
  validateAdminCallableRequest(name, payload);
  const {data} = await httpsCallable<Request, Response>(functions, name)(payload);
  validateAdminCallableResponse(name, data);
  return data;
}

/** One message waiting for approval, as it would go out. */
export interface SalesApproval {
  draftId: string;
  organizerId: string;
  organizerName: string;
  contactName: string | null;
  channel: "instagram_dm" | "email";
  /** The organizer's public handle, or the person's email address. */
  recipient: string | null;
  subject: string | null;
  /** The words a reviewer can change. */
  text: string;
  /** The whole message as it will be sent, link included. */
  sendText: string;
  /** The tracked link in it, or null. Absent from a server that doesn't report links yet. */
  link?: string | null;
  linkNotice?: SalesLinkNotice | null;
  contentHash: string;
  edited: boolean;
  purpose: "first_message" | "follow_up";
  evidence: Array<{claim: string; sources: Array<{sourceRef: string; observedAt: string; excerpt: string | null}>}>;
  /** Why approving would be refused now, because something it rests on changed. */
  problem: string | null;
  createdAt: string;
}

/** The oldest messages waiting for approval, and how many wait in all. */
export interface SalesApprovals {
  approvals: SalesApproval[];
  waiting: number;
  moreWaiting: boolean;
}

/** One decision, bound to the exact words the reviewer read. */
export type SalesApprovalDecision = {requestId: string; draftId: string; expectedContentHash: string} & (
  {factualValidity: "verified"; tone: "approved"; channelReadiness: "manual_copy_only"; recipient: string | null} |
  {decision: "reject"; reason: string} | {decision: "edit"; subject?: string | null; text: string});

let sampleApprovals: SalesApproval[] = ([
  ["sample-draft-1", "Quayside Supper Club", "quayside.supper", "Kavya Rao", "You host a supper on the first Friday of each month.",
    "Would a page that takes bookings and keeps a waitlist help with the next one?"],
  ["sample-draft-2", "Northside Walks", "northside.walks", null, "You run guided walks most Sundays.",
    "Would it help to know who's coming before each walk?"],
  ["sample-draft-3", "The Saffron Table", "saffron.table", "Dev Malhotra", "Your last dinner had a waitlist.",
    "Would you like to see how others handle theirs?"],
] as const).map(([draftId, organizerName, recipient, contactName, claim, question], index): SalesApproval => {
  const text = `${claim}\n\n${question}`;
  return {draftId, organizerId: `sample-host-${index + 1}`, organizerName, contactName, channel: "instagram_dm", recipient,
    subject: null, text, sendText: text, link: null, linkNotice: null, contentHash: String(index + 1).repeat(64), edited: false, purpose: "first_message",
    evidence: [{claim, sources: [{sourceRef: `https://example.com/${draftId}`, observedAt: "2026-12-18T09:00:00.000Z", excerpt: claim}]}],
    problem: index === 2 ? "The evidence for this message is out of date. Draft it again." : null, createdAt: "2026-12-20T09:00:00.000Z"};
});

export async function listSalesApprovals(): Promise<SalesApprovals> {
  if (dataMode() === "sample") return {approvals: structuredClone(sampleApprovals), waiting: sampleApprovals.length, moreWaiting: false};
  const result = await call<object, Partial<SalesApprovals>>("adminListSalesOutreachDrafts", {});
  return {approvals: result.approvals ?? [], waiting: result.waiting ?? 0, moreWaiting: result.moreWaiting ?? false};
}

export async function reviewSalesApproval(input: SalesApprovalDecision): Promise<void> {
  if (dataMode() !== "sample") {
    await call("adminReviewSalesOutreachDraft", input);
    return;
  }
  sampleApprovals = "decision" in input && input.decision === "edit" ? sampleApprovals.map((row) => row.draftId === input.draftId ?
    {...row, text: input.text, sendText: input.text, edited: true, contentHash: crypto.randomUUID().replace(/-/gu, "").repeat(2)} : row) :
    sampleApprovals.filter((row) => row.draftId !== input.draftId);
}
