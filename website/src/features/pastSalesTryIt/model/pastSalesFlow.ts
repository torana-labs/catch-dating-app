import type {TryItAction, TryItCommandClient, TryItProblem} from "../../../shared/api/tryItCommands";
import {
  createTryItFrame,
  emptyTryItFrameState,
  type TryItFrameFlow,
  type TryItFrameStage,
  type TryItFrameState,
  type TryItStep,
} from "../../tryIt/model/tryItFrame";
import {
  emptyPastSalesDetails,
  emptyPastSalesMapping,
  guessPastSalesMapping,
  pastSalesBase64,
  pastSalesDetailsInput,
  pastSalesFileProblem,
  pastSalesMappingProblems,
  pastSalesToday,
  type PastSalesDetailField,
  type PastSalesDetailProblem,
  type PastSalesDetails,
  type PastSalesFile,
  type PastSalesFileProblem,
  type PastSalesImport,
  type PastSalesInput,
  type PastSalesMapping,
  type PastSalesMappingField,
  type PastSalesMappingProblem,
  type PastSalesReport,
  type PastSalesReviewRow,
} from "./pastSalesModel";

/**
 * Reports' export upload, on the try-it tools' shared frame
 * (features/tryIt/model/tryItFrame.ts), which owns the phone step, the
 * private profile and the retries. This part adds:
 *
 * 1. The visitor chooses their export and, if they like, names the night,
 *    its date, a ticket price for rows with no amount and what their
 *    current tool charges. The file stays in the page until step 3.
 * 2. The frame's account step, when no phone is verified by code yet.
 * 3. sales.import-past previews: the file goes to the command, which stores
 *    nothing. `needs_input` asks for a profile (no_workspace) or the file's
 *    columns (needsMapping, with its headers and their shapes); `previewed`
 *    shows the report, and any rows that need a look, which the visitor can
 *    leave out (excludedRowIds) before saving.
 * 4. Saving applies with the same key and the preview's hash. A changed
 *    preview previews again; a retry after an unknown outcome sends the same
 *    key, so the server replays instead of saving the night twice.
 */

/** Why a step stopped: a command client problem (with the command's reason, when it gave one) or its refusal. */
export type PastSalesStopReason = TryItProblem | "refused";

export type PastSalesStage =
  /** A stop's `code` is the command's own reason (its details.reason, or result.reasons on a refusal), when it gave one. */
  | TryItFrameStage<PastSalesStopReason>
  | {readonly name: "mapping"; readonly headers: readonly string[]; readonly shapes: readonly string[]}
  | {readonly name: "review"; readonly report: PastSalesReport; readonly rows: readonly PastSalesReviewRow[]}
  | {readonly name: "done"; readonly report: PastSalesReport; readonly eventId: string; readonly imported: PastSalesImport | null};

export interface PastSalesFlowState extends TryItFrameState<PastSalesStage> {
  /** The chosen file's name and size; the file itself stays inside the flow. */
  readonly file: {readonly name: string; readonly size: number} | null;
  readonly details: PastSalesDetails;
  readonly mapping: PastSalesMapping;
  readonly fields: TryItFrameState["fields"] & {readonly file?: PastSalesFileProblem};
  readonly detailProblems: Readonly<Partial<Record<PastSalesDetailField, PastSalesDetailProblem>>>;
  readonly mappingProblems: Readonly<Partial<Record<PastSalesMappingField, PastSalesMappingProblem>>>;
}

export interface PastSalesFlowDeps {
  readonly client: TryItCommandClient;
  readonly newKey?: () => string;
  /** The file's bytes; the browser's own reader unless a test gives one. */
  readonly readFile?: (file: File) => Promise<Uint8Array>;
  /** Today as YYYY-MM-DD in the market's timezone, the latest date the command takes. */
  readonly today?: () => string;
}

export interface PastSalesFlow extends TryItFrameFlow<PastSalesFlowState> {
  chooseFile(file: File | null): void;
  setDetail<K extends PastSalesDetailField>(field: K, value: PastSalesDetails[K]): void;
  setMapping(field: PastSalesMappingField, column: number | null): void;
  /** Step 1: the file and the night's details are in. */
  submit(): Promise<void>;
  /** The columns are chosen: preview again with them. */
  submitMapping(): Promise<void>;
  /** Leaves the rows that need a look out of the report, and previews again. */
  leaveOutRows(): Promise<void>;
  /** Saves the previewed night. */
  confirm(): Promise<void>;
}

async function browserReadFile(file: File): Promise<Uint8Array> {
  if (typeof file.arrayBuffer === "function") return new Uint8Array(await file.arrayBuffer());
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(new Uint8Array(reader.result as ArrayBuffer));
    reader.onerror = () => reject(reader.error ?? new Error("The file could not be read."));
    reader.readAsArrayBuffer(file);
  });
}

/** Reasons the command gives for an apply whose preview no longer holds: preview again and show what is true now. */
const previewAgainReasons = new Set(["needs_review", "needs_mapping"]);

/** One file asked about: its action is kept across re-previews (columns, rows left out) and the apply. */
interface Sales {
  readonly file: File;
  readonly action: TryItAction<"sales.import-past">;
  encoded: PastSalesFile | null;
  details: Omit<PastSalesInput, "file">;
  mapping: PastSalesMapping | null;
  excludedRowIds: readonly string[];
  input: PastSalesInput | null;
  hash: string | null;
}

export function createPastSalesFlow(deps: PastSalesFlowDeps): PastSalesFlow {
  const readFile = deps.readFile ?? browserReadFile;
  const today = deps.today ?? (() => pastSalesToday());
  // The file stays here, never in the rendered state, and goes only to the command.
  let chosen: File | null = null;
  let sales: Sales | null = null;

  const choices = {mapping: emptyPastSalesMapping, detailProblems: {}, mappingProblems: {}};
  const frame = createTryItFrame<PastSalesFlowState>({
    client: deps.client,
    newKey: deps.newKey,
    initial: {...emptyTryItFrameState, ...choices, file: null, details: emptyPastSalesDetails},
    run: () => salesStep.preview(),
    reset() {
      sales = null;
      return choices;
    },
  });
  const {set, state, stop, guarded} = frame;

  // --- sales.import-past ----------------------------------------------------------------------

  const salesStep: TryItStep = {
    async preview(attempt = 1) {
      const current = sales;
      if (!current) return;
      set({busy: true});
      if (!current.encoded) {
        const read = await frame.during(() => readFile(current.file));
        if (!read) return;
        current.encoded = {fileName: current.file.name, contentBase64: pastSalesBase64(read.value)};
      }
      const input: PastSalesInput = {
        file: current.encoded,
        ...current.details,
        ...(current.mapping ? {mapping: current.mapping} : {}),
        ...(current.excludedRowIds.length ? {excludedRowIds: [...current.excludedRowIds]} : {}),
      };
      current.input = input;
      current.hash = null;
      const response = await frame.call(salesStep, false, attempt, () => current.action.preview(input));
      if (!response) return;
      const {status, summary, result} = response;
      if (status === "needs_input" && result.reasons.includes("no_workspace")) return frame.needWorkspace();
      if (status === "needs_input" && result.needsMapping) {
        const mapping = current.mapping ?? guessPastSalesMapping(result.headers, result.columnShapes);
        return set({busy: false, mapping, mappingProblems: {}, stage: {name: "mapping", headers: result.headers, shapes: result.columnShapes}});
      }
      if (status !== "previewed" || !result.report) return stop("refused", summary, result.reasons[0] ?? null);
      current.hash = response.previewHash;
      set({busy: false, stage: {name: "review", report: result.report, rows: result.rowsNeedingReview}});
    },
    async apply(attempt = 1) {
      if (!sales?.hash || !sales.input) return salesStep.preview();
      const {action, input, hash} = sales;
      const response = await frame.call(salesStep, true, attempt, () => action.apply(input, hash));
      if (!response) return;
      const {status, summary, result: {eventId, report, reasons, import: imported}} = response;
      if ((status !== "applied" && status !== "replayed") || !eventId || !report) return stop("refused", summary, reasons[0] ?? null);
      set({busy: false, stage: {name: "done", report, eventId, imported}});
    },
    restart: () => sales?.action.restart(),
    previewAgain: ({reason}) => reason !== null && previewAgainReasons.has(reason),
  };

  return {
    ...frame.flow,
    chooseFile(file) {
      chosen = file;
      set({file: file ? {name: file.name, size: file.size} : null,
        fields: {...state().fields, file: file ? pastSalesFileProblem(file) ?? undefined : undefined}});
    },
    setDetail: (field, value) => set({details: {...state().details, [field]: value}, detailProblems: {...state().detailProblems, [field]: undefined}}),
    setMapping: (field, column) => set({mapping: {...state().mapping, [field]: column}, mappingProblems: {}}),
    submit: guarded(async () => {
      if (state().busy) return;
      const fileProblem = pastSalesFileProblem(chosen);
      const {problems, input} = pastSalesDetailsInput(state().details, today());
      set({fields: fileProblem ? {file: fileProblem} : {}, detailProblems: problems});
      if (fileProblem || !chosen || Object.keys(problems).length > 0) return;
      if (sales?.file !== chosen) {
        sales = {file: chosen, action: frame.action("sales.import-past"), encoded: null, details: input,
          mapping: null, excludedRowIds: [], input: null, hash: null};
      }
      sales.details = input;
      await frame.begin();
    }),
    submitMapping: guarded(async () => {
      if (state().busy || !sales) return;
      const problems = pastSalesMappingProblems(state().mapping);
      set({mappingProblems: problems});
      if (Object.keys(problems).length > 0) return;
      sales.mapping = state().mapping;
      await salesStep.preview();
    }),
    leaveOutRows: guarded(async () => {
      const {busy, stage} = state();
      if (busy || !sales || stage.name !== "review") return;
      const ids = new Set([...sales.excludedRowIds, ...stage.rows.map((row) => row.rowId)]);
      sales.excludedRowIds = [...ids].slice(0, 250);
      await salesStep.preview();
    }),
    confirm: guarded(async () => {
      const {busy, stage} = state();
      if (!busy && stage.name === "review" && stage.rows.length === 0) await salesStep.apply();
    }),
  };
}
