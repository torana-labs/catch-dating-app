import {useMutation, useQuery, useQueryClient} from "@tanstack/react-query";
import {useCallback} from "react";
import {useAdminPendingOperationGuard} from
  "../../../shared/pendingOperation";
import {adminQueryKeys} from "../../../shared/query/queryKeys";
import {
  loadMessagingStops,
  saveMessagingStops,
  type MessagingChannel,
  type MessagingStops,
} from "../api/messagingStopsRepository";

export interface MessagingStopsController {
  stops: MessagingStops | null;
  loadState: "loading" | "error" | "ready";
  refresh: () => void;
  isSaving: boolean;
  canEdit: boolean;
  /** Saves the full list of stopped channels. */
  save: (channels: MessagingChannel[]) => Promise<boolean>;
}

/** Settings → Messages: the stop for each channel we send on. */
export function useMessagingStopsController({canEdit, onError, onNotice}: {
  canEdit: boolean;
  onError: (message: string | null) => void;
  onNotice: (message: string | null) => void;
}): MessagingStopsController {
  const queryClient = useQueryClient();
  const {beginOperation, endOperation} = useAdminPendingOperationGuard();
  const query = useQuery({queryKey: adminQueryKeys.messaging.stops(),
    queryFn: loadMessagingStops});
  const mutation = useMutation({mutationFn: saveMessagingStops});
  const save = useCallback(async (channels: MessagingChannel[]) => {
    if (!canEdit) {
      onError("Only the owner or an admin can stop messages.");
      return false;
    }
    const operation = beginOperation();
    if (!operation) return false;
    try {
      const next = await mutation.mutateAsync(channels);
      queryClient.setQueryData(adminQueryKeys.messaging.stops(), next);
      onError(null);
      onNotice(next.channels.length === 0 ? "Every channel is sending." :
        "Saved. The stop reaches every server within ten seconds.");
      return true;
    } catch (error) {
      onError(error instanceof Error && error.message ? error.message :
        "Unable to change the message channels.");
      return false;
    } finally {
      endOperation(operation);
    }
  }, [beginOperation, canEdit, endOperation, mutation, onError, onNotice,
    queryClient]);
  return {
    stops: query.data ?? null,
    refresh: () => void query.refetch(),
    loadState: query.isPending ? "loading" : query.isError ? "error" :
      "ready",
    isSaving: mutation.isPending,
    canEdit,
    save,
  };
}
