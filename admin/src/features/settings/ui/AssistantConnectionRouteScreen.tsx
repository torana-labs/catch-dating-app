import {CatchStack} from "@catch/web-ui";
import {useAgentAppsController} from "../controllers/useAgentAppsController";
import {useAssistantConnectionController} from "../controllers/useAssistantConnectionController";
import {useConnectedAssistantsController} from "../controllers/useConnectedAssistantsController";
import {AgentAppsWorkspace} from "./AgentAppsWorkspace";
import {AssistantConnectionWorkspace} from "./AssistantConnectionWorkspace";
import {ConnectedAssistantsWorkspace} from "./ConnectedAssistantsWorkspace";

/** Settings → Assistants, wired to ?connect= and the browser's location. */
export function AssistantConnectionRouteScreen({onError}: {onError: (message: string | null) => void}) {
  const requestId = new URLSearchParams(window.location.search).get("connect");
  const controller = useAssistantConnectionController({requestId, onError,
    redirect: (url) => window.location.assign(url)});
  // A connecting app's request has the page to itself.
  const connected = useConnectedAssistantsController({enabled: requestId === null, onError});
  const agentApps = useAgentAppsController({enabled: requestId === null, onError});
  return (
    <CatchStack gap={24}>
      {requestId === null ? <ConnectedAssistantsWorkspace controller={connected} /> : null}
      <AssistantConnectionWorkspace controller={controller} mcpUrl={`${window.location.origin}/mcp`} requestId={requestId} />
      {requestId === null ? <AgentAppsWorkspace controller={agentApps} /> : null}
    </CatchStack>
  );
}
