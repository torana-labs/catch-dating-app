import {brand} from "@catch/brand";
import type {ReactNode} from "react";
import {useAdminFeedback} from "../../../shared/feedback/AdminFeedbackContext";
import {useOrganizerDirectoryController} from "../controllers/useOrganizerDirectoryController";
import {useOrganizerPageEditorController} from "../controllers/useOrganizerPageEditorController";
import {useOrganizerOverviewController} from "../controllers/useOrganizerOverviewController";
import {OrganizerDirectoryScreen} from "./OrganizerDirectoryScreen";
import {OrganizerPageScreen, type OrganizerPageTab} from "./OrganizerPageScreen";
import {organizerPageEditorPanels} from "./OrganizerPageEditor";

const publicSiteOrigin = String(
  import.meta.env.VITE_ADMIN_PUBLIC_SITE_ORIGIN ?? brand.web.origin
).replace(/\/+$/u, "");

function DirectoryRoute({canNominate, onNavigate}: {canNominate: boolean; onNavigate: (path: string) => void}) {
  const controller = useOrganizerDirectoryController();
  return (
    <OrganizerDirectoryScreen
      controller={controller}
      onAddOrganizer={canNominate ? () => onNavigate("/sales/add-host") : null}
      onOpenOrganizer={(id) => onNavigate(`/organizers/${encodeURIComponent(id)}`)}
    />
  );
}

function PageRoute({canChangeTerms, onNavigate, organizerId, renderBills, renderEvents, tab}: {
  canChangeTerms: boolean;
  onNavigate: (path: string) => void;
  organizerId: string;
  renderBills: ((organizerId: string) => ReactNode) | null;
  renderEvents: (organizerId: string) => ReactNode;
  tab: OrganizerPageTab;
}) {
  const {setError: onError, setNotice: onNotice} = useAdminFeedback();
  const controller = useOrganizerOverviewController(organizerId, {onError, onNotice});
  const editor = useOrganizerPageEditorController(organizerId, {enabled: tab === "page", onError, onNotice});
  const base = `/organizers/${encodeURIComponent(organizerId)}`;
  return (
    <OrganizerPageScreen
      links={{
        eventsTab: tab === "events" ? renderEvents(organizerId) : null,
        moneyBills: tab === "money" && renderBills ? renderBills(organizerId) : null,
        onCheckForEvents: () => void controller.checkForEvents(),
        isCheckingForEvents: controller.isCheckingForEvents,
        eventLinks: controller.eventLinks,
        onEventLinksChanged: controller.setEventLinks,
        eventLinksError: controller.eventLinksError,
        onBack: () => onNavigate("/organizers"),
        onTabChanged: (next) => onNavigate(next === "overview" ? base : `${base}/${next}`),
        onOpenEvent: (source, eventId) => onNavigate(source === "catch" ?
          `/events/${encodeURIComponent(eventId)}` : `/events/external/${encodeURIComponent(eventId)}`),
        onOpenSales: () => onNavigate(`/sales/hosts/${encodeURIComponent(organizerId)}`),
        onOpenTerms: canChangeTerms ?
          () => onNavigate(`/settings/payments/organizer-terms/${encodeURIComponent(organizerId)}`) : null,
        onOpenClaim: (requestId) => onNavigate(`/inbox/claim-${encodeURIComponent(requestId)}`),
        publicPageUrl: (canonicalPath) => `${publicSiteOrigin}${canonicalPath}`,
      }}
      loadError={controller.loadError}
      onRetry={controller.refresh}
      overview={controller.overview}
      editor={tab === "page" ? {
        main: <organizerPageEditorPanels.OrganizerPageEditorForm editor={editor} />,
        aside: <organizerPageEditorPanels.OrganizerPageEditorSide editor={editor} />,
        topBar: organizerPageEditorPanels.organizerPageEditorTopBar(editor),
        menu: (publicPageHref) => <organizerPageEditorPanels.OrganizerPageEditorMenu editor={editor} publicPageHref={publicPageHref} />,
      } : null}
      tab={tab}
    />
  );
}

/** The Organizers area: the directory, or one organizer's page and its tabs. Claims are decided in the Inbox. */
export function OrganizersRouteScreen({
  canChangeTerms,
  canNominate,
  onNavigate,
  organizerId,
  renderBills,
  renderEvents,
  tab,
}: {
  canChangeTerms: boolean;
  /** Adding an organizer nominates it, which the owner and Sales can do and ops cannot. */
  canNominate: boolean;
  onNavigate: (path: string) => void;
  organizerId: string | null;
  /** The Money tab's bills, which the Money area owns; null for those who cannot open Money. */
  renderBills: ((organizerId: string) => ReactNode) | null;
  /** The Events tab: one organizer's events, which the Events area owns. */
  renderEvents: (organizerId: string) => ReactNode;
  tab: OrganizerPageTab;
}) {
  if (organizerId) {
    return (
      <PageRoute canChangeTerms={canChangeTerms} key={organizerId} onNavigate={onNavigate} organizerId={organizerId}
        renderBills={renderBills} renderEvents={renderEvents} tab={tab} />
    );
  }
  return <DirectoryRoute canNominate={canNominate} onNavigate={onNavigate} />;
}
