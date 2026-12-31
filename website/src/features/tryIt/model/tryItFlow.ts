import type {TryItAction, TryItCommandClient, TryItCommandId, TryItInput, TryItProblem, TryItResponse} from "../../../shared/api/tryItCommands";
import {
  createTryItFrame,
  emptyTryItFrameState,
  type TryItAccountProblem,
  type TryItFrameFlow,
  type TryItFrameStage,
  type TryItFrameState,
  type TryItStep,
  type TryItSummary,
} from "./tryItFrame";
import {
  tryItKitLinks,
  tryItKitLinksProblem,
  tryItLink,
  type TryItFormFlag,
  type TryItKitLinksProblem,
  type TryItToolKind,
} from "./tryItModel";

/**
 * The link tools' flow, on the shared frame (./tryItFrame), which owns the
 * phone step, the private profile and the retries. This part adds:
 *
 * 1. The visitor pastes a link (and, for the kit, where they promote it).
 * 2. The frame's account step, when no phone is verified by code yet.
 * 3. The tool's command previews. `running` is polled with the same key;
 *    `needs_input` asks (choose_event lists the events; existing_listing
 *    sends them to claim; no_workspace goes back to step 2); `previewed`
 *    shows the plain-language summary; `refused` shows why.
 * 4. Confirming applies with the same key and the preview's hash. `aborted`
 *    (the result changed) previews again. A retry after an unknown outcome
 *    sends the same key, so the server replays instead of doing it twice.
 *
 * The kit (promotion.create-kit) needs an event the visitor manages, so it
 * follows an event import in the same workspace: the draft this tab made,
 * or one imported as its first step.
 *
 * The form tool (form.import-from-link) answers its preview at once, with
 * the draft form's outline and what the host rebuilds by hand (flags). Its
 * apply reads the form again: when the form changed since the preview the
 * server refuses (`changed`), the flow previews again with the same key, and
 * the review says the form changed.
 */

type OrganizerResponse = TryItResponse<"organizer.import-from-link">;
type EventResponse = TryItResponse<"event.import-from-link">;
type KitResponse = TryItResponse<"promotion.create-kit">;
type FormResponse = TryItResponse<"form.import-from-link">;
export type TryItFormOutline = NonNullable<FormResponse["result"]["form"]>;
export type TryItOrganizerProposal = NonNullable<OrganizerResponse["result"]["proposal"]>;
export type TryItOrganizerMatch = NonNullable<OrganizerResponse["result"]["match"]>;
export type TryItFoundEvent = EventResponse["result"]["events"][number];
export type TryItEventProposal = NonNullable<EventResponse["result"]["proposal"]>;
export type TryItKitResultLink = KitResponse["result"]["links"][number];

/** The private draft event an event import made, which the kit can use. */
export interface TryItDraftEvent {
  readonly uid: string;
  readonly eventId: string;
  readonly name: string;
  readonly localDate: string;
  readonly localStartTime: string;
}

/** Why a step stopped: a command client problem, a command's refusal (its own words), or a read that took too long. */
export type TryItStopReason = TryItProblem | "refused" | "slow";

export type TryItStage =
  | TryItFrameStage<TryItStopReason>
  | {readonly name: "choose"; readonly summary: TryItSummary; readonly events: readonly TryItFoundEvent[]}
  | {readonly name: "review"; readonly step: "organizer"; readonly summary: TryItSummary; readonly proposal: TryItOrganizerProposal;
    readonly match: TryItOrganizerMatch | null}
  | {readonly name: "review"; readonly step: "event"; readonly summary: TryItSummary; readonly proposal: TryItEventProposal}
  | {readonly name: "review"; readonly step: "kit"; readonly summary: TryItSummary; readonly links: readonly TryItKitResultLink[]}
  | {readonly name: "review"; readonly step: "form"; readonly summary: TryItSummary; readonly form: TryItFormOutline;
    readonly flags: readonly TryItFormFlag[]; readonly revised: boolean}
  | {readonly name: "channels"; readonly draft: TryItDraftEvent}
  | {readonly name: "done"; readonly step: "organizer"; readonly summary: TryItSummary; readonly proposal: TryItOrganizerProposal | null}
  | {readonly name: "done"; readonly step: "event"; readonly summary: TryItSummary; readonly draft: TryItDraftEvent; readonly proposal: TryItEventProposal}
  | {readonly name: "done"; readonly step: "kit"; readonly summary: TryItSummary; readonly draft: TryItDraftEvent; readonly links: readonly TryItKitResultLink[]}
  | {readonly name: "done"; readonly step: "form"; readonly summary: TryItSummary; readonly form: TryItFormOutline; readonly flags: readonly TryItFormFlag[]}
  | {readonly name: "listed"; readonly summary: TryItSummary; readonly match: TryItOrganizerMatch};

export type TryItFieldProblem = "linkRequired" | "linkInvalid" | TryItAccountProblem | TryItKitLinksProblem;

export interface TryItFlowState extends TryItFrameState<TryItStage> {
  readonly tool: TryItToolKind;
  readonly link: string;
  readonly channels: string;
  /** Entries of `channels` the visitor marked as a person (lowercased labels). */
  readonly people: ReadonlySet<string>;
  readonly fields: TryItFrameState["fields"] & {readonly link?: "linkRequired" | "linkInvalid"; readonly channels?: TryItKitLinksProblem};
  /** A draft event from this tab the kit can use without importing one. */
  readonly remembered: TryItDraftEvent | null;
}

export interface TryItFlowDeps {
  readonly client: TryItCommandClient;
  readonly newKey?: () => string;
  /** Waits between polls of a running read. */
  readonly wait?: (ms: number) => Promise<void>;
  readonly remembered?: {read(): TryItDraftEvent | null; write(draft: TryItDraftEvent): void};
  /** How long a running read is polled before the visitor is asked to try again. */
  readonly pollBudgetMs?: number;
}

export interface TryItFlow extends TryItFrameFlow<TryItFlowState> {
  setLink(value: string): void;
  setChannels(value: string): void;
  togglePerson(label: string): void;
  /** Step 1: the link (and channels) are in. */
  submit(): Promise<void>;
  chooseEvent(eventKey: string): Promise<void>;
  /** Applies the reviewed preview. */
  confirm(): Promise<void>;
  /** The kit: make links for the draft event. */
  makeLinks(): Promise<void>;
  /** The kit: use this tab's draft event instead of importing one. */
  useRemembered(): Promise<void>;
}

const defaultWait = (ms: number) => new Promise<void>((resolve) => setTimeout(resolve, ms));
const POLL_MIN_MS = 1_000;
const POLL_MAX_MS = 5_000;
const POLL_BUDGET_MS = 180_000;

/** What one link is imported with: its command's action, the event chosen on it and what the preview showed. */
interface Importing {
  readonly link: string;
  eventKey: string | null;
  hash: string | null;
  readonly organizer: TryItAction<"organizer.import-from-link"> | null;
  readonly event: TryItAction<"event.import-from-link"> | null;
  readonly form: TryItAction<"form.import-from-link"> | null;
  proposal: TryItOrganizerProposal | null;
  outline: {form: TryItFormOutline; flags: readonly TryItFormFlag[]} | null;
}

export function createTryItFlow(tool: TryItToolKind, deps: TryItFlowDeps): TryItFlow {
  const wait = deps.wait ?? defaultWait;
  const pollBudgetMs = deps.pollBudgetMs ?? POLL_BUDGET_MS;
  // One action per thing asked for: the import of one link, the kit for one event.
  let importing: Importing | null = null;
  let kit: {action: TryItAction<"promotion.create-kit">; input: TryItInput<"promotion.create-kit">; hash: string | null} | null = null;
  let draft: TryItDraftEvent | null = null;
  // The import's apply was refused because the source changed: the next review says so.
  let revised = false;

  const frame = createTryItFrame<TryItFlowState>({
    client: deps.client,
    newKey: deps.newKey,
    initial: {...emptyTryItFrameState, tool, link: "", channels: "", people: new Set(),
      remembered: tool === "kit" ? deps.remembered?.read() ?? null : null},
    async run() {
      if (tool === "kit" && draft) set({busy: false, stage: {name: "channels", draft}});
      else await importStep.preview();
    },
    reset() {
      revised = false;
      importing = null;
      kit = null;
      draft = null;
      return {};
    },
  });
  const {set, stop, state} = frame;

  // --- the tool's import ----------------------------------------------------------------------

  function importFor(link: string): Importing {
    if (!importing || importing.link !== link) {
      importing = {link, eventKey: null, hash: null, proposal: null, outline: null,
        organizer: tool === "organizer" ? frame.action("organizer.import-from-link") : null,
        event: tool === "event" || tool === "kit" ? frame.action("event.import-from-link") : null,
        form: tool === "form" ? frame.action("form.import-from-link") : null};
    }
    return importing;
  }

  type LinkCommand = "organizer.import-from-link" | "event.import-from-link" | "form.import-from-link";

  /** One preview's answer, polled with the same key while the read runs; null once the frame or this has dealt with it. */
  async function readLink<C extends LinkCommand>(attempt: number, action: TryItAction<C>, input: TryItInput<C>): Promise<TryItResponse<C> | null> {
    const started = Date.now();
    for (;;) {
      const response = await frame.call<TryItCommandId>(importStep, false, attempt, () => action.preview(input)) as TryItResponse<LinkCommand> | null;
      if (!response) return null;
      if (response.status === "running") {
        if (Date.now() - started > pollBudgetMs) {
          stop("slow", response.summary);
          return null;
        }
        set({stage: {name: "working", summary: response.summary}});
        const after = "pollAfterMs" in response.result ? response.result.pollAfterMs : null;
        if (!await frame.during(() => wait(Math.min(POLL_MAX_MS, Math.max(POLL_MIN_MS, after ?? POLL_MIN_MS))))) return null;
        continue;
      }
      if (response.status === "needs_input" && response.result.reasons.includes("no_workspace")) {
        frame.needWorkspace();
        return null;
      }
      return response as TryItResponse<C>;
    }
  }

  async function previewOrganizer(current: Importing, action: NonNullable<Importing["organizer"]>, attempt: number): Promise<void> {
    const response = await readLink(attempt, action, {link: current.link});
    if (!response) return;
    const {status, summary, result: {proposal, match}} = response;
    if (status === "needs_input" && match) return set({busy: false, stage: {name: "listed", summary, match}});
    if (status !== "previewed" || !proposal) return stop("refused", summary);
    current.hash = response.previewHash;
    current.proposal = proposal;
    set({busy: false, stage: {name: "review", step: "organizer", summary, proposal, match}});
  }

  const eventInput = (current: Importing) => ({link: current.link, ...(current.eventKey ? {eventKey: current.eventKey} : {})});

  async function previewEvent(current: Importing, action: NonNullable<Importing["event"]>, attempt: number): Promise<void> {
    const response = await readLink(attempt, action, eventInput(current));
    if (!response) return;
    const {status, summary, result: {events, proposal}} = response;
    if (status === "needs_input" && events.length > 0) return set({busy: false, stage: {name: "choose", summary, events}});
    if (status !== "previewed" || !proposal) return stop("refused", summary);
    current.hash = response.previewHash;
    set({busy: false, stage: {name: "review", step: "event", summary, proposal}});
  }

  async function previewForm(current: Importing, action: NonNullable<Importing["form"]>, attempt: number): Promise<void> {
    const response = await readLink(attempt, action, {link: current.link});
    if (!response) return;
    const {status, summary, result: {form, flags}} = response;
    const changed = revised;
    revised = false;
    if (status !== "previewed" || !form) return stop("refused", summary);
    current.hash = response.previewHash;
    current.outline = {form, flags};
    set({busy: false, stage: {name: "review", step: "form", summary, form, flags, revised: changed}});
  }

  async function applyOrganizer(current: Importing, action: NonNullable<Importing["organizer"]>, hash: string, attempt: number): Promise<void> {
    const response = await frame.call(importStep, true, attempt, () => action.apply({link: current.link}, hash));
    if (!response) return;
    const stored = response.result.proposal;
    // A long proposal is stored without its events: keep the reviewed one's.
    const proposal = stored ? {...stored, events: stored.events.length ? stored.events : current.proposal?.events ?? []} : current.proposal;
    set({busy: false, stage: {name: "done", step: "organizer", summary: response.summary, proposal}});
  }

  async function applyForm(current: Importing, action: NonNullable<Importing["form"]>, hash: string, attempt: number): Promise<void> {
    const response = await frame.call(importStep, true, attempt, () => action.apply({link: current.link}, hash));
    if (!response) return;
    const {status, summary, result} = response;
    const form = result.form ?? current.outline?.form ?? null;
    if (!result.formId || !form || (status !== "applied" && status !== "replayed")) return stop("failed", summary);
    set({busy: false, stage: {name: "done", step: "form", summary, form, flags: result.form ? result.flags : current.outline?.flags ?? []}});
  }

  async function applyEvent(current: Importing, action: NonNullable<Importing["event"]>, hash: string, attempt: number): Promise<void> {
    const response = await frame.call(importStep, true, attempt, () => action.apply(eventInput(current), hash));
    if (!response) return;
    const {summary, result: {eventId, proposal}} = response;
    if (!eventId || !proposal) return stop("failed", summary);
    draft = {uid: state().caller?.uid ?? "", eventId, name: proposal.name, localDate: proposal.localDate, localStartTime: proposal.localStartTime};
    deps.remembered?.write(draft);
    if (tool === "kit") set({busy: false, remembered: draft, stage: {name: "channels", draft}});
    else set({busy: false, stage: {name: "done", step: "event", summary, draft, proposal}});
  }

  const importStep: TryItStep = {
    async preview(attempt = 1) {
      const link = tryItLink(state().link, tool);
      if (!link) return set({busy: false, stage: {name: "start"}, fields: {link: "linkInvalid"}});
      const current = importFor(link);
      if (current.organizer) await previewOrganizer(current, current.organizer, attempt);
      else if (current.form) await previewForm(current, current.form, attempt);
      else if (current.event) await previewEvent(current, current.event, attempt);
    },
    async apply(attempt = 1) {
      const current = importing;
      if (!current?.hash) return importStep.preview();
      if (current.organizer) await applyOrganizer(current, current.organizer, current.hash, attempt);
      else if (current.form) await applyForm(current, current.form, current.hash, attempt);
      else if (current.event) await applyEvent(current, current.event, current.hash, attempt);
    },
    restart: () => (importing?.organizer ?? importing?.event ?? importing?.form)?.restart(),
    previewAgain: ({problem}) => problem === "existing_listing" || problem === "choose_event",
    changed() {
      revised = true;
    },
  };

  // --- promotion.create-kit -----------------------------------------------------------------

  const kitStep: TryItStep = {
    async preview(attempt = 1) {
      if (!draft) return;
      const links = tryItKitLinks(state().channels, state().people);
      const problem = tryItKitLinksProblem(links);
      if (problem) return set({busy: false, fields: {channels: problem}, stage: {name: "channels", draft}});
      const input = {eventId: draft.eventId, links};
      if (!kit || kit.input.eventId !== draft.eventId) kit = {action: frame.action("promotion.create-kit"), input, hash: null};
      kit.input = input;
      const current = kit;
      const response = await frame.call(kitStep, false, attempt, () => current.action.preview(input));
      if (!response) return;
      const {status, summary, result} = response;
      if (status === "previewed") {
        current.hash = response.previewHash;
        return set({busy: false, stage: {name: "review", step: "kit", summary, links: result.links}});
      }
      if (result.reasons.includes("duplicate_label")) return set({busy: false, fields: {channels: "channelsDuplicate"}, stage: {name: "channels", draft}});
      stop("refused", summary);
    },
    async apply(attempt = 1) {
      if (!kit?.hash || !draft) return kitStep.preview();
      const {action, input, hash} = kit;
      const response = await frame.call(kitStep, true, attempt, () => action.apply(input, hash));
      if (!response) return;
      if (response.status === "refused") return stop("refused", response.summary);
      set({busy: false, stage: {name: "done", step: "kit", summary: response.summary, draft, links: response.result.links}});
    },
    restart: () => kit?.action.restart(),
    previewAgain: ({problem}) => problem === "existing_listing" || problem === "choose_event",
  };

  const {guarded} = frame;
  return {
    ...frame.flow,
    setLink: (value) => set({link: value, fields: {...state().fields, link: undefined}}),
    setChannels: (value) => set({channels: value, fields: {...state().fields, channels: undefined}}),
    togglePerson(label) {
      const key = label.toLowerCase();
      const people = new Set(state().people);
      if (people.has(key)) people.delete(key); else people.add(key);
      set({people, fields: {...state().fields, channels: undefined}});
    },
    submit: guarded(async () => {
      if (state().busy) return;
      const link = !state().link.trim() ? "linkRequired" : tryItLink(state().link, tool) ? null : "linkInvalid";
      if (link) return set({fields: {link}});
      draft = null;
      await frame.begin();
    }),
    chooseEvent: guarded(async (eventKey) => {
      if (!importing || state().busy) return;
      importing.eventKey = eventKey;
      importing.hash = null;
      await importStep.preview();
    }),
    confirm: guarded(async () => {
      const {stage, busy} = state();
      if (busy || stage.name !== "review") return;
      await (stage.step === "kit" ? kitStep : importStep).apply();
    }),
    makeLinks: guarded(async () => {
      if (!state().busy) await kitStep.preview();
    }),
    useRemembered: guarded(async () => {
      const {remembered, busy} = state();
      if (!remembered || busy) return;
      set({busy: true});
      const caller = await frame.refreshCaller();
      if (!caller?.phoneNumber || caller.uid !== remembered.uid) return set({busy: false, remembered: null});
      draft = remembered;
      set({busy: false, stage: {name: "channels", draft}});
    }),
  };
}
