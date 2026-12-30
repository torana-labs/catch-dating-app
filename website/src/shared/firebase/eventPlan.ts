import type {ApproveEventPlanCallablePayload} from "../../../../functions/src/platform/generated/approveEventPlanCallablePayload";
import type {ApproveEventPlanCallableResponse} from "../../../../functions/src/platform/generated/approveEventPlanCallableResponse";
import type {PlanEventCallablePayload} from "../../../../functions/src/platform/generated/planEventCallablePayload";
import type {PlanEventCallableResponse} from "../../../../functions/src/platform/generated/planEventCallableResponse";
import {claimFirebaseConfigured} from "./firebaseConfig";
import {invokeWebsiteCallable} from "./runtime";

/**
 * A person's side of an event plan: the same event.plan command an assistant
 * drafts with, to change one part, and event.approve-plan, which only a
 * person runs. Both show a preview first and save exactly that preview.
 */
export type EventPlanInput = PlanEventCallablePayload["input"];
export type EventPlanApproval = ApproveEventPlanCallableResponse;
export type EventRunPlan = NonNullable<ApproveEventPlanCallableResponse["result"]["plan"]>;
export type EventPlanProblem = PlanEventCallableResponse["result"]["problems"][number];
type EventRef = ApproveEventPlanCallablePayload["input"];

const capability = "Event review";
const plan = (payload: Omit<PlanEventCallablePayload, "surface">): Promise<PlanEventCallableResponse> =>
  invokeWebsiteCallable("planEvent", {...payload, surface: "website"}, claimFirebaseConfigured, capability);
const approval = (payload: Omit<ApproveEventPlanCallablePayload, "surface">): Promise<ApproveEventPlanCallableResponse> =>
  invokeWebsiteCallable("approveEventPlan", {...payload, surface: "website"}, claimFirebaseConfigured, capability);

export const previewEventPlan = (idempotencyKey: string, input: EventPlanInput) => plan({mode: "preview", idempotencyKey, input});

export const saveEventPlan = (idempotencyKey: string, input: EventPlanInput, previewHash: string) =>
  plan({mode: "apply", idempotencyKey, input, confirm: {commandId: "event.plan", previewHash}});

export const previewPlanApproval = (idempotencyKey: string, input: EventRef) => approval({mode: "preview", idempotencyKey, input});

export const approveEventPlan = (idempotencyKey: string, input: EventRef, previewHash: string) =>
  approval({mode: "apply", idempotencyKey, input, confirm: {commandId: "event.approve-plan", previewHash}});
