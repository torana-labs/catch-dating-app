import {createContext, createElement, useContext, useEffect, useState, useSyncExternalStore, type FormEvent, type ReactNode} from "react";
import {createTryItCommandClient} from "../../../shared/api/tryItCommands";
import {useTryItSteps} from "../../tryIt/controllers/useTryItSteps";
import {createGuestImportFlow, type GuestImportFile, type GuestImportFlow, type GuestImportFlowDeps, type GuestImportFlowState} from "../model/guestImportFlow";
import {guestFileBase64} from "../model/guestImportModel";

/** A file the browser chose, read as base64 only when the flow sends it. */
export function browserGuestFile(file: File): GuestImportFile {
  return {
    name: file.name,
    size: file.size,
    read: async () => guestFileBase64(new Uint8Array(await file.arrayBuffer())),
  };
}

/** What the tool runs against: the site's command client unless a story or test provides another. */
export type GuestImportToolDeps = Partial<GuestImportFlowDeps>;
const guestImportDepsContext = createContext<GuestImportToolDeps>({});

/**
 * Gives every guest-list tool inside `children` these dependencies.
 *
 * @internal stories and tests answer the commands themselves
 */
export function provideGuestImportDeps(deps: GuestImportToolDeps, children: ReactNode): ReactNode {
  return createElement(guestImportDepsContext.Provider, {value: deps}, children);
}

/**
 * Owns one guest-list tool on a page: its flow (./guestImportFlow), made
 * once and dropped with the component, and the form handlers the view binds.
 */
export function useGuestImportController() {
  const deps = useContext(guestImportDepsContext);
  const [flow] = useState<GuestImportFlow>(() => createGuestImportFlow({...deps, client: deps.client ?? createTryItCommandClient()}));
  useEffect(() => {
    flow.resume();
    return () => flow.dispose();
  }, [flow]);
  const state: GuestImportFlowState = useSyncExternalStore(flow.subscribe, flow.getState, flow.getState);
  const recordStep = useTryItSteps("guests", {
    started: state.stage.name !== "start" || state.file !== null,
    phoneAsked: state.stage.name === "account" && !state.caller?.phoneNumber,
    resultShown: state.stage.name === "review" || state.stage.name === "done",
  }, state.cityId);
  const submitWith = (work: () => Promise<void>) => (event?: FormEvent) => {
    event?.preventDefault();
    void work();
  };
  return {
    state,
    flow,
    recordStep,
    chooseFile: (file: File | null) => flow.setFile(file ? browserGuestFile(file) : null),
    submit: submitWith(() => flow.submit()),
    continueAccount: submitWith(() => flow.continueAccount()),
    submitMapping: submitWith(() => flow.submitMapping()),
  };
}
export type GuestImportController = ReturnType<typeof useGuestImportController>;
