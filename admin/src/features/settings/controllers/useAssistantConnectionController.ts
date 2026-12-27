import {useMutation, useQuery} from "@tanstack/react-query";
import {useCallback, useState} from "react";
import {errorText} from "../../../shared/errors/errorText";
import {useAdminPendingOperationGuard} from "../../../shared/pendingOperation";
import {
  type AssistantAccess, decideAssistantConnection, getAssistantConnection,
} from "../api/assistantConnectionRepository";

/**
 * Settings → Assistants: the pending connection an MCP client opened, and the
 * person's answer. Answering sends the browser back to the client, unless the
 * access they chose now waits for the Owner.
 */
export function useAssistantConnectionController({requestId, onError, redirect}: {
  requestId: string | null;
  onError: (message: string | null) => void;
  /** Leaves Admin for the connecting app; window.location.assign in the app. */
  redirect: (url: string) => void;
}) {
  const {beginOperation, endOperation} = useAdminPendingOperationGuard();
  const request = useQuery({
    enabled: requestId !== null,
    queryKey: ["settings", "assistant-connection", requestId],
    queryFn: () => getAssistantConnection(requestId as string),
    retry: false,
  });
  const [askedOwner, setAskedOwner] = useState(false);
  const decide = useMutation({mutationFn: decideAssistantConnection});
  const answer = useCallback(async (decision: "approve" | "deny", choice: {clientId?: string; access?: AssistantAccess} = {}) => {
    if (!requestId) return;
    const token = beginOperation();
    if (!token) return;
    onError(null);
    try {
      const answered = await decide.mutateAsync({requestId, decision, ...choice});
      if (answered.redirectUrl) redirect(answered.redirectUrl);
      else setAskedOwner(answered.askedOwner);
    } catch (error) {
      onError(errorText(error, "Your answer was not saved. Try again."));
    } finally {
      endOperation(token);
    }
  }, [beginOperation, decide, endOperation, onError, redirect, requestId]);
  return {request, answer, askedOwner, isSaving: decide.isPending};
}

export type AssistantConnectionController = ReturnType<typeof useAssistantConnectionController>;
