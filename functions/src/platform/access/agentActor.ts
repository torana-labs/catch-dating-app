import {AsyncLocalStorage} from "node:async_hooks";

const actor = new AsyncLocalStorage<string>();

/**
 * Runs one agent call for the member who connected the agent. Every
 * permission check inside it then answers for the agent: what the member can
 * do, less what the owner keeps from that member's agents. An agent's call
 * goes through the same commands a person's tap does, so the limit is
 * applied here once and not in each command.
 */
export const asAgentOf = <T>(memberUid: string, work: () => T): T =>
  actor.run(memberUid, work);

/** Whether this call is an agent working for the account. */
export const isAgentOf = (uid: string): boolean => actor.getStore() === uid;
