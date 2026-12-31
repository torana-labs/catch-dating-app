import {lazy} from "react";
import {resolveAdminRoute} from "../adminRoutes";
import type {AdminAreaRender} from "../adminAreaKit";

const SystemRouteScreen = lazy(() => import("../../features/system/ui/SystemRouteScreen").then((m) => ({default: m.SystemRouteScreen})));
const FeatureStatesScreen = lazy(() => import("../../features/system/ui/FeatureStatesScreen").then((m) => ({default: m.FeatureStatesScreen})));

const render: AdminAreaRender = ({adminRoles, canOpen, isSessionReady, mode, navigate, route}) => route.systemPage === "features" ? (
  <FeatureStatesScreen onBack={() => navigate("/system")} />
) : (
  <SystemRouteScreen
    canOpenPath={(path) => {
      const {nav} = resolveAdminRoute(path);
      return nav !== null && canOpen(nav);
    }}
    canReadHostAnalytics={mode === "sample" || adminRoles.includes("adminOwner")}
    isSessionReady={isSessionReady}
    mode={mode}
    onOpenPath={(path) => navigate(path)}
  />
);

export default render;
