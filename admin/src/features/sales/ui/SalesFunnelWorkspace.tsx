import {monthDayTime, monthDayYear, readerTimeZone} from "@catch/web-data/dates";
import {brand} from "@catch/brand";
import {CatchButton, CatchEmptyState, CatchErrorState, CatchSection, CatchStack, CatchTable, CatchText, type CatchTableColumn, CatchSkeleton} from "@catch/web-ui";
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
  {key: "entered", label: "Hosts that moved here", width: "220px"},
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
    <CatchEmptyState title="Every deal" message="This works only with real records." /> :
    <SalesFunnelWorkspace key={actorUid} actorUid={actorUid} />;
}

function SalesFunnelWorkspace({actorUid}: {actorUid: string}) {
  const report = useSalesFunnelController(actorUid);
  const value = report.isSuccess ? report.data : null;
  return (
    <CatchSection title="Every deal" dividers="none">
      <CatchStack gap={12}>
        <CatchText as="p" tone="secondary" variant="body-small">Every host in Sales, also those on hold. Archived hosts and hosts closed for privacy are left out.</CatchText>
        {report.isPending ? <CatchSkeleton label="Loading the totals" shape="rows" /> : null}
        {report.isError ? <CatchErrorState mode="inline" title="The totals couldn't be loaded"
          onRetry={() => void report.refetch()} /> : null}
        {value ? <>
          <CatchText as="p" tone="secondary" variant="body-small">{value.activeHosts} hosts · {value.opportunities} deals with {value.hostsWithOpportunities} of them.
        {" "}As of {monthDayTime(value.asOf, readerTimeZone)}.</CatchText>
          <CatchText as="p" tone="secondary" variant="body-small">{value.overdueOpportunities} deals are overdue · {value.opportunitiesMissingNextStep} have no next step or date · {value.overdueObligations} replies, checks or service tasks are overdue.</CatchText>
                <CatchTable columns={columns} label="Deals by stage" rowKey="key" density="compact"
            rows={value.stages.map((row) => ({key: row.stage, stage: stageLabel(row.stage), opportunities: String(row.opportunities),
              hosts: String(row.distinctHosts), entered: String(row.distinctHostsEntered)}))} />
          <CatchText as="p" tone="secondary" variant="body-small">A host can have several deals, so it can count in several stages. “Moved here” counts every move since {monthDayYear(value.since, readerTimeZone)}, also deals opened again. What they paid is under each deal.</CatchText>
          {value.lifecycle ? <CatchTable columns={lifecycleColumns} label={`Hosts on ${brand.name}`} rowKey="key" density="compact"
            rows={value.lifecycle.map((row) => ({key: row.stage, stage: lifecycleLabels[row.stage], hosts: String(row.hosts)}))} /> : null}
          {value.outreach ? <SalesOutreachReplies outreach={value.outreach} since={value.since} /> : null}
          <CatchText as="p" tone="secondary" variant="body-small">{value.heldHosts} hosts on hold · {value.duplicateReviewHosts} may be listed twice · {value.excludedArchivedOrRestrictedHosts} archived or closed hosts left out.</CatchText>
                <CatchButton label="Count again" variant="secondary" size="sm" onPressed={report.isFetching ? null : () => void report.refetch()} />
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
    return <CatchText as="p" tone="secondary" variant="body-small">No messages marked as sent since {sinceLabel}.</CatchText>;
  }
  return <CatchStack gap={16}>
    <CatchStack gap={4}>
      <CatchText as="h3" variant="title-row">Replies</CatchText>
      <CatchText as="p" variant="body">
        {outreach.sends} messages sent since {sinceLabel} · {outreach.replied} replied ({replyRate(outreach.sends, outreach.replied)}).
      </CatchText>
      <CatchText as="p" tone="secondary" variant="body-small">
        A message counts as replied when the host wrote back before our next one. Rates show from {MIN_SENDS_FOR_RATE} messages.
      </CatchText>
    </CatchStack>
    <CatchTable columns={rateColumns("Channel")} density="compact" label="Replies by channel" rowKey="key"
      rows={outreach.byChannel.map((group) => row(group.key, salesChannelLabels[group.key] ?? group.key, group.sends, group.replied))} />
    <CatchTable columns={rateColumns("Sent to")} density="compact" label="Replies by recipient" rowKey="key"
      rows={outreach.byRecipientType.map((group) => row(group.key, salesRecipientLabels[group.key] ?? group.key, group.sends, group.replied))} />
    <CatchTable columns={rateColumns("Line in the message")} density="compact" label="Replies by line in the message" rowKey="key"
      rows={outreach.byCopyFeature.map((feature) => row(`${feature.slot}-${feature.templateId ?? "own"}`,
        `${salesCopySlotLabels[feature.slot]}: ${feature.templateText ?? (feature.templateId ? "a template since removed" : "written for each host")}`,
        feature.sends, feature.replied))} />
    {outreach.sendsWithoutDraft ? <CatchText as="p" tone="secondary" variant="body-small">
      {outreach.sendsWithoutDraft === 1 ? "1 message has" : `${outreach.sendsWithoutDraft} messages have`} no readable draft,
      {" "}so {outreach.sendsWithoutDraft === 1 ? "it counts" : "they count"} everywhere except the table of lines.
    </CatchText> : null}
  </CatchStack>;
}
