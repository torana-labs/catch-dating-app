import {lazy} from "react";
import type {AdminAreaRender} from "../adminAreaKit";

const StoppedDraftsRouteScreen = lazy(() => import("../../features/stoppedDrafts/ui/StoppedDraftsRouteScreen").then((m) => ({default: m.StoppedDraftsRouteScreen})));

const render: AdminAreaRender = () => <StoppedDraftsRouteScreen />;

export default render;
