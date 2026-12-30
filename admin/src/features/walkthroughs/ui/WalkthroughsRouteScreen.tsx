import {useWalkthroughsController} from "../controllers/useWalkthroughsController";
import {WalkthroughsScreen} from "./WalkthroughsScreen";

export function WalkthroughsRouteScreen(props: Parameters<typeof useWalkthroughsController>[0]) {
  const controller = useWalkthroughsController(props);
  return <WalkthroughsScreen controller={controller} selectedId={props.selectedId} onSelect={props.onSelect} />;
}
