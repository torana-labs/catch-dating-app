import {brand} from "@catch/brand";
import {
  CatchAdminLoadBoundary,
  CatchButton,
  CatchDialog,
  CatchDock,
  CatchEmptyState,
  CatchStack,
  CatchIndexRow,
  CatchMetaRow,
  CatchPaneLayout,
  CatchSection,
  CatchTable,
  CatchText,
  CatchWorkspaceHeader,
  type CatchMetaEntry,
  type CatchTableColumn,
  type CatchWorkspaceHeaderFilterChip,
} from "@catch/web-ui";
import {useState} from "react";
import {formatMinorAmount} from "../../../shared/config/money";
import type {Bill, BillAction, BillsMonth, MoneyIssue} from "../api/moneyRepository";
import type {BillFilter, BillsController} from "../controllers/useBillsController";
import type {MoneyIssuesController} from "../controllers/useMoneyIssuesController";
import {
  errorLabel,
  paidLabel,
  billDue,
  billJourney,
  billPeriod,
  billSending,
  billState,
  refundCreditNote,
  billSummary,
  dayDate,
  issueKindLabels,
  issueSourceLabels,
  monthLabel,
  percent,
  billAmount,
  statusLabel,
  waitingFor,
  waitingTone,
  type MoneyLabel,
} from "../model/moneyLabels";

/** Money's three views: issues waiting on someone, issues closed, and the month's bills to organizers. */
export type MoneyView = "issues" | "resolved" | "bills";

interface IssueRow {
  key: string;
  issue: {title: string; subtitle: string};
  kind: {label: string; tone: "neutral"};
  organizer: string;
  waiting: MoneyLabel;
}

interface BillRow {
  key: string;
  organizer: {title: string; subtitle: string};
  sales: string;
  bill: string;
  state: MoneyLabel;
}

const issueColumns: CatchTableColumn<IssueRow>[] = [
  {key: "issue", label: "Issue", kind: "title"},
  {key: "kind", label: "Kind", kind: "badge", width: "100px"},
  {key: "organizer", label: "Organizer", width: "170px"},
  {key: "waiting", label: "Waiting", width: "110px", sort: "desc", align: "end"},
];

const billColumns: CatchTableColumn<BillRow>[] = [
  {key: "organizer", label: "Organizer", kind: "title"},
  {key: "sales", label: "Ticket sales", kind: "number", width: "120px"},
  {key: "bill", label: "Bill", kind: "number", width: "100px"},
  {key: "state", label: "Where it is", width: "170px", sort: "asc"},
];

const billFilters: Array<{value: BillFilter; label: string; count: (counts: BillsMonth["counts"]) => number}> = [
  {value: "all", label: "All", count: (counts) => counts.all},
  {value: "toSend", label: "To send", count: (counts) => counts.toSend},
  {value: "sent", label: "Issued", count: (counts) => counts.sent},
  {value: "overdue", label: "Overdue", count: (counts) => counts.overdue},
  {value: "paid", label: "Paid", count: (counts) => counts.paid},
  {value: "free", label: "Free month", count: (counts) => counts.free},
];

const issueFilters: Array<{value: "all" | MoneyIssue["kind"]; label: string}> = [
  {value: "all", label: "All"},
  {value: "payment", label: "Payments"},
  {value: "refund", label: "Refunds"},
  {value: "review", label: "Reviews"},
  {value: "bill", label: "Bills"},
];

/**
 * Money: payment issues as a queue (oldest first, one open in the inspector with its decision),
 * and the month's bills to organizers as a second queue. The AdminMoney and AdminMoneyBills boards.
 */
export function MoneyScreen({
  view,
  issues,
  bills,
  nowMillis,
  detailOpen,
  onViewChange,
  onOpenSettings,
  onSelectIssue,
  onSelectBill,
  onOpenBill,
  onCloseDetail,
}: {
  view: MoneyView;
  issues: MoneyIssuesController;
  bills: BillsController;
  nowMillis: number;
  detailOpen: boolean;
  onViewChange: (view: MoneyView) => void;
  onOpenSettings: () => void;
  onSelectIssue: (issueId: string) => void;
  onSelectBill: (billId: string) => void;
  onOpenBill: (billId: string) => void;
  onCloseDetail: () => void;
}) {
  const openCount = view === "issues" ? issues.data?.counts.all : undefined;
  const views = {
    label: "Money views",
    value: view,
    onChanged: (value: string) => onViewChange(value as MoneyView),
    items: [
      {value: "issues", label: "Open issues", count: openCount},
      {value: "resolved", label: "Resolved"},
      {value: "bills", label: "Bills", count: bills.data?.counts.all},
    ],
  };
  const settings = <CatchButton label="Payment settings" onPressed={onOpenSettings} size="sm" variant="secondary" />;
  if (view === "bills") {
    const counts = bills.data?.counts;
    const chips: CatchWorkspaceHeaderFilterChip[] = billFilters.filter((filter) =>
      filter.value === "all" || bills.filter === filter.value || (counts ? filter.count(counts) > 0 : true)).map((filter) => ({
      label: filter.label,
      count: counts ? filter.count(counts) : undefined,
      selected: bills.filter === filter.value,
      onPressed: () => bills.setFilter(filter.value),
    }));
    const totals = bills.data?.totals;
    const month = bills.data?.bills[0]?.month ?? bills.data?.month ?? null;
    const header = (
      <CatchWorkspaceHeader
        actions={settings}
        count={counts?.all}
        filters={{chips, search: {placeholder: "Search bills", value: bills.search, onChanged: bills.setSearch}}}
        note={totals && month ? `${monthLabel(month)} · ${billAmount(totals.billedMinor)} billed, ${billAmount(totals.paidMinor)} paid` : undefined}
        title="Money"
        views={views}
      />
    );
    return (
      <CatchPaneLayout
        detail={bills.selected ? (
          <MoneyBillInspector
            key={bills.selected.billId}
            bill={bills.selected}
            gstRegistered={bills.data?.gstRegistered ?? false}
            organizerHeld={bills.data?.heldOrganizerIds.includes(bills.selected.organizerId) ?? false}
            isActing={bills.isActing}
            actionError={bills.actionError}
            next={nextOf(bills.rows, bills.selected)}
            nowMillis={nowMillis}
            onAct={bills.act}
            onClose={onCloseDetail}
            onSelect={onSelectBill}
            position={positionOf(bills.rows, bills.selected)}
          />
        ) : null}
        detailOpen={detailOpen && bills.selected !== null}
        main={<>{header}{billsMain(bills, nowMillis, onSelectBill)}</>}
        pattern="queue"
      />
    );
  }
  const chips: CatchWorkspaceHeaderFilterChip[] = issueFilters.filter((filter) =>
    filter.value === "all" || issues.kind === filter.value || (issues.data?.counts[filter.value] ?? 0) > 0).map((filter) => ({
    label: filter.label,
    count: issues.data ? issues.data.counts[filter.value] : undefined,
    selected: issues.kind === filter.value,
    onPressed: () => issues.setKind(filter.value),
  }));
  const oldest = issues.rows.length > 0 ? Math.min(...issues.rows.map((issue) => issue.waitingSinceMillis)) : null;
  const header = (
    <CatchWorkspaceHeader
      actions={settings}
      count={issues.data?.counts.all}
      filters={{chips, search: {placeholder: "Search by guest, organizer or event", value: issues.search, onChanged: issues.setSearch}}}
      note={view === "issues" && oldest !== null ? `oldest ${waitingFor(oldest, nowMillis)}` : undefined}
      title="Money"
      views={views}
    />
  );
  return (
    <CatchPaneLayout
      detail={issues.selected ? (
        <MoneyIssueInspector
          key={issues.selected.issueId}
          actionError={issues.actionError}
          isActing={issues.isActing}
          issue={issues.selected}
          next={issues.next}
          nowMillis={nowMillis}
          onClose={onCloseDetail}
          onCloseIssue={issues.close}
          onConfirmBooking={issues.confirmBooking}
          onRecordRefund={issues.recordRefund}
          onSendRefund={issues.sendRefund}
          onOpenBill={onOpenBill}
          onSelect={onSelectIssue}
          position={positionOf(issues.rows, issues.selected)}
          resolved={view === "resolved"}
        />
      ) : null}
      detailOpen={detailOpen && issues.selected !== null}
      main={<>{header}{issuesMain(issues, view, nowMillis, onSelectIssue)}</>}
      pattern="queue"
    />
  );
}

function issuesMain(issues: MoneyIssuesController, view: MoneyView, nowMillis: number,
  onSelect: (issueId: string) => void) {
  const empty = issues.rows.length > 0 ? null : view === "issues" && issues.data?.counts.all === 0 ?
    <CatchEmptyState kind="done" message="Every payment, refund and bill is where it should be." title="No payment issues" /> :
    <CatchEmptyState message={view === "resolved" ? "Issues you close or confirm appear here." : "No issue matches."} title="Nothing here" />;
  const rows: IssueRow[] = issues.rows.map((issue) => ({
    key: issue.issueId,
    issue: {title: issue.title, subtitle: issue.subtitle},
    kind: {label: issueKindLabels[issue.kind], tone: "neutral"},
    organizer: issue.organizerName ?? "—",
    waiting: view === "resolved" && issue.resolution ?
      {text: waitingFor(issue.resolution.resolvedAtMillis, nowMillis) + " ago", tone: "secondary"} :
      {text: waitingFor(issue.waitingSinceMillis, nowMillis), tone: waitingTone(issue.waitingSinceMillis, nowMillis)},
  }));
  return (
    <CatchAdminLoadBoundary empty={empty} error={issues.loadError} onRetry={issues.retry} state={issues.loadState} what="payment issues">
      <CatchTable<IssueRow>
        columns={view === "resolved" ? issueColumns.map((column) => column.key === "waiting" ? {...column, label: "Closed"} : column) : issueColumns}
        density="compact"
        label={view === "resolved" ? "Resolved payment issues" : "Open payment issues"}
        onRowPressed={(row) => onSelect(row.key)}
        rowKey="key"
        rows={rows}
        selectedKey={issues.selected?.issueId ?? null}
      />
    </CatchAdminLoadBoundary>
  );
}

function billsMain(bills: BillsController, nowMillis: number, onSelect: (billId: string) => void) {
  const empty = bills.data?.counts.all === 0 ? (
      <CatchEmptyState
        actions={<CatchButton label={bills.isActing ? "Making bills" : "Make the bills due now"} onPressed={bills.isActing ? null : () => void bills.generate()} />}
        message="After its free trial, each organizer gets a bill the day after every 30 days, or the number of days in its terms. Bills are made every morning. A bill shows under the month its 30 days end."
        title="No bills for this month yet"
      />
    ) : bills.rows.length === 0 ? <CatchEmptyState message="No bill matches." title="Nothing here" /> : null;
  const rows: BillRow[] = bills.rows.map((bill) => ({
    key: bill.billId,
    organizer: {title: bill.organizerName, subtitle: billSummary(bill)},
    sales: billAmount(bill.sales.grossMinor - bill.sales.refundedMinor),
    bill: bill.status === "free" ? "—" : billAmount(bill.totalMinor),
    state: billState(bill, nowMillis, bills.data?.heldOrganizerIds.includes(bill.organizerId) ?? false),
  }));
  return (
    <CatchAdminLoadBoundary empty={empty} error={bills.loadError} onRetry={bills.retry} state={bills.loadState} what="bills">
      <CatchTable<BillRow>
        columns={billColumns}
        density="compact"
        label="Bills to organizers"
        onRowPressed={(row) => onSelect(row.key)}
        rowKey="key"
        rows={rows}
        selectedKey={bills.selected?.billId ?? null}
      />
    </CatchAdminLoadBoundary>
  );
}

/** "1 of 31", with the rows either side for the inspector's arrows. */
interface QueuePosition {
  label: string;
  previousId: string | null;
  nextId: string | null;
}

function idOf(row: Bill | MoneyIssue): string {
  return "billId" in row ? row.billId : row.issueId;
}

function positionOf(rows: Array<Bill | MoneyIssue>, selected: Bill | MoneyIssue): QueuePosition {
  const index = rows.findIndex((row) => idOf(row) === idOf(selected));
  return {
    label: `${index + 1} of ${rows.length}`,
    previousId: index > 0 ? idOf(rows[index - 1]) : null,
    nextId: index >= 0 && index < rows.length - 1 ? idOf(rows[index + 1]) : null,
  };
}

function nextOf<T extends Bill | MoneyIssue>(rows: T[], selected: T): T | null {
  const index = rows.findIndex((row) => idOf(row) === idOf(selected));
  return index >= 0 ? rows[index + 1] ?? null : null;
}

/** What to do about each kind, said in the decision bar's note. */
const guidance: Record<MoneyIssue["kind"], string> = {
  payment: "We ask the payment provider again. If it went through and there is room, the guest is booked. If there is no room, their refund starts.",
  refund: "Send the refund through the payment provider. If the organizer already paid the guest back, record that and say how. Closing this stops no refund and sends none.",
  review: "Look at the payment with the payment provider and put it right there. Then close this and say what you did. Closing moves no money.",
  bill: "Open the bill and look at who owes whom. If we kept too much, pay it back. If they haven't paid, send a reminder.",
};

/** What to do about an issue; a membership payment has no booking to confirm. */
function issueGuidance(issue: MoneyIssue): string {
  // A payment taken in the app has no step here: only the provider's own dashboard can put it right.
  if (issue.source === "payments") {
    return "We can't put this one right from here. Do it in the payment provider's own dashboard, then close this and say what you did. Closing moves no money.";
  }
  return issue.source === "membership" && issue.kind === "payment" ?
    "We ask the payment provider again. If it went through, the member gets the time they paid for. If that can't be done, their refund starts." :
    guidance[issue.kind];
}

/** How each resolution reads in the issue's history. */
const resolutionTitles: Record<NonNullable<MoneyIssue["resolution"]>["action"], string> = {
  confirmedBooking: "Booking confirmed",
  sentRefund: "Refund sent",
  recordedRefund: "Refund recorded as made elsewhere",
  closed: "Closed",
};

/** One payment issue: what is known, what happened, and the decision bar. */
function MoneyIssueInspector({
  issue,
  next,
  position,
  nowMillis,
  resolved,
  isActing,
  actionError,
  onConfirmBooking,
  onSendRefund,
  onRecordRefund,
  onCloseIssue,
  onOpenBill,
  onSelect,
  onClose,
}: {
  issue: MoneyIssue;
  next: MoneyIssue | null;
  position: QueuePosition;
  nowMillis: number;
  resolved: boolean;
  isActing: boolean;
  actionError: string | null;
  onConfirmBooking: (note: string | null) => Promise<boolean>;
  onSendRefund: (note: string | null) => Promise<boolean>;
  onRecordRefund: (note: string | null) => Promise<boolean>;
  onCloseIssue: (note: string | null) => Promise<boolean>;
  onOpenBill: (billId: string) => void;
  onSelect: (issueId: string) => void;
  onClose: () => void;
}) {
  const [note, setNote] = useState("");
  const facts: CatchMetaEntry[] = [
    {label: "Who and what", value: issue.subtitle},
    {label: resolved ? "Waited" : "Waiting", value: waitingFor(issue.waitingSinceMillis, nowMillis), tone: waitingTone(issue.waitingSinceMillis, nowMillis)},
    {label: "Organizer", value: issue.organizerName ?? "—"},
    {label: "Amount", value: formatMinorAmount(issue.amountMinor, issue.currency)},
    {label: "From", value: issueSourceLabels[issue.source]},
    {label: "Status", value: statusLabel(issue.status), tone: issue.kind === "payment" ? "warning" : undefined},
  ];
  if (issue.providerPaymentId) facts.push({label: "Payment ID at the provider", value: issue.providerPaymentId, wide: true});
  if (issue.lastErrorCode) facts.push({label: "What went wrong", value: errorLabel(issue.lastErrorCode), tone: "danger", wide: true});
  const run = async (action: (note: string | null) => Promise<boolean>) => {
    if (await action(note)) setNote((now) => now === note ? "" : now);
  };
  const steps = [
    {title: `${issueKindLabels[issue.kind]} issue opened`, subtitle: issueSourceLabels[issue.source], meta: dayDate(issue.waitingSinceMillis), state: "done" as const},
    ...(issue.resolution ? [{
      title: issue.source === "membership" && issue.resolution.action === "confirmedBooking" ?
        "Membership updated" : resolutionTitles[issue.resolution.action],
      subtitle: issue.resolution.note ?? undefined,
      meta: dayDate(issue.resolution.resolvedAtMillis),
      state: "done" as const,
    }] : [{title: "Waiting for you", subtitle: issueGuidance(issue), meta: "Now", state: "current" as const, tone: waitingTone(issue.waitingSinceMillis, nowMillis) === "warning" ? "warning" as const : "neutral" as const}]),
  ];
  const dock = resolved ? null : issue.kind === "bill" ? (
    <CatchDock
      next={next ? `Then: ${next.title}` : undefined}
      primary={{label: "Open the bill", onPressed: () => onOpenBill(issue.targetId)}}
      recipe="pane"
    />
  ) : (
    <CatchDock
      danger={issue.canConfirmBooking || issue.canSendRefund ?
        {label: "Close", onPressed: isActing || (issue.canSendRefund && note.trim() === "") ? null : () => void run(onCloseIssue)} :
        undefined}
      next={next ? `Then: ${next.title}` : undefined}
      note={{label: "Note", placeholder: issue.canRecordRefund ? "What you did, or how the organizer refunded the guest" : "What you did", value: note,
        onChanged: setNote, required: !issue.canConfirmBooking && !issue.canSendRefund}}
      primary={issue.canConfirmBooking ?
        {label: issue.source === "membership" ? "Check the payment" : "Confirm the booking", isLoading: isActing, onPressed: isActing ? null : () => void run(onConfirmBooking)} :
        issue.canSendRefund ?
          {label: "Send the refund", isLoading: isActing, onPressed: isActing ? null : () => void run(onSendRefund)} :
          {label: "Close", isLoading: isActing, onPressed: isActing || note.trim() === "" ? null : () => void run(onCloseIssue)}}
      recipe="pane"
      secondary={issue.canRecordRefund ?
        {label: "Record a refund made elsewhere", onPressed: isActing || note.trim() === "" ? null : () => void run(onRecordRefund)} :
        undefined}
    />
  );
  return (
    <>
      <CatchWorkspaceHeader
        back={{label: "Back to Money", close: true, onPressed: onClose}}
        kicker={`Money · ${position.label}`}
        position={{
          label: position.label,
          previous: position.previousId ? {label: "Previous issue", onPressed: () => onSelect(position.previousId as string)} : undefined,
          next: position.nextId ? {label: "Next issue", onPressed: () => onSelect(position.nextId as string)} : undefined,
        }}
        title={issue.title}
      />
      <CatchStack gap={28}>
        <CatchMetaRow columns={2} entries={facts} />
        {issue.kind === "bill" ? (
          <CatchButton label="Open the bill" onPressed={() => onOpenBill(issue.targetId)} variant="secondary" />
        ) : null}
        <CatchSection timeline={steps} title="How it got here" />
        {actionError ? <CatchText as="p" tone="danger" variant="body-meta">{actionError}</CatchText> : null}
      </CatchStack>
      {dock}
    </>
  );
}

function Amount({minor, empty}: {minor: number; empty?: boolean}) {
  return <CatchText as="span" variant="label-action">{empty ? "—" : billAmount(minor)}</CatchText>;
}

/** One bill: what it charges and why, the organizer's own costs, how it got here, and its decision bar. */
function MoneyBillInspector({
  bill,
  next,
  position,
  nowMillis,
  gstRegistered,
  organizerHeld,
  isActing,
  actionError,
  onAct,
  onSelect,
  onClose,
}: {
  bill: Bill;
  next: Bill | null;
  position: QueuePosition;
  nowMillis: number;
  gstRegistered: boolean;
  /** Staff hold every bill of this bill's organizer from sending automatically. */
  organizerHeld: boolean;
  isActing: boolean;
  actionError: string | null;
  onAct: (action: BillAction, note: string | null) => Promise<boolean>;
  onSelect: (billId: string) => void;
  onClose: () => void;
}) {
  const [note, setNote] = useState("");
  const [confirmingWriteOff, setConfirmingWriteOff] = useState(false);
  const due = billDue(bill, nowMillis);
  const sending = billSending(bill, organizerHeld);
  const credit = refundCreditNote(bill);
  const {sales, commission, gst} = bill;
  const payPage = bill.razorpayInvoice?.url ?? bill.paymentLink?.url;
  const netSales = sales.grossMinor - sales.refundedMinor;
  const facts: CatchMetaEntry[] = [
    {label: "Period", value: billPeriod(bill)},
    {label: "Due", value: due.text, tone: due.tone},
    {label: "Terms", value: `${percent(commission.rateBasisPoints)} · ${bill.terms.ownTerms ? "their own terms" : "platform terms"}`},
    payPage ?
      {label: "Where they pay", value: payPage, href: payPage} :
      {label: "Where they pay", value: bill.status === "toSend" ? "Made when it is sent" : "No page yet", tone: "secondary"},
    ...(bill.status === "toSend" ? [{label: "Sending", value: sending.label.text, tone: sending.label.tone}] : []),
  ];
  const run = async (action: BillAction) => {
    if (await onAct(action, note)) setNote((now) => now === note ? "" : now);
  };
  const commissionNotes = [
    bill.terms.ownTerms ? "Their own terms" : "Platform terms",
    commission.capMinor === null ? "no cap" :
      `cap of ${billAmount(commission.capMinor)} ${commission.capped ? "reached" : "not reached"}`,
    commission.trialWaivedMinor > 0 ? `${billAmount(commission.trialWaivedMinor)} waived in the free month` : null,
  ].filter(Boolean).join(" · ");
  const open = bill.status === "toSend" || bill.status === "sent";
  const dock = open ? (
    <CatchDock
      danger={{label: "Write off", onPressed: isActing ? null : () => setConfirmingWriteOff(true)}}
      next={next ? `Then: ${next.organizerName}` : undefined}
      note={{label: "Note", placeholder: "Why, if you change anything", value: note, onChanged: setNote}}
      primary={bill.status === "toSend" ?
        {label: "Send the bill", isLoading: isActing, onPressed: isActing ? null : () => void run("send")} :
        {label: "Send a reminder", isLoading: isActing, onPressed: isActing ? null : () => void run("remind")}}
      recipe="pane"
      secondary={bill.status === "sent" ? {label: "Mark as paid", onPressed: isActing ? null : () => void run("markPaid")} :
        sending.automatic ? bill.sendHold ?
          {label: "Release the hold", onPressed: isActing ? null : () => void run("releaseHold")} :
          {label: "Don't send it by itself", onPressed: isActing ? null : () => void run("hold")} : undefined}
    />
  ) : null;
  return (
    <>
      <CatchWorkspaceHeader
        back={{label: "Back to bills", close: true, onPressed: onClose}}
        kicker={`Bills · ${position.label}`}
        position={{
          label: position.label,
          previous: position.previousId ? {label: "Previous bill", onPressed: () => onSelect(position.previousId as string)} : undefined,
          next: position.nextId ? {label: "Next bill", onPressed: () => onSelect(position.nextId as string)} : undefined,
        }}
        title={bill.organizerName}
      />
      <CatchStack gap={28}>
        <CatchMetaRow columns={2} entries={facts} />
        <CatchSection note={bill.invoiceNumber ?? "No invoice number until sent"} title="The bill">
          <CatchIndexRow
            titleVariant="label-action"
            subtitle={`${sales.paymentCount} payments across ${sales.eventCount} ${sales.eventCount === 1 ? "event" : "events"}` +
              (sales.refundedMinor > 0 ? `, after ${billAmount(sales.refundedMinor)} refunded` : "")}
            title="Ticket sales"
            trailing={<Amount minor={netSales} />}
          />
          <CatchIndexRow
            titleVariant="label-action"
            subtitle={commissionNotes}
            title={`Commission at ${percent(commission.rateBasisPoints)}`}
            trailing={<Amount minor={commission.amountMinor} />}
          />
          {credit ? (
            <CatchIndexRow
              titleVariant="label-action"
              subtitle={credit.subtitle}
              title={credit.title}
              trailing={<Amount empty={!bill.refundCredit?.appliedMinor} minor={-(bill.refundCredit?.appliedMinor ?? 0)} />}
            />
          ) : null}
          {bill.messages ? (
            <CatchIndexRow
              titleVariant="label-action"
              subtitle={`${bill.messages.count.toLocaleString("en-IN")} delivered from ${brand.name}'s number, at what WhatsApp charged. Outside the cap and the free month`}
              title="WhatsApp messages"
              trailing={<Amount minor={bill.messages.amountMinor} />}
            />
          ) : null}
          <CatchIndexRow
            titleVariant="label-action"
            subtitle={gst.registered ? `GST at ${percent(gst.rateBasisPoints)}` :
              gstRegistered ? `None: this bill was made before ${brand.name} registered` : `None: ${brand.name} is not GST-registered yet`}
            title="GST"
            trailing={<Amount empty={gst.amountMinor === 0} minor={gst.amountMinor} />}
          />
          <CatchIndexRow
            titleVariant="label-action"
            subtitle={bill.status === "paid" ? paidLabel(bill) :
              bill.status === "free" ? bill.refundCredit?.appliedMinor ? "Refund credit covers this bill" :
                "Nothing to pay for this time" :
                bill.status === "sent" ? payPage ? "It goes to the owner by email, if their email is confirmed, and to the Host app. We can't see here whether it arrived, so send them the page above if they ask" : "There is no page to pay on yet. Send a reminder to make one" :
                  "They pay by UPI or card"}
            title={bill.dueAtMillis !== null ? `Total due ${due.text.split(" · ")[0]}` : "Total"}
            trailing={<Amount empty={bill.status === "free"} minor={bill.totalMinor} />}
          />
        </CatchSection>
        <CatchSection note="for their records" title="Their costs">
          <CatchIndexRow
            titleVariant="label-action"
            subtitle={`Including ${billAmount(sales.providerTaxMinor)} tax. Taken by their payment provider from their account; ${brand.name} never sees this money`}
            title="Payment fees"
            trailing={<Amount minor={sales.providerFeeMinor} />}
          />
          <CatchIndexRow
            titleVariant="label-action"
            subtitle={`In ${billPeriod(bill)}; already off ticket sales`}
            title="Refunds"
            trailing={<Amount empty={sales.refundedMinor === 0} minor={sales.refundedMinor} />}
          />
        </CatchSection>
        <CatchSection timeline={billJourney(bill, nowMillis)} title="How it got here" />
        {actionError ? <CatchText as="p" tone="danger" variant="body-meta">{actionError}</CatchText> : null}
      </CatchStack>
      {dock}
      <CatchDialog
        cancel={{label: "Keep the bill", onPressed: () => setConfirmingWriteOff(false)}}
        confirm={{
          label: "Write off",
          tone: "danger",
          onPressed: isActing ? null : () => {
            setConfirmingWriteOff(false);
            void run("writeOff");
          },
        }}
        message={`${bill.organizerName} no longer owes ${billAmount(bill.totalMinor)}. This can't be undone.${bill.status === "sent" ? " We don't tell them, and the payment page they already have still works, so ask them not to pay." : ""}`}
        onClose={() => setConfirmingWriteOff(false)}
        open={confirmingWriteOff}
        title={`Write off the ${billPeriod(bill)} bill?`}
      />
    </>
  );
}
