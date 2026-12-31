import {useHostSourcesController} from "../controllers/useHostSourcesController";
import {HostSourcesScreen} from "./HostSourcesScreen";

/** The screen as the shell routes it. */
export function HostSourcesRouteScreen() {
  return <HostSourcesScreen controller={useHostSourcesController()} />;
}
