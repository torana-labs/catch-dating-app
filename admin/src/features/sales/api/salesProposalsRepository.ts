import {httpsCallable} from "../../../shared/api/httpsCallable";
import {loadAdminCallableValidators} from "../../../generated/validators/adminCallableValidators";
import {dataMode} from "../../../shared/api/dataMode";
import {functions} from "../../../shared/api/firebaseFunctions";
import type {SalesEvidence} from "../model/salesTypes";

async function call<Request, Response>(name: string, payload: Request): Promise<Response> {
  const {validateAdminCallableRequest, validateAdminCallableResponse} = await loadAdminCallableValidators(name);
  validateAdminCallableRequest(name, payload);
  const {data} = await httpsCallable<Request, Response>(functions, name)(payload);
  validateAdminCallableResponse(name, data);
  return data;
}

/** One host's first message with everything behind it, decided at once. */
export interface SalesProposal {
  proposalId: string;
  organizerId: string;
  organizerName: string;
  city: string | null;
  /** The Instagram handle the message goes to. */
  recipient: string | null;
  /** The handle is new, and approving saves it on the host. */
  addsHandle: boolean;
  /** The saved handle that approving replaces with the recipient; absent until the backend that sends it deploys. */
  replacesHandle?: string | null;
  person: {name: string; role: string; isNew: boolean};
  /** The opening line, the part a reviewer can change. */
  observation: string;
  /** The whole message as it goes out. */
  text: string;
  contentHash: string;
  evidence: Array<{claimKey: SalesEvidence["claimKey"]; signalId: string | null; sourceRef: string; observedAt: string;
    confidence: "high" | "medium" | "low"; excerpt: string | null; inferred: boolean;
    /** The opening line rests on it. */
    supports: boolean;
    accepted: boolean}>;
  /** Why approving would be refused now. */
  problems: string[];
  /** An approval began and stopped partway. */
  started: boolean;
  createdAt: string;
}

export interface SalesProposals {
  proposals: SalesProposal[];
  waiting: number;
  moreWaiting: boolean;
}

/** One decision, bound to the exact words the reviewer read. */
export type SalesProposalDecision = {requestId: string; proposalId: string; expectedContentHash: string} & (
  {decision: "approve"; recipient: string | null} | {decision: "reject"; reason: string} | {decision: "edit"; observation: string});

let sampleProposals: SalesProposal[] = ([
  ["proposal-sample-1", "Lantern Board Games", "lantern.boardgames", "Asha Menon", "Your Tuesday game nights have filled up three weeks in a row."],
  ["proposal-sample-2", "Harbor Sketch Club", "harbor.sketch", null, "You meet to draw by the water on the first Saturday of each month."],
] as const).map(([proposalId, organizerName, recipient, person, observation], index): SalesProposal => ({
  proposalId, organizerId: `sample-host-${index + 4}`, organizerName, city: "Mumbai", recipient, addsHandle: index === 0,
  replacesHandle: index === 1 ? "harbor.old" : null,
  person: {name: person ?? `${organizerName} team`, role: person ? "Founder" : "Team account", isNew: true}, observation,
  text: `${observation}\n\nOur page takes bookings and keeps the waitlist for you.\n\nWould it help with the next one?`,
  contentHash: String(index + 7).repeat(64), problems: [], started: false, createdAt: "2026-12-21T09:00:00.000Z",
  evidence: [
    {claimKey: "recurrence", signalId: null, sourceRef: `https://example.com/${proposalId}/events`, observedAt: "2026-12-20T09:00:00.000Z",
      confidence: "high", excerpt: observation, inferred: false, supports: true, accepted: false},
    {claimKey: "identity", signalId: null, sourceRef: `https://example.com/${proposalId}`, observedAt: "2026-12-20T09:00:00.000Z",
      confidence: "high", excerpt: `${organizerName}, Mumbai`, inferred: false, supports: false, accepted: false},
  ]}));

export async function listSalesProposals(): Promise<SalesProposals> {
  if (dataMode() === "sample") return {proposals: structuredClone(sampleProposals), waiting: sampleProposals.length, moreWaiting: false};
  return call<object, SalesProposals>("adminListSalesOutreachProposals", {});
}

export async function reviewSalesProposal(input: SalesProposalDecision): Promise<void> {
  if (dataMode() !== "sample") {
    await call("adminReviewSalesOutreachProposal", input);
    return;
  }
  sampleProposals = input.decision === "edit" ? sampleProposals.map((row) => row.proposalId === input.proposalId ?
    {...row, observation: input.observation, text: row.text.replace(row.observation, () => input.observation),
      contentHash: crypto.randomUUID().replace(/-/gu, "").repeat(2)} : row) :
    sampleProposals.filter((row) => row.proposalId !== input.proposalId);
}
