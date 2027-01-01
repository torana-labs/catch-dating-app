import {lazy} from "react";
import type {AdminAreaRender} from "../adminAreaKit";

const HostSourcesRouteScreen = lazy(() => import("../../features/hostSources/ui/HostSourcesRouteScreen").then((m) => ({default: m.HostSourcesRouteScreen})));

const render: AdminAreaRender = () => <HostSourcesRouteScreen />;

export default render;
