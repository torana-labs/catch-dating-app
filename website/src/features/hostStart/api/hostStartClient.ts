import {
  createTryItAction,
  createTryItCommandClient,
  tryItIdempotencyKey,
  tryItProblemFor,
  type TryItCommandClient,
  type TryItProblem,
} from "../../../shared/api/tryItCommands";
import type {EventPlanInput, OrganizerPaymentConnections} from "../../../shared/firebase/firebase";
import type {HostedOrganizerRow} from "../../../shared/firebase/firebaseReadModels";

/** Where an organizer's Razorpay connection stands. */
export type HostPaymentsState = "none" | "waiting" | "ready" | "unavailable";

/** A step that stopped: the command client's problem, or the command's own words when it refused. */
export class HostStartError extends Error {
  readonly problem: TryItProblem;
  readonly lines: readonly string[];
  constructor(problem: TryItProblem, lines: readonly string[] = []) {
    super(lines[0] ?? problem);
    this.name = "HostStartError";
    this.problem = problem;
    this.lines = lines;
  }

  /** Any thrown call as a stop with a problem to word. */
  static from(error: unknown): HostStartError {
    return error instanceof HostStartError ? error : new HostStartError(tryItProblemFor(error).problem);
  }
}

/** What signing up in the browser runs against: the same commands the try-it tools, assistants and the Host app use. */
export interface HostStartClient {
  /** The try-it command client, which also reads an event from a link. */
  readonly commands: TryItCommandClient;
  organizers(uid: string): Promise<readonly HostedOrganizerRow[]>;
  /** workspace.ensure: the account's page, made now or already theirs. */
  createOrganizer(input: {organizerName: string; marketId: string}): Promise<{organizerId: string; name: string}>;
  /** event.plan: a private draft, or a change to one; answers its event id. */
  draftEvent(input: EventPlanInput): Promise<string>;
  payments(organizerId: string): Promise<HostPaymentsState>;
  /** A one-use Razorpay sign-in link. */
  connectPayments(organizerId: string): Promise<string>;
}

type PlanCalls = Pick<typeof import("../../../shared/firebase/firebase"), "previewEventPlan" | "saveEventPlan">;
const sitePlan = async (): Promise<PlanCalls> => import("../../../shared/firebase/firebase");

/** The first value a listener gives, which then stops. */
async function readOrganizers(uid: string): Promise<readonly HostedOrganizerRow[]> {
  const {watchHostedOrganizers} = await import("../../../shared/firebase/firebaseReadModels");
  return new Promise((resolve, reject) => {
    const listening: Promise<() => void> = watchHostedOrganizers(uid, (rows) => {
      resolve(rows);
      void listening.then((stop) => stop());
    }, reject);
    listening.catch(reject);
  });
}

export function paymentsState({available, connections}: Pick<OrganizerPaymentConnections, "available" | "connections">): HostPaymentsState {
  if (connections.some(({status}) => status === "ready")) return "ready";
  if (!available) return "unavailable";
  return connections.some(({status}) => status === "connecting" || status === "needsAttention") ? "waiting" : "none";
}

/** The page is created at most this many times over a change between its preview and its save. */
const workspaceTries = 2;

/**
 * The site's client. Each request keeps one idempotency key until it is
 * saved, so pressing again after a lost connection finishes the same request
 * instead of making a second page or event.
 */
export function createHostStartClient({commands = createTryItCommandClient(), organizers = readOrganizers, plan = sitePlan, newKey = tryItIdempotencyKey}: {
  commands?: TryItCommandClient; organizers?: HostStartClient["organizers"]; plan?: () => Promise<PlanCalls>; newKey?: () => string;
} = {}): HostStartClient {
  const keys = new Map<string, string>();
  const keyFor = (request: string) => {
    const key = keys.get(request) ?? newKey();
    keys.set(request, key);
    return key;
  };
  const payments = async (organizerId: string, action: "begin" | "list") =>
    (await import("../../../shared/firebase/firebase")).manageOrganizerPaymentConnection(organizerId, action);
  return {
    commands,
    organizers,
    async createOrganizer(input) {
      const request = `workspace:${JSON.stringify(input)}`;
      const action = createTryItAction(commands, "workspace.ensure", () => keyFor(request));
      for (let attempt = 1; ; attempt += 1) {
        const preview = await action.preview(input);
        if (!preview.ok) throw new HostStartError(preview.problem);
        const found = preview.response.result;
        if (found.exists) return {organizerId: found.organizerId, name: found.organizerName};
        const saved = await action.apply(input, preview.response.previewHash);
        if (saved.ok) {
          keys.delete(request);
          return {organizerId: saved.response.result.organizerId, name: saved.response.result.organizerName};
        }
        if (saved.problem !== "changed" || attempt >= workspaceTries) throw new HostStartError(saved.problem);
      }
    },
    async draftEvent(input) {
      const request = `event:${JSON.stringify(input)}`;
      const key = keyFor(request);
      try {
        const {previewEventPlan, saveEventPlan} = await plan();
        const preview = await previewEventPlan(key, input);
        if (preview.status !== "previewed") throw refused(preview);
        const saved = await saveEventPlan(key, input, preview.previewHash);
        if (!saved.result.eventId || (saved.status !== "applied" && saved.status !== "replayed")) throw refused(saved);
        keys.delete(request);
        return saved.result.eventId;
      } catch (error) {
        throw HostStartError.from(error);
      }
    },
    payments: async (organizerId) => paymentsState(await payments(organizerId, "list")),
    async connectPayments(organizerId) {
      const {authorizationUrl} = await payments(organizerId, "begin");
      if (!authorizationUrl?.startsWith("https://")) throw new HostStartError("failed");
      return authorizationUrl;
    },
  };
}

/** The command's own words for what is missing or can't be saved. */
function refused({result}: {result: {problems: readonly {message: string}[]}}): HostStartError {
  return new HostStartError("failed", result.problems.map(({message}) => message));
}
