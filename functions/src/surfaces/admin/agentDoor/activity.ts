import {activityPage, type ActivityPage} from
  "../../../platform/agentAccess/activity";
import {OAuthError, type OAuthDeps} from "../../../platform/agentAccess/oauth";
import {latestDelegation} from "../../../domain/sales/salesAssistant/access";

/** One assistant's last 30 days, for whom it acts for or the Admin Owner. */
export async function assistantActivity(deps: OAuthDeps,
  caller: {uid: string; roles: readonly string[]},
  input: {clientId: string; cursor?: string}): Promise<ActivityPage> {
  const last = await latestDelegation(deps.db, input.clientId);
  if (!caller.roles.includes("adminOwner") &&
      last?.data.actorUid !== caller.uid) {
    throw new OAuthError(404, "not_found", "Assistant not found.");
  }
  return activityPage(deps, {connectionId: input.clientId,
    cursor: input.cursor});
}
