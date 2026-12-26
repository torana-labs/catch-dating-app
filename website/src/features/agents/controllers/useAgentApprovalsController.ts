import {useMutation, useQuery, useQueryClient} from "@tanstack/react-query";
import {useRef, useState} from "react";
import {decideAgentApproval, listAgentApprovals, type ListAgentApprovalsCallableResponse} from "../../../shared/firebase/firebase";
import {connectedAgentsCopy as copy} from "../../../content/agents";
import {approvalProblem, linkedApprovalId, type AgentApproval} from "../model/agentsModel";

export interface AgentApprovalsController {
  /** Everything the member's own agents ask them, newest first. */
  approvals: readonly AgentApproval[];
  listFailed: boolean;
  decide: (approval: AgentApproval, decision: "approve" | "decline") => void;
  deciding: {approvalId: string; decision: "approve" | "decline"} | null;
  /** How the last answer ended: the words to show, and whether it worked. */
  outcome: {ok: boolean; lines: readonly string[]} | null;
}

function linkedId(): string | null {
  return typeof window === "undefined" ? null : linkedApprovalId(window.location.search);
}

/** What the signed-in member's agents ask them to approve, and answering it. */
export function useAgentApprovalsController(uid: string | null): AgentApprovalsController {
  const queryClient = useQueryClient();
  const [linked, setLinked] = useState<string | null>(linkedId);
  const [outcome, setOutcome] = useState<AgentApprovalsController["outcome"]>(null);
  const sending = useRef(false);
  const queryKey = ["host-agent-approvals", uid];
  const list = useQuery({queryKey, enabled: Boolean(uid), retry: false, gcTime: 0, queryFn: listAgentApprovals});
  const approvals = list.data?.approvals ?? [];
  const change = (update: (current: AgentApproval[]) => AgentApproval[]) =>
    queryClient.setQueryData<ListAgentApprovalsCallableResponse>(queryKey, (current) =>
      current && {approvals: update(current.approvals)});

  const answer = useMutation({retry: false, gcTime: 0,
    mutationFn: ({approval, decision}: {approval: AgentApproval; decision: "approve" | "decline"}) =>
      decideAgentApproval({approvalId: approval.approvalId, decision, previewHash: approval.previewHash}),
    onMutate: () => queryClient.cancelQueries({queryKey}),
    onSuccess: ({status, approval}) => {
      if (status === "changed") {
        change((current) => current.map((item) => item.approvalId === approval.approvalId ? approval : item));
        setOutcome({ok: false, lines: [copy.approvals.changed]});
        return;
      }
      change((current) => current.filter((item) => item.approvalId !== approval.approvalId));
      setOutcome({ok: true, lines: status === "declined" ? [copy.approvals.declined] :
        [approval.summary.headline, ...approval.summary.lines]});
    },
    onError: (error, {approval}) => {
      const {gone, message} = approvalProblem(error);
      if (gone) change((current) => current.filter((item) => item.approvalId !== approval.approvalId));
      setOutcome({ok: false, lines: [message]});
    },
    onSettled: () => {
      sending.current = false;
    },
  });

  // A link to a request that is over says so, until something else happens.
  const linkIsOver = linked !== null && list.data !== undefined && !approvals.some((item) => item.approvalId === linked);
  return {
    approvals,
    listFailed: list.isError && !list.data,
    decide: (approval, decision) => {
      if (sending.current) return;
      sending.current = true;
      setLinked(null);
      setOutcome(null);
      answer.mutate({approval, decision});
    },
    deciding: answer.isPending ? {approvalId: answer.variables.approval.approvalId, decision: answer.variables.decision} : null,
    outcome: outcome ?? (linkIsOver ? {ok: false, lines: [copy.approvals.gone]} : null),
  };
}
