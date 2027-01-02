import {useEffect, useState, useSyncExternalStore, type FormEvent} from "react";
import type {TryItFrameFlow, TryItFrameState} from "../model/tryItFrame";
import type {TryItToolKind} from "../model/tryItModel";
import {useTryItSteps, type RecordTryItStep, type TryItProgress} from "./useTryItSteps";

/** What the shared steps' view (../ui/TryItFrame) binds, whatever the tool. */
export interface TryItFrameController {
  readonly tool: TryItToolKind;
  readonly state: TryItFrameState;
  readonly flow: Omit<TryItFrameFlow<unknown>, "getState" | "subscribe">;
  readonly recordStep: RecordTryItStep;
  readonly continueAccount: (event?: FormEvent) => void;
}

/** A form's submit handler that runs one of the flow's steps. */
export function submitWith(work: () => Promise<void>) {
  return (event?: FormEvent) => {
    event?.preventDefault();
    void work();
  };
}

/** The steps every tool reaches the same way; the tool says when it has its input and when its result is up. */
export interface TryItOwnProgress {
  readonly hasInput: boolean;
  readonly resultShown: boolean;
  readonly claimed?: boolean;
}

/**
 * Owns one try-it tool on a page: its flow, made once and dropped with the
 * component, its measured steps, and the handlers the shared steps bind.
 */
export function useTryItFrame<State extends TryItFrameState, Flow extends TryItFrameFlow<State>>(tool: TryItToolKind, create: () => Flow,
  own: (state: State) => TryItOwnProgress) {
  const [flow] = useState(create);
  useEffect(() => {
    flow.resume();
    return () => flow.dispose();
  }, [flow]);
  const state = useSyncExternalStore(flow.subscribe, flow.getState, flow.getState);
  const {hasInput, resultShown, claimed} = own(state);
  const progress: TryItProgress = {
    started: hasInput || state.stage.name !== "start",
    phoneAsked: state.stage.name === "account" && !state.caller?.phoneNumber,
    resultShown,
    claimed,
  };
  const recordStep = useTryItSteps(tool, progress, state.cityId);
  return {tool, state, flow, recordStep, continueAccount: submitWith(() => flow.continueAccount())};
}
