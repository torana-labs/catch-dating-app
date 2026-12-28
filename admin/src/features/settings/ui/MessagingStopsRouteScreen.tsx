import {useMessagingStopsController} from
  "../controllers/useMessagingStopsController";
import {MessagingStopsWorkspace} from "./MessagingStopsWorkspace";

export function MessagingStopsRouteScreen({
  adminRoles,
  onError,
  onNotice,
}: {
  adminRoles: string[];
  onError: (message: string | null) => void;
  onNotice: (message: string | null) => void;
}) {
  return (
    <MessagingStopsWorkspace settings={useMessagingStopsController({
      canEdit: adminRoles.some((role) =>
        role === "admin" || role === "adminOwner"), onError, onNotice})} />
  );
}
