import {OperationsError} from "../platform/errors.mjs";

// The Sales assistant API (functions/src/domain/sales/salesAssistant) as a registered
// client calls it. An agent such as Claude signs in as its own non-admin
// Firebase account (tool/firebase/assistant_id_token.mjs prints its ID
// token), and every call names its client and delegation, so the server
// applies that delegation's actions, organizers and budgets.

const CATALOG_PREFIX = "sales.";

/** The gateway action for a catalog action, such as outreach.next. */
export function assistantAction(actionId) {
  if (typeof actionId !== "string" || !actionId.startsWith(CATALOG_PREFIX)) {
    throw new OperationsError(
      "ASSISTANT_ACTION_UNSUPPORTED",
      `${actionId} isn't a Sales action, so the assistant API can't run it.`,
      {exitCode: 2}
    );
  }
  return actionId.slice(CATALOG_PREFIX.length);
}

export function assistantBaseUrl({baseUrl, project, region = "asia-south1"}) {
  if (baseUrl) return baseUrl.replace(/\/+$/u, "");
  if (!project) {
    throw new OperationsError(
      "ASSISTANT_PROJECT_REQUIRED",
      "Set --project or CATCH_ADMIN_FIREBASE_PROJECT for assistant calls.",
      {exitCode: 2}
    );
  }
  return `https://${region}-${project}.cloudfunctions.net/salesAssistant`;
}

export class SalesAssistantClient {
  constructor({
    baseUrl, action, clientId, delegationId, idToken,
    fetchImpl = globalThis.fetch, timeoutMs = 30_000,
  }) {
    for (const [name, value] of Object.entries({clientId, delegationId, idToken})) {
      if (typeof value !== "string" || value.length === 0) {
        throw new OperationsError(
          "ASSISTANT_CONFIG_REQUIRED",
          `An assistant ${name} is required.`,
          {exitCode: 2}
        );
      }
    }
    Object.assign(this, {baseUrl, action, clientId, delegationId, idToken,
      fetchImpl, timeoutMs});
  }

  /** Receipts call invoke(callable, payload); the gateway action is fixed. */
  async invoke(_callable, payload) {
    let response;
    try {
      response = await this.fetchImpl(
        `${this.baseUrl}/v1/actions/${this.action}`,
        {
          method: "POST",
          headers: {
            "authorization": `Bearer ${this.idToken}`,
            "content-type": "application/json",
            "x-assistant-client-id": this.clientId,
            "x-assistant-delegation-id": this.delegationId,
          },
          body: JSON.stringify(payload),
          signal: AbortSignal.timeout(this.timeoutMs),
        }
      );
    } catch (error) {
      throw new OperationsError(
        "ASSISTANT_GATEWAY_UNREACHABLE",
        `The assistant API didn't answer: ${error.message}`,
        {cause: error}
      );
    }
    let body = {};
    try {
      body = await response.json();
    } catch {
      body = {};
    }
    if (!response.ok) {
      throw new OperationsError(
        `ASSISTANT_GATEWAY_${response.status}`,
        typeof body.error === "string" ? body.error : `HTTP ${response.status}`,
        {details: {status: response.status}}
      );
    }
    return body.result;
  }
}

/** A dropped connection or a server failure may have run the action. */
export function isIndeterminateAssistantError(error) {
  const code = String(error?.code ?? "");
  return code === "ASSISTANT_GATEWAY_UNREACHABLE" ||
    /^ASSISTANT_GATEWAY_5\d\d$/u.test(code);
}
