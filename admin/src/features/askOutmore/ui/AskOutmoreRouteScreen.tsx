import {useAskOutmoreController} from "../controllers/useAskOutmoreController";
import {AskOutmoreScreen} from "./AskOutmoreScreen";

/** Website questions as the shell routes them. */
export function AskOutmoreRouteScreen() {
  return <AskOutmoreScreen controller={useAskOutmoreController()} />;
}
