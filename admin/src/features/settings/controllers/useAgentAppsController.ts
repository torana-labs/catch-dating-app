import {useMutation, useQuery, useQueryClient} from "@tanstack/react-query";
import {useCallback} from "react";
import {errorText} from "../../../shared/errors/errorText";
import {useAdminPendingOperationGuard} from "../../../shared/pendingOperation";
import {listAgentApps, setAgentAppBlock} from "../api/agentAppsRepository";

const queryKey = ["settings", "agent-apps"];

/** Settings → Assistants: the apps organizers connected, and the Owner stopping one for every organizer. */
export function useAgentAppsController({enabled, onError}: {
  enabled: boolean;
  onError: (message: string | null) => void;
}) {
  const {beginOperation, endOperation} = useAdminPendingOperationGuard();
  const client = useQueryClient();
  const apps = useQuery({enabled, queryKey, queryFn: listAgentApps});
  const change = useMutation({mutationFn: setAgentAppBlock});
  const setBlock = useCallback(async (input: Parameters<typeof setAgentAppBlock>[0]) => {
    const token = beginOperation();
    if (!token) return false;
    onError(null);
    try {
      await change.mutateAsync(input);
      return true;
    } catch (error) {
      onError(errorText(error, "The change was not saved. Try again."));
      return false;
    } finally {
      await client.invalidateQueries({queryKey});
      endOperation(token);
    }
  }, [beginOperation, change, client, endOperation, onError]);
  return {apps, setBlock, isSaving: change.isPending};
}

export type AgentAppsController = ReturnType<typeof useAgentAppsController>;
