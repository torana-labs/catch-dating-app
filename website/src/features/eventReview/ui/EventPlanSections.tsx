import {CatchButton, CatchIndexRow, CatchSection, CatchSkeleton, CatchStack, CatchText} from "@catch/web-ui";
import type {ReactNode} from "react";
import {eventReviewCopy as copy} from "../../../content/eventReview";
import type {EventPlanController} from "../controllers/useEventPlanController";
import {contestsOf, formEditable, groupRows, messageRows, questionRow, runRows, type PlanPart} from "../model/eventPlanModel";
import {detailRows, type DetailRow, type ReviewedEvent} from "../model/eventReviewModel";
import {PlanProblems} from "./EventPlanEditor";
import {EventEditor, FormEditor, GroupsEditor, MessagesEditor, RunEditor} from "./EventPlanEditors";

interface SectionsProps {
  event: ReviewedEvent;
  plan: EventPlanController;
  /** Whether this draft can still be changed here. */
  editable: boolean;
}

/** One part of the plan as rows, with its Edit action. Only one part is edited at a time. */
function PlanTile({title, rows, part, action, plan, note}: {title: string; rows: readonly DetailRow[]; part?: PlanPart; action?: string;
  plan: EventPlanController; note?: ReactNode}) {
  return <CatchSection action={part && action && plan.editing === null && !plan.saving ? {label: action, onPressed: () => plan.edit(part)} : undefined}
    container="tile" dividers="between" footer={note} title={title}>
    {rows.map((row) => <CatchIndexRow density="compact" key={row.title} subtitle={row.value} title={row.title} wrap />)}
  </CatchSection>;
}

const Note = ({children}: {children: string}) => <CatchText as="p" tone="secondary" variant="body-small">{children}</CatchText>;

export function EventDetailsSection({event, plan, editable}: SectionsProps) {
  return editable && plan.editing === "event" ? <EventEditor event={event} plan={plan} /> :
    <PlanTile action={copy.details.edit} part={editable ? "event" : undefined} plan={plan} rows={detailRows(event)} title={copy.details.title} />;
}

/** How the event runs, part by part. A draft with only its basics has none of this. */
export function EventPlanSections({event, plan, retry}: {event: ReviewedEvent; plan: EventPlanController; retry: () => void}) {
  const {status, plan: run, problems} = plan.approval;
  if (status === "loading") return <CatchSkeleton count={3} label={copy.planLoading} shape="rows" />;
  if (status === "failed") return <CatchStack align="start" gap={8}>
    <CatchText as="p" role="alert" tone="danger" variant="body-small">{copy.planFailed}</CatchText>
    <CatchButton label={copy.retry} onPressed={retry} size="sm" variant="secondary" />
  </CatchStack>;
  const contests = run && contestsOf(run);
  const outside = plan.editing === null;
  return <>
    {problems.length ? <CatchSection dividers="none" title={copy.problems.title}>
      <PlanProblems pending={plan.saving || !outside} problems={problems} takeFix={plan.takeFix} />
    </CatchSection> : null}
    {/* A fix taken outside an editor has nowhere else to say it didn't work. */}
    {outside && plan.saveProblems.length ? <PlanProblems pending={plan.saving} problems={plan.saveProblems} takeFix={plan.takeFix} /> : null}
    {outside && plan.saveFailed ? <CatchText as="p" role="alert" tone="danger" variant="body-small">{copy.edit[plan.saveFailed]}</CatchText> : null}
    {run ? <>
      {plan.editing === "groups" ? <GroupsEditor plan={plan} run={run} /> :
        <PlanTile action={copy.groups.edit} part="groups" plan={plan} rows={groupRows(run)} title={copy.groups.title} />}
      {plan.editing === "run" && contests ? <RunEditor contests={contests} plan={plan} run={run} /> :
        <PlanTile action={copy.run.edit} part={contests ? "run" : undefined} plan={plan} rows={runRows(run, event.timezone)} title={copy.run.title} />}
      {plan.editing === "form" ? <FormEditor plan={plan} run={run} /> :
        <CatchSection action={outside && !plan.saving && formEditable(run) ? {label: copy.form.edit, onPressed: () => plan.edit("form")} : undefined} container="tile"
          dividers="between" empty={<CatchIndexRow density="compact" title={copy.form.empty} wrap />}
          footer={formEditable(run) ? undefined : <Note>{copy.form.kept}</Note>} title={copy.form.title}>
          {run.questions.length ? run.questions.map((question) => {
            const row = questionRow(question);
            return <CatchIndexRow density="compact" key={question.key} meta={question.usedForGrouping ? copy.form.grouping : undefined}
              subtitle={row.value} title={row.title} wrap />;
          }) : null}
        </CatchSection>}
      {plan.editing === "messages" ? <MessagesEditor plan={plan} run={run} /> :
        <PlanTile action={copy.messages.edit} note={run.messagesOn ? undefined : <Note>{copy.messages.notYet}</Note>} part="messages" plan={plan}
          rows={messageRows(run)} title={copy.messages.title} />}
    </> : null}
  </>;
}
