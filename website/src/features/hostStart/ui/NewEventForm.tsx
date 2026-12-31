import {CatchButton, CatchField, CatchForm, CatchIndexRow, CatchLoadingIndicator, CatchSection, CatchStack, CatchText} from "@catch/web-ui";
import {hostStartCopy as copy} from "@content/hostStart";
import {interpolateContent as fill} from "@content/interpolate";
import {tryItCopy} from "@content/tryIt";
import {tryItEventWhen} from "../../tryIt/model/tryItModel";
import {useNewEventController, type NewEventController, type NewEventOptions} from "../controllers/useNewEventController";
import {formatField, stepFailure, stepHead} from "./hostStartParts";

const noop = () => undefined;
const words = copy.event;

/**
 * A new private event draft, at sign-up and on Your organizer: a name, a day
 * and a time, or a public event page to read them from. The price, the places
 * and the exact address are set on the draft's own page (/host/events/review/).
 */
export function NewEventForm({title, onCancel, ...options}: NewEventOptions & {title: string; onCancel?: () => void}) {
  const event = useNewEventController(options);
  return event.mode === "link" ? <LinkSteps event={event} title={title} /> : <TypedEvent event={event} onCancel={onCancel} title={title} />;
}

function TypedEvent({event, title, onCancel}: {event: NewEventController; title: string; onCancel?: () => void}) {
  const {fields, problems, saving, set} = event;
  const inputMode = saving ? "inactive" : "editable";
  return (
    <CatchStack gap={12}>
      {stepHead(title, words.lead)}
      <CatchForm aria-label={title} noValidate onSubmit={event.submit} pending={saving}>
        <CatchStack gap={12}>
          {event.asksFormat ? formatField({value: fields.format, onChanged: (value) => set("format", value),
            required: problems.format !== undefined, busy: saving, title: words.format}) : null}
          <CatchField autoComplete="off" errorText={problems.name ? words.nameRequired : null} inputHint={words.nameHint} inputMode={inputMode}
            labelMode="visible" onChanged={(value) => set("name", value)} recipe="input" required title={words.name} value={fields.name} />
          <CatchStack collapseBelow="medium" direction="row" equal gap={12}>
            <CatchField errorText={problems.date ? words[problems.date === "datePast" ? "datePast" : "dateRequired"] : null} inputMode={inputMode}
              keyboardType="date" labelMode="visible" onChanged={(value) => set("date", value)} recipe="input" required title={words.date} value={fields.date} />
            <CatchField errorText={problems.time ? words.timeRequired : null} inputMode={inputMode} keyboardType="time" labelMode="visible"
              onChanged={(value) => set("time", value)} recipe="input" required title={words.time} value={fields.time} />
          </CatchStack>
          <CatchField autoComplete="off" inputHint={words.placeHint} inputMode={inputMode} labelMode="visible"
            onChanged={(value) => set("place", value)} recipe="input" title={words.place} value={fields.place} />
          {stepFailure(event.error)}
          <CatchStack align="center" direction="row" gap={8} wrap>
            <CatchButton label={words.submit} onPressed={noop} status={saving ? "loading" : "idle"} type="submit" />
            {onCancel ? <CatchButton label={words.cancel} onPressed={saving ? null : onCancel} variant="quiet" /> : null}
          </CatchStack>
        </CatchStack>
      </CatchForm>
      {event.canImport ? (
        <CatchStack align="start"><CatchButton label={words.useLink} onPressed={saving ? null : event.showLink} size="sm" variant="quiet" /></CatchStack>
      ) : null}
    </CatchStack>
  );
}

/** Reading a public event page, through the try-it event tool's steps. */
function LinkSteps({event, title}: {event: NewEventController; title: string}) {
  const {link: {state, flow, submit, confirm}} = event;
  const {stage, busy} = state;
  const back = <CatchStack align="start"><CatchButton label={words.type} onPressed={busy ? null : event.showTyped} size="sm" variant="quiet" /></CatchStack>;
  switch (stage.name) {
    case "working":
      return (
        <CatchStack align="center" direction="row" gap={12} role="status">
          <CatchLoadingIndicator label={tryItCopy.working.busy} />
          <CatchText variant="body">{stage.summary?.headline ?? tryItCopy.working.title}</CatchText>
        </CatchStack>
      );
    case "choose":
      return (
        <CatchStack gap={12}>
          {stepHead(tryItCopy.choose.title, fill(tryItCopy.choose.lead, {count: String(stage.events.length)}))}
          <CatchSection container="tile">
            {stage.events.map((found) => (
              <CatchIndexRow density="compact" key={found.eventKey} onTap={busy ? null : () => void flow.chooseEvent(found.eventKey)}
                subtitle={[tryItEventWhen(found.startAt), found.venue].filter(Boolean).join(" · ")} title={found.title ?? tryItCopy.choose.noTitle} wrap />
            ))}
          </CatchSection>
          {back}
        </CatchStack>
      );
    case "review":
    case "done":
      return (
        <CatchStack gap={12}>
          {stepHead(stage.summary.headline)}
          {stage.summary.lines.map((line) => <CatchText as="p" key={line} tone="secondary" variant="body">{line}</CatchText>)}
          <CatchStack align="start">
            <CatchButton label={words.submit} onPressed={busy || stage.name === "done" ? null : confirm} status={busy || stage.name === "done" ? "loading" : "idle"} />
          </CatchStack>
          {back}
        </CatchStack>
      );
    case "problem": {
      const lines = stage.reason === "refused" && stage.summary ? [stage.summary.headline, ...stage.summary.lines] :
        [tryItCopy.problems[stage.reason === "refused" ? "link_unreadable" : stage.reason]];
      return (
        <CatchStack gap={12}>
          <CatchStack gap={4} role="alert">
            {lines.map((line) => <CatchText as="p" key={line} variant="body">{line}</CatchText>)}
          </CatchStack>
          <CatchStack align="start"><CatchButton label={copy.problem.startOver} onPressed={flow.startOver} variant="secondary" /></CatchStack>
          {back}
        </CatchStack>
      );
    }
    // start, and the account steps the sign-up has already done: the link again.
    default:
      return (
        <CatchStack gap={12}>
          {stepHead(title, words.linkLead)}
          <CatchForm aria-label={title} noValidate onSubmit={submit} pending={busy}>
            <CatchStack gap={12}>
              <CatchField autoComplete="url" errorText={state.fields.link === "linkInvalid" ? tryItCopy.linkInvalid : state.fields.link ? tryItCopy.linkRequired : null}
                inputHint={words.linkHint} inputMode={busy ? "inactive" : "editable"} keyboardType="url" labelMode="visible" onChanged={flow.setLink}
                recipe="input" required title={words.link} value={state.link} />
              <CatchStack align="start"><CatchButton label={words.linkSubmit} onPressed={noop} status={busy ? "loading" : "idle"} type="submit" /></CatchStack>
            </CatchStack>
          </CatchForm>
          {back}
        </CatchStack>
      );
  }
}
