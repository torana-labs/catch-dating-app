import {useQuery} from "@tanstack/react-query";
import {errorText} from "../../../shared/errors/errorText";
import type {PartnerWordingGrant} from "../api/partnerRepository";
import {readPartnerWording} from "../api/partnerWording";

/** The server refuses a permission that ended or whose words changed; anything else is worth another try. */
function refusal(failure: unknown): string {
  const code = failure && typeof failure === "object" && "code" in failure ? String(failure.code) : "";
  return ["functions/permission-denied", "functions/failed-precondition", "functions/aborted"].includes(code) ?
    "You can't use this wording any more. Refresh partner access to see what you have." :
    errorText(failure, "This wording could not load. Try again.");
}

/**
 * One permission's words, read when the partner opens it and never kept afterwards. They are gone once the
 * permission or the session ends, and are checked with the server again every minute while open.
 */
export function usePartnerWordingController({actorUid, grant, open, isCurrentSession, read = readPartnerWording}: {
  actorUid: string; grant: PartnerWordingGrant; open: boolean; isCurrentSession: () => boolean;
  read?: typeof readPartnerWording;
}) {
  const query = useQuery({queryKey: ["partner-wording", actorUid, grant.grantId, grant.revision],
    queryFn: () => read(grant), enabled: open, retry: false, gcTime: 0, staleTime: 0, refetchInterval: 60_000});
  const current = open && query.isSuccess && isCurrentSession() && Date.parse(query.data.expiresAt) > Date.now();
  return {
    assets: current ? query.data.assets : null,
    error: open && query.isError ? refusal(query.error) : null,
    ended: open && query.isSuccess && !current,
    refresh: () => void query.refetch(),
  };
}
