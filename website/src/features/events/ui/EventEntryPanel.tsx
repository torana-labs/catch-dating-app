import {CatchButton, CatchField, CatchForm, CatchStack, CatchText} from "@catch/web-ui";
import {eventEntryCopy as copy} from "../../../content/events";
import {useEventEntryController} from "../controllers/useEventEntryController";

type Controller = ReturnType<typeof useEventEntryController>;
const noop = () => undefined;

/** A booked guest's pair or team, on events where people can come as one. */
export function EventEntryPanel({eventId, uid}: {eventId: string; uid: string}) {
  return <EventEntryPanelView controller={useEventEntryController(eventId, uid)} />;
}

export function EventEntryPanelView({controller: c}: {controller: Controller}) {
  if (c.failed) {
    // Without a link nobody asked about a team, and the event may not have any.
    return c.invited ? (
      <CatchStack gap={12}>
        <Note text={copy.unavailable} />
        <CatchButton label={copy.retry} onPressed={c.retry} size="sm" variant="secondary" />
      </CatchStack>
    ) : null;
  }
  if (!c.view) return c.invited ? <Note text={copy.loading} /> : null;
  if (c.view.kind === "person") return null;
  const {kind, mine, open} = c.view;
  return (
    <CatchStack gap={12}>
      <CatchText as="h2" variant="label-action">{mine?.name ?? copy.title[kind]}</CatchText>
      {mine ? <Mine c={c} mine={mine} open={open} /> :
        open ? <Choose c={c} kind={kind} /> : <Note text={copy.closed[kind]} />}
      <CatchText as="p" role="status" tone="secondary" variant="body-meta">{c.message}</CatchText>
    </CatchStack>
  );
}

function Mine({c, mine, open}: {c: Controller; mine: NonNullable<NonNullable<Controller["view"]>["mine"]>; open: boolean}) {
  return (
    <>
      <Note text={mine.memberNames.join(", ")} />
      {open && mine.openPlaces > 0 ? <>
        <Note text={copy.placesLeft(mine.openPlaces)} />
        <CatchButton fullWidth label={copy.invite} onPressed={() => void c.invite(mine.entryId, mine.name)} />
      </> : null}
      {open ? <CatchButton label={copy.leave(mine.name)} onPressed={c.leave} size="sm"
        status={c.pending ? "loading" : "idle"} variant="quiet" /> : null}
    </>
  );
}

/** Join the one from the link, start one, or do nothing and be placed. */
function Choose({c, kind}: {c: Controller; kind: "pair" | "team"}) {
  const invited = c.view?.invited ?? null;
  const canJoin = invited !== null && invited.openPlaces > 0;
  return (
    <>
      {invited && canJoin ? <>
        <Note text={copy.invitedTo(invited.name, invited.openPlaces)} />
        <CatchButton fullWidth label={copy.join(invited.name)} onPressed={() => c.join(invited.entryId)}
          status={c.pending ? "loading" : "idle"} />
      </> : c.invited ? <Note text={invited ? copy.full(invited.name) : copy.gone[kind]} /> : null}
      <Note text={copy.alone[kind]} />
      <CatchForm noValidate onSubmit={(event) => { event.preventDefault(); c.start(); }} pending={c.pending}>
        <CatchStack gap={12}>
          <CatchField id="event-entry-name" helperText={copy.nameHint} inputMode={c.pending ? "inactive" : "editable"}
            maxLength={40} onChanged={(value) => c.setName(value)} recipe="input" title={copy.name[kind]} value={c.name} />
          <CatchButton fullWidth label={copy.start[kind]} onPressed={noop} status={c.pending ? "loading" : "idle"}
            type="submit" variant={canJoin ? "secondary" : "primary"} />
        </CatchStack>
      </CatchForm>
    </>
  );
}

function Note({text}: {text: string}) {
  return <CatchText as="p" tone="secondary" variant="body-small">{text}</CatchText>;
}
