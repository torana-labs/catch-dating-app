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
import type {CalendarEvent} from "../model/eventCalendar";
import {AddToCalendar} from "./AddToCalendar";
import {BookingEmailField} from "./BookingEmailField";
import {phoneCodeCopy, phoneStepField} from "@content/phoneField";

const noop = () => undefined;

export function PublicEventRegistration({eventId, inviteToken, mode = "free", allowNewBookings = true, places, event}: {
  eventId: string; inviteToken?: string | null; mode?: "free" | "paid"; allowNewBookings?: boolean;
  /** Paid: the places chosen before signing in. */
  places?: number;
  event?: CalendarEvent;
}) {
  if (!allowNewBookings && mode === "paid") return <PublicPaidEventRegistration key={eventId} eventId={eventId} allowNewBookings={false} inviteToken={inviteToken ?? null} />;
  return <AccountEventRegistration key={eventId} eventId={eventId} event={event} inviteToken={inviteToken} mode={mode} places={places} />;
}
function AccountEventRegistration({eventId, inviteToken, mode, places, event}: {
  eventId: string; inviteToken?: string | null; mode: "free" | "paid"; places?: number; event?: CalendarEvent;
}) {
  const account = useWebsiteAccountController({eventId});
  if (!account.ready) return renderAccountForm(account);
  return mode === "paid" ? <PublicPaidEventRegistration key={account.uid} event={event} eventId={eventId} initialDisplayName={account.account?.displayName}
    initialPlaces={places} inviteToken={inviteToken ?? eventInviteToken()} /> :
    <FreeEventRegistration key={account.uid} event={event} eventId={eventId} initialDisplayName={account.account?.displayName} inviteToken={inviteToken} />;
}

function FreeEventRegistration({
  eventId,
  inviteToken: inviteTokenOverride,
  initialDisplayName,
  event,
}: {
  eventId: string;
  event?: CalendarEvent;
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
            {event ? <AddToCalendar event={event} /> : null}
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
      leading={<>
        <CatchField
          recipe="input"
          autoComplete="name"
          inputMode={c.pending ? "inactive" : "editable"}
          id={`${c.reactId}-event-registration-name`}
          title={copy.nameLabel}
          maxLength={120}
          onChanged={(value) => c.setDisplayName(value)}
          inputHint={copy.namePlaceholder}
          value={c.displayName}
        />
        {c.emailKnown ? null : <BookingEmailField enabled={!c.pending} id={`${c.reactId}-event-registration-email`}
          onChanged={c.setEmail} value={c.email} />}
      </>}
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
