/** Drafting actions, served by drafting.ts rather than the Sales service. */
const DRAFTING_READ_ACTIONS =
  ["drafting.catalog", "drafting.job"] as const;
const DRAFTING_WRITE_ACTIONS =
  ["drafting.saveClause", "drafting.generate"] as const;
export const DRAFTING_ACTIONS: readonly string[] =
  [...DRAFTING_READ_ACTIONS, ...DRAFTING_WRITE_ACTIONS];
/** Sales demo blueprint actions, served by demos.ts from salesDemo. */
const DEMO_READ_ACTIONS = ["demos.capability", "demos.blueprint"] as const;
const DEMO_WRITE_ACTIONS = ["demos.saveBlueprint"] as const;
export const DEMO_ACTIONS: readonly string[] =
  [...DEMO_READ_ACTIONS, ...DEMO_WRITE_ACTIONS];
export const READ_ACTIONS = [
  "hosts.search", "hosts.get", "tasks.list", "opportunities.list",
  "fields.list", "receipts.get", "outreach.status", ...DRAFTING_READ_ACTIONS,
  ...DEMO_READ_ACTIONS,
] as const;
export const WRITE_ACTIONS = [
  "activities.log", "tasks.upsert", "opportunities.upsert",
  "fields.create", "fields.setValue", "evidence.propose",
  "outreach.next", "outreach.confirm", ...DRAFTING_WRITE_ACTIONS,
  ...DEMO_WRITE_ACTIONS,
] as const;
/** A delegation holding only these may leave its organizer list empty. */
export {OUTREACH_QUEUE_ACTIONS as QUEUE_ACTIONS} from
  "../admin/sales/outreach";
export const ASSISTANT_ACTIONS: readonly string[] =
  [...READ_ACTIONS, ...WRITE_ACTIONS];
