import {createContext, createElement, useContext, type ReactNode} from "react";
import {createTryItCommandClient} from "../../../shared/api/tryItCommands";
import {submitWith, useTryItFrame} from "../../tryIt/controllers/useTryItFrame";
import {createPastSalesFlow, type PastSalesFlowDeps, type PastSalesFlowState} from "../model/pastSalesFlow";

/** What the report tool runs against: the site's command client unless a story or test provides another. */
export type PastSalesToolDeps = Omit<PastSalesFlowDeps, "client"> & Partial<Pick<PastSalesFlowDeps, "client">>;
const pastSalesDepsContext = createContext<PastSalesToolDeps>({});

/**
 * Gives the report tool inside `children` these dependencies.
 *
 * @internal stories and tests answer the commands themselves
 */
export function providePastSalesDeps(deps: PastSalesToolDeps, children: ReactNode): ReactNode {
  return createElement(pastSalesDepsContext.Provider, {value: deps}, children);
}

/** Owns Reports' export upload on the page: its flow (../model/pastSalesFlow) on the shared frame, and the form handlers the view binds. */
export function usePastSalesToolController() {
  const deps = useContext(pastSalesDepsContext);
  const frame = useTryItFrame("report", () => createPastSalesFlow({...deps, client: deps.client ?? createTryItCommandClient()}),
    ({stage, file, details}: PastSalesFlowState) => ({
      hasInput: file !== null || Object.values(details).some((value) => value !== null && value !== ""),
      resultShown: stage.name === "review" || stage.name === "done",
    }));
  const {flow} = frame;
  return {...frame, submit: submitWith(() => flow.submit()), submitMapping: submitWith(() => flow.submitMapping())};
}
export type PastSalesToolController = ReturnType<typeof usePastSalesToolController>;
