import {useMutation, useQuery, useQueryClient} from "@tanstack/react-query";
import {useCallback, useRef, useState} from "react";
import {useAdminPendingOperationGuard} from "../../../shared/pendingOperation";
import {
  confirmSalesOutreach, getSalesOutreachStatus, nextSalesOutreach, saveSalesOutreachPolicy,
  saveSalesOutreachTemplates, saveSalesQualificationPolicy, type SalesOutreachItem,
  type SalesOutreachPolicy, type SalesOutreachTemplate, type SalesUnconfirmedOutreach,
} from "../api/salesRepository";
import {salesErrorMessage} from "./salesLabels";

/** How many approved messages one press of "Send the next messages" leases. */
const OUTREACH_BATCH = 5;

export type OutreachNotSentReason =
  "recipient_unavailable" | "already_in_conversation" | "account_restricted" | "wording_rejected" | "other";

const heldLabels: Record<string, string> = {
  daily_cap_reached: "today's limit is reached",
  no_recipient: "no Instagram account or email",
  endpoint_hidden: "email hidden from this sender",
  listing_suppressed: "on the do-not-contact list",
  suppression_check_unavailable: "the do-not-contact check is unavailable",
  qualification_expired: "its evidence is out of date",
  founding_places_gone: "no founding places are left in its city",
  privacy_restricted: "a privacy request",
  account_unavailable: "not in Sales",
  account_suppressed: "the host is on hold",
  identity_review: "identity needs review",
  draft_changed: "the message changed since approval",
  contact_not_reviewed: "the contact isn't reviewed",
};

/** "3 held: today's limit is reached (2), no Instagram account or email (1)". */
export function heldSummary(held: ReadonlyArray<{reason: string}>): string | null {
  if (!held.length) return null;
  const counts = new Map<string, number>();
  for (const entry of held) {
    const label = heldLabels[entry.reason] ?? entry.reason.replace(/_/gu, " ");
    counts.set(label, (counts.get(label) ?? 0) + 1);
  }
  return `${held.length} held: ${[...counts].map(([label, count]) => `${label} (${count})`).join(", ")}`;
}

/**
 * Settings → Sales → Outreach: today's count against the cap, the messages
 * leased to this person to send by hand, and the Owner's two policies.
 */
export function useSalesOutreachController({onError, onNotice}: {
  onError: (message: string | null) => void;
  onNotice: (message: string | null) => void;
}) {
  const queryClient = useQueryClient();
  const {beginOperation, endOperation} = useAdminPendingOperationGuard();
  const pendingRequestIds = useRef(new Map<string, string>());
  const [items, setItems] = useState<SalesOutreachItem[]>([]);
  const [held, setHeld] = useState<string | null>(null);

  const status = useQuery({queryKey: ["sales", "outreach-status"], queryFn: getSalesOutreachStatus});
  const lease = useMutation({mutationFn: nextSalesOutreach});
  const confirm = useMutation({mutationFn: confirmSalesOutreach});
  const saveOutreach = useMutation({mutationFn: saveSalesOutreachPolicy});
  const saveQualification = useMutation({mutationFn: saveSalesQualificationPolicy});
  const saveLibrary = useMutation({mutationFn: saveSalesOutreachTemplates});

  const execute = useCallback(async <Result>(action: string, material: unknown,
    invoke: (requestId: string) => Promise<Result>, success: string | null): Promise<Result | null> => {
    const token = beginOperation();
    if (!token) return null;
    // A failed attempt may have committed remotely, so the same material keeps its request ID.
    const key = `${action}:${JSON.stringify(material)}`;
    const requestId = pendingRequestIds.current.get(key) ?? crypto.randomUUID();
    pendingRequestIds.current.set(key, requestId);
    onError(null);
    try {
      const result = await invoke(requestId);
      pendingRequestIds.current.delete(key);
      if (success) onNotice(success);
      await queryClient.invalidateQueries({queryKey: ["sales"]});
      return result;
    } catch (error) {
      onError(salesErrorMessage(error));
      return null;
    } finally {
      endOperation(token);
    }
  }, [beginOperation, endOperation, onError, onNotice, queryClient]);

  /** Leases the next approved messages; the ones already in hand stay. */
  const takeNext = useCallback(async () => {
    // Each press is a new lease, so it gets its own request ID.
    const result = await execute("next", crypto.randomUUID(), (requestId) =>
      lease.mutateAsync({requestId, limit: OUTREACH_BATCH}), null);
    if (!result) return;
    setItems((current) => [...current, ...result.items.filter((item) =>
      !current.some((held) => held.draftId === item.draftId))]);
    setHeld(heldSummary(result.held));
    onNotice(result.items.length ? `${result.items.length} message${result.items.length === 1 ? "" : "s"} to send.` :
      "No messages to send right now.");
  }, [execute, lease, onNotice]);

  const report = useCallback(async (item: SalesOutreachItem, outcome: "sent" | "not_sent",
    reason?: OutreachNotSentReason) => {
    const material = {draftId: item.draftId, outcome, reason};
    const done = await execute("confirm", material, (requestId) => confirm.mutateAsync({
      requestId, organizerId: item.organizerId, draftId: item.draftId, outcome,
      occurredAt: new Date().toISOString(), ...(reason ? {reason} : {})}),
    outcome === "sent" ? `Marked sent to ${item.organizerName}.` : `Marked not sent to ${item.organizerName}.`);
    if (done) setItems((current) => current.filter((entry) => entry.draftId !== item.draftId));
    return done !== null;
  }, [confirm, execute]);

  /** Settles a message whose sender never reported it. A send is dated when it was handed out. */
  const settle = useCallback(async (item: SalesUnconfirmedOutreach, outcome: "sent" | "not_sent" | "send_again") => {
    const name = item.organizerName || "the host";
    const notice = {sent: `Marked sent to ${name}.`, not_sent: `Marked not sent to ${name}.`,
      send_again: `The message to ${name} is back in the queue.`}[outcome];
    const done = await execute("settle", {draftId: item.draftId, outcome}, (requestId) => confirm.mutateAsync({
      requestId, organizerId: item.organizerId, draftId: item.draftId, outcome,
      occurredAt: outcome === "sent" && item.leasedAt ? item.leasedAt : new Date().toISOString(),
      ...(outcome === "not_sent" ? {reason: "other"} : {})}), notice);
    if (done) setItems((current) => current.filter((entry) => entry.draftId !== item.draftId));
  }, [confirm, execute]);

  const saveOutreachPolicy = useCallback(async (policy: SalesOutreachPolicy) => {
    const expectedRevision = status.data?.policy?.revision ?? 0;
    return (await execute("outreach-policy", {policy, expectedRevision}, (requestId) =>
      saveOutreach.mutateAsync({requestId, expectedRevision, policy}), "Outreach limits saved.")) !== null;
  }, [execute, saveOutreach, status.data]);

  const saveQualificationPolicy = useCallback(async (policy: Record<string, unknown>) => {
    const expectedRevision = status.data?.qualification?.revision ?? 0;
    return (await execute("qualification-policy", {policy, expectedRevision}, (requestId) =>
      saveQualification.mutateAsync({requestId, expectedRevision, policy}), "Qualification policy saved.")) !== null;
  }, [execute, saveQualification, status.data]);

  const saveTemplates = useCallback(async (templates: SalesOutreachTemplate[]) => {
    const expectedRevision = status.data?.templates?.revision ?? 0;
    return (await execute("outreach-templates", {templates, expectedRevision}, (requestId) =>
      saveLibrary.mutateAsync({requestId, expectedRevision, templates}), "Templates saved.")) !== null;
  }, [execute, saveLibrary, status.data]);

  return {
    status, items, held, takeNext, report, settle, saveOutreachPolicy, saveQualificationPolicy, saveTemplates,
    isSaving: lease.isPending || confirm.isPending || saveOutreach.isPending || saveQualification.isPending ||
      saveLibrary.isPending,
  };
}

export type SalesOutreachController = ReturnType<typeof useSalesOutreachController>;
