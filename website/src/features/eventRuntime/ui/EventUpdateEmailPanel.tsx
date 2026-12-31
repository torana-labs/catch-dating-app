import {CatchButton, CatchField, CatchForm, CatchSection, CatchStack, CatchText} from "@catch/web-ui";
import {eventUpdateEmailCopy as copy} from "../../../content/eventPhotos";
import {useEventUpdateEmail} from "../controllers/useEventUpdateEmail";

const noop = () => undefined;

/** Where an event's messages go for a guest without the app. A guest whose email we had already sees nothing. */
export function EventUpdateEmailPanel({eventId, uid, email}: {eventId: string; uid: string; email: string | null}) {
  const panel = useEventUpdateEmail(eventId, uid, email);
  if (email) return null;
  return (
    <CatchSection dividers="none" title={copy.title}>
      {panel.verified ? <CatchText role="status" tone="secondary" variant="body">{copy.done(panel.verified)}</CatchText> : (
        <CatchForm data-fields="boxed" noValidate onSubmit={(event) => {
          event.preventDefault();
          if (panel.email.trim()) panel.send();
        }} pending={panel.pending}>
          <CatchStack gap={12}>
            <CatchText tone="secondary" variant="body">{panel.sentTo ? copy.sent(panel.sentTo) : copy.body}</CatchText>
            {panel.sentTo ? (
              <CatchButton fill label={copy.opened} onPressed={panel.check} status={panel.pending ? "loading" : "idle"} />
            ) : (
              <>
                <CatchField autoComplete="email" id="event-update-email" keyboardType="emailAddress"
                  onChanged={(value) => panel.setEmail(value)} recipe="input" title={copy.email} value={panel.email} />
                <CatchButton fill label={copy.send} onPressed={noop} status={panel.pending ? "loading" : "idle"} type="submit" variant="secondary" />
              </>
            )}
            {panel.message ? <CatchText role="status" tone="danger" variant="body-small">{panel.message}</CatchText> : null}
          </CatchStack>
        </CatchForm>
      )}
    </CatchSection>
  );
}
