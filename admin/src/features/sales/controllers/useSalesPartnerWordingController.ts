import {useLayoutEffect, useRef, useState} from "react";
import {useMutation, useQuery, useQueryClient} from "@tanstack/react-query";
import {campaignIdFor, type PartnerWordingChannel} from "../../../shared/domain/partnerWording";
import {errorText} from "../../../shared/errors/errorText";
import {useAdminPendingOperationGuard} from "../../../shared/pendingOperation";
import {adminQueryKeys} from "../../../shared/query/queryKeys";
import type {PartnerAccess, PartnerWordingPermission} from "../api/salesPartnerAccess";
import {salesPartnerWordingApi, type SalesPartnerWordingApi, type WordingPreview} from "../api/salesPartnerWording";

const definitive = ["aborted", "invalid-argument", "permission-denied", "unauthenticated",
  "failed-precondition", "already-exists", "not-found", "resource-exhausted"];
const codeOf = (failure: unknown) => failure && typeof failure === "object" && "code" in failure ?
  String(failure.code).replace(/^functions\//u, "") : "";

function refusal(code: string, failure: unknown): string {
  if (["aborted", "failed-precondition"].includes(code)) {
    return "The wording or their access changed since you looked. Check the wording again.";
  }
  if (code === "permission-denied" || code === "unauthenticated") {
    return "Only an admin or the owner can change this. Sign in again if your role just changed.";
  }
  if (code === "resource-exhausted") return "Too many changes. Wait a minute, then try again.";
  return errorText(failure, "That didn't work. Check what it shows now, then try again.");
}

/**
 * Lets the partner who has a host use exact approved wording about it. Staff check the words first; the
 * approval names what they checked, so wording that changed in between is refused. An unconfirmed change
 * freezes its request, so a retry can only repeat it.
 */
export function useSalesPartnerWordingController(actorUid: string, organizerId: string, access: PartnerAccess,
  choosing: boolean, api: SalesPartnerWordingApi = salesPartnerWordingApi) {
  const client = useQueryClient();
  const {beginOperation, endOperation} = useAdminPendingOperationGuard();
  const accessKey = adminQueryKeys.sales.partnerAccess(organizerId);
  const choices = useQuery({queryKey: [...accessKey, "wording"], queryFn: () => api.choices(organizerId),
    enabled: choosing, retry: false, staleTime: 0, gcTime: 0});
  const mutation = useMutation({mutationFn: (work: () => Promise<unknown>) => work(), retry: false, gcTime: 0});
  const epoch = useRef(0); const pending = useRef<(() => Promise<unknown>) | null>(null); const busy = useRef(false);
  const [unconfirmed, setUnconfirmed] = useState(false);
  const [preview, setPreview] = useState<WordingPreview | null>(null);
  const [error, setError] = useState<string | null>(null);
  useLayoutEffect(() => {
    epoch.current += 1; pending.current = null; busy.current = false;
    setUnconfirmed(false); setPreview(null); setError(null);
    return () => {epoch.current += 1; pending.current = null;};
  }, [actorUid, organizerId]);

  const run = async (work: () => Promise<unknown>, saves: boolean) => {
    if (busy.current || (pending.current && pending.current !== work)) return false;
    const lease = beginOperation(); if (!lease) return false;
    busy.current = true; setError(null);
    if (saves) pending.current = work;
    const generation = epoch.current;
    try {
      await mutation.mutateAsync(work);
      if (generation !== epoch.current) return false;
      pending.current = null; setUnconfirmed(false);
      if (saves) {setPreview(null); void client.invalidateQueries({queryKey: accessKey});}
      return true;
    } catch (failure) {
      if (generation !== epoch.current) return false;
      const refused = definitive.includes(codeOf(failure));
      if (refused || !saves) {
        pending.current = null; setUnconfirmed(false);
        // What was checked may no longer be true, so it has to be checked again.
        if (saves) {setPreview(null); void client.invalidateQueries({queryKey: accessKey});}
        setError(refusal(codeOf(failure), failure));
      } else {
        setUnconfirmed(true);
        setError("We couldn't confirm the change. Retry the same request: it can't happen twice.");
      }
      return false;
    } finally {
      if (generation === epoch.current) {busy.current = false; mutation.reset();}
      endOperation(lease);
    }
  };

  const check = (campaign: string, channel: PartnerWordingChannel, assetIds: string[]) => {
    const partnerUid = access.assignment?.partnerUid; const campaignId = campaignIdFor(campaign);
    if (!partnerUid || pending.current) return Promise.resolve(false);
    if (!campaignId || !assetIds.length) {
      setError(campaignId ? "Choose at least one piece of wording." : "Name the campaign with letters or numbers.");
      return Promise.resolve(false);
    }
    return run(async () => setPreview(await api.preview({partnerUid, organizerId, campaignId, channel, assetIds})), false);
  };
  const approve = (expiresAt: string, reason: string) => {
    if (!preview || pending.current) return Promise.resolve(false);
    const {partnerUid, campaignId, channel, assetIds, expectedMembershipRevision, expectedGrantRevision,
      sourceHash} = preview;
    const input = {requestId: crypto.randomUUID(), partnerUid, organizerId, campaignId, channel, assetIds,
      expectedMembershipRevision, expectedGrantRevision, sourceHash, expiresAt, reason: reason.trim()};
    return run(() => api.approve(input), true);
  };
  const end = (permission: PartnerWordingPermission, reason: string) => {
    if (!access.membership || pending.current) return Promise.resolve(false);
    const input = {requestId: crypto.randomUUID(), partnerUid: access.membership.partnerUid,
      grantId: permission.grantId, expectedMembershipRevision: access.membership.revision,
      expectedGrantRevision: permission.revision, reason: reason.trim()};
    return run(() => api.end(input), true);
  };
  return {
    choices: choices.data ?? null,
    choicesError: choices.isError ? "The approved wording could not load. Try again." : null,
    reloadChoices: () => void choices.refetch(),
    preview, clearPreview: () => {if (!pending.current) setPreview(null);},
    check, approve, end,
    retry: () => pending.current ? run(pending.current, true) : Promise.resolve(false),
    unconfirmed, error, clearError: () => setError(null), busy: mutation.isPending,
  };
}
