import {CatchButton, CatchCheckboxInput, CatchField, CatchPhoneCodeStep, CatchStack, CatchText} from "@catch/web-ui";
import {useWebsiteAccountController} from "../../account/controllers/useWebsiteAccountController";
import {renderAccountForm} from "../../account/ui/accountForm";
import {useFreeEventRegistrationController} from "../controllers/useFreeEventRegistrationController";
import {PublicPaidEventRegistration} from "./PublicPaidEventRegistration";
import {EventWhatsappPreferencesPanel} from "../../eventMessaging/ui/EventWhatsappPreferencesPanel";
import {EventRcsPreferencesPanel} from "../../eventMessaging/ui/EventRcsPreferencesPanel";
import {EventSmsPreferencePanel} from "../../eventMessaging/ui/EventSmsPreferencePanel";
import {eventDetailCopy} from "../../../content/events";
import {usePendingRequestNavigationBlocked} from "../../../shared/pendingRequest";
import {TermsLine} from "../../account/ui/TermsLine";
import {eventInviteToken} from "../../../shared/eventInviteAttribution";
import {phoneCodeCopy, phoneStepField} from "@content/phoneField";

const noop = () => undefined;

export function PublicEventRegistration({eventId, inviteToken, mode = "free", allowNewBookings = true}: {eventId: string; inviteToken?: string | null; mode?: "free" | "paid"; allowNewBookings?: boolean}) {
  if (!allowNewBookings && mode === "paid") return <PublicPaidEventRegistration key={eventId} eventId={eventId} allowNewBookings={false} inviteToken={inviteToken ?? null} />;
  return <AccountEventRegistration key={eventId} eventId={eventId} inviteToken={inviteToken} mode={mode} />;
}
function AccountEventRegistration({eventId, inviteToken, mode}: {eventId: string; inviteToken?: string | null; mode: "free" | "paid"}) {
  const account = useWebsiteAccountController({eventId});
  if (!account.ready) return renderAccountForm(account);
  return mode === "paid" ? <PublicPaidEventRegistration key={account.uid} eventId={eventId} initialDisplayName={account.account?.displayName} inviteToken={inviteToken ?? eventInviteToken()} /> :
    <FreeEventRegistration key={account.uid} eventId={eventId} initialDisplayName={account.account?.displayName} inviteToken={inviteToken} />;
}

function FreeEventRegistration({
  eventId,
  inviteToken: inviteTokenOverride,
  initialDisplayName,
}: {
  eventId: string;
  inviteToken?: string | null;
  initialDisplayName?: string;
}) {
  const c = useFreeEventRegistrationController(eventId, inviteTokenOverride, initialDisplayName);
  // Links hold while a booking request is in flight.
  const go = usePendingRequestNavigationBlocked() ? null : noop;
  const copy = eventDetailCopy.hero.webRegistration;

  if (c.stage === "success") {
    return (
      <CatchStack gap={12}>
        <CatchText as="p" role="status" tone="secondary" variant="body-meta">{c.status.message}</CatchText>
        {c.registeredScope?.eventId === eventId ?
          <>
            <CatchButton fullWidth href={`/booking/${encodeURIComponent(eventId)}/`} label={eventDetailCopy.hero.guestAction}
              onPressed={go} />
            <EventSmsPreferencePanel {...c.registeredScope} />
            <EventRcsPreferencesPanel {...c.registeredScope} />
            <EventWhatsappPreferencesPanel {...c.registeredScope} />
          </> : null}
      </CatchStack>
    );
  }
  return (
    <CatchPhoneCodeStep
      {...phoneStepField}
      code={c.code}
      copy={{...phoneCodeCopy, phone: copy.phoneLabel, phoneHint: copy.phonePlaceholder,
        send: c.verified ? copy.registerAction : copy.sendCodeAction, code: copy.codeLabel, verify: copy.confirmAction}}
      error={c.status.tone === "is-error" ? c.status.message : null}
      footer={<TermsLine />}
      id={`${c.reactId}-event-registration`}
      leading={<CatchField
        recipe="input"
        autoComplete="name"
        inputMode={c.pending ? "inactive" : "editable"}
        id={`${c.reactId}-event-registration-name`}
        title={copy.nameLabel}
        maxLength={120}
        onChanged={(value) => c.setDisplayName(value)}
        inputHint={copy.namePlaceholder}
        value={c.displayName}
      />}
      message={c.status.message}
      onChangeNumber={c.changePhone}
      onCodeChanged={c.setCode}
      onPhoneChanged={c.setPhoneNumber}
      onResend={() => void c.resendCode()}
      onSend={(event) => void c.handleSubmit(event)}
      onVerify={(event) => void c.handleSubmit(event)}
      pending={c.pending}
      phone={c.phoneNumber}
      phoneVerified={c.verified}
      recaptchaId={c.recaptchaContainerId}
      resendIn={c.resendIn}
      step={c.stage === "code" ? "code" : "phone"}
    >
      <CatchCheckboxInput label={copy.whatsappConsent} value={c.whatsappUpdates}
        onChanged={c.pending ? null : c.setWhatsappUpdates} />
      <CatchCheckboxInput label={copy.smsConsent} value={c.smsUpdates}
        onChanged={c.pending ? null : c.setSmsUpdates} />
      <CatchText as="p" tone="secondary" variant="body-meta">{copy.consentDetail}</CatchText>
    </CatchPhoneCodeStep>
  );
}
