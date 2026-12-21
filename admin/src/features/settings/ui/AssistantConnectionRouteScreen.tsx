import {useAssistantConnectionController} from "../controllers/useAssistantConnectionController";
import {AssistantConnectionWorkspace} from "./AssistantConnectionWorkspace";

/** Settings → Assistants, wired to ?connect= and the browser's location. */
export function AssistantConnectionRouteScreen({onError}: {onError: (message: string | null) => void}) {
  const requestId = new URLSearchParams(window.location.search).get("connect");
  const controller = useAssistantConnectionController({requestId, onError,
    redirect: (url) => window.location.assign(url)});
  return <AssistantConnectionWorkspace controller={controller} mcpUrl={`${window.location.origin}/mcp`}
    requestId={requestId} />;
}
