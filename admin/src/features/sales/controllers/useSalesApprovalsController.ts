import {useMutation, useQuery, useQueryClient} from "@tanstack/react-query";
import {useCallback, useRef} from "react";
import {useAdminPendingOperationGuard} from "../../../shared/pendingOperation";
import {listSalesApprovals, reviewSalesApproval, type SalesApproval, type SalesApprovalDecision} from "../api/salesApprovalsRepository";
import {salesErrorMessage} from "../model/salesLabels";

const approvalsKey = ["sales", "approvals"] as const;

/** The messages waiting for approval, shared by the Sales tabs, Today and Messages. */
export function useSalesApprovals({enabled}: {enabled: boolean}) {
  return useQuery({queryKey: approvalsKey, queryFn: listSalesApprovals, enabled});
}

type Decision = SalesApprovalDecision extends infer Each ?
  Each extends unknown ? Omit<Each, "requestId" | "draftId" | "expectedContentHash"> : never : never;

/**
 * Sales → Messages: the messages waiting for approval, oldest first, and one
 * decision at a time on the exact words on screen. Deciding opens the next
 * one, so a person can work through the queue in one sitting.
 */
export function useSalesApprovalsController({selectedDraftId, onSelect, onError, onNotice}: {
  selectedDraftId: string | null;
  onSelect: (draftId: string | null) => void;
  onError: (message: string | null) => void;
  onNotice: (message: string | null) => void;
}) {
  const queryClient = useQueryClient();
  const {beginOperation, endOperation} = useAdminPendingOperationGuard();
  const pendingRequestIds = useRef(new Map<string, string>());
  const approvals = useSalesApprovals({enabled: true});
  const review = useMutation({mutationFn: reviewSalesApproval});
  const rows = approvals.data?.approvals ?? [];
  const index = rows.findIndex((row) => row.draftId === selectedDraftId);
  const next = index < 0 ? null : rows[index + 1] ?? (rows.length > 1 ? rows[0] ?? null : null);

  const decide = useCallback(async (card: SalesApproval, decision: Decision, notice: string, after: string | null) => {
    const token = beginOperation();
    if (!token) return false;
    // A failed attempt may have been saved, so the same decision keeps its request ID.
    const material = JSON.stringify({draftId: card.draftId, expectedContentHash: card.contentHash, ...decision});
    const requestId = pendingRequestIds.current.get(material) ?? crypto.randomUUID();
    pendingRequestIds.current.set(material, requestId);
    onError(null);
    let saved = false;
    try {
      await review.mutateAsync({requestId, draftId: card.draftId, expectedContentHash: card.contentHash, ...decision} as SalesApprovalDecision);
      pendingRequestIds.current.delete(material);
      saved = true;
      onNotice(notice);
      onSelect(after);
    } catch (error) {
      onError(salesErrorMessage(error));
    }
    // A refused decision usually means the message changed, so show what is there now either way.
    try {
      await queryClient.invalidateQueries({queryKey: ["sales"]});
    } finally {
      endOperation(token);
    }
    return saved;
  }, [beginOperation, endOperation, onError, onNotice, onSelect, queryClient, review]);

  return {
    approvals, rows, next,
    waiting: approvals.data?.waiting ?? 0,
    moreWaiting: approvals.data?.moreWaiting ?? false,
    selected: rows[index] ?? null,
    position: index >= 0 ? {index: index + 1, of: rows.length, previous: rows[index - 1]?.draftId ?? null, next: rows[index + 1]?.draftId ?? null} : null,
    /** Lets this exact message out, to the recipient on screen. */
    approve: (card: SalesApproval) => decide(card, {factualValidity: "verified", tone: "approved",
      channelReadiness: "manual_copy_only", recipient: card.recipient}, `Approved for ${card.organizerName}.`, next?.draftId ?? null),
    /** Sends it back with a reason whoever wrote it can read. */
    reject: (card: SalesApproval, reason: string) => decide(card, {decision: "reject", reason},
      `Sent back. ${card.organizerName} won't get this message.`, next?.draftId ?? null),
    /** Keeps the reviewer's words. The message still needs approving after this. */
    edit: (card: SalesApproval, words: {subject: string | null; text: string}) => decide(card, {decision: "edit", text: words.text,
      ...(card.channel === "email" ? {subject: words.subject} : {})}, "Saved. Read it once more, then approve it.", card.draftId),
    isSaving: review.isPending,
  };
}

export type SalesApprovalsController = ReturnType<typeof useSalesApprovalsController>;
