import {lazy} from "react";
import type {AdminAreaRender} from "../adminAreaKit";
import {renderSales} from "./salesScreens";

const InboxRouteScreen = lazy(() => import("../../features/inbox/ui/InboxRouteScreen").then((m) => ({default: m.InboxRouteScreen})));

/** The inbox's own list and item, held to host leads and walkthroughs, inside Sales. */
const render: AdminAreaRender = (context) => {
  const {canOpen, mode, navigate, route, setError, setNotice, userUid} = context;
  return renderSales(context, "leads", (
    <InboxRouteScreen
      canFillIn
      canSettleWalkthroughs={canOpen("walkthroughs")}
      leadsOnly
      onError={setError}
      onNotice={setNotice}
      onSelect={(itemId) => navigate(itemId ? `/sales/leads/${encodeURIComponent(itemId)}` : "/sales/leads")}
      selectedItemId={route.params.salesLeadId ?? null}
      uid={userUid ?? (mode === "sample" ? "sample-owner" : null)}
    />
  ));
};

export default render;
