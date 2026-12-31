import {
  CatchButton,
  CatchDock,
  CatchEmptyState,
  CatchIndexRow,
  CatchMetaRow,
  CatchPaneLayout,
  CatchSection,
  CatchSkeleton,
  CatchTable,
  CatchWorkspaceHeader,
  type CatchSectionStep,
  type CatchTableColumn,
} from "@catch/web-ui";
import {useState} from "react";
import type {LeadFollowUp} from "../api/leadFollowUpsRepository";
import type {SalesInHandOutreach} from "../api/salesRepository";
import type {SalesAccountDetail, SalesTask} from "../model/salesTypes";
import {dueLabel, researchLabels, stageLabel, dueScope, taskKindLabels, todayKinds, todayScopeLabels, type TodayKind, type TodayScope} from "../model/salesLabels";
import type {SalesTodayController} from "../controllers/useSalesTodayController";

export type SalesTodayModel = Pick<SalesTodayController,
  "scope" | "setScope" | "kind" | "setKind" | "rows" | "counts" | "loadState" | "selected" | "nextTask" | "position" |
  "logAndComplete" | "snooze" | "complete" | "isSaving"> & Partial<Pick<SalesTodayController, "retry">> & {
    account: SalesAccountDetail | null; accountFailed?: boolean; retryAccount?: () => void; names: ReadonlyMap<string, string>;
    /** Website leads with a day to come back to them. */
    leads?: {rows: readonly LeadFollowUp[]; isFailed: boolean; retry: () => void; onOpen: (itemId: string) => void};
    /** The messages waiting on this person; null for a sales associate, who doesn't approve them. */
    messages: {approvals: {approvals: ReadonlyArray<{draftId: string; organizerName: string}>; waiting: number} | null; approvalsFailed: boolean; retryApprovals: () => void;
      inHand: readonly SalesInHandOutreach[]; inHandFailed?: boolean; retryInHand?: () => void; onOpen: (target: "approve" | "send" | {draftId: string}) => void} | null};

interface Row {
  key: string;
  task: {title: string; subtitle?: string};
  kind: {label: string; tone: "neutral"};
  stage: string;
  due: {text: string; tone?: "warning" | "danger"};
}

const columns: CatchTableColumn<Row>[] = [
  {key: "task", label: "Task", kind: "title"},
  {key: "kind", label: "Kind", kind: "badge", width: "110px"},
  {key: "stage", label: "Stage", width: "120px"},
  {key: "due", label: "Due", width: "110px", sort: "asc", align: "end"},
];

function inspector(model: SalesTodayModel, task: SalesTask, note: string, setNote: (value: string) => void, onClose: () => void) {
  const account = model.account;
  const unread = model.accountFailed ? "Not loaded" : "…";
  const research = account ? researchLabels[account.account.researchStatus] : null;
  const due = dueLabel(task.dueAt);
  const deal = account?.opportunities[0];
  const steps: CatchSectionStep[] = [
    ...(account?.activities ?? []).slice(0, 6).reverse().map((activity): CatchSectionStep => ({
      title: activity.note || activity.type, meta: new Intl.DateTimeFormat("en-IN", {day: "numeric", month: "short"})
        .format(new Date(activity.occurredAt)), state: "done"})),
    {title: task.title, subtitle: due.text, meta: "Now", state: "current", ...(due.tone ? {tone: due.tone} : {})},
  ];
  return (
    <>
      <CatchWorkspaceHeader title={model.names.get(task.organizerId) ?? account?.organizerSummary.name ?? "Host"} kicker="Today"
        back={{label: "Back to Today", onPressed: onClose, close: true}}
        actions={task.status === "open" ? <CatchButton label="Done" variant="secondary" size="sm" onPressed={() => void model.complete(task)} /> : undefined}
        {...(model.position ? {position: {label: `${model.position.index} of ${model.position.of}`}} : {})} />
      <CatchMetaRow columns={2} entries={[
        {label: "Task", value: task.title, wide: true},
        {label: "Due", value: due.text, ...(due.tone ? {tone: due.tone} : {})},
        {label: "Stage", value: deal ? stageLabel(deal.stage) : account ? "No deal yet" : unread},
        {label: "Research", value: research?.text ?? unread, ...(research?.tone ? {tone: research.tone} : {})},
        {label: "City", value: account ? account.organizerSummary.city ?? "Not set" : unread},
        ...(account?.account.summary ? [{label: "Summary", value: account.account.summary, wide: true}] : []),
      ]} />
      {model.accountFailed ? <CatchEmptyState title="This host's history could not be loaded"
        actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={model.retryAccount ?? null} />} /> : null}
      <CatchSection title="How it got here" timeline={steps} dividers="none" />
      {task.status === "open" ? (
        <CatchDock recipe="pane"
          primary={{label: "Log what happened", isLoading: model.isSaving,
            onPressed: note.trim() ? () => void model.logAndComplete(task, note.trim()) : null}}
          secondary={{label: "Snooze to Monday", onPressed: () => void model.snooze(task)}}
          note={{label: "What happened", placeholder: "Called them; demo on Tuesday", value: note, onChanged: setNote}}
          next={model.nextTask ? `Then ${model.names.get(model.nextTask.organizerId) ?? model.nextTask.title}` : "Then you're done for today"} />
      ) : null}
    </>
  );
}

/** "Harbor", "Harbor and Lantern", "Harbor, Lantern and 3 more". */
function namedHosts(rows: ReadonlyArray<{organizerName: string}>, total: number): string {
  const shown = rows.slice(0, total > 3 ? 2 : 3).map((row) => row.organizerName || "Host");
  return new Intl.ListFormat("en-IN").format(total > shown.length ? [...shown, `${total - shown.length} more`] : shown);
}

/** The messages waiting for a yes, and the ones taken and not yet reported. Nothing waiting draws nothing. */
function MessagesToday({approvals, approvalsFailed, retryApprovals, inHand, inHandFailed, retryInHand, onOpen}: NonNullable<SalesTodayModel["messages"]>) {
  const waiting = approvals?.waiting ?? 0;
  const oldest = approvals?.approvals[0];
  if (!approvalsFailed && !inHandFailed && !waiting && !inHand.length) return null;
  return (
    <CatchSection title="Messages">
      {approvalsFailed ? <CatchIndexRow density="regular" title="Messages to approve could not be loaded"
        action={{label: "Try again", onPressed: retryApprovals}} /> : null}
      {waiting ? <CatchIndexRow density="regular" title={waiting === 1 ? "1 message to approve" : `${waiting} messages to approve`}
        subtitle={namedHosts(approvals?.approvals ?? [], waiting)} chevron onTap={() => onOpen(oldest ? {draftId: oldest.draftId} : "approve")} /> : null}
      {inHandFailed ? <CatchIndexRow density="regular" title="Messages to send could not be loaded"
        {...(retryInHand ? {action: {label: "Try again", onPressed: retryInHand}} : {})} /> : null}
      {inHand.length ? <CatchIndexRow density="regular" title={inHand.length === 1 ? "1 message to send and report" : `${inHand.length} messages to send and report`}
        subtitle={namedHosts(inHand, inHand.length)} chevron onTap={() => onOpen("send")} /> : null}
    </CatchSection>
  );
}

/** The website leads to come back to in this view, soonest first; each opens the lead itself. */
function LeadsToday({rows, isFailed, retry, onOpen}: NonNullable<SalesTodayModel["leads"]>) {
  if (!rows.length && !isFailed) return null;
  return (
    <CatchSection title="Website leads to follow up" {...(isFailed ? {} : {count: rows.length})}>
      {isFailed ? <CatchIndexRow density="regular" title="Leads to follow up could not be loaded" action={{label: "Try again", onPressed: retry}} /> : null}
      {rows.map((lead) => <CatchIndexRow key={lead.itemId} density="regular" title={lead.title}
        subtitle={[dueLabel(lead.followUpAt).text, lead.assigneeName].filter(Boolean).join(" · ")} chevron onTap={() => onOpen(lead.itemId)} />)}
    </CatchSection>
  );
}

/** A sales associate's day: their tasks by when they are due, done from the pane beside them. */
export function SalesTodayScreen({model, selectedTaskId, onSelect}: {
  model: SalesTodayModel;
  selectedTaskId: string | null;
  onSelect: (taskId: string | null) => void;
}) {
  const [note, setNote] = useState("");
  const loaded = model.loadState === "ready";
  const retry = {actions: <CatchButton label="Try again" variant="secondary" size="sm" onPressed={model.retry ?? null} />};
  const rows: Row[] = model.rows.map((task) => {
    const due = dueLabel(task.dueAt);
    return {
      key: task.taskId,
      task: {title: model.names.get(task.organizerId) ?? task.title, subtitle: task.title},
      kind: {label: taskKindLabels[task.kind], tone: "neutral"},
      stage: task.status === "open" ? "Open" : "Done",
      due: {text: due.text, ...(due.tone ? {tone: due.tone} : {})},
    };
  });
  const leads = model.leads ? {...model.leads, rows: model.kind ? [] : model.leads.rows.filter((lead) => {
    const scope = dueScope(lead.followUpAt);
    return scope === model.scope || (model.scope === "week" && scope === "due");
  })} : null;
  const scopes = (Object.keys(todayScopeLabels) as TodayScope[]).map((value) => ({value, label: todayScopeLabels[value],
    ...(value !== "done" && loaded ? {count: model.counts[value]} : {})}));
  return (
    <CatchPaneLayout
      pattern="queue"
      detailOpen={selectedTaskId !== null}
      main={<>
        <CatchWorkspaceHeader title="Today" {...(loaded ? {count: model.counts.week} : {})}
          note={[model.counts.due ? `${model.counts.due} due` : null].filter(Boolean).join(" · ") || null}
          views={{items: scopes, value: model.scope, label: "When", onChanged: (value) => model.setScope(value as TodayScope)}}
          filters={{chips: [
            {label: "All", ...(loaded ? {count: model.rows.length} : {}), selected: model.kind === null, onPressed: () => model.setKind(null)},
            ...todayKinds.map((entry) => ({label: entry.label, ...(loaded ? {count: model.counts.kinds[entry.value]} : {}),
              selected: model.kind === entry.value, onPressed: () => model.setKind(entry.value as TodayKind)})),
          ]}} />
        {model.messages ? <MessagesToday {...model.messages} /> : null}
        {leads ? <LeadsToday {...leads} /> : null}
        {rows.length ? <CatchTable columns={columns} rows={rows} label="Today" rowKey="key" selectedKey={selectedTaskId}
          onRowPressed={(row) => { setNote(""); onSelect(row.key); }} density="compact" /> :
          model.loadState === "loading" ? <CatchSkeleton label="Loading tasks" shape="rows" /> :
            model.loadState === "error" ? <CatchEmptyState title="Tasks could not be loaded" {...retry} /> :
              leads && (leads.rows.length || leads.isFailed) ? null :
                <CatchEmptyState title="Nothing due" message="Every task in this view is done." kind="done" />}
      </>}
      detail={model.selected && selectedTaskId ? inspector(model, model.selected, note, setNote, () => onSelect(null)) :
        selectedTaskId && model.loadState === "error" ? <CatchEmptyState title="This task could not be loaded" {...retry} /> :
        selectedTaskId && model.loadState === "loading" ? <CatchSkeleton label="Loading this task" shape="rows" /> :
        <CatchEmptyState title="Pick a task" message="Its host and what happened so far open here." />}
    />
  );
}
