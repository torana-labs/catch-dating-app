import type {NightPlanFormat} from "@content/nightPlanTryIt";
import type {TryItRehearsalPayload} from "../../../shared/firebase/firebase";
import {tryItProblemFor, type TryItAction, type TryItCommandClient, type TryItProblem, type TryItResponse} from "../../../shared/api/tryItCommands";
import type {TryItDraftEvent, TryItFlowDeps} from "./tryItFlow";
import {
  createTryItFrame,
  emptyTryItFrameState,
  type TryItAccountProblem,
  type TryItFrameFlow,
  type TryItFrameStage,
  type TryItFrameState,
  type TryItStep,
} from "./tryItFrame";
import {
  isNightPlanFormat,
  nightPlanGuestCount,
  nightRehearsalGuestUrl,
  nightRehearsalPayload,
  nightRehearsalSeed,
  type NightPlan,
  type NightPlanInput,
  type NightRehearsalSetup,
} from "./nightPlanModel";

/**
 * The plan-a-night tool's flow, on the shared frame (./tryItFrame), which
 * owns the phone step, the private profile and the retries. This part adds:
 *
 * 1. The visitor picks a format and a head count.
 * 2. The frame's account step, when no phone is verified by code yet.
 * 3. night.plan previews. `needs_input` with no_workspace goes back to step
 *    2. Any answer with a plan (previewed, or refused with its reasons) shows
 *    the plan: groups, the mixing moment, the run of show and the missions.
 * 4. "Try it with a friend" starts a practice session from the plan's
 *    rehearsal setup (createEventRehearsal) and shows its guest link.
 * 5. "Save to my event", offered when this tab's event import left a draft
 *    for this account, applies night.plan with the same key and the
 *    preview's hash. A refusal (event_format_mismatch, no_draft_event…) is
 *    said plainly and the plan stays on screen.
 */

type PlanResponse = TryItResponse<"night.plan">;
export type NightSummary = PlanResponse["summary"];

/** Why a step stopped: a command client problem, or a refusal with no plan to show. */
export type NightStopReason = TryItProblem | "refused";

export type NightSaveState =
  | {readonly name: "idle"}
  | {readonly name: "saved"; readonly summary: NightSummary}
  | {readonly name: "refused"; readonly reasons: readonly string[]; readonly summary: NightSummary}
  | {readonly name: "problem"; readonly problem: TryItProblem};

export type NightRehearsalState =
  | {readonly name: "idle"}
  | {readonly name: "ready"; readonly guestUrl: string}
  | {readonly name: "problem"; readonly problem: TryItProblem};

export interface NightPlanShown {
  readonly plan: NightPlan;
  readonly status: PlanResponse["status"];
  readonly reasons: readonly string[];
  readonly summary: NightSummary;
  readonly organizerId: string | null;
  readonly rehearsalSetup: NightRehearsalSetup | null;
}

export type NightStage =
  | TryItFrameStage<NightStopReason>
  | ({readonly name: "plan"} & NightPlanShown);

export type NightFieldProblem = "formatRequired" | "guestsInvalid" | TryItAccountProblem;

export interface NightPlanFlowState extends TryItFrameState<NightStage> {
  /** Which of the plan's two buttons is in flight, so the view shows the right one as busy. */
  readonly doing: null | "save" | "rehearsal";
  readonly format: NightPlanFormat | null;
  readonly guests: string;
  readonly fields: TryItFrameState["fields"] & {readonly format?: "formatRequired"; readonly guests?: "guestsInvalid"};
  /** This tab's draft event for the signed-in account, which the plan can be saved to. */
  readonly draft: TryItDraftEvent | null;
  readonly save: NightSaveState;
  readonly rehearsal: NightRehearsalState;
}

/** createEventRehearsal as the tool calls it: one call that never throws. */
export type NightRehearsalStart = (payload: TryItRehearsalPayload) => Promise<{ok: true; guestUrl: string} | {ok: false; problem: TryItProblem}>;

export interface NightPlanFlowDeps {
  readonly client: TryItCommandClient;
  readonly rehearse: NightRehearsalStart;
  readonly newKey?: () => string;
  readonly seed?: () => number;
  /** This tab's draft event, as the link tools remember it (features/tryIt). */
  readonly remembered?: TryItFlowDeps["remembered"];
}

export interface NightPlanFlow extends TryItFrameFlow<NightPlanFlowState> {
  setFormat(value: string | null): void;
  setGuests(value: string): void;
  /** Step 1: format and head count are in. */
  submit(): Promise<void>;
  /** Starts a practice session from the plan. */
  tryWithFriend(): Promise<void>;
  /** Saves the plan on this tab's draft event. */
  save(): Promise<void>;
}

/** The site's practice session starter: createEventRehearsal through the site's Firebase, its failures named like a command's. */
export const siteNightRehearsal: NightRehearsalStart = async (payload) => {
  try {
    const response = await (await import("../../../shared/firebase/firebase")).createTryItRehearsal(payload);
    const guestUrl = nightRehearsalGuestUrl(response?.guestUrl);
    return guestUrl ? {ok: true, guestUrl} : {ok: false, problem: "failed"};
  } catch (error) {
    return {ok: false, problem: tryItProblemFor(error).problem};
  }
};

const untouched = {doing: null, save: {name: "idle"}, rehearsal: {name: "idle"}} as const;

export function createNightPlanFlow(deps: NightPlanFlowDeps): NightPlanFlow {
  // One action per plan asked for: the same format, head count and draft keep the key.
  let planning: {action: TryItAction<"night.plan">; input: NightPlanInput; hash: string | null} | null = null;

  const frame = createTryItFrame<NightPlanFlowState>({
    client: deps.client,
    newKey: deps.newKey,
    initial: {...emptyTryItFrameState, ...untouched, format: null, guests: "", draft: null},
    run: () => planStep.preview(),
    reset() {
      planning = null;
      return untouched;
    },
    onCaller(caller) {
      // The draft the link tools remembered counts only for the account that made it.
      const remembered = deps.remembered?.read() ?? null;
      return {draft: caller?.phoneNumber && remembered && remembered.uid === caller.uid ? remembered : null};
    },
  });
  const {set, stop, state, guarded} = frame;

  function fieldProblems(): NightPlanFlowState["fields"] {
    return {
      ...(state().format ? {} : {format: "formatRequired" as const}),
      ...(nightPlanGuestCount(state().guests) === null ? {guests: "guestsInvalid" as const} : {}),
    };
  }

  function planInput(): NightPlanInput | null {
    const {format, guests, draft} = state();
    const guestCount = nightPlanGuestCount(guests);
    return format && guestCount !== null ? {format, guestCount, ...(draft ? {eventId: draft.eventId} : {})} : null;
  }

  // --- night.plan -----------------------------------------------------------------------------

  function planFor(input: NightPlanInput) {
    if (!planning || JSON.stringify(planning.input) !== JSON.stringify(input)) {
      planning = {action: frame.action("night.plan"), input, hash: null};
    }
    return planning;
  }

  const needsWorkspace = (response: PlanResponse) => response.status === "needs_input" && response.result.reasons.includes("no_workspace");

  const planStep: TryItStep = {
    async preview(attempt = 1) {
      const input = planInput();
      if (!input) return set({busy: false, stage: {name: "start"}, fields: fieldProblems()});
      const current = planFor(input);
      set({...untouched, stage: {name: "working", summary: null}});
      const response = await frame.call(planStep, false, attempt, () => current.action.preview(input));
      if (!response) return;
      if (needsWorkspace(response)) return frame.needWorkspace();
      const {status, summary, previewHash, result: {plan, rehearsalSetup, organizerId, reasons}} = response;
      // A refused answer still carries the plan when there is one: it is drawn, with the reason.
      current.hash = plan ? previewHash : null;
      if (!plan) return stop("refused", summary);
      set({busy: false, stage: {name: "plan", plan, status, reasons, summary, organizerId, rehearsalSetup}});
    },
    async apply() {
      const current = planning;
      if (!current?.hash || state().stage.name !== "plan") return;
      const {action, input, hash} = current;
      set({doing: "save", save: {name: "idle"}});
      const response = await frame.call(saveStep, true, 1, () => action.apply(input, hash));
      if (!response) return;
      if (needsWorkspace(response)) return frame.needWorkspace();
      const {status, summary, result: {reasons}} = response;
      set({busy: false, doing: null, save: status === "applied" || status === "replayed" ? {name: "saved", summary} : {name: "refused", reasons, summary}});
    },
    restart: () => planning?.action.restart(),
  };
  /** Saving: a problem is said under the plan, which stays on screen. */
  const saveStep: TryItStep = {
    ...planStep,
    handled({problem}) {
      if (problem === "changed") return false;
      set({busy: false, doing: null, save: {name: "problem", problem}});
      return true;
    },
  };

  // --- createEventRehearsal -------------------------------------------------------------------

  async function startRehearsal(): Promise<void> {
    const {stage} = state();
    if (stage.name !== "plan" || !stage.organizerId || !stage.rehearsalSetup) return;
    const payload = nightRehearsalPayload({organizerId: stage.organizerId, plan: stage.plan, setup: stage.rehearsalSetup,
      seed: (deps.seed ?? nightRehearsalSeed)()});
    set({busy: true, doing: "rehearsal", rehearsal: {name: "idle"}});
    const started = await frame.during(() => deps.rehearse(payload));
    if (!started) return;
    const {value} = started;
    set({busy: false, doing: null, rehearsal: value.ok ? {name: "ready", guestUrl: value.guestUrl} : {name: "problem", problem: value.problem}});
  }

  return {
    ...frame.flow,
    setFormat: (value) => set({format: isNightPlanFormat(value) ? value : null, fields: {...state().fields, format: undefined}}),
    setGuests: (value) => set({guests: value, fields: {...state().fields, guests: undefined}}),
    submit: guarded(async () => {
      if (state().busy) return;
      const fields = fieldProblems();
      set({fields});
      if (Object.keys(fields).length === 0) await frame.begin();
    }),
    tryWithFriend: guarded(async () => {
      if (!state().busy) await startRehearsal();
    }),
    save: guarded(async () => {
      if (!state().busy && state().draft) await planStep.apply();
    }),
  };
}
