import {
  catchBandColor,
  type CatchBandGround,
  CatchBandHeader,
  CatchButton,
  CatchField,
  CatchForm,
  CatchGroundCard,
  CatchIndexRow,
  CatchLoadingIndicator,
  CatchQrCode,
  CatchSection,
  CatchStack,
  CatchSurface,
  CatchText,
} from "@catch/web-ui";
import {demoNightCopy as copy, demoNights, type DemoNight} from "@content/demoNight";
import {interpolateContent as fill} from "@content/interpolate";
import {tryItCopy} from "@content/tryIt";
import type {TryItProblem} from "../../../shared/api/tryItCommands";
import {trackSiteCtaClick} from "../../../shared/site/siteTracking";
import {useSignInSheetController} from "../../account/controllers/useSignInSheetController";
import {SignInSheetView} from "../../account/ui/SignInSheet";
import {tryItCities} from "../../tryIt/model/tryItModel";
import {useDemoNightController, useDemoNightDeskController, type DemoNightController} from "../controllers/useDemoNightController";
import type {DemoNightStarted} from "../model/demoNightModel";

const noop = () => undefined;

function problemText(problem: TryItProblem): string {
  const own: Readonly<Partial<Record<TryItProblem, string>>> = copy.problems;
  return own[problem] ?? tryItCopy.problems[problem];
}

/** The three ready-made nights, each one tap away. */
function Nights({onPick}: {onPick: (night: DemoNight) => void}) {
  return (
    <CatchStack gap={16}>
      <CatchStack columns={3}>
        {demoNights.map((night) => (
          <CatchGroundCard ground="white" key={night.id} outlined>
            <CatchStack align="start" gap={12}>
              <CatchText as="h3" variant="display-xs">{night.title}</CatchText>
              <CatchText as="p" tone="secondary" variant="body">{night.body}</CatchText>
              <CatchButton label={night.action} onPressed={() => { trackSiteCtaClick(`demo_night_${night.id}`, "#now"); onPick(night); }} />
            </CatchStack>
          </CatchGroundCard>
        ))}
      </CatchStack>
      <CatchText as="p" tone="secondary" variant="body-meta">{copy.first}</CatchText>
    </CatchStack>
  );
}

/** The first time only: a name and a city for the private profile the demo sits in, and the phone it belongs to. */
function AccountStep({controller}: {controller: DemoNightController}) {
  const {state, flow} = controller;
  const sheet = useSignInSheetController({onSignedIn: () => void flow.signedIn()});
  const account = tryItCopy.account;
  const verified = Boolean(state.caller?.phoneNumber);
  const cities = tryItCities();
  const inputMode = state.busy ? "inactive" : "editable";
  const button = (
    <CatchButton label={verified ? account.continue : account.continueWithPhone} onPressed={noop} status={state.busy ? "loading" : "idle"} type="submit" />
  );
  return (
    <CatchForm aria-label={account.title} noValidate onSubmit={controller.continueAccount} pending={state.busy}>
      <CatchStack gap={12}>
        <CatchText as="h3" variant="display-xs">{account.title}</CatchText>
        <CatchText as="p" tone="secondary" variant="body">{verified ? account.signedInLead : account.lead}</CatchText>
        <CatchField autoComplete="organization" errorText={state.fields.brand ? account.brandRequired : null} inputHint={account.brandHint}
          inputMode={inputMode} labelMode="visible" onChanged={flow.setBrand} recipe="input" required title={account.brand} value={state.brand} />
        <CatchField<string> errorText={state.fields.city ? account.cityRequired : null} helperText={account.cityHelp} hintText={account.cityHint} inputMode={inputMode}
          itemLabelBuilder={(id) => cities.find((city) => city.id === id)?.label ?? id} labelMode="visible" onChanged={flow.setCity}
          recipe="select" required title={account.city} value={state.cityId} values={cities.map((city) => city.id)} />
        <CatchStack align="start" direction="row" gap={8} wrap>
          {verified ? button : <SignInSheetView onClose={() => {sheet.reset(); flow.closeSignIn();}} open={state.signIn} sheet={sheet} trigger={button} />}
          <CatchButton label={copy.back} onPressed={controller.leave} variant="quiet" />
        </CatchStack>
      </CatchStack>
    </CatchForm>
  );
}

function Lines({headline, lines = [], alert = false}: {headline: string; lines?: readonly string[]; alert?: boolean}) {
  return (
    <CatchStack aria-live={alert ? "assertive" : "polite"} gap={4} role={alert ? "alert" : "status"}>
      <CatchText as="h3" variant="display-xs">{headline}</CatchText>
      {lines.map((line) => <CatchText as="p" key={line} tone="secondary" variant="body">{line}</CatchText>)}
    </CatchStack>
  );
}

function Problem({problem, onRetry, onBack}: {problem: string; onRetry: (() => void) | null; onBack: () => void}) {
  return (
    <CatchStack gap={12}>
      <Lines alert headline={problem} />
      <CatchStack align="start" direction="row" gap={8} wrap>
        {onRetry ? <CatchButton label={tryItCopy.problem.retry} onPressed={onRetry} /> : null}
        <CatchButton label={copy.back} onPressed={onBack} variant={onRetry ? "quiet" : "primary"} />
      </CatchStack>
    </CatchStack>
  );
}

/** Everything between the tap and the running night. */
function Starting({controller}: {controller: DemoNightController}) {
  const {state, flow} = controller;
  const {stage, rehearsal} = state;
  if (stage.name === "account") return <AccountStep controller={controller} />;
  if (stage.name === "workspace") {
    return (
      <CatchStack gap={12}>
        <Lines headline={stage.summary.headline} lines={stage.summary.lines} />
        <CatchStack align="start" direction="row" gap={8} wrap>
          <CatchButton label={tryItCopy.workspace.confirm} onPressed={state.busy ? null : () => void flow.confirmWorkspace()} status={state.busy ? "loading" : "idle"} />
          <CatchButton label={copy.back} onPressed={controller.leave} variant="quiet" />
        </CatchStack>
      </CatchStack>
    );
  }
  if (stage.name === "problem") {
    const lasting = stage.reason === "refused" || ["invalid", "market_not_open", "multiple_organizers", "not_configured", "not_allowed"].includes(stage.reason);
    return <Problem onBack={controller.leave} onRetry={lasting ? null : () => void flow.retry()}
      problem={stage.reason === "refused" ? stage.summary?.headline ?? tryItCopy.problems.failed : problemText(stage.reason)} />;
  }
  if (stage.name === "plan" && rehearsal.name === "problem") {
    return <Problem onBack={controller.leave} onRetry={controller.retryStart} problem={problemText(rehearsal.problem)} />;
  }
  return (
    <CatchStack align="center" aria-live="polite" direction="row" gap={12} role="status">
      <CatchLoadingIndicator label={tryItCopy.working.busy} />
      <CatchText as="h3" variant="display-xs">{copy.starting}</CatchText>
    </CatchStack>
  );
}

/** The host's desk beside the code guests join with. */
function Desk({night, started, startHref, onLeave}: {night: DemoNight; started: DemoNightStarted; startHref: string; onLeave: () => void}) {
  const desk = useDemoNightDeskController(started);
  const {view} = desk;
  if (view?.ended) {
    return (
      <CatchStack gap={12}>
        <Lines headline={copy.done.title} lines={[copy.done.lead]} />
        <CatchStack align="start" direction="row" gap={8} wrap>
          <CatchButton href={startHref} label={copy.done.start} onPressed={() => trackSiteCtaClick("demo_night_done_start", startHref)} />
          <CatchButton label={copy.done.again} onPressed={onLeave} variant="secondary" />
        </CatchStack>
      </CatchStack>
    );
  }
  const problem = desk.moveFailed ? copy.desk.moveFailed : desk.stale ? copy.desk.stale : null;
  return (
    <CatchStack gap={24}>
      <Lines headline={fill(copy.desk.title, {night: night.title})} lines={[copy.desk.lead]} />
      <CatchStack collapseBelow="expanded" direction="row" equal gap={24}>
        <CatchStack align="start" gap={12}>
          <CatchText as="h4" variant="title-bar">{copy.desk.join}</CatchText>
          <CatchQrCode label={copy.desk.qr} size="m" value={started.guestUrl} />
          <CatchText as="p" tone="secondary" variant="body">{copy.desk.joinLead}</CatchText>
          <CatchButton href={started.guestUrl} label={copy.desk.open} newTab size="sm" variant="secondary" />
        </CatchStack>
        <CatchStack gap={12}>
          {view ? (
            <CatchSection container="tile" title={copy.desk.nowTitle}>
              <CatchIndexRow body={view.moment.body} title={view.moment.title} wrap />
              <CatchIndexRow density="compact" title={view.arrived} />
              {view.help ? <CatchIndexRow density="compact" title={view.help} /> : null}
            </CatchSection>
          ) : <CatchLoadingIndicator label={tryItCopy.working.busy} />}
          <CatchStack align="start">
            <CatchButton label={view?.next === "complete" ? copy.desk.end : copy.desk.next} onPressed={view && !desk.moving ? desk.moveOn : null}
              status={desk.moving ? "loading" : "idle"} />
          </CatchStack>
          {problem ? <CatchText as="p" role="alert" tone="danger" variant="body-small">{problem}</CatchText> : null}
          <CatchText as="p" tone="secondary" variant="body-meta">{copy.desk.kept}</CatchText>
        </CatchStack>
      </CatchStack>
    </CatchStack>
  );
}

/**
 * /host/demo/'s ready-made nights: a quiz, a run or a supper, started on the
 * spot as a private practice session with sample guests. The visitor moves
 * the night along here while phones join as guests by QR code.
 */
export function DemoNightBand({id, ground, kicker, title, lead, startHref}: {
  id: string;
  ground: CatchBandGround;
  kicker?: string;
  title: string;
  lead?: string;
  /** Where the end of the night leads: the free trial. */
  startHref: string;
}) {
  const controller = useDemoNightController();
  const {night, started} = controller;
  const titleId = `${id}-title`;
  return (
    <CatchSurface aria-labelledby={titleId} as="section" block="band" color={catchBandColor(ground)} id={id}>
      <CatchStack gap={24}>
        <CatchBandHeader ground={ground} kicker={kicker} lead={lead} title={title} titleId={titleId} />
        {night ? (
          <CatchGroundCard ground="white" outlined padding="spacious">
            {started ? <Desk key={started.sessionId} night={night} onLeave={controller.leave} startHref={startHref} started={started} /> : <Starting controller={controller} />}
          </CatchGroundCard>
        ) : <Nights onPick={controller.pick} />}
      </CatchStack>
    </CatchSurface>
  );
}
