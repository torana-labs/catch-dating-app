import {lazy} from "react";
import {adminPathForNav} from "../adminRoutes";
import type {AdminAreaRender} from "../adminAreaKit";

const WalkthroughsRouteScreen = lazy(() => import("../../features/walkthroughs/ui/WalkthroughsRouteScreen")
  .then((m) => ({default: m.WalkthroughsRouteScreen})));

const render: AdminAreaRender = ({navigate, route, setError, setNotice}) => (
  <WalkthroughsRouteScreen
    onError={setError}
    onNotice={setNotice}
    onSelect={(bookingId) => navigate(bookingId ? `${adminPathForNav("walkthroughs")}/${encodeURIComponent(bookingId)}` : adminPathForNav("walkthroughs"))}
    selectedId={route.params.bookingId ?? null}
  />
);

export default render;
