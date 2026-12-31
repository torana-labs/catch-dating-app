import {
  CatchButton,
  CatchEmptyState,
  CatchMetricSection,
  CatchPageTabBar,
  CatchPaneLayout,
  CatchSection,
  CatchStack,
  CatchTable,
  CatchText,
  CatchWorkspaceHeader,
  type CatchTableColumn,
} from "@catch/web-ui";
import type {HostSources, HostSourcesRange} from "../api/hostSourcesRepository";
import type {HostSourcesController} from "../controllers/useHostSourcesController";

const ranges: {value: HostSourcesRange; label: string}[] = [
  {value: "30d", label: "30 days"}, {value: "90d", label: "90 days"}, {value: "all", label: "All"},
];
const rangeNotes: Record<HostSourcesRange, string> = {"30d": "last 30 days", "90d": "last 90 days", all: "since the start"};

type Counts = HostSources["totals"];
interface SourceRow {
  key: string;
  name: {title: string; subtitle?: string};
  leads: string;
  signedUp: string;
  paying: string;
}

const count = (value: number) => value.toLocaleString("en-IN");
const share = (part: number, whole: number) => whole ? `${Math.round(part * 100 / whole)}% of leads` : undefined;
const columnsFor = (label: string): CatchTableColumn<SourceRow>[] => [
  {key: "name", label, kind: "title"},
  {key: "leads", label: "Leads", kind: "number"},
  {key: "signedUp", label: "Signed up", kind: "number"},
  {key: "paying", label: "Paying", kind: "number"},
];
const cells = ({leads, signedUp, paying}: Counts) => ({leads: count(leads), signedUp: count(signedUp), paying: count(paying)});

function pageName(page: HostSources["pages"][number]): SourceRow["name"] {
  if (page.kind === "metaForm") return {title: "Facebook or Instagram lead form", subtitle: "Filled in without visiting the website"};
  if (page.kind === "unknown") return {title: "Page not recorded", subtitle: "Arrived before pages were kept"};
  return page.path === "/" ? {title: "Homepage"} : {title: page.path ?? ""};
}

const words = (label: string | null) => label?.replace(/_/gu, " ") ?? null;
function campaignName({source, medium, campaign}: HostSources["campaigns"][number]): SourceRow["name"] {
  const from = [words(source), words(medium)].filter(Boolean).join(" · ");
  return campaign ? {title: words(campaign)!, ...(from ? {subtitle: from} : {})} : {title: from, subtitle: "No campaign name"};
}

/**
 * Where hosts come from: the page each host's first form was on and the campaign that brought
 * them, with how many signed up and how many pay.
 */
export function HostSourcesScreen({controller}: {controller: HostSourcesController}) {
  const {data} = controller;
  const header = (
    <CatchWorkspaceHeader
      actions={<CatchPageTabBar label="Range" onChanged={(value) => controller.setRange(value as HostSourcesRange)} options={ranges}
        selected={controller.range} size="sm" />}
      filters={{chips: [{label: "Show tests", selected: controller.includeTest, onPressed: controller.toggleTests}]}}
      note={data && !data.complete ? "Counts cover the leads read so far" : "which pages and campaigns bring them"}
      title="Where hosts come from"
    />
  );
  if (!data) {
    return (
      <>
        {header}
        <CatchPaneLayout
          main={controller.loadState === "error" ? <CatchEmptyState title="Where hosts come from could not be loaded" message={controller.loadError ?? undefined}
            actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={controller.retry} />} /> :
            <CatchText as="p" tone="secondary" variant="body-small">Loading where hosts come from</CatchText>}
          pattern="feed"
        />
      </>
    );
  }
  const {totals} = data;
  const note = rangeNotes[data.range];
  const left = data.testLeads ? `${count(data.testLeads)} test ${data.testLeads === 1 ? "lead" : "leads"} left out` : null;
  return (
    <>
      {header}
      <CatchPaneLayout
        main={totals.leads === 0 ? (
          <CatchEmptyState message={["When a host fills in a form, books a walkthrough or starts a draft, it shows here.", left ? `${left}.` : null].filter(Boolean).join(" ")}
            title="No host leads in this range" />
        ) : (
          <CatchStack gap={28}>
            <CatchMetricSection label="Hosts at a glance" metrics={[
              {label: "Leads", value: count(totals.leads), note: left ?? "different people"},
              {label: "Signed up", value: count(totals.signedUp), note: share(totals.signedUp, totals.leads)},
              {label: "Paying", value: count(totals.paying), note: share(totals.paying, totals.leads)},
            ]} />
            <CatchSection dividers="none" note={note} title="By page">
              <CatchTable<SourceRow> columns={columnsFor("Page")} density="compact" label="Host leads by page" rowKey="key"
                rows={data.pages.map((page) => ({key: `${page.kind}:${page.path}`, name: pageName(page), ...cells(page.counts)}))} />
            </CatchSection>
            <CatchSection dividers="none" note={`known for ${count(data.campaignKnown)} of ${count(totals.leads)} leads, who allowed analytics`} title="By campaign">
              {data.campaigns.length ? (
                <CatchTable<SourceRow> columns={columnsFor("Campaign")} density="compact" label="Host leads by campaign" rowKey="key"
                  rows={data.campaigns.map((campaign) => ({key: JSON.stringify([campaign.source, campaign.medium, campaign.campaign]),
                    name: campaignName(campaign), ...cells(campaign.counts)}))} />
              ) : <CatchText as="p" tone="secondary" variant="body-meta">No lead in this range came from a campaign we recognise.</CatchText>}
            </CatchSection>
          </CatchStack>
        )}
        pattern="feed"
      />
    </>
  );
}
