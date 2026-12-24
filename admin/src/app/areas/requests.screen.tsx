import {lazy} from "react";
import {adminPathForNav} from "../adminRoutes";
import type {AdminAreaRender} from "../adminAreaKit";

const RequestsRouteScreen = lazy(() => import("../../features/requests/ui/RequestsRouteScreen").then((m) => ({default: m.RequestsRouteScreen})));

const render: AdminAreaRender = ({isSessionReady, navigate, route, setError, setNotice}) => (
  <RequestsRouteScreen
    isSessionReady={isSessionReady}
    onError={setError}
    onNotice={setNotice}
    onSelect={(approvalId) => navigate(approvalId ? `${adminPathForNav("requests")}/${encodeURIComponent(approvalId)}` : adminPathForNav("requests"))}
    selectedId={route.params.approvalId ?? null}
  />
);

export default render;
