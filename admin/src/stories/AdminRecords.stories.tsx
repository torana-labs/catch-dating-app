import type {Meta, StoryObj} from "@storybook/react-vite";
import {brand} from "@catch/brand";
import type {EventDirectoryController} from "../features/events/controllers/useEventDirectoryController";
import {initialEventDirectoryFilters} from "../features/events/controllers/useEventDirectoryController";
import {EventDirectoryScreen, OrganizerEventsWorkspace} from "../features/events/ui/EventDirectoryScreen";
import {formFromEventProfile} from "../features/events/model/eventPublishingHelpers";
import type {EventPageEditorController} from "../features/events/controllers/useEventPageEditorController";
import {eventPageEditorPanels} from "../features/events/ui/EventPageEditor";
import {EventPageScreen} from "../features/events/ui/EventPageScreen";
import {emptyPublishChecklist, formFromOrganizerProfile} from "../features/organizers/model/organizerPublishingHelpers";
import type {OrganizerPageEditorController} from "../features/organizers/controllers/useOrganizerPageEditorController";
import {organizerPageEditorPanels} from "../features/organizers/ui/OrganizerPageEditor";
import type {AdminOrganizerDetails} from "../shared/types/adminTypes";
import {OrganizerBillsWorkspace} from "../features/money/ui/OrganizerBillsWorkspace";
import {
  organizerMonthBreakdown,
  organizerMoneySummary,
  type OrganizerBillsController,
} from "../features/money/controllers/useOrganizerBillsController";
import {moneySampleNowMillis, sampleManageOrganizerBills} from "../features/money/model/moneySamples";
import type {OrganizerDirectoryController} from "../features/organizers/controllers/useOrganizerDirectoryController";
import {initialOrganizerDirectoryFilters} from "../features/organizers/controllers/useOrganizerDirectoryController";
import {OrganizerDirectoryScreen} from "../features/organizers/ui/OrganizerDirectoryScreen";
import {OrganizerPageScreen, type OrganizerPageLinks} from "../features/organizers/ui/OrganizerPageScreen";
import {sampleEventDetails, sampleExternalEventRows, sampleOrganizerDetails} from "../shared/api/sampleData";
import {
  sampleGetOrganizerOverview,
  sampleListEventDirectory,
  sampleListOrganizerDirectory,
} from "../shared/api/sampleRecords";

type Story = StoryObj;

const noop = () => undefined;

function organizerDirectory(): OrganizerDirectoryController {
  const page = sampleListOrganizerDirectory({view: "all", limit: 50});
  return {
    filters: initialOrganizerDirectoryFilters, rows: page.rows, total: page.total, views: page.views,
    facets: page.facets, complete: true, loadState: "ready", loadError: null, hasMore: false,
    isLoadingMore: false, setView: noop, setQuery: noop, toggleCity: noop, toggleKind: noop,
    toggleClaimState: noop, toggleMine: noop, toggleTests: noop, loadMore: noop, refresh: noop,
  };
}

function eventDirectory(organizerId: string | null = null): EventDirectoryController {
  const page = sampleListEventDirectory({view: "upcoming", organizerId, limit: 50});
  return {
    filters: initialEventDirectoryFilters, rows: page.rows, total: page.total, views: page.views,
    facets: page.facets, complete: true, loadState: "ready", loadError: null, hasMore: false,
    isLoadingMore: false, setView: noop, setQuery: noop, toggleCity: noop, toggleSource: noop,
    toggleNeedsCheck: noop, toggleThisWeek: noop, toggleTests: noop, loadMore: noop, refresh: noop,
  };
}

function organizerBills(): OrganizerBillsController {
  const {bills, trial, billingPlan, billReview} = sampleManageOrganizerBills({action: "list", month: null,
    organizerId: "mumbai-padel-social", billId: null, expectedRevision: null, note: null});
  return {bills, summary: organizerMoneySummary(bills),
    latest: bills[0] ? organizerMonthBreakdown(bills[0]) : null, trial, billingPlan, billReview,
    loadState: "ready", loadError: null, retry: () => undefined, isActing: false, actionError: null, setHold: async () => true};
}

const organizerLinks: OrganizerPageLinks = {
  eventsTab: <OrganizerEventsWorkspace controller={eventDirectory("moonmoth")} onOpenEvent={noop} />,
  moneyBills: <OrganizerBillsWorkspace controller={organizerBills()} nowMillis={moneySampleNowMillis} onOpenBill={noop} />,
  onCheckForEvents: noop,
  isCheckingForEvents: false,
  eventLinks: "",
  onEventLinksChanged: noop,
  eventLinksError: null,
  onBack: noop,
  onTabChanged: noop,
  onOpenEvent: noop,
  onOpenSales: noop,
  onOpenTerms: noop,
  onOpenClaim: noop,
  publicPageUrl: (canonicalPath) => `${brand.web.origin}${canonicalPath}`,
};

const meta = {
  title: "Admin Dashboard/Records",
  parameters: {
    catchComponentRegistry: {
      path: "design/admin/components.json",
    },
  },
} satisfies Meta;

export default meta;

export const OrganizerDirectoryRouteStory: Story = {
  name: "Organizers",
  parameters: {catchComponent: {id: "route_organizer_directory", states: ["all", "views", "chips"]}},
  render: () => (
    <OrganizerDirectoryScreen controller={organizerDirectory()} onAddOrganizer={noop} onOpenOrganizer={noop} />
  ),
};

export const OrganizerPageRouteStory: Story = {
  name: "Organizer page",
  parameters: {catchComponent: {id: "route_organizer_page", states: ["overview", "journey", "upcoming"]}},
  render: () => (
    <OrganizerPageScreen
      links={organizerLinks}
      loadError={null}
      onRetry={() => undefined}
      overview={sampleGetOrganizerOverview({organizerId: "moonmoth"})}
      editor={null}
      tab="overview"
    />
  ),
};

export const OrganizerMoneyRouteStory: Story = {
  name: "Organizer page, money",
  parameters: {catchComponent: {id: "route_organizer_page", states: ["money"]}},
  render: () => (
    <OrganizerPageScreen
      links={organizerLinks}
      loadError={null}
      onRetry={() => undefined}
      overview={sampleGetOrganizerOverview({organizerId: "mumbai-padel-social"})}
      editor={null}
      tab="money"
    />
  ),
};

export const OrganizerBillsWorkspaceStory: Story = {
  name: "Organizer bills",
  parameters: {adminFrame: "pane", catchComponent: {id: "workspace_organizer_bills", states: ["bills", "latest-month"]}},
  render: () => <OrganizerBillsWorkspace controller={organizerBills()} nowMillis={moneySampleNowMillis} onOpenBill={noop} />,
};

export const EventDirectoryRouteStory: Story = {
  name: "Events",
  parameters: {catchComponent: {id: "route_event_directory", states: ["upcoming", "catch-and-imported"]}},
  render: () => <EventDirectoryScreen controller={eventDirectory()} onOpenEvent={noop} />,
};

export const OrganizerEventsWorkspaceStory: Story = {
  name: "Organizer events",
  parameters: {adminFrame: "pane", catchComponent: {id: "workspace_organizer_events", states: ["upcoming"]}},
  render: () => <OrganizerEventsWorkspace controller={eventDirectory("moonmoth")} onOpenEvent={noop} />,
};

export const EventPageRouteStory: Story = {
  name: "Event page",
  parameters: {catchComponent: {id: "route_event_page", states: ["catch-event"]}},
  render: () => (
    <EventPageScreen
      loadError={null}
      onRetry={() => undefined}
      onBack={noop}
      onOpenOrganizer={noop}
      onTabChanged={noop}
      pageEditor={null}
      record={{source: "catch", event: sampleEventDetails["mumbai-padel-mixer-1"]!}}
      tab="overview"
    />
  ),
};

function sampleOrganizerEditor(organizer: AdminOrganizerDetails): OrganizerPageEditorController {
  return {
    organizer,
    loadFailed: false, retry: () => undefined,
    form: {...formFromOrganizerProfile(organizer), headline: "Run first, then the party"},
    setForm: noop,
    diffRows: [{field: "Headline", before: "empty", after: "Run first, then the party"}],
    issues: [],
    publishIssues: [],
    checklist: emptyPublishChecklist,
    setChecklist: noop,
    isBusy: false,
    canSave: true,
    canPublish: true,
    save: async () => true,
    saveAndPublish: async () => true,
    discard: noop,
  };
}

export const OrganizerPageEditorStory: Story = {
  name: "Organizer page, Page tab",
  parameters: {catchComponent: {id: "route_organizer_page", states: ["page-tab"]}},
  render: () => {
    const editor = sampleOrganizerEditor(sampleOrganizerDetails.moonmoth!);
    return (
      <OrganizerPageScreen
        editor={{
          main: <organizerPageEditorPanels.OrganizerPageEditorForm editor={editor} />,
          aside: <organizerPageEditorPanels.OrganizerPageEditorSide editor={editor} />,
          topBar: organizerPageEditorPanels.organizerPageEditorTopBar(editor),
          menu: (publicPageHref) => <organizerPageEditorPanels.OrganizerPageEditorMenu editor={editor} publicPageHref={publicPageHref} />,
        }}
        links={organizerLinks}
        loadError={null}
        onRetry={() => undefined}
        overview={sampleGetOrganizerOverview({organizerId: "moonmoth"})}
        tab="page"
      />
    );
  },
};

function sampleEventEditor(overrides: Partial<EventPageEditorController> = {}): EventPageEditorController {
  const event = sampleEventDetails["mumbai-padel-mixer-1"]!;
  return {
    event,
    loadFailed: false,
    retry: noop,
    form: {...formFromEventProfile(event), description: "Teams of up to six and five rounds."},
    update: noop,
    diffRows: [{field: "Description", before: event.description, after: "Teams of up to six and five rounds."}],
    issues: [{id: "review-note", label: "Note for the team", detail: "Save needs a note: say what you checked or changed. It's kept in History.", severity: "blocker"}],
    isSaving: false,
    canSave: false,
    save: async () => true,
    discard: noop,
    savePilotReview: async () => true,
    ...overrides,
  };
}

export const EventPageEditorStory: Story = {
  name: "Event page, Page tab",
  parameters: {catchComponent: {id: "route_event_page", states: ["page-tab"]}},
  render: () => {
    const editor = sampleEventEditor();
    return (
      <EventPageScreen
        editor={{
          main: <eventPageEditorPanels.EventPageEditorForm editor={editor} />,
          aside: <eventPageEditorPanels.EventPageEditorSide editor={editor} />,
          topBar: eventPageEditorPanels.eventPageEditorTopBar(editor),
        }}
        loadError={null}
        onRetry={() => undefined}
        onBack={noop}
        onOpenOrganizer={noop}
        onTabChanged={noop}
        pageEditor={null}
        record={{source: "catch", event: sampleEventDetails["mumbai-padel-mixer-1"]!}}
        tab="page"
      />
    );
  },
};

export const EventPilotReviewStory: Story = {
  name: "Event page, pilot review",
  parameters: {catchComponent: {id: "route_event_page", states: ["pilot-review"]}},
  render: () => (
    <EventPageScreen
      loadError={null}
      onRetry={() => undefined}
      onBack={noop}
      onOpenOrganizer={noop}
      onTabChanged={noop}
      pageEditor={null}
      pilots={<eventPageEditorPanels.EventPilotReviewSection editor={sampleEventEditor()} />}
      record={{source: "catch", event: sampleEventDetails["mumbai-padel-mixer-1"]!}}
      tab="overview"
    />
  ),
};

export const ImportedEventPageRouteStory: Story = {
  name: "Event page, imported",
  parameters: {catchComponent: {id: "route_event_page", states: ["imported-event"]}},
  render: () => (
    <EventPageScreen
      loadError={null}
      onRetry={() => undefined}
      onBack={noop}
      onOpenOrganizer={noop}
      onTabChanged={noop}
      pageEditor={null}
      record={{source: "imported", event: sampleExternalEventRows[0]!}}
      tab="overview"
    />
  ),
};
