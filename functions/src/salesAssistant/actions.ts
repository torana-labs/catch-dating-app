export const READ_ACTIONS = [
  "hosts.search", "hosts.get", "tasks.list", "opportunities.list",
  "fields.list", "receipts.get", "outreach.status",
] as const;
export const WRITE_ACTIONS = [
  "activities.log", "tasks.upsert", "opportunities.upsert",
  "fields.create", "fields.setValue", "evidence.propose",
  "outreach.next", "outreach.confirm",
] as const;
/** A delegation holding only these may leave its organizer list empty. */
export {OUTREACH_QUEUE_ACTIONS as QUEUE_ACTIONS} from
  "../admin/sales/outreach";
export const ASSISTANT_ACTIONS: readonly string[] =
  [...READ_ACTIONS, ...WRITE_ACTIONS];
