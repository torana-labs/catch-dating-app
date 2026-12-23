import {useMutation, useQuery, useQueryClient} from "@tanstack/react-query";
import {useCallback} from "react";
import {useAdminPendingOperationGuard} from "../../../shared/pendingOperation";
import {listConnectedAssistants, updateConnectedAssistant} from "../api/assistantConnectionRepository";

const queryKey = ["settings", "connected-assistants"];

/** Settings → Assistants: the assistants with access to Sales, and the Owner's renew, change and revoke. */
export function useConnectedAssistantsController({enabled, onError}: {
  enabled: boolean;
  onError: (message: string | null) => void;
}) {
  const {beginOperation, endOperation} = useAdminPendingOperationGuard();
  const client = useQueryClient();
  const assistants = useQuery({enabled, queryKey, queryFn: listConnectedAssistants});
  const change = useMutation({mutationFn: updateConnectedAssistant});
  const update = useCallback(async (input: Parameters<typeof updateConnectedAssistant>[0]) => {
    const token = beginOperation();
    if (!token) return false;
    onError(null);
    try {
      await change.mutateAsync(input);
      return true;
    } catch (error) {
      onError(error instanceof Error ? error.message : "The change could not be saved.");
      return false;
    } finally {
      // A refused change means the list was out of date, so reload either way.
      await client.invalidateQueries({queryKey});
      endOperation(token);
    }
  }, [beginOperation, change, client, endOperation, onError]);
  return {assistants, update, isSaving: change.isPending};
}

export type ConnectedAssistantsController = ReturnType<typeof useConnectedAssistantsController>;
