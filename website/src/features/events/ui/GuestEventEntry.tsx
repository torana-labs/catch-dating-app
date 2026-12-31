import {
  CatchButton, CatchCheckboxInput, CatchField, CatchForm, CatchIndexRow, CatchPhoneCodeStep, CatchStack, CatchStepper, CatchText,
} from "@catch/web-ui";
import {TermsLine} from "../../account/ui/TermsLine";
import {useState, type ReactNode} from "react";
import {offerCodeSent} from "../../../content/eventOffer";
import {approvalNotificationCopy as notificationCopy, eventEntryCopy, eventPageCopy, guestEventCopy as copy} from "../../../content/events";
import type {User} from "../../../shared/firebase/firebase";
import {usePendingRequestNavigationBlocked} from "../../../shared/pendingRequest";
import {guestEventAction, type GuestEventState} from "../model/guestEventAction";
import {EventEntryPanel} from "./EventEntryPanel";
import {PublicEventRegistration} from "./PublicEventRegistration";
import {useInvitedEntry} from "../controllers/useEventEntryController";
import {useApprovalNotificationsController} from "../controllers/useApprovalNotificationsController";
import {useGuestEventController} from "../controllers/useGuestEventController";
import {interpolateContent as fill} from "@content/interpolate";
import {formatMinorAmount} from "@content/markets/money";
import {publicCheckoutFlowCopy} from "../../../content/publicCheckout";
import type {CalendarEvent} from "../model/eventCalendar";
import type {EventBookingTerms} from "../model/eventPageModel";
import {AddToCalendar} from "./AddToCalendar";
import {phoneCodeCopy, phoneStepField} from "@content/phoneField";

type Controller = ReturnType<typeof useGuestEventController>;
type Flow = {uid: string; mode: "free" | "paid"};
const noop = () => undefined;

/**
 * A Catch event's booking steps in the event page's booking card (CAT-252).
 * The card sticks beside the page, or opens in a sheet on a phone, so each
 * step takes the last one's place: the start, the guest's phone and code,
 * the existing free registration or paid checkout, then their place. The
 * step follows the guest's live records; commands still decide admission.
 */
export function GuestEventEntry({eventId, startLabel, terms, event}: {
  eventId: string; startLabel?: string; terms?: EventBookingTerms; event?: CalendarEvent;
}) {
  const controller = useGuestEventController(eventId);
  const uid = controller.user?.phoneNumber ? controller.user.uid : null;
  return <GuestEventEntryView controller={controller} event={event} eventId={eventId} startLabel={startLabel} terms={terms}
    team={uid ? <EventEntryPanel eventId={eventId} key={uid} uid={uid} /> : null} />;
}

export function GuestEventEntryView({eventId, controller: c, startLabel, terms, event, team = null}: {
  eventId: string; controller: Controller;
  /** The start action before the guest's state is known, such as "Book now". Without one the steps begin at once. */
  startLabel?: string;
  /** What the event page says beside the start button: the price of each place and the refund rule. */
  terms?: EventBookingTerms;
  /** The event as its page knows it, for a booked guest's calendar. */
  event?: CalendarEvent;
  /** The guest's pair or team, shown once they hold a place. */
  team?: ReactNode;
}) {
  const [started, setStarted] = useState(startLabel === undefined);
  const [flow, setFlow] = useState<Flow | null>(null);
  const [places, setPlaces] = useState(1);
  const uid = c.user?.phoneNumber ? c.user.uid : null;
  const guest = c.error ? null : c.viewer?.guest ?? null;
  const invited = useInvitedEntry(eventId) !== null;
  const mode = guest?.action === "registerFree" ? "free" : guest?.action === "bookPaid" ? "paid" : null;
  // A status change can move a guest mid-checkout to recoverPayment, so the
  // transaction stays mounted until the guest changes identity. A guest who
  // started before signing in goes straight on once the server allows it.
  if (flow && flow.uid !== uid) setFlow(null);
  else if (!flow && started && uid && mode) setFlow({uid, mode});

  if (c.loading) return <CatchButton fullWidth label={copy.loading} onPressed={null} />;
  if (flow && flow.uid === uid) {
    return <PublicEventRegistration event={event} eventId={eventId} key={`${eventId}:${flow.uid}`} mode={flow.mode}
      places={flow.mode === "paid" ? places : undefined} />;
  }
  if (!uid) {
    return started || startLabel === undefined ? <PhoneStep c={c} /> :
      <Start label={startLabel} note={invited ? eventEntryCopy.invitedFirst : copy.ready} onPlacesChanged={setPlaces}
        onStart={() => setStarted(true)} places={places} terms={terms} />;
  }
  const notifications = c.user && guest?.applicationStatus ?
    <ApprovalNotifications eventId={eventId} key={`${eventId}:${uid}`} user={c.user} /> : null;
  const next = guest && mode ? guestEventAction(guest, eventId) : null;
  return (
    <CatchStack gap={28}>
      {!guest ? <CatchText as="p" tone="secondary" role="status" variant="body-small">{copy.unavailable}</CatchText> :
        next && mode ? <Start label={next.label} note={invited ? eventEntryCopy.invitedFirst : next.status} onPlacesChanged={setPlaces}
          onStart={() => setFlow({uid, mode})} places={places} terms={mode === "paid" ? terms : undefined} /> :
          <GuestStatus event={event} eventId={eventId} guest={guest} />}
      {guest?.action === "registered" ? team : null}
      {notifications}
      <CatchStack direction="row" gap={8} wrap>
        <CatchButton label={copy.refresh} onPressed={() => c.refresh()} size="sm" variant="quiet" />
        <CatchButton label={copy.changeAccount} onPressed={() => void c.changeAccount()} size="sm" variant="quiet" />
      </CatchStack>
    </CatchStack>
  );
}

/** The start: how many places and the whole price on the button when the event sells places here, then the refund rule. */
function Start({label, note, onStart, terms, places, onPlacesChanged}: {
  label: string; note: string; onStart: () => void;
  terms?: EventBookingTerms; places: number; onPlacesChanged: (places: number) => void;
}) {
  const copy = publicCheckoutFlowCopy.places;
  const sale = terms?.sale ?? null;
  const countLabel = (count: number) => count === 1 ? copy.value.one : fill(copy.value.other, {count}) as string;
  return (
    <CatchStack gap={12}>
      {sale && sale.maxPlaces > 1 ? (
        <CatchIndexRow density="compact" subtitle={fill(copy.hint, {max: sale.maxPlaces})} title={copy.label} wrap
          trailing={<CatchStepper decreaseSemanticLabel={copy.fewer} increaseSemanticLabel={copy.more} max={sale.maxPlaces} min={1}
            onChanged={onPlacesChanged} value={places} valueLabelBuilder={countLabel} />} />
      ) : null}
      <CatchButton fullWidth onPressed={onStart} label={sale ? fill(eventPageCopy.booking.bookPlaces,
        {count: places, amount: formatMinorAmount(sale.unitAmountPaise * places, sale.currency)}) : label} />
      {terms?.refund ? <CatchText as="p" tone="secondary" variant="body-meta">{terms.refund}</CatchText> : null}
      <CatchText as="p" tone="secondary" role="status" variant="body-meta">{note}</CatchText>
    </CatchStack>
  );
}

function PhoneStep({c}: {c: Controller}) {
  return (
    <CatchPhoneCodeStep
      {...phoneStepField}
      code={c.code}
      copy={{...phoneCodeCopy, phone: copy.phone, phoneNote: eventPageCopy.booking.phoneNote, send: copy.continue,
        code: copy.code, verify: copy.verify}}
      error={c.message || null}
      footer={<TermsLine />}
      id={c.recaptchaId}
      message={c.codeSent ? offerCodeSent(c.phone) : null}
      onChangeNumber={c.changePhone}
      onCodeChanged={c.setCode}
      onPhoneChanged={c.setPhone}
      onResend={() => void c.resendCode()}
      onSend={(event) => void c.submit(event)}
      onVerify={(event) => void c.submit(event)}
      pending={c.pending}
      phone={c.phone}
      recaptchaId={c.recaptchaId}
      resendIn={c.resendIn}
      step={c.codeSent ? "code" : "phone"}
    />
  );
}

/** A state the guest can't book from here: what it means, and where it goes next. */
function GuestStatus({guest, eventId, event}: {guest: GuestEventState; eventId: string; event?: CalendarEvent}) {
  // Links hold while a booking request is in flight.
  const go = usePendingRequestNavigationBlocked() ? null : noop;
  const action = guestEventAction(guest, eventId);
  const payment = guest.action === "recoverPayment" ? undefined :
    guest.offerPaymentId ? `/offer/?payment=${encodeURIComponent(guest.offerPaymentId)}` :
      guest.publicPaymentId ? `/booking/${encodeURIComponent(eventId)}/?payment=${encodeURIComponent(guest.publicPaymentId)}` :
        undefined;
  const help = ["unsupported", "unavailable", "awaitingOffer", "declined"].includes(guest.action);
  return (
    <CatchStack gap={12}>
      <CatchText as="p" role="status" variant="body-small">{action.status}</CatchText>
      {action.href ? <CatchButton fullWidth href={action.href} label={action.label} onPressed={go} /> : null}
      {guest.action === "registered" && event ? <AddToCalendar event={event} /> : null}
      {payment ? <CatchButton fullWidth href={payment} label={copy.payment} onPressed={go} variant="secondary" /> : null}
      {help ? <CatchButton fullWidth href="/help/" label={copy.help} onPressed={go} variant="secondary" /> : null}
    </CatchStack>
  );
}

function ApprovalNotifications({eventId, user}: {eventId: string; user: User}) {
  const c = useApprovalNotificationsController(eventId, user);
  if (c.loading) return <CatchText as="p" tone="secondary" role="status" variant="body-meta">{notificationCopy.loading}</CatchText>;
  return (
    <CatchForm noValidate onSubmit={c.save} pending={c.pending}>
      <CatchStack gap={12}>
        <CatchText as="h2" variant="label-action">{notificationCopy.title}</CatchText>
        <CatchText as="p" tone="secondary" variant="body-meta">{notificationCopy.explanation}</CatchText>
        {c.value && c.choices ? <>
          {!c.value.available ? <CatchText tone="secondary" as="p" variant="body-meta">{notificationCopy.unavailable}</CatchText> : null}
          <CatchCheckboxInput label={c.value.terms.phone} value={c.choices.phoneUpdates}
            onChanged={c.pending || !c.value.phoneVerified && !c.choices.phoneUpdates ? null :
              (value) => c.choose("phoneUpdates", value)} />
          <CatchCheckboxInput label={c.value.terms.email} value={c.choices.emailUpdates}
            onChanged={c.pending || !c.value.emailVerified && !c.choices.emailUpdates ? null :
              (value) => c.choose("emailUpdates", value)} />
          {!c.value.emailVerified ? <>
            <CatchText as="p" tone="secondary" variant="body-meta">{notificationCopy.verifyFirst}</CatchText>
            <CatchField autoComplete="email" id={`${c.id}-email`} keyboardType="emailAddress"
              inputMode={c.pending ? "inactive" : user.email ? "readOnly" : "editable"}
              onChanged={(value) => c.setEmail(value)} recipe="input" title={notificationCopy.email} value={c.email} />
            <CatchButton label={notificationCopy.verify} onPressed={c.pending || !c.email.trim() ? null : () => void c.verify()}
              variant="secondary" />
          </> : null}
          <CatchButton label={notificationCopy.save} onPressed={noop} status={c.pending ? "loading" : "idle"} type="submit" />
        </> : null}
        <CatchButton label={notificationCopy.refresh} onPressed={c.pending ? null : () => void c.refresh()} variant="quiet" />
        <CatchText as="p" tone="secondary" role="status" variant="body-meta">{c.message || (c.error ? notificationCopy.error : "")}</CatchText>
      </CatchStack>
    </CatchForm>
  );
}
