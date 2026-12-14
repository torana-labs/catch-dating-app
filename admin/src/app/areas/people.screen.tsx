import {lazy} from "react";
import type {AdminAreaRender} from "../adminAreaKit";

const PeopleRouteScreen = lazy(() => import("../../features/people/ui/PeopleRouteScreen").then((m) => ({default: m.PeopleRouteScreen})));

// A person's activity is the owner's alone; the server checks it again.
const render: AdminAreaRender = ({adminRoles, mode, navigate}) => (
  <PeopleRouteScreen
    canReadActivity={mode === "sample" || adminRoles.includes("adminOwner")}
    onOpenSafety={() => navigate("/safety/actions")}
  />
);

export default render;
