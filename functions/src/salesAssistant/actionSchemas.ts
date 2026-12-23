import {SALES_ACTION_SCHEMAS, SALES_READ_SCHEMAS} from
  "../admin/sales/schemas";
import type {SalesMutationAction, SalesReadAction} from "../admin/sales/types";
import {DEMO_SCHEMAS} from "./demoSchemas";
import {DRAFTING_SCHEMAS} from "./draftingSchemas";
import {PROSPECTING_SCHEMAS} from "./prospectingSchemas";

/** The request schema of one assistant action, whichever module serves it. */
export function actionSchema(action: string): Record<string, unknown> {
  return PROSPECTING_SCHEMAS[action] ?? DRAFTING_SCHEMAS[action] ??
    DEMO_SCHEMAS[action] ?? SALES_READ_SCHEMAS[action as SalesReadAction] ??
    SALES_ACTION_SCHEMAS[action as SalesMutationAction] ?? {type: "object"};
}
