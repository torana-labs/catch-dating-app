import {
  CatchButton,
  CatchField,
  CatchForm,
  CatchGroundCard,
  CatchLoadingIndicator,
  CatchStack,
  CatchStoreButton,
  CatchText,
} from "@catch/web-ui";
import {useEffect, type ReactNode} from "react";
import {interpolateContent as fill} from "@content/interpolate";
import {tryItCopy as copy} from "@content/tryIt";
import {useSignInSheetController} from "../../account/controllers/useSignInSheetController";
import {SignInSheetView} from "../../account/ui/SignInSheet";
import {useAppDownloadCtas} from "../../marketing/controllers/useAppDownloadCtas";
import {tryItComeBackCopy} from "@content/tryItDrafts";
import {useTryItComeBack} from "../controllers/useTryItDrafts";
import type {RecordTryItStep} from "../controllers/useTryItSteps";
import type {TryItFrameController} from "../controllers/useTryItFrame";
import type {TryItCaller} from "../../../shared/firebase/firebase";
import type {TryItFrameStage, TryItProblemStage, TryItSummary} from "../model/tryItFrame";
import {draftsPath, keepDate, selfSendHref} from "../model/tryItDrafts";
import {tryItCities} from "../model/tryItModel";

/** A tool's own words around the shared steps. */
export interface TryItFrameWords {
  /** The card's title; null leaves the card without its heading, as in a closing band. */
  readonly title: string | null;
  /** The title's heading level: 2 right under the page's own title, 3 otherwise. */
  readonly titleLevel?: 2 | 3;
  /** What happens to what the visitor gives, under the account step. */
  readonly private: string;
  /** The way back to the tool's input: "Use another link". */
  readonly back: string;
  /** While the command runs and has no words of its own yet. */
  readonly working: string;
}

/** What went wrong, in the tool's words, and whether trying again can help. */
export interface TryItProblemWords {
  readonly lines: readonly string[];
  readonly retriable: boolean;
  /** The quiet button beside "Try again"; "Start again" unless the tool names it. */
  readonly startOver?: string;
}

interface TryItFrameProps {
  readonly controller: TryItFrameController;
  readonly words: TryItFrameWords;
  readonly problem: (stage: TryItProblemStage) => TryItProblemWords;
  /** The tool's own stages: its input, what it asks and its result. */
  readonly children: ReactNode;
}

/** A step's words from the command: said aloud when they change. */
export function TryItSummaryText({summary, as = "status"}: {summary: TryItSummary; as?: "status" | "alert"}) {
  return (
    <CatchStack aria-live={as === "alert" ? "assertive" : "polite"} gap={4} role={as}>
      <CatchText as="h3" variant="display-xs">{summary.headline}</CatchText>
      {summary.lines.map((line) => <CatchText as="p" key={line} tone="secondary" variant="body">{line}</CatchText>)}
    </CatchStack>
  );
}

/** The phone step: brand and city start the private profile, then the phone is confirmed by code. */
function AccountStep({controller, privateLine}: {controller: TryItFrameController; privateLine: string}) {
  const {state, flow, recordStep} = controller;
  const {account} = copy;
  const sheet = useSignInSheetController({onSignedIn: () => void flow.signedIn()});
  useEffect(() => {
    if (sheet.stage === "code") recordStep("code_sent");
  }, [sheet.stage, recordStep]);
  const verified = Boolean(state.caller?.phoneNumber);
  const cities = tryItCities();
  const inputMode = state.busy ? "inactive" : "editable";
  const button = (
    <CatchButton label={verified ? account.continue : account.continueWithPhone} onPressed={() => undefined}
      status={state.busy ? "loading" : "idle"} type="submit" />
  );
  return (
    <CatchForm aria-label={account.title} noValidate onSubmit={controller.continueAccount} pending={state.busy}>
      <CatchStack gap={12}>
        <CatchText as="h3" variant="display-xs">{account.title}</CatchText>
        <CatchText as="p" tone="secondary" variant="body">{verified ? account.signedInLead : account.lead}</CatchText>
        <CatchField autoComplete="organization" errorText={state.fields.brand ? account[state.fields.brand] : null} inputHint={account.brandHint}
          inputMode={inputMode} labelMode="visible" onChanged={flow.setBrand} recipe="input" required title={account.brand} value={state.brand} />
        <CatchField<string> errorText={state.fields.city ? account[state.fields.city] : null} helperText={account.cityHelp} hintText={account.cityHint} inputMode={inputMode}
          itemLabelBuilder={(id) => cities.find((city) => city.id === id)?.label ?? id} labelMode="visible" onChanged={flow.setCity}
          recipe="select" required title={account.city} value={state.cityId} values={cities.map((city) => city.id)} />
        {verified ? <CatchText as="p" tone="secondary" variant="body-small">{fill(account.signedInAs, {phone: state.caller?.phoneNumber ?? ""})}</CatchText> : null}
        <CatchStack align="start">
          {verified ? button : (
            <SignInSheetView onClose={() => {sheet.reset(); flow.closeSignIn();}} open={state.signIn} sheet={sheet} trigger={button} />
          )}
        </CatchStack>
        <CatchText as="p" tone="secondary" variant="body-meta">{privateLine}</CatchText>
      </CatchStack>
    </CatchForm>
  );
}

/** The step's button and the way back, both held while a call is in flight. */
export function TryItConfirm({busy, label, onConfirm, back, onBack}: {
  busy: boolean; label: string; onConfirm: (() => void) | null; back: string; onBack: () => void;
}) {
  return (
    <CatchStack align="start" direction="row" gap={8} wrap>
      <CatchButton label={label} onPressed={busy ? null : onConfirm} status={busy ? "loading" : "idle"} />
      <CatchButton label={back} onPressed={busy ? null : onBack} variant="quiet" />
    </CatchStack>
  );
}

function ProblemStep({controller, words, back}: {controller: TryItFrameController; words: TryItProblemWords; back: string}) {
  const {state, flow} = controller;
  const {retriable, lines: [headline = copy.problems.failed, ...lines]} = words;
  return (
    <CatchStack gap={12}>
      <TryItSummaryText as="alert" summary={{headline, lines}} />
      <CatchStack align="start" direction="row" gap={8} wrap>
        {retriable ? <CatchButton label={copy.problem.retry} onPressed={state.busy ? null : () => void flow.retry()} status={state.busy ? "loading" : "idle"} /> : null}
        <CatchButton label={retriable ? words.startOver ?? copy.problem.startOver : back} onPressed={flow.startOver} variant={retriable ? "quiet" : "primary"} />
      </CatchStack>
    </CatchStack>
  );
}

function SharedStep({controller, words, problem, children}: TryItFrameProps) {
  const {state, flow} = controller;
  const stage = state.stage as TryItFrameStage<string>;
  switch (stage.name) {
    case "account":
      return <AccountStep controller={controller} privateLine={words.private} />;
    case "workspace":
      return (
        <CatchStack gap={12}>
          <TryItSummaryText summary={stage.summary} />
          <TryItConfirm back={words.back} busy={state.busy} label={copy.workspace.confirm} onBack={flow.startOver}
            onConfirm={() => void flow.confirmWorkspace()} />
        </CatchStack>
      );
    case "working":
      return (
        <CatchStack aria-live="polite" gap={12} role="status">
          <CatchStack align="center" direction="row" gap={12}>
            <CatchLoadingIndicator label={copy.working.busy} />
            <CatchText as="h3" variant="display-xs">{stage.summary?.headline ?? words.working}</CatchText>
          </CatchStack>
          {stage.summary?.lines.map((line) => <CatchText as="p" key={line} tone="secondary" variant="body">{line}</CatchText>)}
        </CatchStack>
      );
    case "problem":
      return <ProblemStep back={words.back} controller={controller} words={problem(stage)} />;
    default:
      return children;
  }
}

/**
 * Every try-it tool's card and shared steps: the phone step, the private
 * profile, the wait and the problem. The tool draws the rest as `children`:
 * its input at rest, what it asks along the way, and its result.
 */
export function TryItFrame(props: TryItFrameProps) {
  const {title, titleLevel = 3} = props.words;
  return (
    <CatchGroundCard ground="white" outlined>
      <CatchStack gap={16}>
        {title ? (
          <CatchStack align="start" gap={8}>
            <CatchText tone="secondary" variant="label-kicker">{copy.kicker}</CatchText>
            <CatchText as={titleLevel === 2 ? "h2" : "h3"} variant="title-bar">{title}</CatchText>
          </CatchStack>
        ) : null}
        <SharedStep {...props} />
      </CatchStack>
    </CatchGroundCard>
  );
}

/** "Claim it in Catch Host": the store badges and the number to sign in with, under what claiming means. */
export function TryItClaimInHost({lead, phone, placement, recordStep}: {
  lead: string; phone: string | null; placement: string; recordStep: RecordTryItStep;
}) {
  const stores = useAppDownloadCtas({placement, app: "host"});
  return (
    <CatchStack gap={12}>
      <CatchText as="p" variant="body">{lead}</CatchText>
      <CatchText as="h3" variant="display-xs">{copy.claimInHost.title}</CatchText>
      <CatchText as="p" tone="secondary" variant="body">{fill(copy.claimInHost.lead, {phone: phone ?? ""})}</CatchText>
      <CatchStack direction="row" gap={12} wrap>
        {stores.map((store) => (
          <CatchStoreButton badgeSrc={store.badgeSrc} comingSoon={store.comingSoon} href={store.href || undefined} key={store.store}
            label={store.accessibleLabel} onClick={() => {recordStep("claimed"); store.onClick();}} size="m" store={store.store} />
        ))}
      </CatchStack>
    </CatchStack>
  );
}

/**
 * How to come back to what a tool just made, on any device: until when it is
 * kept, "Send me the link on WhatsApp", and the drafts page itself. Our own
 * number sends the link once the owner switches that message on; until then,
 * or when it could not be sent, the visitor sends it to themselves.
 */
export function TryItComeBack({caller}: {caller: TryItCaller | null}) {
  const words = tryItComeBackCopy;
  const {drafts, status, sending, send} = useTryItComeBack(caller?.uid ?? null);
  const phone = caller?.phoneNumber;
  if (!phone) return null;
  const said = status === "sent" ? fill(words.sent, {phone}) : status === "already_sent" ? fill(words.alreadySent, {phone}) : status ? words.failed : null;
  const sent = status === "sent" || status === "already_sent";
  return (
    <CatchStack gap={12}>
      <CatchText as="h3" variant="display-xs">{words.title}</CatchText>
      <CatchText as="p" tone="secondary" variant="body">{fill(words.lead, {phone})}</CatchText>
      {drafts?.organizer ? (
        <CatchText as="p" variant="body">{drafts.deletesAt ? fill(words.keptUntil, {date: keepDate(drafts.deletesAt)}) : words.kept}</CatchText>
      ) : null}
      <CatchStack align="start" direction="row" gap={8} wrap>
        {send ? <CatchButton label={words.send} onPressed={sending || sent ? null : send} status={sending ? "loading" : "idle"} variant="secondary" /> : (
          <CatchButton href={selfSendHref(phone)} label={words.send} variant="secondary" />
        )}
        <CatchButton href={draftsPath} label={words.open} variant="quiet" />
      </CatchStack>
      {send ? null : <CatchText as="p" tone="secondary" variant="body-small">{words.selfSend}</CatchText>}
      <CatchStack role="status">
        {said ? <CatchText as="p" tone={sent ? "secondary" : "danger"} variant="body-small">{said}</CatchText> : null}
      </CatchStack>
      {sent && drafts?.whatsapp.reminder && drafts.deletesAt ? <CatchText as="p" tone="secondary" variant="body-small">{words.reminder}</CatchText> : null}
    </CatchStack>
  );
}
