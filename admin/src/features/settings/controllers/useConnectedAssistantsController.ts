import {useMutation, useQuery, useQueryClient} from "@tanstack/react-query";
import {useCallback} from "react";
import {errorText} from "../../../shared/errors/errorText";
import {useAdminPendingOperationGuard} from "../../../shared/pendingOperation";
import {listConnectedAssistants, updateConnectedAssistant} from "../api/assistantConnectionRepository";

const queryKey = ["settings", "connected-assistants"];

/** Settings → Assistants: the assistants with access to Admin, and renewing, changing and revoking it. */
export function useConnectedAssistantsController({enabled, onError, onNotice}: {
  enabled: boolean;
  onError: (message: string | null) => void;
  onNotice: (message: string | null) => void;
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
      const {askedOwner} = await change.mutateAsync(input);
      if (askedOwner) onNotice("Sent to the Owner. The change starts when they approve it.");
      return true;
    } catch (error) {
      onError(errorText(error, "The change was not saved. Try again."));
      return false;
    } finally {
      // A refused change means the list was out of date, so reload either way.
      await client.invalidateQueries({queryKey});
      endOperation(token);
    }
  }, [beginOperation, change, client, endOperation, onError, onNotice]);
  return {assistants, update, isSaving: change.isPending};
}

export type ConnectedAssistantsController = ReturnType<typeof useConnectedAssistantsController>;
