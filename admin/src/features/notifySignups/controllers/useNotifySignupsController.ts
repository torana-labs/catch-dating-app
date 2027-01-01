import {keepPreviousData, useMutation, useQuery, useQueryClient} from "@tanstack/react-query";
import {useState} from "react";
import {errorText} from "../../../shared/errors/errorText";
import {useAdminPendingOperationGuard} from "../../../shared/pendingOperation";
import {
  loadNotifySignups,
  manageNotifySignups,
  type CityOpening,
  type NotifySignups,
  type NotifySignupsAction,
  type NotifySignupsManaged,
  type SignupGroup,
} from "../api/notifySignupsRepository";

export interface NotifySignupsController {
  data: NotifySignups | null;
  loadState: "loading" | "error" | "ready";
  /** The server's own reason, when it gave one. */
  loadError: string | null;
  /** The city and notice that is open, or null for everyone. */
  group: SignupGroup | null;
  /** The open group's own rows have not arrived yet. */
  groupLoading: boolean;
  isWorking: boolean;
  open: (group: SignupGroup | null) => void;
  retry: () => void;
  /** Downloads the numbers of the open group, or of everyone. */
  exportNumbers: () => Promise<NotifySignupsManaged["export"]>;
  /** Approves exactly the message and the people that were shown. */
  approve: (opening: CityOpening) => Promise<boolean>;
}

const key = ["admin", "notifySignups"] as const;

/** Who asked to be messaged, their download, and a city's message. */
export function useNotifySignupsController({onError, onNotice}: {
  onError: (message: string | null) => void;
  onNotice: (message: string | null) => void;
}): NotifySignupsController {
  const [group, open] = useState<SignupGroup | null>(null);
  const client = useQueryClient();
  const {beginOperation, endOperation} = useAdminPendingOperationGuard();
  const query = useQuery({queryKey: [...key, group?.cityKey ?? null, group?.notice ?? null],
    queryFn: () => loadNotifySignups(group), placeholderData: keepPreviousData});
  const mutation = useMutation({mutationFn: manageNotifySignups});

  const manage = async (action: NotifySignupsAction): Promise<NotifySignupsManaged | null> => {
    const operation = beginOperation();
    if (!operation) return null;
    try {
      const result = await mutation.mutateAsync(action);
      onError(null);
      return result;
    } catch (error) {
      onError(errorText(error, action.action === "export" ? "The numbers could not be downloaded." : "The message was not approved."));
      return null;
    } finally {
      // Either way the list, its counts and who exported may have changed.
      await client.invalidateQueries({queryKey: key});
      endOperation(operation);
    }
  };

  return {
    data: query.data ?? null,
    loadState: query.data ? "ready" : query.isError ? "error" : "loading",
    loadError: query.error ? errorText(query.error, "") || null : null,
    group,
    groupLoading: query.isPlaceholderData,
    isWorking: mutation.isPending,
    open,
    retry: () => void query.refetch(),
    exportNumbers: async () => (await manage({action: "export",
      ...(group ? {notice: group.notice, cityKey: group.cityKey} : {})}))?.export ?? null,
    approve: async ({cityId, people, reviewHash, label}) => {
      const result = await manage({action: "approveOpening", cityId, people, reviewHash});
      if (!result) return false;
      onNotice(`${result.queued ?? 0} people in ${label} will get the message, in the daytime where they are.`);
      return true;
    },
  };
}
