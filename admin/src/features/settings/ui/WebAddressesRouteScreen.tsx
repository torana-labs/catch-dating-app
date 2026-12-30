import {useWebAddressesController} from "../controllers/useWebAddressesController";
import {WebAddressesWorkspace} from "./WebAddressesWorkspace";

export function WebAddressesRouteScreen({onError, onNotice}: {
  onError: (message: string | null) => void;
  onNotice: (message: string | null) => void;
}) {
  return <WebAddressesWorkspace controller={useWebAddressesController({onError, onNotice})} />;
}
