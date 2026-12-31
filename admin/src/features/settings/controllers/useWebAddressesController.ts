import {useMutation, useQuery, useQueryClient} from "@tanstack/react-query";
import {useCallback} from "react";
import {errorText} from "../../../shared/errors/errorText";
import {useAdminPendingOperationGuard} from "../../../shared/pendingOperation";
import {adminQueryKeys} from "../../../shared/query/queryKeys";
import {decideWebAddress, loadWebAddresses, type WebAddressDecision} from "../api/webAddressesRepository";

/** Settings → Web addresses: organizers' own addresses, and staff's decisions about them. */
export function useWebAddressesController({onError, onNotice}: {
  onError: (message: string | null) => void;
  onNotice: (message: string | null) => void;
}) {
  const queryClient = useQueryClient();
  const {beginOperation, endOperation} = useAdminPendingOperationGuard();
  const addresses = useQuery({queryKey: adminQueryKeys.settings.webAddresses(), queryFn: loadWebAddresses});
  const {mutateAsync, isPending: isSaving} = useMutation({mutationFn: decideWebAddress});
  const decide = useCallback(async (decision: WebAddressDecision, notice: string) => {
    const operation = beginOperation();
    if (!operation) return false;
    try {
      queryClient.setQueryData(adminQueryKeys.settings.webAddresses(), await mutateAsync(decision));
      onError(null);
      onNotice(notice);
      return true;
    } catch (error) {
      onError(errorText(error, "The address couldn't be changed. Try again."));
      return false;
    } finally {
      endOperation(operation);
    }
  }, [beginOperation, endOperation, mutateAsync, onError, onNotice, queryClient]);
  return {addresses, decide, isSaving};
}

export type WebAddressesController = ReturnType<typeof useWebAddressesController>;
