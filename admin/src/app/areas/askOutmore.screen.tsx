import {lazy} from "react";
import type {AdminAreaRender} from "../adminAreaKit";

const AskOutmoreRouteScreen = lazy(() => import("../../features/askOutmore/ui/AskOutmoreRouteScreen").then((m) => ({default: m.AskOutmoreRouteScreen})));

const render: AdminAreaRender = () => <AskOutmoreRouteScreen />;

export default render;
