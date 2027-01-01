import {monthDayTime, monthDayYear, readerTimeZone} from "@catch/web-data/dates";
import {brand} from "@catch/brand";
import {CatchButton, CatchEmptyState, CatchSection, CatchStack, CatchTable, CatchText, type CatchTableColumn} from "@catch/web-ui";
import {dataMode} from "../../../shared/api/dataMode";
import {lifecycleLabels, stageLabel} from "../model/salesLabels";
import {useSalesFunnelController} from "../controllers/useSalesFunnelController";
import type {SalesOutreachReport} from "../api/salesFunnelRepository";
import {MIN_SENDS_FOR_RATE, replyRate, salesChannelLabels, salesCopySlotLabels, salesRecipientLabels} from "../model/salesReplyRates";

interface StageRow {
  key: string;
  stage: string;
  opportunities: string;
  hosts: string;
  entered: string;
}

const columns: CatchTableColumn<StageRow>[] = [
  {key: "stage", label: "Stage", kind: "title"},
  {key: "opportunities", label: "Deals now", width: "120px"},
  {key: "hosts", label: "Hosts now", width: "120px"},
  {key: "entered", label: "Hosts entering in the window", width: "220px"},
];

interface LifecycleRow {
  key: string;
  stage: string;
  hosts: string;
}

/** What hosts have done, whatever Sales is doing with them. */
const lifecycleColumns: CatchTableColumn<LifecycleRow>[] = [
  {key: "stage", label: `On ${brand.name}`, kind: "title"},
  {key: "hosts", label: "Hosts now", width: "120px"},
];

export function renderSalesFunnelWorkspace(actorUid: string) {
  return dataMode() === "sample" ?
    <CatchEmptyState title="Company pipeline" message="Company totals are available with live Sales records." /> :
    <SalesFunnelWorkspace key={actorUid} actorUid={actorUid} />;
}

function SalesFunnelWorkspace({actorUid}: {actorUid: string}) {
  const report = useSalesFunnelController(actorUid);
  const value = report.isSuccess ? report.data : null;
  return (
    <CatchSection title="Company pipeline" dividers="none">
      <CatchStack gap={12}>
        <CatchText as="p" tone="secondary" variant="body-small">All active Sales hosts at one snapshot, including hosts on an outreach hold.
          Archived and privacy-restricted hosts are excluded.</CatchText>
        {report.isPending ? <CatchText as="p" tone="secondary" variant="body-small">Loading company totals…</CatchText> : null}
        {report.isError ? <CatchEmptyState title="Company totals couldn't be loaded" message="Check your connection and try again."
          actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={() => void report.refetch()} />} /> : null}
        {value ? <>
          <CatchText as="p" tone="secondary" variant="body-small">{value.activeHosts} hosts · {value.opportunities} opportunities across {value.hostsWithOpportunities} hosts.
        {" "}As of {monthDayTime(value.asOf, readerTimeZone)}.</CatchText>
          <CatchText as="p" tone="secondary" variant="body-small">{value.overdueOpportunities} opportunities overdue · {value.opportunitiesMissingNextStep} missing a next step/date · {value.overdueObligations} overdue service, reply or review tasks.</CatchText>
                <CatchTable columns={columns} label="Company pipeline stages" rowKey="key" density="compact"
            rows={value.stages.map((row) => ({key: row.stage, stage: stageLabel(row.stage), opportunities: String(row.opportunities),
              hosts: String(row.distinctHosts), entered: String(row.distinctHostsEntered)}))} />
          <CatchText as="p" tone="secondary" variant="body-small">A host can have several opportunities and appear in several stages.
        Stage entries since {monthDayYear(value.since, readerTimeZone)} describe recorded movement, including reopens; these are
        not conversion rates. Revenue is verified separately, under each deal's payment.</CatchText>
          {value.lifecycle ? <CatchTable columns={lifecycleColumns} label={`Hosts on ${brand.name}`} rowKey="key" density="compact"
            rows={value.lifecycle.map((row) => ({key: row.stage, stage: lifecycleLabels[row.stage], hosts: String(row.hosts)}))} /> : null}
          {value.outreach ? <SalesOutreachReplies outreach={value.outreach} since={value.since} /> : null}
          <CatchText as="p" tone="secondary" variant="body-small">{value.heldHosts} hosts on hold · {value.duplicateReviewHosts} identity reviews · {value.excludedArchivedOrRestrictedHosts} archived or restricted hosts excluded.</CatchText>
                <CatchButton label="Refresh totals" variant="secondary" size="sm" onPressed={report.isFetching ? null : () => void report.refetch()} />
        </> : null}
      </CatchStack>
    </CatchSection>
  );
}

interface RateRow {key: string; label: string; detail?: string; sends: string; replied: string; rate: string}

const rateColumns = (first: string): CatchTableColumn<RateRow>[] => [
  {key: "label", label: first, kind: "title"},
  {key: "sends", label: "Sent", width: "90px"},
  {key: "replied", label: "Replied", width: "90px"},
  {key: "rate", label: "Reply rate", width: "110px"},
];

const row = (key: string, label: string, sends: number, replied: number): RateRow =>
  ({key, label, sends: String(sends), replied: String(replied), rate: replyRate(sends, replied)});

/** Reply rates by channel, recipient and copy feature, for the funnel's window. */
function SalesOutreachReplies({outreach, since}: {outreach: SalesOutreachReport; since: string}) {
  const sinceLabel = monthDayYear(since, readerTimeZone);
  if (outreach.sends === 0) {
    return <CatchText as="p" tone="secondary" variant="body-small">No confirmed sends since {sinceLabel}.</CatchText>;
  }
  return <CatchStack gap={16}>
    <CatchStack gap={4}>
      <CatchText as="h3" variant="title-row">Replies</CatchText>
      <CatchText as="p" variant="body">
        {outreach.sends} messages sent since {sinceLabel} · {outreach.replied} replied ({replyRate(outreach.sends, outreach.replied)}).
      </CatchText>
      <CatchText as="p" tone="secondary" variant="body-small">
        A send counts as replied when the host replied before the next message to them. Rates show from {MIN_SENDS_FOR_RATE} sends.
      </CatchText>
    </CatchStack>
    <CatchTable columns={rateColumns("Channel")} density="compact" label="Replies by channel" rowKey="key"
      rows={outreach.byChannel.map((group) => row(group.key, salesChannelLabels[group.key] ?? group.key, group.sends, group.replied))} />
    <CatchTable columns={rateColumns("Sent to")} density="compact" label="Replies by recipient" rowKey="key"
      rows={outreach.byRecipientType.map((group) => row(group.key, salesRecipientLabels[group.key] ?? group.key, group.sends, group.replied))} />
    <CatchTable columns={rateColumns("Line in the message")} density="compact" label="Replies by copy feature" rowKey="key"
      rows={outreach.byCopyFeature.map((feature) => row(`${feature.slot}-${feature.templateId ?? "own"}`,
        `${salesCopySlotLabels[feature.slot]}: ${feature.templateText ?? (feature.templateId ? feature.templateId : "written for each host")}`,
        feature.sends, feature.replied))} />
    {outreach.sendsWithoutDraft ? <CatchText as="p" tone="secondary" variant="body-small">
      {outreach.sendsWithoutDraft === 1 ? "1 send had" : `${outreach.sendsWithoutDraft} sends had`} no readable draft,
      {" "}so {outreach.sendsWithoutDraft === 1 ? "it counts" : "they count"} everywhere except the copy table.
    </CatchText> : null}
  </CatchStack>;
}
