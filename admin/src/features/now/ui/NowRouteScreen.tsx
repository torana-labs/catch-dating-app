import {longDate, readerTimeZone} from "@catch/web-data/dates";
import type {DataMode} from "../../../shared/types/adminTypes";
import {useNowController, type NowDestination} from "../controllers/useNowController";
import {NowScreen} from "./NowScreen";

export type {NowDestination} from "../controllers/useNowController";


export function NowRouteScreen({
  canOpen,
  isSessionReady,
  mode,
  onOpen,
  onOpenRequest,
}: {
  canOpen: (destination: NowDestination) => boolean;
  isSessionReady: boolean;
  mode: DataMode;
  onOpen: (destination: NowDestination, targetPath?: string | null) => void;
  onOpenRequest: (approvalId: string) => void;
}) {
  const controller = useNowController({isSessionReady, mode});
  return (
    <NowScreen
      canOpen={canOpen}
      dateLabel={longDate(new Date(), readerTimeZone)}
      error={controller.error}
      isLoading={controller.isLoading}
      model={controller.model}
      onOpenItem={(item) => onOpen(item.destination, item.targetPath)}
      onOpenKind={(destination) => onOpen(destination)}
      onOpenRequest={onOpenRequest}
      requests={controller.requests}
      requestsState={controller.requestsState}
      onRefresh={() => void controller.refresh()}
    />
  );
}
