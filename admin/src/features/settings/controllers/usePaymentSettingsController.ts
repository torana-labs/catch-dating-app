import {useMutation, useQuery, useQueryClient} from "@tanstack/react-query";
import {errorText} from "../../../shared/errors/errorText";
import {useAdminPendingOperationGuard} from "../../../shared/pendingOperation";
import {
  loadMoneySettings,
  saveMoneySettings,
  type MoneySettings,
  type MoneySettingsState,
} from "../api/paymentSettingsRepository";

export interface PaymentSettingsController {
  state: MoneySettingsState | null;
  loadState: "loading" | "error" | "ready";
  loadError: string | null;
  refresh?: () => void;
  isSaving: boolean;
  saveError: string | null;
  /** Saves a change against the revision on screen. */
  save: (change: (settings: MoneySettings) => MoneySettings) =>
    Promise<boolean>;
}

const key = ["admin", "settings", "money"] as const;

/** Settings → Payments' GST switch, bill due day and nominator credit. */
export function usePaymentSettingsController(): PaymentSettingsController {
  const client = useQueryClient();
  const {beginOperation, endOperation} = useAdminPendingOperationGuard();
  const query = useQuery({queryKey: key, queryFn: loadMoneySettings});
  const mutation = useMutation({
    mutationFn: (input: {revision: number; settings: MoneySettings}) =>
      saveMoneySettings(input.revision, input.settings),
    onSuccess: (data) => client.setQueryData(key, data),
  });
  return {
    state: query.data ?? null,
    loadState: query.data ? "ready" : query.isError ? "error" : "loading",
    refresh: () => void query.refetch(),
    loadError: query.error ? errorText(query.error, "Payment settings could not be loaded. Try again.") : null,
    isSaving: mutation.isPending,
    saveError: mutation.error ?
      errorText(mutation.error, "The payment settings were not saved. Try again.") : null,
    save: async (change) => {
      if (!query.data) return false;
      const operation = beginOperation();
      if (!operation) return false;
      try {
        await mutation.mutateAsync({revision: query.data.revision,
          settings: change(query.data.settings)});
        return true;
      } catch {
        return false;
      } finally {
        endOperation(operation);
      }
    },
  };
}
