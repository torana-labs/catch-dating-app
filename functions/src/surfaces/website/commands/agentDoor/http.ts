import * as admin from "firebase-admin";
import {onRequest} from "firebase-functions/v2/https";
import {organizerContactIdentityKey} from
  "../../../../domain/audience/organizerAudienceSecrets";
import {handleOAuth} from "../../../../platform/agentAccess/oauth";
import {accountOf} from "./access";
import {AGENT_OAUTH_DOOR} from "./door";
import {AGENT_COMMAND_HANDLERS} from "./handlers";
import {handleMcp, type AgentDoorDeps} from "./mcp";
import {agentNotices} from "./notices";

function deps(): AgentDoorDeps {
  return {
    db: admin.firestore(),
    now: () => new Date(),
    accountOf,
    notices: agentNotices,
    personIdSecret: () => organizerContactIdentityKey.value(),
    handlers: AGENT_COMMAND_HANDLERS,
  };
}

/**
 * The organizer agent door: the MCP endpoint (/mcp) and its OAuth server
 * (/oauth, /.well-known), served on the website through its Hosting
 * rewrites. A team member connects an agent on the website's consent
 * screen (getAgentConnection, decideAgentConnection).
 */
export const agentDoor = onRequest({
  region: "asia-south1", invoker: "public", cors: false,
  maxInstances: 10, timeoutSeconds: 60, memory: "512MiB",
  secrets: [organizerContactIdentityKey],
}, async (req, res) => {
  const doorDeps = deps();
  if (await handleOAuth(req, res, doorDeps, AGENT_OAUTH_DOOR)) return;
  if (await handleMcp(req, res, doorDeps)) return;
  res.status(404).json({error: "not_found"});
});
