import {lazy} from "react";
import {adminPathForNav} from "../adminRoutes";
import type {AdminAreaRender} from "../adminAreaKit";
import {paymentSettingsPath} from "./settings";

const SettingsRouteScreen = lazy(() => import("../../features/settings/ui/SettingsRouteScreen").then((m) => ({default: m.SettingsRouteScreen})));
const IntakeSettingsRouteScreen = lazy(() => import("../../features/intake/ui/IntakeSettingsRouteScreen").then((m) => ({default: m.IntakeSettingsRouteScreen})));
const SalesSettingsRouteScreen = lazy(() => import("../../features/sales/ui/SalesSettingsRouteScreen").then((m) => ({default: m.SalesSettingsRouteScreen})));
const PaymentSettingsRouteScreen = lazy(() => import("../../features/settings/ui/PaymentSettingsRouteScreen").then((m) => ({default: m.PaymentSettingsRouteScreen})));
const SafetySettingsRouteScreen = lazy(() => import("../../features/safety/ui/SafetySettingsRouteScreen").then((m) => ({default: m.SafetySettingsRouteScreen})));
const AssistantConnectionRouteScreen = lazy(() => import("../../features/settings/ui/AssistantConnectionRouteScreen").then((m) => ({default: m.AssistantConnectionRouteScreen})));
const MessagingStopsRouteScreen = lazy(() => import("../../features/settings/ui/MessagingStopsRouteScreen").then((m) => ({default: m.MessagingStopsRouteScreen})));
const WebAddressesRouteScreen = lazy(() => import("../../features/settings/ui/WebAddressesRouteScreen").then((m) => ({default: m.WebAddressesRouteScreen})));
const DiscoverySettingsRouteScreen = lazy(() => import("../../features/discovery/ui/DiscoverySettingsRouteScreen").then((m) => ({default: m.DiscoverySettingsRouteScreen})));

const render: AdminAreaRender = ({adminRoles: claims, canOpen, mode, navigate, route, setError, setNotice, userUid}) => {
  // Sample data signs in as the sample owner, who holds no claims.
  const adminRoles = mode === "sample" ? ["adminOwner"] : claims;
  return (
  <SettingsRouteScreen
    canManageTeam={adminRoles.includes("adminOwner")}
    currentUserUid={userUid ?? (mode === "sample" ? "sample-owner" : null)}
    onError={setError}
    onNavigate={navigate}
    onNotice={setNotice}
    otherPages={[
      ...(canOpen("organizer-intake") ? [{
        id: "intake", title: "Intake", subtitle: "Nominations, what runs on its own, launch cities",
        render: () => <IntakeSettingsRouteScreen onError={setError} onNotice={setNotice} />,
      }] : []),
      ...(adminRoles.some((role) => role === "admin" || role === "adminOwner") ? [{
        id: "sales", title: "Sales", subtitle: "Private host fields, imports",
        render: () => (
          <SalesSettingsRouteScreen
            canCorrect={adminRoles.includes("adminOwner")}
            currentUserUid={userUid ?? (mode === "sample" ? "sample-owner" : null)}
            onError={setError}
            onNotice={setNotice}
            onOpenPrivacy={(organizerId) => navigate(`${adminPathForNav("sales-hosts")}/${encodeURIComponent(organizerId)}/privacy`)}
          />
        ),
      }] : []),
      ...(adminRoles.includes("adminOwner") ? [{
        id: "payments", title: "Payments", subtitle: "Terms, partner credit, GST",
        render: () => (
          <PaymentSettingsRouteScreen
            actorUid={userUid ?? (mode === "sample" ? "sample-owner" : "")}
            canManage
            edit={route.paymentsEdit}
            onBackToSettings={() => navigate(adminPathForNav("settings"))}
            onError={setError}
            onNotice={setNotice}
            onOpen={(edit, organizerId) => navigate(paymentSettingsPath(edit ?? null, organizerId ?? null))}
            termsOrganizerId={route.params.termsOrganizerId ?? null}
          />
        ),
      }] : []),
      // Any staff member connects an assistant that acts for them.
      {
        id: "assistants", title: "Assistants", subtitle: "Connect an assistant, and see what each may do",
        render: () => <AssistantConnectionRouteScreen adminRoles={adminRoles} onError={setError} onNotice={setNotice}
          currentUserUid={userUid ?? (mode === "sample" ? "sample-owner" : null)} />,
      },
      ...(canOpen("safety") ? [{
        id: "safety", title: "Safety", subtitle: "Account actions, deadlines, grievance contact",
        render: () => <SafetySettingsRouteScreen adminRoles={adminRoles} onError={setError} onNotice={setNotice} />,
      }] : []),
      ...(adminRoles.some((role) => ["admin", "adminOwner", "support"].includes(role)) ? [{
        id: "messages", title: "Messages", subtitle: "Stop a channel for everyone",
        render: () => <MessagingStopsRouteScreen adminRoles={adminRoles} onError={setError} onNotice={setNotice} />,
      }, {
        id: "web-addresses", title: "Web addresses", subtitle: "Organizers' own addresses",
        render: () => <WebAddressesRouteScreen onError={setError} onNotice={setNotice} />,
      }] : []),
      // Every role but Sales staff reads Discovery; only the owner changes it.
      ...(adminRoles.some((role) => role !== "salesStaff") ? [{
        id: "discovery", title: "Discovery", subtitle: "Where organizers appear",
        render: () => (
          <DiscoverySettingsRouteScreen
            adminRoles={adminRoles}
            currentUserUid={userUid ?? (mode === "sample" ? "sample-owner" : null)}
            onError={setError}
            onNotice={setNotice}
          />
        ),
      }] : []),
    ]}
    selectedPage={route.params.teamMemberUid ? "team" : route.settingsPage ?? route.params.settingsPage ?? null}
    teamMemberUid={route.params.teamMemberUid ?? null}
  />
  );
};

export default render;
