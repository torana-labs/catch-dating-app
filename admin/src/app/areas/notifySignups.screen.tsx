import {lazy} from "react";
import type {AdminAreaRender} from "../adminAreaKit";

const NotifySignupsRouteScreen = lazy(() => import("../../features/notifySignups/ui/NotifySignupsRouteScreen").then((m) => ({default: m.NotifySignupsRouteScreen})));

const render: AdminAreaRender = ({setError, setNotice}) => <NotifySignupsRouteScreen onError={setError} onNotice={setNotice} />;

export default render;
