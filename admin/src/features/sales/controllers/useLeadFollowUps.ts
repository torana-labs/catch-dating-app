import {useQuery} from "@tanstack/react-query";
import {adminQueryKeys} from "../../../shared/query/queryKeys";
import {listLeadFollowUps} from "../api/leadFollowUpsRepository";

/** Website leads with a day to come back to them. Kept under the inbox's key, so setting one there refreshes Today. */
export function useLeadFollowUps() {
  const query = useQuery({queryKey: [...adminQueryKeys.inbox(), "follow-ups"], queryFn: listLeadFollowUps});
  return {rows: query.data ?? [], isFailed: query.isError && !query.data, retry: () => void query.refetch()};
}
