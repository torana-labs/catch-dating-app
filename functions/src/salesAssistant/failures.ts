import {HttpsError} from "firebase-functions/v2/https";
import {salesErrorDetails} from "../admin/sales/errors";

// What a refused call tells the assistant: a stable code to branch on, a
// message, and what to do next. Never internal detail.

/** A refusal made by the assistant door itself. */
export class GatewayError extends Error {
  constructor(public readonly status: number, message: string,
    public readonly code?: string, public readonly remedy?: string) {
    super(message);
  }
}

export interface AssistantFailure {
  status: number;
  code: string;
  message: string;
  remedy: string;
}

/** The code and remedy of a refusal that names none of its own. */
const BY_STATUS: Record<number, {code: string; remedy: string}> = {
  400: {code: "invalid_request",
    remedy: "Check the input against the action's schema, then retry."},
  401: {code: "not_authenticated",
    remedy: "Connect again with current credentials."},
  403: {code: "not_allowed",
    remedy: "This is outside the access the Owner approved. They can change " +
      "it in Admin, at Settings → Assistants."},
  404: {code: "not_found",
    remedy: "Search for the record again; its id may be wrong."},
  409: {code: "conflict",
    remedy: "Read the record again before you retry, with a new requestId."},
  413: {code: "too_large", remedy: "Send a smaller request."},
  415: {code: "json_required", remedy: "Send the request as JSON."},
  429: {code: "limit_reached",
    remedy: "Wait before the next call. Daily limits reset at midnight UTC."},
  503: {code: "unavailable",
    remedy: "Try again in a minute, with the same requestId."},
};

const BY_HTTPS_CODE: Record<string,
  {status: number; code?: string; remedy?: string}> = {
    "invalid-argument": {status: 400},
    "unauthenticated": {status: 401},
    "permission-denied": {status: 403},
    "not-found": {status: 404},
    "already-exists": {status: 409, code: "already_exists",
      remedy: "Use a new requestId for new material, and send the same one " +
        "only to repeat the same request."},
    "aborted": {status: 409, code: "record_changed"},
    "failed-precondition": {status: 409, code: "not_ready",
      remedy: "Read the host with hosts.get and its people with " +
        "contacts.list. The holds say what is missing, if anything is."},
    "resource-exhausted": {status: 429},
  };

/** Describes any error for the assistant that made the call. */
export function assistantFailure(error: unknown): AssistantFailure {
  if (error instanceof GatewayError) {
    const usual = BY_STATUS[error.status] ?? BY_STATUS[503];
    return {status: error.status, message: error.message,
      code: error.code ?? usual.code, remedy: error.remedy ?? usual.remedy};
  }
  if (error instanceof HttpsError) {
    const known = BY_HTTPS_CODE[error.code] ?? {status: 503};
    const usual = BY_STATUS[known.status];
    return {status: known.status, message: error.message,
      code: known.code ?? usual.code, remedy: known.remedy ?? usual.remedy,
      ...salesErrorDetails(error)};
  }
  return {status: 503, message: "Something went wrong on our side.",
    code: "unavailable", remedy: "Try again in a minute, with the same " +
      "requestId if you sent one. If it fails again, stop and tell the " +
      "person you act for which call failed."};
}
