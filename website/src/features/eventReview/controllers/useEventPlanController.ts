import {keepPreviousData, useMutation, useQuery} from "@tanstack/react-query";
import {useRef, useState} from "react";
import {randomHex} from "../../../shared/api/tryItCommands";
import {previewEventPlan, previewPlanApproval, saveEventPlan, type EventPlanProblem, type EventRunPlan} from "../../../shared/firebase/firebase";
import type {PlanChange, PlanPart} from "../model/eventPlanModel";
import {refusal, type ReviewedEvent, type ReviewedOrganizer} from "../model/eventReviewModel";

export interface EventPlanController {
  /** Everything one approval covers, or how reading it went. */
  approval: {
    status: "loading" | "ready" | "failed";
    /** Null while the event only has its basics. */
    plan: EventRunPlan | null;
    problems: readonly EventPlanProblem[];
    /** What has to be added first; null until it has loaded. */
    missing: readonly string[] | null;
    booking: "form" | "free" | "paid" | null;
  };
  editing: PlanPart | null;
  edit: (part: PlanPart | null) => void;
  /** Saves one part, after the same checks an assistant's change gets. */
  save: (change: PlanChange) => void;
  /** Takes an offered fix, along with the change it was offered for. */
  takeFix: (fix: PlanChange) => void;
  saving: boolean;
  /** Why the last change wasn't saved. */
  saveProblems: readonly EventPlanProblem[];
  saveFailed: "changed" | "failed" | null;
}

/** A new idempotency key that says what it is for. */
export function newId(prefix: string): string {
  return `${prefix}-${randomHex()}`;
}

/** The change was understood and can't be saved as it is. */
class PlanRefused extends Error {
  constructor(readonly problems: readonly EventPlanProblem[]) {
    super("The plan can't be saved like this.");
  }
}

/**
 * The plan behind one approval, and changing a part of it. `current` is what
 * the page shows; `previewHash` names it, so only what a person read is
 * approved.
 */
export function useEventPlanController({uid, event, organizer, attempt, active}: {uid: string | null; event: ReviewedEvent | null;
  organizer: ReviewedOrganizer | null; attempt: number; active: boolean}) {
  const [editing, setEditing] = useState<PlanPart | null>(null);
  const last = useRef<PlanChange>({});
  const target = event && {organizerId: event.organizerId, eventId: event.eventId};
  const approval = useQuery({
    queryKey: ["event-plan-approval", uid, event?.eventId, event?.revision, organizer?.isPublic, attempt],
    enabled: active && target !== null, retry: false, gcTime: 0, placeholderData: keepPreviousData, refetchOnWindowFocus: true,
    queryFn: () => previewPlanApproval(newId("approve"), target!),
  });
  const change = useMutation({retry: false, gcTime: 0, mutationFn: async (fields: PlanChange) => {
    const key = newId("plan");
    const input = {...target!, ...fields};
    const preview = await previewEventPlan(key, input);
    if (preview.status !== "previewed") {
      if (preview.result.reasons.every((reason) => reason === "nothing_to_change")) return;
      throw new PlanRefused(preview.result.problems);
    }
    await saveEventPlan(key, input, preview.previewHash);
    // The form and the live plan aren't part of the event's own revision.
    await approval.refetch();
  }, onSuccess: () => setEditing(null)});
  const send = (fields: PlanChange) => {
    if (!target || change.isPending) return;
    last.current = fields;
    change.mutate(fields);
  };
  const refused = change.error instanceof PlanRefused ? change.error.problems : [];
  const result = approval.data?.result;
  const controller: EventPlanController = {
    approval: {status: approval.isError ? "failed" : result ? "ready" : "loading", plan: result?.plan ?? null,
      problems: result?.problems ?? [], missing: result?.missing ?? null, booking: result?.booking ?? null},
    editing,
    edit: (part) => {
      if (change.isPending) return;
      change.reset();
      last.current = {};
      setEditing(part);
    },
    save: send,
    takeFix: (fix) => send({...last.current, ...fix}),
    saving: change.isPending,
    saveProblems: refused,
    saveFailed: !change.error || refused.length > 0 ? null : refusal(change.error).code === "aborted" ? "changed" : "failed",
  };
  return {controller, refetch: approval.refetch,
    /** The preview on screen, once nothing newer is on its way. */
    previewHash: approval.isSuccess && !approval.isFetching && !approval.isPlaceholderData && result?.missing?.length === 0 ?
      approval.data!.previewHash : null};
}
