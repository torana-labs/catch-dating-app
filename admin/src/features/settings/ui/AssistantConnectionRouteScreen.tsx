import {CatchStack} from "@catch/web-ui";
import {useAgentAppsController} from "../controllers/useAgentAppsController";
import {useAgentFeatureRequests} from "../controllers/useAgentFeatureRequests";
import {useAssistantConnectionController} from "../controllers/useAssistantConnectionController";
import {useConnectedAssistantsController} from "../controllers/useConnectedAssistantsController";
import {AgentAppsWorkspace} from "./AgentAppsWorkspace";
import {AgentFeatureRequestsWorkspace} from "./AgentFeatureRequestsWorkspace";
import {AssistantConnectionWorkspace} from "./AssistantConnectionWorkspace";
import {ConnectedAssistantsWorkspace} from "./ConnectedAssistantsWorkspace";

/** Settings → Assistants, wired to ?connect= and the browser's location. */
export function AssistantConnectionRouteScreen({adminRoles, currentUserUid, onError, onNotice}: {
  adminRoles: readonly string[];
  currentUserUid: string | null;
  onError: (message: string | null) => void;
  onNotice: (message: string | null) => void;
}) {
  const requestId = new URLSearchParams(window.location.search).get("connect");
  const controller = useAssistantConnectionController({requestId, onError,
    redirect: (url) => window.location.assign(url)});
  // A connecting app's request has the page to itself.
  const connected = useConnectedAssistantsController({enabled: requestId === null, onError, onNotice});
  // Only the Owner decides which apps organizers may connect, and reads what those apps report.
  const showAgentApps = requestId === null && adminRoles.includes("adminOwner");
  const agentApps = useAgentAppsController({enabled: showAgentApps, onError});
  const featureRequests = useAgentFeatureRequests({enabled: showAgentApps});
  return (
    <CatchStack gap={24}>
      {requestId === null ? <ConnectedAssistantsWorkspace controller={connected}
        currentUserUid={currentUserUid} roles={adminRoles} /> : null}
      <AssistantConnectionWorkspace controller={controller} mcpUrl={`${window.location.origin}/mcp`} requestId={requestId} roles={adminRoles} />
      {showAgentApps ? <AgentAppsWorkspace controller={agentApps} /> : null}
      {showAgentApps ? <AgentFeatureRequestsWorkspace controller={featureRequests} /> : null}
    </CatchStack>
  );
}
