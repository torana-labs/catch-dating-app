import {useMutation, useQuery, useQueryClient} from "@tanstack/react-query";
import {useCallback} from "react";
import {useAdminPendingOperationGuard} from "../../../shared/pendingOperation";
import {
  decideAssistantRequest, listAssistantRequests, type AssistantRequest,
} from "../../../shared/api/assistantRequestsApi";
import {adminQueryKeys} from "../../../shared/query/queryKeys";

const requestsKey = adminQueryKeys.assistantRequests.waiting();

function messageOf(error: unknown): string {
  const message = typeof error === "object" && error !== null ? (error as {message?: unknown}).message : null;
  return typeof message === "string" && message ? message : "Nothing was changed. Try again.";
}

/** One answer at a time, for the exact preview on screen. */
export function useRequestsController({isSessionReady, selectedId, onSelect, onError, onNotice}: {
  isSessionReady: boolean;
  selectedId: string | null;
  onSelect: (approvalId: string | null) => void;
  onError: (message: string | null) => void;
  onNotice: (message: string | null) => void;
}) {
  const queryClient = useQueryClient();
  const {beginOperation, endOperation} = useAdminPendingOperationGuard();
  const requests = useQuery({queryKey: requestsKey, queryFn: listAssistantRequests, enabled: isSessionReady});
  const answer = useMutation({mutationFn: decideAssistantRequest});
  const rows = requests.data ?? [];
  const index = rows.findIndex((row) => row.approvalId === selectedId);
  const next = index < 0 ? null : rows[index + 1] ?? (rows.length > 1 ? rows[0] ?? null : null);

  const decide = useCallback(async (request: AssistantRequest, decision: "approve" | "decline") => {
    const token = beginOperation();
    if (!token) return;
    onError(null);
    onNotice(null);
    try {
      const {status, approval} = await answer.mutateAsync({approvalId: request.approvalId, decision, previewHash: request.previewHash});
      if (status === "changed") {
        queryClient.setQueryData<AssistantRequest[]>(requestsKey, (current) =>
          current?.map((row) => row.approvalId === approval.approvalId ? approval : row));
        onError("This changed since the assistant asked, so nothing was done. Read it again, then decide.");
        return;
      }
      onNotice(status === "declined" ? "Declined. Nothing was changed." : approval.summary.headline);
      onSelect(next?.approvalId ?? null);
    } catch (error) {
      onError(messageOf(error));
    } finally {
      endOperation(token);
      // Refused or not, what waits may be different now.
      void queryClient.invalidateQueries({queryKey: adminQueryKeys.all});
    }
  }, [answer, beginOperation, endOperation, next, onError, onNotice, onSelect, queryClient]);

  return {
    requests, rows, next,
    selected: rows[index] ?? null,
    position: index >= 0 ? {index: index + 1, of: rows.length, previous: rows[index - 1]?.approvalId ?? null,
      next: rows[index + 1]?.approvalId ?? null} : null,
    approve: (request: AssistantRequest) => void decide(request, "approve"),
    decline: (request: AssistantRequest) => void decide(request, "decline"),
    isSaving: answer.isPending,
  };
}

export type RequestsController = ReturnType<typeof useRequestsController>;
