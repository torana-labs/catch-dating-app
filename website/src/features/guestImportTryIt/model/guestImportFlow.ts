import type {TryItAction, TryItCommandClient, TryItProblem} from "../../../shared/api/tryItCommands";
import {
  createTryItFrame,
  emptyTryItFrameState,
  type TryItAccountProblem,
  type TryItFrameFlow,
  type TryItFrameStage,
  type TryItFrameState,
  type TryItStep,
  type TryItSummary,
} from "../../tryIt/model/tryItFrame";
import {
  emptyGuestMapping,
  guestFileProblem,
  guestMappingProblem,
  guestStartingMapping,
  isGuestFileRefusal,
  isGuestMappingRefusal,
  type GuestColumnShape,
  type GuestFileProblem,
  type GuestFileRefusal,
  type GuestImportInput,
  type GuestImportResult,
  type GuestMappedField,
  type GuestMapping,
  type GuestMappingProblem,
} from "./guestImportModel";

/**
 * The guest-list try-it tool's flow (guests.import-list, website surface),
 * on the try-it tools' shared frame (features/tryIt/model/tryItFrame.ts),
 * which owns the phone step, the private profile and the retries. This part
 * adds:
 *
 * 1. The visitor chooses a CSV or Excel file. It is checked in the browser
 *    (type, empty, 5 MB) and sent nowhere yet.
 * 2. The frame's account step, when no phone is verified by code yet. The
 *    file is read and sent only after this step.
 * 3. guests.import-list previews with no event named, so the guests go on
 *    the workspace's private draft event. `needs_input` (needsMapping) asks
 *    which column is which and previews again with the visitor's mapping;
 *    `previewed` shows the review: counts, columns, rows that need a look
 *    (which the visitor can leave out and preview again), and the merge
 *    and tag suggestions. A no_workspace refusal goes back to step 2.
 * 4. Saving applies with the same idempotency key and the preview's hash
 *    (`confirm.previewHash`), sending exactly the input that was previewed.
 *    A changed preview or a needs_review refusal previews again; a retry
 *    after an unknown outcome sends the same key, so the server replays.
 */

/** A chosen file: its name and size for the checks, and its bytes as base64 on demand. */
export interface GuestImportFile {
  readonly name: string;
  readonly size: number;
  read(): Promise<string>;
}

/** Why a step stopped: a command client problem, a refused file by its reason, or another refusal the command names. */
export type GuestImportStopReason = TryItProblem | GuestFileRefusal | "city_unavailable" | "intake_refused" | "unreadable";

export type GuestImportStage =
  | TryItFrameStage<GuestImportStopReason>
  | {readonly name: "mapping"; readonly summary: TryItSummary; readonly headers: readonly string[]; readonly shapes: readonly GuestColumnShape[]}
  | {readonly name: "review"; readonly summary: TryItSummary; readonly result: GuestImportResult}
  | {readonly name: "done"; readonly summary: TryItSummary; readonly result: GuestImportResult};

type GuestFileFieldProblem = "fileRequired" | GuestFileProblem | "fileUnreadable";
type GuestMappingFieldProblem = GuestMappingProblem | "invalidMapping";
export type GuestImportFieldProblem = GuestFileFieldProblem | GuestMappingFieldProblem | TryItAccountProblem;

export interface GuestImportFlowState extends TryItFrameState<GuestImportStage> {
  /** The chosen file's name and size; its bytes stay in the flow. */
  readonly file: {readonly name: string; readonly size: number} | null;
  readonly fields: TryItFrameState["fields"] & {readonly file?: GuestFileFieldProblem; readonly mapping?: GuestMappingFieldProblem};
  /** The visitor's column choice, sent once they make one. */
  readonly mapping: GuestMapping;
  /** Rows the visitor leaves out of this import, by rowId. */
  readonly excluded: ReadonlySet<string>;
}

export interface GuestImportFlowDeps {
  readonly client: TryItCommandClient;
  readonly newKey?: () => string;
}

export interface GuestImportFlow extends TryItFrameFlow<GuestImportFlowState> {
  /** Step 1: a file was chosen (or the choice cleared). */
  setFile(file: GuestImportFile | null): void;
  /** Step 1 done: read the list (after the phone step, when it is still to do). */
  submit(): Promise<void>;
  setColumn(field: GuestMappedField, column: number | null): void;
  /** The visitor chose the columns: preview again with them. */
  submitMapping(): Promise<void>;
  /** Leaves a row out of this import, or puts it back. */
  toggleExcluded(rowId: string): void;
  /** Previews again with the rows the visitor left out. */
  previewAgain(): Promise<void>;
  /** Saves the reviewed preview. */
  confirm(): Promise<void>;
}

export function createGuestImportFlow(deps: GuestImportFlowDeps): GuestImportFlow {
  let chosen: GuestImportFile | null = null;
  // One action per file: kept across the column choice, re-previews, the save and its retries.
  let importing: {action: TryItAction<"guests.import-list">; content: string | null; input: GuestImportInput | null; hash: string | null} | null = null;
  // The visitor's columns go with every call once they chose them.
  let mapped = false;
  // The last column choice asked for, so a refused choice goes back to it.
  let mappingStage: Extract<GuestImportStage, {name: "mapping"}> | null = null;

  const choices = () => ({mapping: emptyGuestMapping, excluded: new Set<string>()});
  const frame = createTryItFrame<GuestImportFlowState>({
    client: deps.client,
    newKey: deps.newKey,
    initial: {...emptyTryItFrameState, ...choices(), file: null},
    run: () => importStep.preview(),
    reset() {
      importing = null;
      mapped = false;
      mappingStage = null;
      return choices();
    },
  });
  const {set, state, stop, guarded} = frame;

  // --- guests.import-list -------------------------------------------------------------------

  /** The file's bytes, read once per file; null (and the file step) when the browser cannot read them. */
  async function fileContent(current: NonNullable<typeof importing>, file: GuestImportFile): Promise<string | null> {
    if (current.content === null) {
      const read = await frame.during(() => file.read().catch(() => ""));
      if (!read) return null;
      if (!read.value) {
        set({busy: false, stage: {name: "start"}, fields: {file: "fileUnreadable"}});
        return null;
      }
      current.content = read.value;
    }
    return current.content;
  }

  function importInput(fileName: string, contentBase64: string): GuestImportInput {
    const excludedRowIds = [...state().excluded].sort();
    return {
      file: {fileName, contentBase64},
      ...(mapped ? {mapping: {...state().mapping}} : {}),
      ...(excludedRowIds.length ? {excludedRowIds} : {}),
    };
  }

  const importStep: TryItStep = {
    async preview(attempt = 1) {
      set({busy: true, stage: {name: "working", summary: null}});
      if (!chosen) return;
      importing ??= {action: frame.action("guests.import-list"), content: null, input: null, hash: null};
      const current = importing;
      const file = chosen;
      const content = await fileContent(current, file);
      if (!content) return;
      const input = importInput(file.name, content);
      current.input = input;
      current.hash = null;
      const response = await frame.call(importStep, false, attempt, () => current.action.preview(input));
      if (!response) return;
      const {status, summary, result} = response;
      if (status === "needs_input" || result.needsMapping) {
        mappingStage = {name: "mapping", summary, headers: result.headers, shapes: result.columnShapes};
        return set({busy: false, mapping: mapped ? state().mapping : guestStartingMapping(result), stage: mappingStage});
      }
      if (status === "applied" || status === "replayed") return set({busy: false, stage: {name: "done", summary, result}});
      current.hash = response.previewHash;
      set({busy: false, stage: {name: "review", summary, result}});
    },
    async apply(attempt = 1) {
      if (!importing?.hash || !importing.input) return importStep.preview();
      const {action, input, hash} = importing;
      const response = await frame.call(importStep, true, attempt, () => action.apply(input, hash));
      if (response) set({busy: false, stage: {name: "done", summary: response.summary, result: response.result}});
    },
    restart: () => importing?.action.restart(),
    // Apply found rows that need a look.
    previewAgain: ({reason}) => reason === "needs_review",
    handled({problem, reason}) {
      if (reason === "needs_review") return false;
      if (problem === "invalid") {
        if (isGuestMappingRefusal(reason) && mappingStage) set({busy: false, stage: mappingStage, fields: {mapping: "invalidMapping"}});
        else stop(isGuestFileRefusal(reason) ? reason : "unreadable");
        return true;
      }
      if (reason !== "city_unavailable" && reason !== "intake_refused") return false;
      stop(reason);
      return true;
    },
  };

  return {
    ...frame.flow,
    setFile(file) {
      const problem = file ? guestFileProblem(file) : null;
      chosen = file && !problem ? file : null;
      frame.flow.startOver();
      set({file: chosen ? {name: chosen.name, size: chosen.size} : null, fields: problem ? {file: problem} : {}});
    },
    submit: guarded(async () => {
      if (state().busy) return;
      if (chosen) await frame.begin();
      else set({fields: {file: state().fields.file ?? "fileRequired"}});
    }),
    setColumn: (field, column) => set({mapping: {...state().mapping, [field]: column}, fields: {...state().fields, mapping: undefined}}),
    submitMapping: guarded(async () => {
      if (state().busy || state().stage.name !== "mapping") return;
      const problem = guestMappingProblem(state().mapping);
      if (problem) return set({fields: {mapping: problem}});
      mapped = true;
      await importStep.preview();
    }),
    toggleExcluded(rowId) {
      if (state().busy) return;
      const excluded = new Set(state().excluded);
      if (excluded.has(rowId)) excluded.delete(rowId); else excluded.add(rowId);
      set({excluded});
    },
    previewAgain: guarded(async () => {
      if (!state().busy && state().stage.name === "review") await importStep.preview();
    }),
    confirm: guarded(async () => {
      const {busy, stage} = state();
      if (!busy && stage.name === "review" && stage.result.eligibleForApply) await importStep.apply();
    }),
  };
}
