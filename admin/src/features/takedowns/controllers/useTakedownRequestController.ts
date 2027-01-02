import {useMutation, useQuery, useQueryClient} from "@tanstack/react-query";
import {useState} from "react";
import {errorText} from "../../../shared/errors/errorText";
import {useAdminPendingOperationGuard} from "../../../shared/pendingOperation";
import {
  getTakedownRequest,
  updateTakedownRequest,
  type TakedownDeclineReason,
  type TakedownInfoTemplate,
  type TakedownOutcome,
  type TakedownStep,
} from "../api/takedownRepository";
import {takedownStepNotices} from "../model/takedownLabels";

const caseIdPattern = /^TD-[0-9]{4,6}$/u;

/**
 * One listing request in the Admin Inbox: its detail and the fixed steps on
 * it. Each step needs only its own fixed choice (a template, an outcome and
 * case id, a reason or an appeal decision) and an optional note.
 */
export function useTakedownRequestController({requestId, onError, onNotice, onChanged}: {
  requestId: string;
  onError: (message: string | null) => void;
  onNotice: (message: string) => void;
  /** Refreshes the inbox item after a step. */
  onChanged?: () => void;
}) {
  const queryClient = useQueryClient();
  const {beginOperation, endOperation} = useAdminPendingOperationGuard();
  const key = ["takedownRequest", requestId] as const;
  const detail = useQuery({queryKey: key, queryFn: () => getTakedownRequest(requestId)});
  const [infoTemplate, setInfoTemplate] = useState<TakedownInfoTemplate | null>(null);
  const [outcome, setOutcome] = useState<TakedownOutcome | null>(null);
  const [caseId, setCaseId] = useState("");
  const [declineReason, setDeclineReason] = useState<TakedownDeclineReason | null>(null);
  const [note, setNote] = useState("");
  const step = useMutation({
    mutationFn: (input: TakedownStep) => updateTakedownRequest(input),
    onSuccess: async (_request, input) => {
      onError(null);
      onNotice(takedownStepNotices[input.action]);
      setNote((now) => now.trim().slice(0, 500) === (input.note ?? "") ? "" : now);
      await queryClient.invalidateQueries({queryKey: key});
      onChanged?.();
    },
    onError: (error) => onError(errorText(error, "That step was not saved. Try again.")),
  });

  const caseNeeded = outcome !== null && (detail.data?.caseOutcomes ?? []).includes(outcome);
  const caseIdValid = caseIdPattern.test(caseId.trim());
  const takeStep = async (input: Omit<TakedownStep, "requestId" | "note">) => {
    const operation = beginOperation();
    if (!operation) return;
    try {
      await step.mutateAsync({requestId, ...input, ...(note.trim() ? {note: note.trim().slice(0, 500)} : {})});
    } catch {
      // The mutation's onError has already told the operator.
    } finally {
      endOperation(operation);
    }
  };
  const run = (input: Omit<TakedownStep, "requestId" | "note">) => {
    void takeStep(input);
  };

  return {
    detail: detail.data ?? null,
    loading: detail.isPending,
    failed: detail.isError && !detail.data,
    retry: () => {
      void detail.refetch();
    },
    busy: step.isPending,
    infoTemplate, setInfoTemplate,
    outcome, setOutcome,
    caseId, setCaseId,
    caseNeeded,
    caseIdError: caseNeeded && caseId.trim() && !caseIdValid ? "Use the case number, such as TD-0001." : null,
    declineReason, setDeclineReason,
    note, setNote,
    acknowledge: () => run({action: "acknowledge"}),
    requestInfo: infoTemplate ? () => run({action: "requestInfo", infoTemplate}) : null,
    action: outcome && (!caseNeeded || caseIdValid) ?
      () => run({action: "action", outcome, ...(caseNeeded || caseIdValid ? {caseId: caseId.trim()} : {})}) : null,
    decline: declineReason ? () => run({action: "decline", declineReason}) : null,
    recordAppeal: () => run({action: "recordAppeal"}),
    decideAppeal: (appealDecision: "upheld" | "overturned") => run({action: "decideAppeal", appealDecision}),
    close: () => run({action: "close"}),
    /** One click takes the named organizer's page down; null when this caller or request cannot. */
    suspendOrganizer: detail.data?.canSuspendOrganizer ? () => run({action: "suspendOrganizer"}) : null,
  };
}

export type TakedownRequestController = ReturnType<typeof useTakedownRequestController>;
