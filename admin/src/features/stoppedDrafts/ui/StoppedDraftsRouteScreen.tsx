import {useStoppedDraftsController} from "../controllers/useStoppedDraftsController";
import {StoppedDraftsScreen} from "./StoppedDraftsScreen";

/** The screen as the shell routes it. */
export function StoppedDraftsRouteScreen() {
  return <StoppedDraftsScreen controller={useStoppedDraftsController()} />;
}
