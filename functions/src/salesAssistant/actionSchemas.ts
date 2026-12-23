import {SALES_ACTION_SCHEMAS, SALES_READ_SCHEMAS} from
  "../admin/sales/schemas";
import type {SalesMutationAction, SalesReadAction} from "../admin/sales/types";
import {DEMO_SCHEMAS} from "./demoSchemas";
import {DRAFTING_SCHEMAS} from "./draftingSchemas";
import {PROSPECTING_SCHEMAS} from "./prospectingSchemas";

/** Hosts one hosts.get may read. */
export const HOSTS_PER_READ = 10;
const organizerId = {type: "string", minLength: 1, maxLength: 96,
  pattern: "^[A-Za-z0-9][A-Za-z0-9._:-]*$"};
/** The door's hosts.get reads several hosts too (hostReads.ts). */
const HOST_READ_SCHEMAS: Record<string, Record<string, unknown>> = {
  "hosts.get": {type: "object", additionalProperties: false,
    description: "Send organizerId, or organizerIds for several hosts.",
    properties: {organizerId, organizerIds: {type: "array", minItems: 1,
      maxItems: HOSTS_PER_READ, uniqueItems: true, items: organizerId}}},
};

/** The request schema of one assistant action, whichever module serves it. */
export function actionSchema(action: string): Record<string, unknown> {
  return HOST_READ_SCHEMAS[action] ?? PROSPECTING_SCHEMAS[action] ??
    DRAFTING_SCHEMAS[action] ??
    DEMO_SCHEMAS[action] ?? SALES_READ_SCHEMAS[action as SalesReadAction] ??
    SALES_ACTION_SCHEMAS[action as SalesMutationAction] ?? {type: "object"};
}
