import {useMutation, useQuery} from "@tanstack/react-query";
import {useCallback, useDeferredValue, useState} from "react";
import {useAdminPendingOperationGuard} from "../../../shared/pendingOperation";
import {
  type AssistantAccess, decideAssistantConnection, getAssistantConnection, searchAssistantOrganizers,
} from "../api/assistantConnectionRepository";

/**
 * Settings → Assistants: the pending connection an MCP client opened, and the
 * Owner's answer. Answering sends the browser back to the client.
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
  const [organizerQuery, setOrganizerQuery] = useState("");
  const searched = useDeferredValue(organizerQuery.trim());
  const organizers = useQuery({
    enabled: requestId !== null && searched.length >= 2,
    queryKey: ["settings", "assistant-organizers", searched],
    queryFn: () => searchAssistantOrganizers(searched),
  });
  const decide = useMutation({mutationFn: decideAssistantConnection});
  const answer = useCallback(async (decision: "approve" | "deny", choice: {clientId?: string; access?: AssistantAccess} = {}) => {
    if (!requestId) return;
    const token = beginOperation();
    if (!token) return;
    onError(null);
    try {
      const {redirectUrl} = await decide.mutateAsync({requestId, decision, ...choice});
      redirect(redirectUrl);
    } catch (error) {
      onError(error instanceof Error ? error.message : "The answer could not be saved.");
    } finally {
      endOperation(token);
    }
  }, [beginOperation, decide, endOperation, onError, redirect, requestId]);
  return {request, answer, organizerQuery, setOrganizerQuery, organizers, isSaving: decide.isPending};
}

export type AssistantConnectionController = ReturnType<typeof useAssistantConnectionController>;
