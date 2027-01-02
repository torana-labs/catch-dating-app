import {
  CatchButton,
  CatchChip,
  CatchField,
  CatchForm,
  CatchIndexRow,
  CatchQrCode,
  CatchSection,
  CatchStack,
  CatchText,
} from "@catch/web-ui";
import type {ReactNode} from "react";
import {interpolateContent as fill} from "@content/interpolate";
import {tryItCopy as copy} from "@content/tryIt";
import type {PlaybookLeadForm} from "../../../content/playbook/playbookContract";
import type {TryItFlowState, TryItFormOutline, TryItOrganizerMatch, TryItOrganizerProposal} from "../model/tryItFlow";
import type {TryItProblemStage} from "../model/tryItFrame";
import {
  tryItEventWhen,
  tryItFormFlagGroups,
  tryItKitLinks,
  tryItLocalDate, tryItLocalTime,
  type TryItFormFlag,
  type TryItLinkToolKind,
} from "../model/tryItModel";
import {useTryItToolController, type TryItToolController} from "../controllers/useTryItToolController";
import {TryItClaimInHost, TryItComeBack, TryItConfirm, TryItFrame, TryItSummaryText, type TryItProblemWords} from "./TryItFrame";

/** Where the tool sits: a try-it band's second column (a card), or a closing band's capture row. */
export type TryItPlacement = "split" | "cta";

interface TryItToolProps {
  readonly form: PlaybookLeadForm;
  readonly tool: TryItLinkToolKind;
  readonly placement: TryItPlacement;
  readonly titleLevel?: 2 | 3;
  readonly analyticsPlacement: string;
}

const noop = () => undefined;

function claimHref(organizerId: string): string {
  return `/claim/?organizerId=${encodeURIComponent(organizerId)}`;
}

/** What the organizer import read from the page: the parts it found, as rows. */
function OrganizerFound({proposal, verifyNote = false}: {proposal: TryItOrganizerProposal; verifyNote?: boolean}) {
  const found = copy.tools.organizer.found;
  const rows: {title: string; value: string}[] = [];
  if (proposal.name) rows.push({title: found.name, value: proposal.name});
  if (proposal.instagramHandle) rows.push({title: found.instagram, value: `@${proposal.instagramHandle}`});
  if (proposal.categories.length) rows.push({title: found.tags, value: proposal.categories.join(", ")});
  if (proposal.sources.length) rows.push({title: found.links, value: proposal.sources.map((source) => source.platform).join(", ")});
  return (
    <CatchStack gap={8}>
      {rows.length || proposal.description || proposal.eventCount ? (
        <CatchSection container="tile" title={found.title}>
          {rows.map((row) => <CatchIndexRow density="compact" key={row.title} subtitle={row.value} title={row.title} wrap />)}
          {proposal.description ? <CatchIndexRow body={proposal.description} density="compact" title={found.about} wrap /> : null}
          {proposal.eventCount ? <CatchIndexRow density="compact" title={fill(found.events, {count: String(proposal.eventCount)})} wrap /> : null}
          {proposal.events.slice(0, 3).map((event) => (
            <CatchIndexRow density="compact" key={`${event.sourceUrl}-${event.startAt}`} subtitle={tryItEventWhen(event.startAt)}
              title={event.title ?? copy.choose.noTitle} wrap />
          ))}
        </CatchSection>
      ) : null}
      {verifyNote && proposal.verificationNeeded ? <CatchText as="p" tone="secondary" variant="body-small">{found.verify}</CatchText> : null}
    </CatchStack>
  );
}

const formQuestionsShown = 6;

/** The draft form's sections and questions, as the import read them, and how many answer-based jumps it keeps. */
function FormFound({form}: {form: TryItFormOutline}) {
  const found = copy.tools.form.found;
  const kinds: Readonly<Record<string, string>> = found.kinds;
  return (
    <CatchStack gap={8}>
      <CatchText as="p" tone="secondary" variant="body-small">
        {fill(found.counts, {questions: String(form.questionCount), sections: String(form.sections.length)})}
      </CatchText>
      {form.sections.map((section, sectionIndex) => (
        <CatchSection container="tile" key={`${sectionIndex}-${section.title}`} title={section.title}>
          {section.questions.slice(0, formQuestionsShown).map((question, index) => (
            <CatchIndexRow density="compact" key={`${index}-${question.label}`} title={question.label} wrap
              subtitle={[kinds[question.kind] ?? kinds.other, question.optionCount ? fill(found.choices, {count: String(question.optionCount)}) : null,
                question.required ? found.required : null].filter(Boolean).join(" · ")} />
          ))}
          {section.questions.length > formQuestionsShown ? (
            <CatchIndexRow density="compact" title={fill(found.more, {count: String(section.questions.length - formQuestionsShown)})} />
          ) : null}
        </CatchSection>
      ))}
      {form.ruleCount > 0 ? <CatchText as="p" tone="secondary" variant="body-small">{fill(found.jumps, {count: String(form.ruleCount)})}</CatchText> : null}
    </CatchStack>
  );
}

/** What the import could not bring across, one plain line per kind, with the questions or sections it came from. */
function FormFlags({flags}: {flags: readonly TryItFormFlag[]}) {
  const groups = tryItFormFlagGroups(flags);
  if (!groups.length) return null;
  const words = copy.tools.form.flags;
  return (
    <CatchSection container="tile" title={words.title}>
      {groups.map((group) => (
        <CatchIndexRow density="compact" key={group.code} title={group.code === "other" ? words.other : words.codes[group.code]} wrap
          subtitle={group.items.length ? group.items.join(", ") : undefined} />
      ))}
    </CatchSection>
  );
}

/** Organizers already on the site that the page may belong to, each with its way to claim. */
function Candidates({match, onClaim}: {match: TryItOrganizerMatch; onClaim: () => void}) {
  return (
    <CatchSection container="tile" title={copy.listed.possible}>
      {match.candidates.map((candidate) => (
        <CatchIndexRow density="compact" key={candidate.organizerId} title={candidate.name} wrap
          trailing={candidate.claimable ? <CatchButton href={claimHref(candidate.organizerId)} label={copy.listed.claim} onPressed={onClaim} size="sm" variant="secondary" /> : undefined}
          subtitle={candidate.claimable ? undefined : copy.listed.managed} />
      ))}
    </CatchSection>
  );
}

/** Stops a retry cannot fix: the link, the city or the caller's rights. */
const finalProblems = new Set(["invalid", "link_unreadable", "refused", "market_not_open", "multiple_organizers", "not_configured", "not_allowed"]);

function problemWords({reason, summary}: TryItProblemStage): TryItProblemWords {
  const problems: Readonly<Record<string, string>> = copy.problems;
  return {
    lines: reason !== "refused" ? [problems[reason] ?? copy.problems.failed] : summary ? [summary.headline, ...summary.lines] : [copy.problems.link_unreadable],
    retriable: !finalProblems.has(reason),
  };
}

function fieldText(problem: TryItFlowState["fields"]["link" | "channels"]): string | null {
  if (!problem) return null;
  return problem === "linkRequired" || problem === "linkInvalid" ? copy[problem] : copy.tools.kit[problem];
}

function StartStep({controller, form, tool, placement}: {controller: TryItToolController; form: PlaybookLeadForm; tool: TryItLinkToolKind; placement: TryItPlacement}) {
  const {state, flow} = controller;
  const card = copy.tools[tool];
  const inputMode = state.busy ? "inactive" : "editable";
  const link = (
    <CatchField autoComplete="url" errorText={fieldText(state.fields.link)} inputHint={card.placeholder} inputMode={inputMode}
      keyboardType="url" labelMode={placement === "cta" ? "hidden" : "visible"} onChanged={flow.setLink} recipe="input" required
      title={form.label} value={state.link} />
  );
  const button = (
    <CatchButton label={form.submitLabel} onPressed={noop} status={state.busy ? "loading" : "idle"} type="submit"
      variant={placement === "cta" ? "secondary" : "primary"} />
  );
  const channels = tool === "kit" && placement === "split" ? (
    <CatchField errorText={fieldText(state.fields.channels)} helperText={copy.tools.kit.channelsHint} inputHint={copy.tools.kit.channelsPlaceholder}
      inputMode={inputMode} labelMode="visible" onChanged={flow.setChannels} recipe="input" title={copy.tools.kit.channels} value={state.channels} />
  ) : null;
  return (
    <CatchStack gap={12}>
      <CatchForm aria-label={placement === "split" ? card.title : form.submitLabel} noValidate onSubmit={controller.submit} pending={state.busy}>
        {placement === "cta" ? (
          <CatchStack align="start" collapseBelow="medium" direction="row" gap={8} railWidth="fit">{link}{button}</CatchStack>
        ) : (
          <CatchStack gap={12}>{link}{channels}<CatchStack align="start">{button}</CatchStack></CatchStack>
        )}
      </CatchForm>
      {tool === "kit" && state.remembered ? (
        <CatchStack align="start">
          <CatchButton label={fill(copy.tools.kit.useDraft, {name: state.remembered.name})} onPressed={state.busy ? null : () => void flow.useRemembered()}
            size="sm" variant="quiet" />
        </CatchStack>
      ) : null}
      {(tool === "organizer" || tool === "form") && placement === "split" ? <CatchText as="p" tone="secondary" variant="body-small">{copy.tools[tool].chip}</CatchText> : null}
      <CatchText as="p" tone="secondary" variant="body-meta">{form.note ?? copy.private}</CatchText>
    </CatchStack>
  );
}

function ChannelsStep({controller, name}: {controller: TryItToolController; name: string}) {
  const {state, flow} = controller;
  const kit = copy.tools.kit;
  const links = tryItKitLinks(state.channels, state.people);
  return (
    <CatchForm aria-label={fill(kit.linksFor, {name})} noValidate onSubmit={controller.makeLinks} pending={state.busy}>
      <CatchStack gap={12}>
        <CatchText as="h3" variant="display-xs">{fill(kit.linksFor, {name})}</CatchText>
        <CatchField errorText={fieldText(state.fields.channels)} helperText={kit.channelsHint} inputHint={kit.channelsPlaceholder}
          inputMode={state.busy ? "inactive" : "editable"} labelMode="visible" onChanged={flow.setChannels} recipe="input" required
          title={kit.channels} value={state.channels} />
        {links.length ? (
          <CatchSection container="tile">
            {links.map((link, index) => (
              <CatchIndexRow density="compact" key={`${link.label}-${index}`} title={link.label} wrap
                trailing={<CatchChip label={kit.promoter} onChanged={() => flow.togglePerson(link.label)} recipe="selectable"
                  selected={link.kind === "promoter"} />} />
            ))}
          </CatchSection>
        ) : null}
        <CatchStack align="start">
          <CatchButton label={kit.makeLinks} onPressed={noop} status={state.busy ? "loading" : "idle"} type="submit" />
        </CatchStack>
      </CatchStack>
    </CatchForm>
  );
}

function StageBody({controller, form, tool, placement, analyticsPlacement}: TryItToolProps & {controller: TryItToolController}) {
  const {state, flow} = controller;
  const {stage} = state;
  const onClaim = () => controller.recordStep("claimed");
  switch (stage.name) {
    case "start":
      return <StartStep controller={controller} form={form} placement={placement} tool={tool} />;
    case "choose":
      return (
        <CatchStack gap={12}>
          <CatchStack aria-live="polite" gap={4} role="status">
            <CatchText as="h3" variant="display-xs">{copy.choose.title}</CatchText>
            <CatchText as="p" tone="secondary" variant="body">{fill(copy.choose.lead, {count: String(stage.events.length)})}</CatchText>
          </CatchStack>
          <CatchSection container="tile">
            {stage.events.map((event) => (
              <CatchIndexRow density="compact" key={event.eventKey} onTap={state.busy ? null : () => void flow.chooseEvent(event.eventKey)}
                subtitle={[tryItEventWhen(event.startAt), event.venue].filter(Boolean).join(" · ")} title={event.title ?? copy.choose.noTitle} wrap />
            ))}
          </CatchSection>
          <CatchStack align="start"><CatchButton label={copy.review.back} onPressed={state.busy ? null : flow.startOver} variant="quiet" /></CatchStack>
        </CatchStack>
      );
    case "review":
      return (
        <CatchStack gap={12}>
          {stage.step === "form" && stage.revised ? <CatchText as="p" variant="body">{copy.tools.form.revised}</CatchText> : null}
          <TryItSummaryText summary={stage.summary} />
          {stage.step === "form" ? <FormFound form={stage.form} /> : null}
          {stage.step === "form" ? <FormFlags flags={stage.flags} /> : null}
          {stage.step === "organizer" ? <OrganizerFound proposal={stage.proposal} /> : null}
          {stage.step === "organizer" && stage.match ? <Candidates match={stage.match} onClaim={onClaim} /> : null}
          {stage.step === "kit" ? (
            <CatchSection container="tile">
              {stage.links.map((link) => <CatchIndexRow density="compact" key={link.label} subtitle={link.kind === "promoter" ? copy.tools.kit.done.promoter : copy.tools.kit.done.channel} title={link.label} />)}
            </CatchSection>
          ) : null}
          <CatchText as="p" tone="secondary" variant="body-small">{copy.review.note}</CatchText>
          <TryItConfirm back={copy.review.back} busy={state.busy} label={copy.tools[stage.step].confirm} onBack={flow.startOver}
            onConfirm={() => void flow.confirm()} />
        </CatchStack>
      );
    case "channels":
      return <ChannelsStep controller={controller} name={stage.draft.name} />;
    case "done":
      return (
        <CatchStack gap={16}>
          <TryItSummaryText summary={stage.summary} />
          {stage.step === "organizer" && stage.proposal ? <OrganizerFound proposal={stage.proposal} verifyNote /> : null}
          {stage.step === "event" ? (
            <CatchSection container="tile" title={copy.tools.event.draft.title}>
              <CatchIndexRow density="compact" status={copy.tools.event.draft.status} title={stage.draft.name} wrap
                subtitle={fill(copy.tools.event.draft.when, {date: tryItLocalDate(stage.draft.localDate), time: tryItLocalTime(stage.draft.localStartTime)})} />
            </CatchSection>
          ) : null}
          {stage.step === "event" ? <CatchText as="p" tone="secondary" variant="body">{copy.tools.event.draft.lead}</CatchText> : null}
          {stage.step === "form" ? (
            <CatchSection container="tile" title={copy.tools.form.draft.title}>
              <CatchIndexRow density="compact" status={copy.tools.form.draft.status} title={stage.form.title} wrap
                subtitle={fill(copy.tools.form.found.counts, {questions: String(stage.form.questionCount), sections: String(stage.form.sections.length)})} />
            </CatchSection>
          ) : null}
          {stage.step === "form" ? <FormFlags flags={stage.flags} /> : null}
          {stage.step === "form" ? <CatchText as="p" tone="secondary" variant="body">{copy.tools.form.draft.lead}</CatchText> : null}
          {stage.step === "kit" ? (
            <CatchStack gap={12}>
              <CatchSection container="tile" title={copy.tools.kit.done.title}>
                {stage.links.map((link) => (
                  <CatchIndexRow density="compact" key={link.label} title={link.label} wrap
                    body={link.url ?? undefined} subtitle={link.kind === "promoter" ? copy.tools.kit.done.promoter : copy.tools.kit.done.channel}
                    trailing={link.url ? <CatchQrCode label={fill(copy.tools.kit.done.qr, {label: link.label})} size="s" value={link.url} /> : undefined} />
                ))}
              </CatchSection>
            </CatchStack>
          ) : null}
          <TryItClaimInHost lead={copy.nothingLive} phone={state.caller?.phoneNumber ?? null} placement={analyticsPlacement} recordStep={controller.recordStep} />
          <TryItComeBack caller={state.caller} />
        </CatchStack>
      );
    case "listed": {
      const [first] = stage.match.candidates;
      return (
        <CatchStack gap={12}>
          <TryItSummaryText summary={stage.summary} />
          {first?.claimable ? (
            <CatchStack align="start" gap={8}>
              <CatchText as="p" tone="secondary" variant="body">{copy.listed.claimLead}</CatchText>
              <CatchButton href={claimHref(first.organizerId)} label={copy.listed.claim} onPressed={onClaim} />
            </CatchStack>
          ) : (
            <CatchStack align="start" gap={8}>
              <CatchText as="p" tone="secondary" variant="body">{copy.listed.managed}</CatchText>
              <CatchButton href="/help/" label={copy.listed.help} variant="secondary" />
            </CatchStack>
          )}
          {stage.match.candidates.length > 1 ? <Candidates match={{...stage.match, candidates: stage.match.candidates.slice(1)}} onClaim={onClaim} /> : null}
          <CatchStack align="start"><CatchButton label={copy.review.back} onPressed={flow.startOver} variant="quiet" /></CatchStack>
        </CatchStack>
      );
    }
    // The frame draws the shared steps.
    default:
      return null;
  }
}

function TryItTool(props: TryItToolProps) {
  const controller = useTryItToolController(props.tool);
  const body = <StageBody {...props} controller={controller} />;
  const atRest = controller.state.stage.name === "start";
  if (props.placement === "cta" && atRest) return body;
  const words = {title: props.placement === "split" ? copy.tools[props.tool].title : null, titleLevel: props.titleLevel, private: copy.private, back: copy.review.back, working: copy.working.title};
  return <TryItFrame controller={controller} problem={problemWords} words={words}>{body}</TryItFrame>;
}

/**
 * A page's try-it tool in a tool form's place: the band's card (a split) or
 * the closing band's capture row (a cta), running its command end to end.
 * Keyed by page, band and form, so each starts empty.
 */
export function tryItToolNode(props: {form: PlaybookLeadForm; tool: TryItLinkToolKind; placement: TryItPlacement; pageId: string; sectionId: string; titleLevel?: 2 | 3}): ReactNode {
  const key = `${props.pageId}-${props.sectionId}-${props.form.id}`;
  return <TryItTool analyticsPlacement={`try_it_${props.pageId}_${props.sectionId}`} form={props.form} key={key} placement={props.placement} titleLevel={props.titleLevel} tool={props.tool} />;
}
