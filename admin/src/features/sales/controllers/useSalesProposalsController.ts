import {useMutation, useQuery, useQueryClient} from "@tanstack/react-query";
import {useCallback, useRef} from "react";
import {useAdminPendingOperationGuard} from "../../../shared/pendingOperation";
import {listSalesProposals, reviewSalesProposal, type SalesProposal, type SalesProposalDecision} from "../api/salesProposalsRepository";
import {salesErrorMessage} from "../model/salesLabels";

const proposalsKey = ["sales", "proposals"] as const;

/** The first messages waiting for a decision, shared by the Sales tabs, Today and Messages. */
export function useSalesProposals({enabled}: {enabled: boolean}) {
  return useQuery({queryKey: proposalsKey, queryFn: listSalesProposals, enabled});
}

type Decision = SalesProposalDecision extends infer Each ?
  Each extends unknown ? Omit<Each, "requestId" | "proposalId" | "expectedContentHash"> : never : never;

/**
 * Sales → Messages: new hosts, each with its first message and everything
 * behind it, decided once. Deciding opens the next one.
 */
export function useSalesProposalsController({canDecide, selectedId, onSelect, onError, onNotice}: {
  /** Approving accepts evidence and wording, which only the Owner does. */
  canDecide: boolean;
  selectedId: string | null;
  onSelect: (proposalId: string | null) => void;
  onError: (message: string | null) => void;
  onNotice: (message: string | null) => void;
}) {
  const queryClient = useQueryClient();
  const {beginOperation, endOperation} = useAdminPendingOperationGuard();
  const pendingRequestIds = useRef(new Map<string, string>());
  const proposals = useSalesProposals({enabled: true});
  const review = useMutation({mutationFn: reviewSalesProposal});
  const rows = proposals.data?.proposals ?? [];
  const index = rows.findIndex((row) => row.proposalId === selectedId);
  const next = index < 0 ? null : rows[index + 1] ?? (rows.length > 1 ? rows[0] ?? null : null);

  const decide = useCallback(async (card: SalesProposal, decision: Decision, notice: string, after: string | null) => {
    const token = beginOperation();
    if (!token) return false;
    // A failed attempt may have been saved, so the same decision keeps its request ID.
    const material = JSON.stringify({proposalId: card.proposalId, expectedContentHash: card.contentHash, ...decision});
    const requestId = pendingRequestIds.current.get(material) ?? crypto.randomUUID();
    pendingRequestIds.current.set(material, requestId);
    onError(null);
    let saved = false;
    try {
      await review.mutateAsync({requestId, proposalId: card.proposalId, expectedContentHash: card.contentHash, ...decision} as SalesProposalDecision);
      pendingRequestIds.current.delete(material);
      saved = true;
      onNotice(notice);
      onSelect(after);
    } catch (error) {
      onError(salesErrorMessage(error));
    }
    // A refused decision usually means something changed, so show what is there now either way.
    try {
      await queryClient.invalidateQueries({queryKey: ["sales"]});
    } finally {
      endOperation(token);
    }
    return saved;
  }, [beginOperation, endOperation, onError, onNotice, onSelect, queryClient, review]);

  return {
    proposals, rows, next, canDecide,
    waiting: proposals.data?.waiting ?? 0,
    moreWaiting: (proposals.data?.waiting ?? 0) > rows.length || (proposals.data?.moreWaiting ?? false),
    selected: rows[index] ?? null,
    position: index >= 0 ? {index: index + 1, of: rows.length, previous: rows[index - 1]?.proposalId ?? null, next: rows[index + 1]?.proposalId ?? null} : null,
    /** Accepts the evidence and lets these exact words out, to the recipient on screen. */
    approve: (card: SalesProposal) => decide(card, {decision: "approve", recipient: card.recipient},
      `Approved. ${card.organizerName}'s message is ready to send.`, next?.proposalId ?? null),
    /** Sends it back with a reason whoever prepared it can read. */
    reject: (card: SalesProposal, reason: string) => decide(card, {decision: "reject", reason},
      `Sent back. ${card.organizerName} won't get this message.`, next?.proposalId ?? null),
    /** Keeps the reviewer's opening line. The message still needs approving after this. */
    edit: (card: SalesProposal, observation: string) => decide(card, {decision: "edit", observation},
      "Saved. Read it once more, then approve it.", card.proposalId),
    isSaving: review.isPending,
  };
}

export type SalesProposalsController = ReturnType<typeof useSalesProposalsController>;
