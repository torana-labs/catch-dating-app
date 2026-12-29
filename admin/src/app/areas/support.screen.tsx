import {lazy} from "react";
import type {AdminAreaRender} from "../adminAreaKit";

const SupportRouteScreen = lazy(() => import("../../features/support/ui/SupportRouteScreen").then((m) => ({default: m.SupportRouteScreen})));

const render: AdminAreaRender = ({mode, navigate, route, setError, setNotice, userUid}) => (
  <SupportRouteScreen
    conversationId={route.params.supportConversationId ?? null}
    onError={setError}
    onNavigate={navigate}
    onNotice={setNotice}
    userUid={userUid ?? (mode === "sample" ? "sample-owner" : null)}
  />
);

export default render;
