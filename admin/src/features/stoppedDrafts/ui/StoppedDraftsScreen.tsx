import {
  CatchButton,
  CatchEmptyState,
  CatchMetricSection,
  CatchPaneLayout,
  CatchSection,
  CatchStack,
  CatchTable,
  CatchText,
  CatchWorkspaceHeader,
  type CatchTableColumn,
} from "@catch/web-ui";
import {shortDateLabel} from "../../../shared/domain/recordDates";
import type {StoppedDraft} from "../api/stoppedDraftsRepository";
import type {StoppedDraftsController} from "../controllers/useStoppedDraftsController";

/** What each tool left behind, as the person's last step. */
const lastSteps: Record<StoppedDraft["tool"], string> = {
  page: "Built their page", event: "Brought an event over", form: "Brought a form over", guests: "Brought a guest list over",
  sales: "Added past sales", night: "Planned a night", setup: "Confirmed their phone, then stopped", unknown: "Not recorded",
};
const toolNames: Record<StoppedDraft["tool"], string> = {
  page: "Page from a link", event: "Event from a link", form: "Google Form", guests: "Guest list", sales: "Past sales", night: "Night plan",
  setup: "None yet", unknown: "Not recorded",
};
const contacts: Record<StoppedDraft["contact"], {text: string; tone: "secondary" | "warning"}> = {
  mayMessage: {text: "Yes", tone: "secondary"}, notTold: {text: "No, they weren’t told we might", tone: "warning"},
  noNumber: {text: "No number", tone: "secondary"}, optedOut: {text: "No, they opted out", tone: "warning"},
};

interface DraftRow {
  key: string;
  host: {title: string; subtitle?: string};
  tool: string;
  city: string;
  lastStep: {title: string; subtitle: string};
  claimed: string;
  message: string | {text: string; tone: "secondary" | "warning"};
  daysLeft: {text: string; tone?: "danger"};
}

const columns: CatchTableColumn<DraftRow>[] = [
  {key: "host", label: "Host", kind: "title"},
  {key: "daysLeft", label: "Days left", align: "end", width: "90px"},
  {key: "tool", label: "Tool", width: "160px"},
  {key: "city", label: "City", width: "110px"},
  {key: "lastStep", label: "Last step", kind: "title"},
  {key: "claimed", label: "Claimed", width: "80px"},
  {key: "message", label: "May we message them?", width: "220px"},
];

function tableRow(draft: StoppedDraft): DraftRow {
  return {
    key: draft.organizerId,
    host: {title: draft.name, ...(draft.page ? {subtitle: `Started on ${draft.page === "/" ? "the homepage" : draft.page}`} : {})},
    tool: draft.tools.length ? draft.tools.map((tool) => toolNames[tool]).join(", ") : toolNames[draft.tool],
    city: draft.cityLabel ?? "Not set",
    lastStep: {title: lastSteps[draft.tool], subtitle: shortDateLabel(draft.lastStepAt)},
    claimed: draft.claimed ? "Yes" : "No",
    message: draft.contact === "mayMessage" && draft.phone ? draft.phone : contacts[draft.contact],
    daysLeft: draft.claimed ? {text: "Kept"} : draft.daysLeft === null ? {text: "—"} :
      {text: String(draft.daysLeft), ...(draft.daysLeft <= 3 ? {tone: "danger" as const} : {})},
  };
}

/**
 * Stopped drafts: hosts who confirmed a phone number and built something with a website tool, then
 * left. A number shows only when the phone step told them we might message it.
 */
export function StoppedDraftsScreen({controller}: {controller: StoppedDraftsController}) {
  const {data, filters} = controller;
  const header = (
    <CatchWorkspaceHeader
      count={data?.totals.unclaimed}
      filters={{chips: [
        {label: "Show claimed", ...(data ? {count: data.totals.claimed} : {}), selected: filters.includeClaimed, onPressed: () => controller.toggle("includeClaimed")},
        {label: "Show tests", selected: filters.includeTest, onPressed: () => controller.toggle("includeTest")},
      ]}}
      note={data && !data.complete ? "Counts cover the drafts read so far" : "hosts who started and left; a draft is deleted after 30 days without use"}
      title="Stopped drafts"
    />
  );
  if (!data) {
    return (
      <>
        {header}
        <CatchPaneLayout
          main={controller.loadState === "error" ? <CatchEmptyState title="Stopped drafts could not be loaded" message={controller.loadError ?? undefined}
            actions={<CatchButton label="Try again" variant="secondary" onPressed={controller.retry} />} /> :
            <CatchText as="p" tone="secondary" variant="body-small">Loading stopped drafts</CatchText>}
          pattern="wide-table"
        />
      </>
    );
  }
  const soon = data.rows.filter((draft) => !draft.claimed && draft.daysLeft !== null && draft.daysLeft <= 3).length;
  return (
    <>
      {header}
      <CatchPaneLayout
        main={data.rows.length === 0 ? (
          <CatchEmptyState message="When someone confirms their phone, starts a draft with a website tool and leaves, it shows here." title="No stopped drafts" />
        ) : (
          <CatchStack gap={28}>
            <CatchMetricSection label="Stopped drafts at a glance" metrics={[
              {label: "Not claimed", value: String(data.totals.unclaimed)},
              {label: "We may message", value: String(data.totals.mayMessage), note: "were told we may help them finish"},
              {label: "Deleted within 3 days", value: String(soon), noteTone: "warning"},
            ]} />
            <CatchSection dividers="none" note="deleted soonest first" title="Drafts">
              <CatchTable<DraftRow> columns={columns} density="compact" label="Stopped drafts" rowKey="key" rows={data.rows.map(tableRow)} />
            </CatchSection>
          </CatchStack>
        )}
        pattern="wide-table"
      />
    </>
  );
}
