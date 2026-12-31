import {createContext, createElement, useContext, type ReactNode} from "react";
import {createTryItCommandClient} from "../../../shared/api/tryItCommands";
import {submitWith, useTryItFrame} from "./useTryItFrame";
import {tryItSessionDraft} from "./useTryItToolController";
import {createNightPlanFlow, siteNightRehearsal, type NightPlanFlowDeps, type NightPlanFlowState} from "../model/nightPlanFlow";

/** What the tool runs against: the site's command client and practice session starter unless a story or test provides others. */
export type NightPlanDeps = Partial<NightPlanFlowDeps>;
const nightPlanDepsContext = createContext<NightPlanDeps>({});

/**
 * Gives the plan-a-night tool inside `children` these dependencies.
 *
 * @internal stories and tests answer the calls themselves
 */
export function provideNightPlanDeps(deps: NightPlanDeps, children: ReactNode): ReactNode {
  return createElement(nightPlanDepsContext.Provider, {value: deps}, children);
}

/** Owns the plan-a-night tool on a page: its flow (../model/nightPlanFlow) on the shared frame, and the form handler the view binds. */
export function useNightPlanController() {
  const deps = useContext(nightPlanDepsContext);
  const frame = useTryItFrame("night", () => createNightPlanFlow({
    ...deps,
    client: deps.client ?? createTryItCommandClient(),
    rehearse: deps.rehearse ?? siteNightRehearsal,
    remembered: deps.remembered ?? tryItSessionDraft,
  }), ({stage, format, guests, save}: NightPlanFlowState) => ({
    hasInput: format !== null || guests.trim() !== "",
    resultShown: stage.name === "plan",
    // This tool has no claim link: the plan saved on the visitor's draft event is its last step.
    claimed: save.name === "saved",
  }));
  const {flow} = frame;
  return {...frame, submit: submitWith(() => flow.submit())};
}
export type NightPlanController = ReturnType<typeof useNightPlanController>;
