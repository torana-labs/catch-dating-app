import {
  CatchBarIndicator,
  CatchButton,
  CatchEmptyState,
  CatchField,
  CatchStack,
  CatchIndexRow,
  CatchMetricSection,
  CatchPageTabBar,
  CatchPaneLayout,
  CatchSection,
  CatchTable,
  CatchText,
  CatchWorkspaceHeader,
  type CatchMetricData,
  type CatchTableColumn,
} from "@catch/web-ui";
import {useState} from "react";
import type {PeopleSearchController} from
  "../controllers/usePeopleSearchController";
import type {
  PersonActivityController,
  PersonActivityGrouping,
  PersonActivityRange,
} from "../controllers/usePersonActivityController";
import type {PersonActivityReport, PersonRow} from "../api/peopleRepository";

interface PersonTableRow {
  key: string;
  person: {title: string; subtitle: string};
  city: string;
  account: {text: string; tone?: "danger"};
}

const columns: CatchTableColumn<PersonTableRow>[] = [
  {key: "person", label: "Person", kind: "title"},
  {key: "city", label: "City", width: "140px"},
  {key: "account", label: "Account", width: "120px"},
];

function tableRow(row: PersonRow): PersonTableRow {
  return {
    key: row.uid,
    person: {title: row.name ?? row.uid,
      subtitle: [row.uid, row.phone].filter(Boolean).join(" · ")},
    city: row.city ?? "—",
    account: row.deleted ? {text: "Deleted", tone: "danger"} :
      {text: "Active"},
  };
}

function Fact({label, value}: {label: string; value: string}) {
  return (
    <CatchIndexRow title={label} titleVariant="body-small"
      trailing={<CatchText as="span" variant="label-action">{value}
      </CatchText>} />
  );
}

/**
 * People (board AdminPeople): search by name, phone or user id. Every
 * search is logged with the searcher's name, so it runs only when asked.
 * The person beside the results opens their account actions in Safety; an
 * owner also sees their activity there.
 */
export function PeopleScreen({
  activity = null,
  onOpenSafety,
  search,
}: {
  /** Owners only: the selected person's activity. Null hides it. */
  activity?: PersonActivityController | null;
  onOpenSafety: (uid: string) => void;
  search: PeopleSearchController;
}) {
  const rows = search.rows.map(tableRow);
  const person = search.selected;
  return (
    <CatchPaneLayout
      detail={person ? (
        <>
          <CatchWorkspaceHeader kicker="People" title={person.name ??
            person.uid} />
          <CatchStack gap={28}>
            <CatchStack gap={12}>
              <Fact label="User id" value={person.uid} />
              <Fact label="Record" value={`users/${person.uid}`} />
              <Fact label="Phone" value={person.phone ?? "Not given"} />
              <Fact label="City" value={person.city ?? "Not given"} />
              <Fact label="Account"
                value={person.deleted ? "Deleted" : "Active"} />
            </CatchStack>
            <CatchButton
              label="Account actions in Safety"
              onPressed={() => onOpenSafety(person.uid)}
              size="sm"
              variant="secondary"
            />
            <CatchText as="p" tone="secondary" variant="body-meta">
              Searches and views are logged.
            </CatchText>
            {activity && activity.uid === person.uid ? (
              <PersonActivity activity={activity} key={person.uid} />
            ) : null}
          </CatchStack>
        </>
      ) : undefined}
      detailOpen={person !== null}
      main={
        <>
          <CatchWorkspaceHeader
            actions={<CatchButton label="Search"
              onPressed={search.draft.trim() ? search.search : null}
              size="sm" />}
            count={search.result ? rows.length : undefined}
            filters={{search: {placeholder: "Name, phone or user id",
              value: search.draft, onChanged: search.setDraft}}}
            note="every search is logged with your name"
            title="People"
          />
          {search.loadState === "idle" ? (
            <CatchText as="p" tone="secondary" variant="body-small">
              Search by name, the last digits of a phone number, or a user
              id.
            </CatchText>
          ) : search.loadState === "error" ? (
            <CatchEmptyState title="People could not be searched"
              actions={<CatchButton label="Try again" onPressed={search.retry}
                size="sm" variant="secondary" />} />
          ) : rows.length === 0 ? (
            <CatchText as="p" tone="secondary" variant="body-small">
              {search.loadState === "loading" ? "Searching" : "No one matches."}
            </CatchText>
          ) : (
            <CatchTable
              columns={columns}
              label="People"
              onRowPressed={(row) => search.select(row.key)}
              rows={rows}
              selectedKey={person?.uid ?? null}
            />
          )}
        </>
      }
      pattern="queue"
    />
  );
}

// ---------- Activity (owners only) ----------

const ranges: Array<{value: PersonActivityRange; label: string}> = [
  {value: "7d", label: "7d"},
  {value: "30d", label: "30d"},
  {value: "90d", label: "90d"},
  {value: "month", label: "Month"},
  {value: "custom", label: "Custom"},
];

const groupings: Array<{value: PersonActivityGrouping; label: string}> = [
  {value: "day", label: "Day"},
  {value: "week", label: "Week"},
  {value: "month", label: "Month"},
];

/** The headline numbers and the four trend series, in this order. */
const activitySeries = [
  {id: "profileViews", label: "Profile views"},
  {id: "mutualCatches", label: "Mutual catches"},
  {id: "chatsStarted", label: "Chats started"},
  {id: "eventsAttended", label: "Events attended"},
] as const;

type ActivitySeriesId = (typeof activitySeries)[number]["id"];

const failureTitles = {
  forbidden: "Only an owner can read activity.",
  missing: "No activity has been recorded for this person.",
  error: "Activity could not load.",
} as const;

function PersonActivity({activity}: {activity: PersonActivityController}) {
  const {report, view} = activity;
  return (
    <CatchSection note="owners only · each load is logged" title="Activity">
      <CatchStack gap={12}>
        <CatchPageTabBar label="Range"
          onChanged={(value) => activity.setRange(value as PersonActivityRange)}
          options={ranges} selected={activity.range} size="sm" />
        <CatchPageTabBar label="Group by"
          onChanged={(value) =>
            activity.setGrouping(value as PersonActivityGrouping)}
          options={groupings} selected={activity.grouping} size="sm" />
        {activity.range === "custom" ? (
          <CatchStack direction="row" gap={12} wrap>
            <CatchField keyboardType="date" onChanged={activity.setStartDate}
              recipe="input" title="Start date" value={activity.startDate} />
            <CatchField errorText={activity.rangeIssue}
              keyboardType="date" onChanged={activity.setEndDate}
              recipe="input" title="End date" value={activity.endDate} />
          </CatchStack>
        ) : null}
        <CatchButton
          label={view === "idle" ? "Load activity" : "Reload activity"}
          status={view === "loading" ? "loading" : "idle"}
          onPressed={activity.rangeIssue ? null : activity.load}
          size="sm"
          variant="secondary"
        />
        {view === "forbidden" || view === "missing" || view === "error" ? (
          <CatchText as="p" tone="danger" variant="body-meta">
            {failureTitles[view]} {activity.error}
          </CatchText>
        ) : view === "empty" ? (
          <CatchText as="p" tone="secondary" variant="body-meta">
            No activity in this range.
          </CatchText>
        ) : null}
        {report ? <ActivityReport report={report} /> : null}
      </CatchStack>
    </CatchSection>
  );
}

function ActivityReport({report}: {report: PersonActivityReport}) {
  const [shown, setShown] = useState<ActivitySeriesId>("profileViews");
  const headline: CatchMetricData[] = activitySeries.map(({id, label}) => {
    const card = report.summaryCards.find((item) => item.id === id);
    return {
      label: card?.label ?? label,
      value: card ? metricValue(card) : "—",
      note: card?.caption ?? undefined,
      noteTone: card && card.status !== "ready" ? "warning" : undefined,
    };
  });
  const periods = report.trend.map((point) => ({
    label: periodLabel(point.periodStart, report.range.granularity),
    partial: Date.parse(point.periodEnd) > Date.parse(report.generatedAt),
    values: point.metrics,
  }));
  const shownLabel = activitySeries.find(({id}) => id === shown)?.label ?? "";
  const {connectionSummary: connection, profileSummary: profile} = report;
  return (
    <CatchStack gap={28}>
      <CatchMetricSection label="Activity at a glance" metrics={headline}
        recipe="inline" />
      <CatchSection note={`${periods.length} periods`} title="By period">
        {periods.length === 0 ? (
          <CatchText as="p" tone="secondary" variant="body-meta">
            No periods in this range.
          </CatchText>
        ) : (
          <CatchStack gap={12}>
            <CatchPageTabBar label="Series"
              onChanged={(value) => setShown(value as ActivitySeriesId)}
              options={activitySeries.map(({id, label}) =>
                ({value: id, label}))}
              selected={shown} size="sm" />
            <CatchBarIndicator
              bars={periods.map((period) => ({label: period.label,
                value: count(period.values[shown]), partial: period.partial}))}
              label={`${shownLabel}, by ${report.range.granularity}`}
              recipe="chart"
            />
          </CatchStack>
        )}
      </CatchSection>
      {periods.length > 0 ? (
        <CatchSection dividers="none" title="Chart data as a table">
          <CatchTable<Record<string, string>>
            columns={[{key: "period", label: "Period"},
              ...activitySeries.map(({id, label}) =>
                ({key: id, label, kind: "number" as const}))]}
            density="compact" label="Activity by period" rowKey="period"
            rows={periods.map((period) => ({period: period.label,
              ...Object.fromEntries(activitySeries.map(({id}) =>
                [id, count(period.values[id]).toLocaleString("en-IN")]))}))}
          />
        </CatchSection>
      ) : null}
      <CatchSection title="Totals">
        <Fact label="Outgoing likes" value={whole(connection.outgoingLikes)} />
        <Fact label="Incoming likes" value={whole(connection.incomingLikes)} />
        <Fact label="Private interest received"
          value={whole(connection.privateInterestReceived)} />
        <Fact label="Mutual catches" value={whole(connection.mutualCatches)} />
        <Fact label="Chats started" value={whole(connection.chatsStarted)} />
        <Fact label="Messages sent" value={whole(connection.chatMessagesSent)} />
        <Fact label="Profile dwell" value={`${whole(profile.profileDwellSeconds)}s`} />
        <Fact label="Top photo" value={profile.topPhotoId ?? "None"} />
        <Fact label="Active minutes" value={whole(profile.activeMinutes)} />
      </CatchSection>
      <CatchSection title="Report scope">
        <Fact label="Generated" value={dateTime(report.generatedAt)} />
        <Fact label="From" value={dateTime(report.range.startDate)} />
        <Fact label="To" value={dateTime(report.range.endDate)} />
        <Fact label="Grouped by" value={report.range.granularity} />
        <Fact label="Timezone" value={report.timezone} />
      </CatchSection>
      <CatchSection count={report.coachingTipRefs.length}
        empty={<CatchText as="p" tone="secondary" variant="body-meta">None
        </CatchText>} title="Coaching references">
        {report.coachingTipRefs.map((tip) => (
          <CatchIndexRow key={tip.id}
            subtitle={`priority ${tip.priority} · ${tip.metricIds.join(", ")}`}
            title={tip.copyKey} titleVariant="body-small" />
        ))}
      </CatchSection>
      <CatchSection note={`${report.dataQuality.filter((row) =>
        row.state !== "ok").length} warnings`} title="Data quality">
        {report.dataQuality.map((row) => (
          <CatchIndexRow key={row.id} status={row.state}
            statusTone={row.state === "ok" ? "success" : "warning"}
            subtitle={row.detail} title={row.id} titleVariant="body-small" />
        ))}
      </CatchSection>
    </CatchStack>
  );
}

function metricValue(card: PersonActivityReport["summaryCards"][number]): string {
  if (card.unit === "percent") return `${card.value}%`;
  if (card.unit === "duration_seconds") return `${whole(card.value)}s`;
  return whole(card.value);
}

function count(value: number | undefined): number {
  return typeof value === "number" && Number.isFinite(value) ? value : 0;
}

function whole(value: number | undefined): string {
  return new Intl.NumberFormat("en-IN", {maximumFractionDigits: 0})
    .format(value ?? 0);
}

function periodLabel(value: string, grouping: PersonActivityGrouping): string {
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return value;
  return new Intl.DateTimeFormat("en-IN", grouping === "month" ?
    {month: "short", year: "numeric", timeZone: "UTC"} :
    {day: "numeric", month: "short", timeZone: "UTC"}).format(date);
}

function dateTime(value: string): string {
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return value;
  return new Intl.DateTimeFormat("en-IN", {dateStyle: "medium",
    timeStyle: "short"}).format(date);
}
