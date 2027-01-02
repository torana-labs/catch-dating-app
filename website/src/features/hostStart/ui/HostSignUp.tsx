import {
  CatchBadge,
  CatchButton,
  CatchCodeInput,
  CatchField,
  CatchForm,
  CatchGroundCard,
  CatchIndexRow,
  CatchLinkedText,
  CatchLoadingIndicator,
  CatchNotice,
  CatchSection,
  CatchStack,
  CatchStoreButton,
  CatchText,
  useCatch,
} from "@catch/web-ui";
import {useState} from "react";
import {draftReviewHref, hostHomeHref, hostStartCopy as copy} from "@content/hostStart";
import {hostWebAppHref} from "@content/hostWebApp";
import {interpolateContent as fill} from "@content/interpolate";
import {activePhoneCountry} from "@content/markets";
import {phoneFieldCopy} from "@content/phoneField";
import {TermsLine} from "../../account/ui/TermsLine";
import {useStoreBadges} from "../../marketing/controllers/useAppDownloadCtas";
import {tryItCities, tryItLocalDate, tryItLocalTime} from "../../tryIt/model/tryItModel";
import {useHostSignUpController, type HostSignUpController, type HostSignUpStage} from "../controllers/useHostSignUpController";
import {usePaymentsStartController} from "../controllers/usePaymentsStartController";
import {formatField, stepFailure, stepHead} from "./hostStartParts";
import {NewEventForm} from "./NewEventForm";

const noop = () => undefined;
type StageProps<Name extends HostSignUpStage["name"]> = {signUp: HostSignUpController; stage: Extract<HostSignUpStage, {name: Name}>};

/** The phone number, then the six-digit code, in place: the first step is never behind a sheet. */
function Contact({signUp: {sheet}}: {signUp: HostSignUpController}) {
  const words = copy.contact;
  const busy = sheet.pending ? "loading" : "idle";
  return (
    <CatchStack gap={12}>
      {sheet.stage === "code" ? (
        <CatchForm aria-label={words.codeTitle} noValidate onSubmit={sheet.verify} pending={sheet.pending}>
          <CatchStack gap={12}>
            {stepHead(words.codeTitle, fill(words.codeLead, {phone: sheet.phone}))}
            <CatchCodeInput height={56} onChanged={sheet.setCode} onSubmitted={noop} semanticsLabel={fill(words.codeLabel, {phone: sheet.phone})}
              status={sheet.status.tone === "is-error" ? "error" : "ready"} value={sheet.code} />
            <CatchButton fullWidth label={words.verify} onPressed={noop} status={busy} type="submit" />
            <CatchStack align="center" direction="row" gap={8} justify="between" wrap>
              <CatchButton label={words.change} onPressed={sheet.pending ? null : sheet.changePhone} size="sm" variant="quiet" />
              <CatchButton label={sheet.resendIn > 0 ? fill(words.resendIn, {seconds: sheet.resendIn}) : words.resend}
                onPressed={sheet.pending || sheet.resendIn > 0 ? null : () => void sheet.resend()} size="sm" variant="quiet" />
            </CatchStack>
          </CatchStack>
        </CatchForm>
      ) : (
        <CatchForm aria-label={copy.card.title} noValidate onSubmit={sheet.sendCode} pending={sheet.pending}>
          <CatchStack gap={12}>
            <CatchField copy={phoneFieldCopy} countryCode={activePhoneCountry} inputHint={words.phoneHint} inputMode={sheet.pending ? "inactive" : "editable"}
              labelMode="visible" onChanged={sheet.setPhone} recipe="phone" required title={words.phone} value={sheet.phone} />
            <CatchButton fullWidth label={words.send} onPressed={noop} status={busy} type="submit" />
            <TermsLine />
          </CatchStack>
        </CatchForm>
      )}
      {sheet.status.tone === "is-error" ? <CatchText as="p" role="alert" tone="danger" variant="body-small">{sheet.status.message}</CatchText> : null}
      <CatchStack id={sheet.recaptchaId} />
    </CatchStack>
  );
}

/** The brand, city and format that make the page; an account that already runs one is only asked what comes next. */
function Details({signUp, stage}: StageProps<"details">) {
  const {details, problems, pending, setDetail} = signUp;
  const words = copy.details;
  const cities = tryItCities();
  const inputMode = pending ? "inactive" : "editable";
  return (
    <CatchForm aria-label={words.title} noValidate onSubmit={signUp.submitDetails} pending={pending}>
      <CatchStack gap={12}>
        {stepHead(words.title, stage.existing ? fill(words.existing, {name: stage.existing.name}) : words.lead)}
        {stage.existing ? null : (
          <>
            <CatchField autoComplete="organization" errorText={problems.brand ? words.brandRequired : null} inputHint={words.brandHint} inputMode={inputMode}
              labelMode="visible" onChanged={(value) => setDetail("brand", value)} recipe="input" required title={words.brand} value={details.brand} />
            <CatchField<string> errorText={problems.cityId ? words.cityRequired : null} helperText={words.cityHelp} hintText={words.cityHint} inputMode={inputMode}
              itemLabelBuilder={(id) => cities.find((city) => city.id === id)?.label ?? id} labelMode="visible"
              onChanged={(value) => setDetail("cityId", value)} recipe="select" required title={words.city} value={details.cityId} values={cities.map((city) => city.id)} />
          </>
        )}
        {formatField({value: details.format, onChanged: (value) => setDetail("format", value), required: problems.format !== undefined, busy: pending, title: words.format})}
        {stepFailure(signUp.failure)}
        <CatchButton fullWidth label={stage.existing ? words.next : words.submit} onPressed={noop} status={pending ? "loading" : "idle"} type="submit" />
      </CatchStack>
    </CatchForm>
  );
}

/** The first step after sign-up: paid tickets wait on Razorpay, so its approval starts before the event does. */
function Payments({signUp, stage}: StageProps<"payments">) {
  const words = copy.payments;
  const payments = usePaymentsStartController(stage.organizer.organizerId);
  const {state} = payments;
  const canConnect = !payments.loading && state !== "ready" && state !== "unavailable";
  const note = state === "ready" ? words.ready : state === "unavailable" ? words.unavailable : payments.opened ? words.opened :
    state === "waiting" ? words.waiting : words.noAccount;
  return (
    <CatchStack gap={12}>
      {stepHead(words.title, words.lead)}
      {payments.loading ? null : <CatchNotice body={note} recipe="inline" tone={state === "ready" ? "success" : "neutral"} />}
      {payments.failed ? <CatchText as="p" role="alert" tone="danger" variant="body-small">{words.failed}</CatchText> : null}
      {payments.link ? <CatchButton fullWidth href={payments.link} label={words.open} newTab /> : canConnect ? (
        <CatchButton fullWidth label={payments.connecting ? words.connecting : words.connect} onPressed={payments.connect}
          status={payments.connecting ? "loading" : "idle"} variant={payments.opened ? "secondary" : "primary"} />
      ) : null}
      <CatchButton fullWidth label={state === "ready" || state === "unavailable" || payments.opened || payments.link ? words.next : words.skip} onPressed={signUp.toEvent}
        variant={canConnect && !payments.opened ? "secondary" : "primary"} />
    </CatchStack>
  );
}

/** The saved draft, where to finish it, and the app for the night itself. */
function Done({signUp, stage}: StageProps<"done">) {
  const words = copy.done;
  const {draft, organizer} = stage;
  const stores = useStoreBadges("host_sign_up_done", "host");
  const browser = hostWebAppHref();
  return (
    <CatchStack gap={16}>
      {stepHead(words.title, words.lead)}
      <CatchSection container="tile">
        <CatchIndexRow density="compact" status={words.status} title={draft.name} wrap
          subtitle={fill(words.when, {date: tryItLocalDate(draft.localDate), time: tryItLocalTime(draft.localStartTime)})} />
      </CatchSection>
      {draft.imported ? <CatchText as="p" tone="secondary" variant="body-small">{words.keep}</CatchText> : null}
      <CatchStack gap={8}>
        <CatchButton fullWidth href={draftReviewHref(draft.eventId)} label={words.review} />
        <CatchButton fullWidth href={hostHomeHref(organizer.organizerId)} label={words.home} variant="secondary" />
      </CatchStack>
      <CatchStack gap={8}>
        <CatchText as="h3" variant="title-row">{words.appTitle}</CatchText>
        <CatchText as="p" tone="secondary" variant="body-small">{fill(words.appLead, {phone: signUp.phone ?? ""})}</CatchText>
        <CatchStack align="center" direction="row" gap={12} wrap>
          {stores.map((store) => <CatchStoreButton {...store} key={store.store} size="m" />)}
          {browser ? <CatchButton href={browser} label={copy.app.open} newTab size="md" variant="quiet" /> : null}
        </CatchStack>
      </CatchStack>
    </CatchStack>
  );
}

function Stage({signUp}: {signUp: HostSignUpController}) {
  const {stage} = signUp;
  switch (stage.name) {
    case "contact":
      return <Contact signUp={signUp} />;
    case "checking":
      return signUp.failure ? stepFailure(signUp.failure, signUp.retryOpening) : (
        <CatchStack align="center" direction="row" gap={12} role="status">
          <CatchLoadingIndicator />
          <CatchText variant="body">{copy.checking}</CatchText>
        </CatchStack>
      );
    case "details":
      return <Details signUp={signUp} stage={stage} />;
    case "several":
      return (
        <CatchStack gap={12}>
          {stepHead(copy.several.title, copy.several.lead)}
          <CatchSection container="tile">
            {stage.organizers.map((organizer) => (
              <CatchIndexRow density="compact" key={organizer.organizerId} onTap={() => signUp.chooseOrganizer(organizer)} title={organizer.name} />
            ))}
          </CatchSection>
        </CatchStack>
      );
    case "payments":
      return <Payments signUp={signUp} stage={stage} />;
    case "event":
      return <NewEventForm canImport={signUp.canImport} format={signUp.details.format} onSaved={signUp.saved} organizerId={stage.organizer.organizerId} title={copy.event.title} />;
    case "done":
      return <Done signUp={signUp} stage={stage} />;
  }
}

/**
 * The free trial's sign-up, in the browser: a phone code, the brand, city and
 * format that make a private page, Razorpay, and a first draft event. On a
 * phone the store buttons come first, so the card waits behind one button.
 */
export function HostSignUp() {
  const signUp = useHostSignUpController();
  const {sizeClass} = useCatch();
  const [opened, setOpened] = useState(false);
  const first = signUp.stage.name === "contact" && signUp.sheet.stage === "start";
  const waiting = sizeClass === "compact" && !opened && first;
  return (
    <CatchGroundCard as="section" aria-label={copy.card.title} ground="white">
      <CatchStack gap={16}>
        {first ? (
          <CatchStack align="start" gap={8}>
            <CatchBadge label={copy.card.kicker} tone="success" />
            <CatchText as="h2" variant="title-bar">{copy.card.title}</CatchText>
            <CatchText as="p" tone="secondary" variant="body">{copy.card.lead}</CatchText>
          </CatchStack>
        ) : null}
        {waiting ? <CatchButton fullWidth label={copy.card.open} onPressed={() => setOpened(true)} variant="secondary" /> : <Stage signUp={signUp} />}
        {first ? <CatchLinkedText parts={[copy.card.home, " ", {label: copy.card.homeLink, href: hostHomeHref(), arrow: true}]} /> : null}
      </CatchStack>
    </CatchGroundCard>
  );
}
