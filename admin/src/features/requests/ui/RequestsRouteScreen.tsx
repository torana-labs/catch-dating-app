import {useRequestsController} from "../controllers/useRequestsController";
import {RequestsScreen} from "./RequestsScreen";

export function RequestsRouteScreen(props: Parameters<typeof useRequestsController>[0]) {
  const controller = useRequestsController(props);
  return <RequestsScreen controller={controller} selectedId={props.selectedId} onSelect={props.onSelect} />;
}
