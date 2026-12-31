import {
  createTryItAction,
  type TryItAction,
  type TryItCall,
  type TryItCommandClient,
  type TryItCommandId,
  type TryItInput,
  type TryItProblem,
  type TryItResponse,
} from "../../../shared/api/tryItCommands";
import type {TryItCaller} from "../../../shared/firebase/firebase";

/**
 * The steps every try-it tool shares, as a plain state machine a tool's own
 * flow is built on: the link tools (./tryItFlow), the plan-a-night tool
 * (./nightPlanFlow), the guest list (features/guestImportTryIt) and the
 * report from an export (features/pastSalesTryIt). The order is the command
 * layer's:
 *
 * 1. The visitor gives the tool its input, and the tool calls `begin`.
 * 2. With no phone verified by code, the account step asks for the brand
 *    name and city, and the site's one sign-in sheet confirms the phone.
 *    workspace.ensure previews their private profile and applies once they
 *    confirm; an existing profile is used as it is.
 * 3. The tool runs its own command (`run`), through `call`: one command call
 *    that knows which step it belongs to, so a problem either carries on by
 *    itself (previews again with the same key, or takes a new key, or goes
 *    back to the account step) or stops with words, and `retry` runs the
 *    step that stopped again.
 *
 * A tool adds only its own input, its own stages and what its command's
 * answers mean.
 */

export type TryItSummary = TryItResponse<"workspace.ensure">["summary"];
export type TryItFailure = Extract<TryItCall<TryItCommandId>, {ok: false}>;

/** The stages the frame moves through and draws; a tool adds its own. */
export type TryItFrameStage<Reason extends string = TryItProblem> =
  | {readonly name: "start"}
  | {readonly name: "account"}
  | {readonly name: "workspace"; readonly summary: TryItSummary}
  | {readonly name: "working"; readonly summary: TryItSummary | null}
  | TryItProblemStage<Reason>;

export interface TryItProblemStage<Reason extends string = string> {
  readonly name: "problem";
  readonly reason: Reason;
  /** The command's own reason, when the tool has words for it. */
  readonly code: string | null;
  readonly summary: TryItSummary | null;
}

export type TryItAccountProblem = "brandRequired" | "cityRequired";

export interface TryItFrameState<Stage extends {readonly name: string} = {readonly name: string}> {
  readonly stage: Stage;
  readonly busy: boolean;
  readonly brand: string;
  readonly cityId: string | null;
  /** What is wrong with each field, by its name; the frame owns brand and city. */
  readonly fields: {readonly brand?: TryItAccountProblem; readonly city?: TryItAccountProblem};
  readonly caller: TryItCaller | null;
  /** Open the site's sign-in sheet: the account step needs a phone verified by code. */
  readonly signIn: boolean;
}

/** The frame's part of a new flow's state. */
export const emptyTryItFrameState = {
  stage: {name: "start"}, busy: false, brand: "", cityId: null, fields: {}, caller: null, signIn: false,
} as const;

/** One thing the visitor asked for that a command does, and how to run it again. */
export interface TryItStep {
  preview(attempt?: number): Promise<void>;
  apply(attempt?: number): Promise<void>;
  /** Takes a new key: this one already went with another request. */
  restart(): void;
  /** Whether a problem means the preview no longer holds, beyond "changed" and "not_ready". */
  previewAgain?(failure: TryItFailure, applied: boolean): boolean;
  /** Handles a failure the tool shows its own way; true when it did. */
  handled?(failure: TryItFailure): boolean;
  /** Told when an apply is about to be previewed again because the result changed. */
  changed?(): void;
}

/** What every tool's view can call, whatever the tool. */
export interface TryItFrameFlow<State> {
  getState(): State;
  subscribe(listener: () => void): () => void;
  setBrand(value: string): void;
  setCity(cityId: string | null): void;
  /** Brand and city in; opens the sign-in sheet when no phone is verified yet. */
  continueAccount(): Promise<void>;
  /** The sign-in sheet confirmed the phone. */
  signedIn(): Promise<void>;
  closeSignIn(): void;
  confirmWorkspace(): Promise<void>;
  /** Runs the step that stopped again, with the same key. */
  retry(): Promise<void>;
  /** Back to the input, keeping what was typed; the next try is a new request. */
  startOver(): void;
  /** Takes updates again after dispose, when the same component mounts again. */
  resume(): void;
  /** Stops updates and drops any call in flight. */
  dispose(): void;
}

export interface TryItFrame<State extends TryItFrameState> {
  readonly flow: TryItFrameFlow<State>;
  state(): State;
  set(patch: Partial<State>): void;
  stop(reason: string, summary?: TryItSummary | null, code?: string | null): void;
  /** A new action (one idempotency key) for one thing asked for. */
  action<C extends TryItCommandId>(commandId: C): TryItAction<C>;
  /** Step 1 is done: the account step when no phone is verified, else the tool. */
  begin(): Promise<void>;
  /** Who the visitor is signed in as, read again. */
  refreshCaller(): Promise<TryItCaller | null>;
  /** Back to the account step: there is no private profile yet. */
  needWorkspace(): void;
  /**
   * One command call for `step`. Null when the flow moved on meanwhile, or
   * when the call failed and the frame dealt with it: the caller returns.
   */
  call<C extends TryItCommandId>(step: TryItStep, applied: boolean, attempt: number, send: () => Promise<TryItCall<C>>): Promise<TryItResponse<C> | null>;
  /** Runs work that is not a command; null when the flow moved on meanwhile. */
  during<T>(work: () => Promise<T>): Promise<{readonly value: T} | null>;
  /** Drops any call in flight, so it cannot move the flow. */
  drop(): void;
  /** A step that throws (a bug, an unreadable file, a browser without crypto) stops with a plain failure instead of staying busy. */
  guarded<A extends unknown[]>(work: (...args: A) => Promise<void>): (...args: A) => Promise<void>;
}

export interface TryItFrameOptions<State extends TryItFrameState> {
  readonly client: TryItCommandClient;
  readonly newKey?: () => string;
  readonly initial: State;
  /** The tool's own command, once there is a verified phone. It answers no_workspace when there is no profile yet. */
  readonly run: () => Promise<void>;
  /** Forgets the tool's request for startOver, and gives its fields' starting values. */
  readonly reset: () => Partial<State>;
  /** What else changes when the caller is read. */
  readonly onCaller?: (caller: TryItCaller | null) => Partial<State>;
}

/** Previews that carry on by themselves run at most this many times for one press. */
const maxAttempts = 2;

export function createTryItFrame<State extends TryItFrameState>(options: TryItFrameOptions<State>): TryItFrame<State> {
  const {client} = options;
  const listeners = new Set<() => void>();
  let disposed = false;
  let state = options.initial;
  let workspace: {action: TryItAction<"workspace.ensure">; input: TryItInput<"workspace.ensure">; hash: string | null} | null = null;
  let last: {step: TryItStep; applied: boolean} | null = null;
  // Bumped by drop, so a call still in flight cannot move the new flow.
  let run = 0;

  const set = (patch: Partial<State>) => {
    if (disposed) return;
    state = {...state, ...patch};
    for (const listener of listeners) listener();
  };
  /** The frame's own fields and stages, which every tool's state includes. */
  const setFrame = (patch: Partial<TryItFrameState<TryItFrameStage<string>>>) => set(patch as unknown as Partial<State>);
  const stop: TryItFrame<State>["stop"] = (reason, summary = null, code = null) =>
    setFrame({busy: false, stage: {name: "problem", reason, code, summary}});
  const action: TryItFrame<State>["action"] = (commandId) => createTryItAction(client, commandId, options.newKey);
  const drop = () => {
    run += 1;
  };

  async function refreshCaller(): Promise<TryItCaller | null> {
    const caller = await client.caller();
    set({...options.onCaller?.(caller), caller} as Partial<State>);
    return caller;
  }

  function needWorkspace() {
    workspace = null;
    setFrame({busy: false, stage: {name: "account"}});
  }

  /** What a problem means for its step: carry on by itself where it can, otherwise stop with words for it. */
  async function handleFailure(failure: TryItFailure, step: TryItStep, applied: boolean, attempt: number): Promise<void> {
    const {problem, reason} = failure;
    if (problem === "sign_in") return setFrame({busy: false, caller: null, stage: {name: "account"}});
    if (problem === "no_workspace") return needWorkspace();
    if (step.handled?.(failure)) return;
    if (attempt <= maxAttempts) {
      if (problem === "key_reused") {
        step.restart();
        return step.preview(attempt + 1);
      }
      if (problem === "changed" || problem === "not_ready" || step.previewAgain?.(failure, applied)) {
        // Preview again with the same key: the summary shows what is true now.
        if (problem === "changed" && applied) step.changed?.();
        return step.preview(attempt + 1);
      }
    }
    stop(problem, null, reason);
  }

  const call: TryItFrame<State>["call"] = async (step, applied, attempt, send) => {
    const mine = run;
    last = {step, applied};
    setFrame({busy: true});
    const answer = await send();
    if (mine !== run) return null;
    if (answer.ok) return answer.response;
    await handleFailure(answer, step, applied, attempt);
    return null;
  };

  const during: TryItFrame<State>["during"] = async (work) => {
    const mine = run;
    const value = await work();
    return mine === run ? {value} : null;
  };

  // --- workspace.ensure -----------------------------------------------------------------------

  const workspaceStep: TryItStep = {
    async preview(attempt = 1) {
      if (!workspace) return;
      const {action: ensure, input} = workspace;
      const response = await call(workspaceStep, false, attempt, () => ensure.preview(input));
      if (!response || !workspace) return;
      // An existing profile is used as it is: every tool writes into it.
      if (response.result.exists) return options.run();
      workspace.hash = response.previewHash;
      setFrame({busy: false, stage: {name: "workspace", summary: response.summary}});
    },
    async apply(attempt = 1) {
      if (!workspace?.hash) return workspaceStep.preview();
      const {action: ensure, input, hash} = workspace;
      const response = await call(workspaceStep, true, attempt, () => ensure.apply(input, hash));
      if (response) return options.run();
    },
    restart: () => workspace?.action.restart(),
  };

  // --- the account step -----------------------------------------------------------------------

  async function continueAccount(): Promise<void> {
    const fields: TryItFrameState["fields"] = {
      ...(state.brand.trim() ? {} : {brand: "brandRequired" as const}),
      ...(state.cityId ? {} : {city: "cityRequired" as const}),
    };
    setFrame({fields});
    if (Object.keys(fields).length > 0 || state.busy) return;
    setFrame({busy: true});
    const caller = await refreshCaller();
    if (!caller?.phoneNumber) return setFrame({busy: false, signIn: true});
    const input = {organizerName: state.brand.trim().replace(/\s+/gu, " ").slice(0, 120), marketId: state.cityId ?? ""};
    if (!workspace || workspace.input.organizerName !== input.organizerName || workspace.input.marketId !== input.marketId) {
      workspace = {action: action("workspace.ensure"), input, hash: null};
    }
    await workspaceStep.preview();
  }

  async function begin(): Promise<void> {
    setFrame({busy: true});
    const caller = await refreshCaller();
    if (!caller?.phoneNumber) return setFrame({busy: false, stage: {name: "account"}});
    // A verified visitor goes straight to the tool: it answers no_workspace when they have no profile yet.
    await options.run();
  }

  const guarded: TryItFrame<State>["guarded"] = (work) => async (...args) => {
    try {
      await work(...args);
    } catch {
      stop("failed");
    }
  };

  const flow: TryItFrameFlow<State> = {
    getState: () => state,
    subscribe(listener) {
      listeners.add(listener);
      return () => listeners.delete(listener);
    },
    setBrand: (value) => setFrame({brand: value, fields: {...state.fields, brand: undefined}}),
    setCity: (cityId) => setFrame({cityId, fields: {...state.fields, city: undefined}}),
    continueAccount: guarded(continueAccount),
    signedIn: guarded(async () => {
      setFrame({signIn: false});
      await continueAccount();
    }),
    closeSignIn: () => setFrame({signIn: false}),
    confirmWorkspace: guarded(() => workspaceStep.apply()),
    retry: guarded(async () => {
      if (state.busy) return;
      // Nothing was sent yet, such as a file the browser could not read: run the tool again.
      if (!last) return options.run();
      await (last.applied ? last.step.apply() : last.step.preview());
    }),
    startOver() {
      drop();
      last = null;
      set({busy: false, signIn: false, fields: {}, stage: {name: "start"}, ...options.reset()} as unknown as Partial<State>);
    },
    resume() {
      disposed = false;
    },
    dispose() {
      // React may unmount and mount the same component again (StrictMode), so
      // a disposed flow can resume; a call still in flight is dropped either way.
      disposed = true;
      drop();
    },
  };

  return {flow, state: () => state, set, stop, action, begin, refreshCaller, needWorkspace, call, during, drop, guarded};
}
