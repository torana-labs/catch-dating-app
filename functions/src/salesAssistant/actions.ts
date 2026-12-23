/** Drafting actions, served by drafting.ts rather than the Sales service. */
const DRAFTING_READ_ACTIONS =
  ["drafting.catalog", "drafting.job", "drafting.drafts"] as const;
const DRAFTING_WRITE_ACTIONS =
  ["outreach.propose", "drafting.saveClause", "drafting.generate"] as const;
export const DRAFTING_ACTIONS: readonly string[] =
  [...DRAFTING_READ_ACTIONS, ...DRAFTING_WRITE_ACTIONS];
/** Sales demo blueprint actions, served by demos.ts from salesDemo. */
const DEMO_READ_ACTIONS = ["demos.capability", "demos.blueprint"] as const;
const DEMO_WRITE_ACTIONS = ["demos.saveBlueprint"] as const;
export const DEMO_ACTIONS: readonly string[] =
  [...DEMO_READ_ACTIONS, ...DEMO_WRITE_ACTIONS];
/** Finding new hosts, served by prospecting.ts through the import. */
const PROSPECTING_READ_ACTIONS = ["leads.list"] as const;
const PROSPECTING_WRITE_ACTIONS = ["hosts.add", "leads.complete"] as const;
/**
 * Actions about hosts Sales doesn't have yet. No list of named hosts can
 * hold one, so only a delegation that covers every Sales host has them.
 */
export const ALL_HOSTS_ACTIONS: readonly string[] =
  [...PROSPECTING_READ_ACTIONS, ...PROSPECTING_WRITE_ACTIONS];
export const READ_ACTIONS = [
  "hosts.search", "hosts.get", "contacts.list", "tasks.list",
  "opportunities.list", "fields.list", "receipts.get", "outreach.status",
  ...PROSPECTING_READ_ACTIONS, ...DRAFTING_READ_ACTIONS,
  ...DEMO_READ_ACTIONS,
] as const;
export const WRITE_ACTIONS = [
  ...PROSPECTING_WRITE_ACTIONS, "hosts.update", "hosts.settleDuplicate",
  "contacts.upsert", "activities.log", "tasks.upsert", "opportunities.upsert",
  "fields.create", "fields.setValue", "evidence.propose",
  "outreach.next", "outreach.confirm", ...DRAFTING_WRITE_ACTIONS,
  ...DEMO_WRITE_ACTIONS,
] as const;
/** A delegation holding only these may leave its organizer list empty. */
export {QUEUE_WIDE_ACTIONS as QUEUE_ACTIONS} from
  "../admin/sales/outreach";
export const ASSISTANT_ACTIONS: readonly string[] =
  [...READ_ACTIONS, ...WRITE_ACTIONS];
