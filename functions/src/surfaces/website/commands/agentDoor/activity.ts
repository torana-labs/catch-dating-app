import {
  activityPage, recordDoorActivity, type ActivityEntry, type ActivityPage,
} from "../../../../platform/agentAccess/activity";
import type {OAuthDeps} from "../../../../platform/agentAccess/oauth";
import {AGENT_OAUTH_DOOR} from "./door";
import {reachableConnection} from "./connections";
import {usedToday} from "./limits";

// The organizer door's activity (README.md, Activity): the shared log, with
// what the connection used today, for the people who may see it.

export {type ActivityOutcome} from
  "../../../../platform/agentAccess/activity";

export const recordActivity = (deps: OAuthDeps, entry: ActivityEntry &
  {organizerId: string}) => recordDoorActivity(deps, AGENT_OAUTH_DOOR, entry);

export interface AgentActivityPage extends ActivityPage {
  today: {people: number; exports: number};
}

/** One connection's last 30 days, for its member or the organizer's owner. */
export async function listAgentActivity(deps: OAuthDeps, uid: string,
  input: {organizerId: string; connectionId: string; cursor?: string}):
  Promise<AgentActivityPage> {
  await reachableConnection(deps, uid, input);
  const [page, today] = await Promise.all([activityPage(deps, input),
    usedToday(deps, input.connectionId)]);
  return {today, ...page};
}
