import {executeSalesAction, executeSalesRead, type SalesServiceDeps} from
  "../admin/sales/service";
import type {
  SalesMutationAction, SalesReadAction,
} from "../admin/sales/types";
import {ALL_HOSTS_ACTIONS} from "./actions";
import {DEMO_ACTIONS, executeDemos} from "./demos";
import {DRAFTING_ACTIONS, executeDrafting} from "./drafting";
import type {AssistantAuthorization, AssistantGatewayDeps,
  AssistantPrincipal} from "./gateway";
import {readHosts} from "./hostReads";
import {executeProspecting} from "./prospecting";

/** What a door needs from its environment; a test supplies its own. */
export type DoorEnvironment =
  Pick<AssistantGatewayDeps, "db" | "verifyIdToken" | "getUser" | "now"> &
  Pick<SalesServiceDeps, "importDeps" | "outreachSuppression">;

/** Sends each action of the door to the module that serves it. */
export function assistantDeps(environment: DoorEnvironment):
  AssistantGatewayDeps {
  const {importDeps, outreachSuppression, ...door} = environment;
  const service = {importDeps, outreachSuppression};
  /** Prospecting, demos and drafting have their own modules; else null. */
  const ownAction = (db: FirebaseFirestore.Firestore,
    principal: AssistantPrincipal, action: string,
    payload: Record<string, unknown>, now: () => Date,
    authorization: AssistantAuthorization): Promise<unknown> | null => {
    if (DEMO_ACTIONS.includes(action)) {
      return executeDemos(db, principal, action, payload, now, authorization,
        door.getUser);
    }
    if (ALL_HOSTS_ACTIONS.includes(action)) {
      return executeProspecting(db, principal, action, payload, now,
        authorization, importDeps);
    }
    if (DRAFTING_ACTIONS.includes(action)) {
      return executeDrafting(db, principal, action, payload, now,
        authorization, outreachSuppression);
    }
    return null;
  };
  return {
    ...door,
    executeRead: (db, principal, action, payload, authorization) => {
      const own = ownAction(db, principal, action, payload, door.now,
        authorization);
      if (own) return own;
      const deps: SalesServiceDeps = {firestore: () => db, now: door.now,
        ...service, ...authorization};
      return action === "hosts.get" && "organizerIds" in payload ?
        readHosts(principal, payload, deps) :
        executeSalesRead(principal, action as SalesReadAction, payload, deps);
    },
    executeAction: (db, principal, action, payload, now, authorization) =>
      ownAction(db, principal, action, payload, () => now, authorization) ??
      executeSalesAction(principal, action as SalesMutationAction, payload,
        {firestore: () => db, now: () => now, ...service, ...authorization}),
  };
}
