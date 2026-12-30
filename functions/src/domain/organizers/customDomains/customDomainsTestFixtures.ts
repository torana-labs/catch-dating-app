import type {CallableRequest} from "firebase-functions/v2/https";
import {FakeFirestore} from "../../../platform/testing/fakeFirestore";
import type {CustomHostnameProvider, ProviderHostname} from
  "./cloudflareSaas";
import type {CustomDomainRecord, DomainProbe} from "./domainPolicy";
import type {OwnerDomainDeps} from "./ownerDomains";

/** An organizer, DNS and a provider a test can steer. */
export const hostname = "www.example-events.test";
export const cnameTarget = "addresses.neutral.example";

export function domainWorld(options: {on?: boolean} = {}) {
  const world = {
    nowMillis: 1_700_000_000_000,
    on: options.on ?? true,
    /** "record" publishes what the record asks for. */
    dns: "none" as "none" | "record" | "elsewhere" | "down",
    provider: {status: "pending", ssl: "initializing",
      errors: [] as string[]} as {status: string; ssl: string;
      errors: string[]} | null,
    providerFailure: null as Error | null,
    removedAtProvider: [] as string[],
  };
  const store = new FakeFirestore({
    "organizers/organizer-1": {name: "Example Events", status: "active",
      archived: false, ownerUserId: "owner-1", hostUserIds: ["owner-1"],
      hostUserId: "owner-1", ownership: {state: "userCreated"},
      claim: {state: "unclaimed"}},
    "organizers/organizer-2": {name: "Other Events", status: "active",
      archived: false, ownerUserId: "owner-2", hostUserIds: ["owner-2"],
      hostUserId: "owner-2", ownership: {state: "programmatic"},
      claim: {state: "verified"}},
  });
  const db = store.asFirestore();
  const record = () =>
    store.get(`customDomains/${hostname}`) as CustomDomainRecord | undefined;
  const entry = (): ProviderHostname | null => world.provider && {
    id: "provider-entry-1", hostname, hostnameStatus: world.provider.status,
    sslStatus: world.provider.ssl, errors: world.provider.errors};
  const answer = async <T>(value: T): Promise<T> => {
    if (world.providerFailure) throw world.providerFailure;
    return value;
  };
  const provider: CustomHostnameProvider = {
    ensure: () => answer(entry()!),
    read: () => answer(entry()),
    remove: async (id) => {
      await answer(null);
      world.removedAtProvider.push(id);
    },
  };
  const probe = async (name: string): Promise<DomainProbe | null> => {
    if (world.dns === "down") return null;
    const current = record();
    return {hostname: name, checkedAtMillis: world.nowMillis,
      txtValues: world.dns === "none" || !current ? [] :
        [current.ownershipChallenge],
      cnameTarget: world.dns === "record" ? cnameTarget :
        world.dns === "elsewhere" ? "sites.elsewhere.example" : null};
  };
  const now = () => world.nowMillis;
  const deps: OwnerDomainDeps = {firestore: () => db, now, probe,
    setup: () => world.on ? {cnameTarget, provider} : null,
    checkRateLimit: async () => undefined};
  const changeOrganizer = (id: string, change: Record<string, unknown>) =>
    store.put(`organizers/${id}`, {...store.get(`organizers/${id}`),
      ...change});
  return {world, store, db, record, deps, changeOrganizer,
    advance: {db, now, probe, setup: {cnameTarget, provider}}};
}

export function asUser(uid: string, data: unknown): CallableRequest<unknown> {
  return {auth: {uid, token: {}}, data} as CallableRequest<unknown>;
}
