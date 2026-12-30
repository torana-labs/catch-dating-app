import {createHash} from "node:crypto";

// Shared pieces of a WhatsApp reply from the platform's own number: the
// window, and the ids that key replies and STOP records.

export type {CatchWhatsappEndpointStopDocument as CatchEndpointStop}
  from "../../../platform/generated/catchWhatsappEndpointStopDocument";

export const CATCH_SUPPORT_WINDOW_MS = 24 * 60 * 60 * 1000;

/** The platform's own WhatsApp account and number. */
export interface CatchNumberScope {
  wabaId: string;
  phoneNumberId: string;
}

export const catchReplyHash = (value: unknown): string =>
  createHash("sha256").update(JSON.stringify(value)).digest("hex");
export const catchEndpointHash = (e164: string): string =>
  catchReplyHash(["catch-whatsapp-endpoint/v1", e164]);
export const catchStopId = (scope: CatchNumberScope, endpointHash: string):
  string =>
  "cwstop_" + catchReplyHash([scope.wabaId, scope.phoneNumberId, endpointHash]);
export const safeMillis = (value: unknown): value is number =>
  typeof value === "number" && Number.isSafeInteger(value) && value >= 0;
