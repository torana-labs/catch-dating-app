import type {ReactNode} from "react";
import {errorText} from "../../../shared/errors/errorText";
import {useInboxController} from "../controllers/useInboxController";
import {InboxScreen} from "./InboxScreen";

/** The live inbox route: the controller and its queries, drawn by InboxScreen. */
export function InboxRouteScreen({selectedItemId, onSelect, uid, onError, onNotice, canFillIn, canSettleWalkthroughs, leadsOnly, takedownPanel}: {
  selectedItemId: string | null;
  onSelect: (itemId: string | null) => void;
  uid: string | null;
  onError: (message: string | null) => void;
  onNotice: (message: string) => void;
  canFillIn: boolean;
  canSettleWalkthroughs: boolean;
  /** Sales' Website leads: host leads and walkthroughs, and nothing else. */
  leadsOnly?: boolean;
  /** A listing request's panel, from the takedowns feature through the app shell. */
  takedownPanel?: (input: {requestId: string; onChanged: () => void}) => ReactNode;
}) {
  const controller = useInboxController({onError, onNotice, selectedItemId, onSelect, leadsOnly});
  return (
    <InboxScreen
      model={{...controller, detail: controller.detail.data ?? null, detailError: controller.detail.isError,
        detailErrorText: errorText(controller.detail.error, "") || null, takedownPanel}}
      canFillIn={canFillIn}
      canSettleWalkthroughs={canSettleWalkthroughs}
      onSelect={onSelect}
      selectedItemId={selectedItemId}
      uid={uid}
    />
  );
}
