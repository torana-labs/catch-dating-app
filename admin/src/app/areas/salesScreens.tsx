import {lazy, type ReactNode} from "react";
import {adminPathForNav} from "../adminRoutes";
import type {AdminAreaContext} from "../adminAreaKit";

const SalesRouteScreen = lazy(() => import("../../features/sales/ui/SalesRouteScreen").then((m) => ({default: m.SalesRouteScreen})));

const salesAreaPaths = {today: "sales", leads: "sales-leads", hosts: "sales-hosts", deals: "sales-deals", messages: "sales-messages", nominations: "nominations"} as const;

/** One Sales area. A sales associate sees their own work; anyone else sees the team's. */
export function renderSales(context: AdminAreaContext, area: keyof typeof salesAreaPaths, leads: ReactNode = null) {
  const {adminRoles, mode, navigate, route, setError, setNotice, userUid} = context;
  const base = adminPathForNav(salesAreaPaths[area]);
  const selectedId = (area === "today" ? route.params.salesTaskId : area === "hosts" ? route.params.salesOrganizerId :
    area === "nominations" ? route.params.nominationItemId : area === "messages" ? route.params.salesDraftId : undefined) ?? null;
  return (
    <SalesRouteScreen
      area={area}
      leads={leads}
      onOpenLead={(itemId) => navigate(`${adminPathForNav("sales-leads")}/${encodeURIComponent(itemId)}`)}
      hostPage={route.salesHostPage}
      messagesView={route.salesMessagesView}
      onOpenMessages={(target) => navigate(`${adminPathForNav("sales-messages")}${target === "approve" ? "" : target === "send" ? "/send" :
        `/${encodeURIComponent(target.draftId)}`}`)}
      isAdminOwner={mode === "sample" || adminRoles.includes("adminOwner")}
      onOpenHostPage={(organizerId, page) => navigate(`${adminPathForNav("sales-hosts")}/${encodeURIComponent(organizerId)}/${page}`)}
      onError={setError}
      onAddHost={() => navigate("/sales/add-host")}
      onOpenFitQueue={() => navigate("/sales/fit-queue")}
      onNotice={setNotice}
      onOpenHost={(organizerId) => navigate(`${adminPathForNav("sales-hosts")}/${encodeURIComponent(organizerId)}`)}
      onOpenOrganizer={(organizerId) => navigate(`${adminPathForNav("organizers")}/${encodeURIComponent(organizerId)}`)}
      onSelect={(id) => navigate(id ? `${base}/${encodeURIComponent(id)}` : base)}
      ownWorkOnly={adminRoles.includes("salesStaff") && !adminRoles.some((role) => role === "admin" || role === "adminOwner")}
      selectedId={selectedId}
      uid={userUid ?? (mode === "sample" ? "sample-owner" : null)}
    />
  );
}
