import {createContext, createElement, useContext, type ReactNode} from "react";
import {createTryItCommandClient} from "../../../shared/api/tryItCommands";
import {submitWith, useTryItFrame} from "../../tryIt/controllers/useTryItFrame";
import {createGuestImportFlow, type GuestImportFile, type GuestImportFlowDeps, type GuestImportFlowState} from "../model/guestImportFlow";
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

/** Owns one guest-list tool on a page: its flow (../model/guestImportFlow) on the shared frame, and the form handlers the view binds. */
export function useGuestImportController() {
  const deps = useContext(guestImportDepsContext);
  const frame = useTryItFrame("guests", () => createGuestImportFlow({...deps, client: deps.client ?? createTryItCommandClient()}),
    ({stage, file}: GuestImportFlowState) => ({hasInput: file !== null, resultShown: stage.name === "review" || stage.name === "done"}));
  const {flow} = frame;
  return {
    ...frame,
    chooseFile: (file: File | null) => flow.setFile(file ? browserGuestFile(file) : null),
    submit: submitWith(() => flow.submit()),
    submitMapping: submitWith(() => flow.submitMapping()),
  };
}
export type GuestImportController = ReturnType<typeof useGuestImportController>;
