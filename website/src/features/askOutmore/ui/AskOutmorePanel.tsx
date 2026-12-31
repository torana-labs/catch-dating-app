import {
  CatchButton,
  CatchConsentNote,
  CatchField,
  CatchForm,
  CatchGroundCard,
  CatchLinkedText,
  CatchLoadingIndicator,
  CatchStack,
  CatchText,
} from "@catch/web-ui";
import {askOutmoreCopy} from "@content/askOutmore";
import {askOutmoreFormats, askOutmoreMaxQuestion, askOutmorePanelCopy} from "@content/askOutmorePanel";
import {interpolateContent as fill} from "@content/interpolate";
import {trackSiteCtaClick} from "../../../shared/site/siteTracking";
import {useAskOutmoreController, type AskOutmoreController} from "../controllers/useAskOutmoreController";
import {askOutmoreSuggestions, type AskOutmoreTurn} from "../model/askOutmoreModel";

const copy = askOutmorePanelCopy.panel;
const noop = () => undefined;

/** A question and how it was answered: words with the pages behind them, a person, or another try. */
function Turn({turn, controller}: {turn: AskOutmoreTurn; controller: AskOutmoreController}) {
  const {state} = turn;
  return (
    <CatchGroundCard ground="paper">
      <CatchStack gap={8}>
        <CatchText as="p" tone="secondary" variant="body-small">{copy.you}</CatchText>
        <CatchText as="h3" variant="title-bar">{turn.question}</CatchText>
        <CatchStack aria-live="polite" gap={8} role="status">
          {state.name === "asking" ? (
            <CatchStack align="center" direction="row" gap={8}>
              <CatchLoadingIndicator label={copy.working} />
              <CatchText as="p" tone="secondary" variant="body">{copy.working}</CatchText>
            </CatchStack>
          ) : null}
          {state.name === "answered" ? <CatchText as="p" variant="body">{state.answer}</CatchText> : null}
          {state.name === "handover" ? <CatchText as="p" variant="body">{askOutmorePanelCopy.handover.reasons[state.reason]}</CatchText> : null}
          {state.name === "failed" ? <CatchText as="p" tone="danger" variant="body">{copy.failed}</CatchText> : null}
        </CatchStack>
        {state.name === "failed" ? (
          <CatchStack align="start"><CatchButton label={copy.retry} onPressed={controller.busy ? null : () => controller.retry(turn)} size="sm" variant="secondary" /></CatchStack>
        ) : null}
        {state.name === "answered" ? (
          <CatchStack gap={4}>
            <CatchText as="p" tone="secondary" variant="body-small">{copy.sources}</CatchText>
            {state.sources.map((source) => (
              <CatchLinkedText key={source.path + source.heading} parts={[{label: fill(copy.source, {page: source.page, heading: source.heading}), href: source.path, newTab: true}]} />
            ))}
          </CatchStack>
        ) : null}
      </CatchStack>
    </CatchGroundCard>
  );
}

function Suggestions({path, controller}: {path: string; controller: AskOutmoreController}) {
  return (
    <CatchStack gap={8}>
      <CatchText as="h3" tone="secondary" variant="body-small">{copy.suggestions}</CatchText>
      <CatchStack direction="row" gap={8} wrap>
        {askOutmoreSuggestions(path).map((question) => (
          <CatchButton key={question} label={question} onPressed={() => controller.ask(question)} size="sm" variant="secondary" />
        ))}
      </CatchStack>
    </CatchStack>
  );
}

/** A person on WhatsApp, with the conversation, the city and the format already typed. */
function Handover({controller}: {controller: AskOutmoreController}) {
  const handover = askOutmorePanelCopy.handover;
  return (
    <CatchStack gap={12}>
      <CatchText as="h3" variant="title-bar">{handover.title}</CatchText>
      <CatchText as="p" tone="secondary" variant="body-small">{handover.lead}</CatchText>
      <CatchField<string> hintText={handover.cityHint} itemLabelBuilder={(slug) => controller.cities.find((city) => city.slug === slug)?.label ?? slug}
        labelMode="visible" onChanged={controller.setCity} recipe="select" title={handover.city} value={controller.city}
        values={controller.cities.map((city) => city.slug)} />
      <CatchField<string> hintText={handover.formatHint} itemLabelBuilder={(id) => askOutmoreFormats.find((format) => format.id === id)?.label ?? id}
        labelMode="visible" onChanged={controller.setFormat} recipe="select" title={handover.format} value={controller.format}
        values={askOutmoreFormats.map((format) => format.id)} />
      <CatchStack align="start">
        <CatchButton href={controller.whatsappHref} label={handover.action} newTab onPressed={() => trackSiteCtaClick("ask_outmore_whatsapp", "whatsapp")} />
      </CatchStack>
    </CatchStack>
  );
}

/**
 * askOutmore's conversation: what it is and how long questions are kept,
 * the questions and answers, the next question, and a person. It loads only
 * when someone presses Ask (./AskOutmoreBand).
 */
export function AskOutmorePanel({path}: {path: string}) {
  const controller = useAskOutmoreController(path);
  const {turns, busy} = controller;
  // Once a person should take over, that is the next thing to do.
  const needsPerson = turns.at(-1)?.state.name === "handover";
  const handover = <Handover controller={controller} />;
  return (
    <CatchStack gap={16}>
      <CatchConsentNote href="/privacy/" linkLabel={copy.privacy} text={copy.notice} />
      {turns.map((turn) => <Turn controller={controller} key={turn.id} turn={turn} />)}
      {needsPerson ? handover : null}
      <CatchForm aria-label={askOutmoreCopy.band.sheet} noValidate onSubmit={controller.submit} pending={busy}>
        <CatchStack gap={12}>
          <CatchField errorText={controller.problem} inputHint={copy.hint} inputMode={busy ? "inactive" : "editable"} labelMode="visible"
            maxLength={askOutmoreMaxQuestion} maxLines={3} onChanged={controller.setQuestion} recipe="input" title={copy.field} value={controller.question} />
          <CatchStack align="start"><CatchButton label={copy.send} onPressed={noop} status={busy ? "loading" : "idle"} type="submit" /></CatchStack>
        </CatchStack>
      </CatchForm>
      {turns.length ? null : <Suggestions controller={controller} path={path} />}
      {needsPerson ? null : handover}
      <CatchLinkedText parts={[{label: copy.assistants, href: copy.assistantsHref, arrow: true}]} />
    </CatchStack>
  );
}
