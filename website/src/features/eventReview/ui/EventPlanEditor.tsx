import {CatchButton, CatchField, CatchForm, CatchGroundCard, CatchIndexRow, CatchSection, CatchStack, CatchStepper, CatchText} from "@catch/web-ui";
import type {FormEvent, ReactNode} from "react";
import {interpolateContent as fill} from "@content/interpolate";
import {eventReviewCopy as copy} from "../../../content/eventReview";
import type {EventPlanProblem} from "../../../shared/firebase/firebase";
import type {EventPlanController} from "../controllers/useEventPlanController";
import type {PlanChange} from "../model/eventPlanModel";

const noop = () => undefined;

/** What stands in the way, and the changes that would solve it. */
export function PlanProblems({problems, takeFix, pending}: {problems: readonly EventPlanProblem[]; takeFix: (fix: PlanChange) => void; pending: boolean}) {
  return <CatchStack gap={8} role="alert">
    {problems.map(({reason, message, fixes}) => <CatchStack gap={8} key={`${reason} ${message}`}>
      <CatchText as="p" tone="danger" variant="body-small">{message}</CatchText>
      {fixes.length ? <CatchStack direction="row" gap={8} wrap>
        {fixes.map(({label, input}) => <CatchButton key={label} label={label.replace(/\.$/u, "")} onPressed={pending ? null : () => takeFix(input)}
          size="sm" variant="secondary" />)}
      </CatchStack> : null}
    </CatchStack>)}
  </CatchStack>;
}

/** One part of the plan while it is edited: its fields, why it can't be saved, and Save and Cancel. */
export function PlanEditor({title, plan, change, children}: {title: string; plan: EventPlanController;
  /** The change to save; null while a field needs a look. */
  change: () => PlanChange | null; children: ReactNode}) {
  const submit = (event: FormEvent) => {
    event.preventDefault();
    const next = change();
    if (next) plan.save(next);
  };
  return <CatchSection dividers="none" title={title}>
    <CatchGroundCard ground="white" outlined>
      <CatchForm aria-label={title} noValidate onSubmit={submit} pending={plan.saving}>
        <CatchStack gap={16}>
          {children}
          {plan.saveProblems.length ? <PlanProblems pending={plan.saving} problems={plan.saveProblems} takeFix={plan.takeFix} /> : null}
          {plan.saveFailed ? <CatchText as="p" role="alert" tone="danger" variant="body-small">{copy.edit[plan.saveFailed]}</CatchText> : null}
          <CatchStack direction="row" gap={8} wrap>
            <CatchButton label={copy.edit.save} onPressed={noop} size="md" status={plan.saving ? "loading" : "idle"} type="submit" variant="primary" />
            <CatchButton label={copy.edit.cancel} onPressed={() => plan.edit(null)} size="md" variant="quiet" />
          </CatchStack>
        </CatchStack>
      </CatchForm>
    </CatchGroundCard>
  </CatchSection>;
}

export function NumberRow({title, value, min, max, onChanged}: {title: string; value: number; min: number; max: number;
  onChanged: (value: number) => void}) {
  return <CatchIndexRow density="compact" title={title} trailing={<CatchStepper decreaseSemanticLabel={fill(copy.groups.fewer, {setting: title})}
    increaseSemanticLabel={fill(copy.groups.more, {setting: title})} max={max} min={min} onChanged={onChanged} value={value} />} wrap />;
}

export function SwitchField({title, value, onChanged}: {title: string; value: boolean; onChanged: (value: boolean) => void}) {
  return <CatchField onChanged={onChanged} recipe="toggle" title={title} value={value} />;
}
