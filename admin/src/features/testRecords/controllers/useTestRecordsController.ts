import {useMutation, useQuery, useQueryClient} from "@tanstack/react-query";
import {errorText} from "../../../shared/errors/errorText";
import {useAdminPendingOperationGuard} from "../../../shared/pendingOperation";
import {loadTestRecords, markTestRecord, type TestRecordChange, type TestRecords} from "../api/testRecordsRepository";

export interface TestRecordsController {
  data: TestRecords | null;
  loadState: "loading" | "error" | "ready";
  /** The server's own reason, when it gave one. */
  loadError: string | null;
  saving: boolean;
  /** Marks or unmarks one record; true once saved. */
  change: (change: TestRecordChange) => Promise<boolean>;
  retry: () => void;
}

/** Records marked as tests, and the ones that look like tests. */
export function useTestRecordsController({onError, onNotice}: {
  onError: (message: string | null) => void;
  onNotice: (message: string | null) => void;
}): TestRecordsController {
  const queryClient = useQueryClient();
  const {beginOperation, endOperation} = useAdminPendingOperationGuard();
  const query = useQuery({queryKey: ["admin", "testRecords"], queryFn: loadTestRecords});
  const mark = useMutation({mutationFn: markTestRecord});
  const change = async (next: TestRecordChange) => {
    const operation = beginOperation();
    if (!operation) return false;
    onError(null);
    try {
      await mark.mutateAsync(next);
      onNotice(next.test ? "Marked as a test. Counts and lists now leave it out." : "No longer marked as a test.");
      return true;
    } catch (error) {
      onError(errorText(error, "Nothing was changed. Try again."));
      return false;
    } finally {
      endOperation(operation);
      // Every count and list in Admin can move when a mark changes.
      void queryClient.invalidateQueries({queryKey: ["admin"]});
    }
  };
  return {data: query.data ?? null,
    loadState: query.data ? "ready" : query.isError ? "error" : "loading",
    loadError: query.error ? errorText(query.error, "") || null : null,
    saving: mark.isPending, change, retry: () => void query.refetch()};
}
