import type {CallableRequest} from "firebase-functions/v2/https";

/** What a staff agent tool runs: a deployed Admin callable. */
export interface AdminCallable {
  run(request: CallableRequest<unknown>): unknown;
}

/** Callables by name, each loaded when first called. */
export type AdminCallables = Record<string, () => Promise<AdminCallable>>;

/** Some of one module's callables (../wiring/agentCallables.ts). */
export function from<K extends string>(load: () => Promise<
  Record<K, AdminCallable>>, names: readonly K[]): AdminCallables {
  return Object.fromEntries(names.map((name) =>
    [name, async () => (await load())[name]]));
}
