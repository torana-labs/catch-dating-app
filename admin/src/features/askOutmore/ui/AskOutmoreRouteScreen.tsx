import {useAskOutmoreController} from "../controllers/useAskOutmoreController";
import {AskOutmoreScreen} from "./AskOutmoreScreen";

/** Ask Outmore as the shell routes it. */
export function AskOutmoreRouteScreen() {
  return <AskOutmoreScreen controller={useAskOutmoreController()} />;
}
