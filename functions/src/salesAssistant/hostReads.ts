import {salesErrorDetails} from "../admin/sales/errors";
import {executeSalesRead, type SalesServiceDeps} from
  "../admin/sales/service";
import {HttpsError} from "firebase-functions/v2/https";
import {HOSTS_PER_READ} from "./actionSchemas";
import {coversOrganizer, GatewayError, outsideHosts,
  type AssistantPrincipal} from "./gateway";

/**
 * Reads several hosts, each exactly as hosts.get reads one, with its own
 * authorization. A host that can't be read says why and stops nothing else.
 */
export async function readHosts(principal: AssistantPrincipal,
  payload: Record<string, unknown>, deps: SalesServiceDeps):
  Promise<Record<string, unknown>> {
  const ids = payload.organizerIds;
  if (Object.keys(payload).length !== 1 || !Array.isArray(ids) ||
      !ids.length || ids.length > HOSTS_PER_READ ||
      new Set(ids).size !== ids.length ||
      ids.some((id) => typeof id !== "string")) {
    throw new GatewayError(400, "Send organizerId, or organizerIds with 1 " +
      `to ${HOSTS_PER_READ} different hosts.`);
  }
  if (ids.some((id) => !coversOrganizer(principal, id))) throw outsideHosts();
  return {hosts: await Promise.all((ids as string[]).map(async (id) => {
    try {
      return {organizerId: id, ...await executeSalesRead(principal,
        "hosts.get", {organizerId: id}, deps)};
    } catch (error) {
      // An ended delegation stops the whole call; a missing host doesn't.
      if (!(error instanceof HttpsError) ||
          error.code === "permission-denied") throw error;
      return {organizerId: id, error: salesErrorDetails(error)?.code ??
        error.code, message: error.message};
    }
  }))};
}
