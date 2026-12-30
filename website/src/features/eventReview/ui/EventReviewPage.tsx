import {
  CatchButton,
  CatchField,
  CatchFlowLayout,
  CatchForm,
  CatchGroundCard,
  CatchIndexRow,
  CatchRoot,
  CatchSection,
  CatchSkeleton,
  CatchStack,
  CatchText,
} from "@catch/web-ui";
import {useState, type FormEvent} from "react";
import {interpolateContent as fill} from "@content/interpolate";
import {eventReviewCopy as copy} from "../../../content/eventReview";
import {PublicSiteFooter, PublicSiteHeader, WebsitePageMain} from "../../../shared/site";
import {SignInButton} from "../../account/ui/SignInSheet";
import {stillNeeded, type ReviewedEvent, type ReviewedOrganizer} from "../model/eventReviewModel";
import {useEventReviewController, type EventReviewController} from "../controllers/useEventReviewController";
import {EventDetailsSection, EventPlanSections} from "./EventPlanSections";

type Ready = EventReviewController & {event: ReviewedEvent; organizer: ReviewedOrganizer};

export function EventReviewPage() {
  return <EventReviewView {...useEventReviewController()} />;
}

function head({phase, event, organizer}: EventReviewController): {title: string; lead?: string} {
  switch (phase) {
  case "signedOut": return {title: copy.title, lead: copy.signedOut.lead};
  case "notFound": return copy.notFound;
  case "failed": return {title: copy.title, lead: copy.failed};
  case "loading": return {title: copy.title};
  case "canceled": return {title: event?.name ?? copy.title, lead: copy.canceled};
  case "past": return {title: event?.name ?? copy.title, lead: copy.past};
  case "published": return {title: event?.name ?? copy.title, lead: copy.published.lead};
  default: return {title: event?.name ?? copy.title, lead: fill(copy.draftLead, {organizer: organizer?.name ?? copy.organizerFallback})};
  }
}

/**
 * /host/events/review/: the step an agent can't take. A person on the team
 * reads the whole private plan, changes any part of it, picks its exact place,
 * makes the organizer's page public if it isn't, and approves it once. The page is private and out of search.
 */
export function EventReviewView(props: EventReviewController) {
  const {phase, event, organizer} = props;
  const ready: Ready | null = event && organizer && !["loading", "signedOut", "notFound", "failed"].includes(phase) ?
    {...props, event, organizer} : null;
  return (
    <CatchRoot theme="day">
      <PublicSiteHeader variant="minimal" />
      <WebsitePageMain id="event-review">
        <CatchFlowLayout {...head(props)}>
          {phase === "loading" ? <CatchSkeleton count={4} label={copy.loading} shape="rows" /> : null}
          {phase === "signedOut" ? <CatchGroundCard ground="white" outlined>
            <CatchStack align="start">
              <SignInButton label={copy.signedOut.action} size="md" variant="primary" />
            </CatchStack>
          </CatchGroundCard> : null}
          {phase === "failed" ? <CatchStack align="start">
            <CatchButton label={copy.retry} onPressed={props.refresh} size="md" variant="secondary" />
          </CatchStack> : null}
          {ready ? <ReviewSections {...ready} /> : null}
        </CatchFlowLayout>
      </WebsitePageMain>
      <PublicSiteFooter variant="minimal" />
    </CatchRoot>
  );
}

function Alert({children}: {children: string}) {
  return <CatchText as="p" role="alert" tone="danger" variant="body-small">{children}</CatchText>;
}

function ReviewSections(props: Ready) {
  const {phase, event, organizer, plan} = props;
  const editable = phase === "draft" || phase === "past";
  return (
    <>
      {phase === "published" ? <PublishedSection {...props} /> : null}
      <EventDetailsSection editable={editable} event={event} plan={plan} />
      {editable ? <PlaceSection {...props} /> : event.place || event.venueName ? <PlaceTile event={event} /> : null}
      {editable && !organizer.isPublic ? <OrganizerSection {...props} /> : null}
      {editable ? <EventPlanSections event={event} plan={plan} retry={props.refresh} /> : null}
      {editable ? <NeedsSection missing={plan.approval.missing ?? event.missing} /> : null}
      {phase === "draft" ? <PublishSection {...props} /> : null}
    </>
  );
}

function PlaceTile({event, onChange}: {event: ReviewedEvent; onChange?: () => void}) {
  const {place} = event;
  return (
    <CatchSection container="tile" title={copy.place.title}>
      <CatchIndexRow action={onChange ? {label: copy.place.change, onPressed: onChange} : undefined} density="regular"
        subtitle={place?.address ?? undefined} title={place?.name ?? event.venueName ?? ""} wrap />
    </CatchSection>
  );
}

/** The chosen place, or a search that starts from the venue the agent named. */
function PlaceSection(props: Ready) {
  const {event, search, choosing, settling} = props;
  // The place being replaced; once another is saved, the search closes by itself.
  const [changing, setChanging] = useState<string | null>(null);
  const [query, setQuery] = useState<string | null>(null);
  const [missing, setMissing] = useState(false);
  const current = event.place ? `${event.place.name}\n${event.place.address ?? ""}` : null;
  if (current !== null && changing !== current) return <PlaceTile event={event} onChange={() => setChanging(current)} />;
  const typed = query ?? event.venueName ?? "";
  const submit = (event: FormEvent) => {
    event.preventDefault();
    const input = typed.trim().slice(0, 120);
    setMissing(input.length < 2);
    if (input.length >= 2) props.searchPlace(input);
  };
  return (
    <CatchSection dividers="none" title={copy.place.title}>
      <CatchStack gap={12}>
        <CatchGroundCard ground="white" outlined>
          <CatchForm aria-label={copy.place.field} noValidate onSubmit={submit} pending={search.busy}>
            <CatchStack gap={12}>
              <CatchText as="p" tone="secondary" variant="body-small">{copy.place.pick}</CatchText>
              <CatchField errorText={missing ? copy.place.required : null} inputHint={copy.place.hint} labelMode="visible" onChanged={setQuery}
                recipe="input" title={copy.place.field} value={typed} />
              <CatchStack direction="row" gap={8} wrap>
                <CatchButton label={copy.place.search} onPressed={noop} size="md" status={search.busy ? "loading" : "idle"} type="submit"
                  variant="secondary" />
                {current !== null ? <CatchButton label={copy.place.keep} onPressed={() => setChanging(null)} size="md" variant="quiet" /> : null}
              </CatchStack>
              {search.failed ? <Alert>{copy.place.failed}</Alert> : null}
              {search.results?.length === 0 ? <CatchText as="p" role="status" tone="secondary" variant="body-small">{copy.place.none}</CatchText> : null}
            </CatchStack>
          </CatchForm>
        </CatchGroundCard>
        {search.results?.length ? <CatchStack gap={8}>
          <CatchStack aria-label={copy.place.results} role="group">
            <CatchSection container="tile" dividers="between">
              {search.results.map((place) => <CatchIndexRow density="regular" key={place.placeId}
                onTap={choosing || settling ? null : () => props.choosePlace(place)}
                subtitle={place.secondaryText || undefined} title={place.mainText} wrap
                status={choosing === place.placeId ? copy.saving : undefined} />)}
            </CatchSection>
          </CatchStack>
          <CatchText as="p" tone="secondary" translate="no" variant="body-small">{copy.attribution}</CatchText>
        </CatchStack> : null}
        {props.placeFailed ? <Alert>{copy.place.saveFailed}</Alert> : null}
      </CatchStack>
    </CatchSection>
  );
}

const noop = () => undefined;

function OrganizerSection(props: Ready) {
  const {organizer, makingPublic, publicFailed} = props;
  const [description, setDescription] = useState(organizer.description);
  const [area, setArea] = useState(organizer.area);
  const [tried, setTried] = useState(false);
  const {name} = organizer;
  if (!organizer.isOwner || organizer.unverified || publicFailed === "verify") {
    return (
      <CatchSection dividers="none" title={copy.organizer.title}>
        <CatchText as="p" tone="secondary" variant="body">
          {organizer.isOwner ? copy.organizer.verify : fill(copy.organizer.notOwner, {organizer: name})}
        </CatchText>
      </CatchSection>
    );
  }
  const fields = {description: description.trim(), area: area.trim()};
  const required = (value: string) => tried && !value ? copy.organizer.required : null;
  const inputMode = makingPublic ? "inactive" : "editable";
  const submit = (event: FormEvent) => {
    event.preventDefault();
    setTried(true);
    if (fields.description && fields.area) props.makePublic(fields);
  };
  return (
    <CatchSection dividers="none" title={copy.organizer.title}>
      <CatchGroundCard ground="white" outlined>
        <CatchForm aria-label={copy.organizer.title} noValidate onSubmit={submit} pending={makingPublic}>
          <CatchStack gap={12}>
            <CatchText as="p" tone="secondary" variant="body-small">{fill(copy.organizer.lead, {organizer: name})}</CatchText>
            <CatchField errorText={required(fields.description)} inputHint={copy.organizer.descriptionHint} inputMode={inputMode}
              labelMode="visible" maxLength={2000} maxLines={6} minLines={3} onChanged={setDescription} recipe="input" required
              title={fill(copy.organizer.description, {organizer: name})} value={description} />
            <CatchField errorText={required(fields.area)} inputHint={copy.organizer.areaHint} inputMode={inputMode} labelMode="visible"
              maxLength={120} onChanged={setArea} recipe="input" required title={copy.organizer.area} value={area} />
            <CatchStack align="start">
              <CatchButton label={copy.organizer.action} onPressed={noop} size="md" status={makingPublic ? "loading" : "idle"} type="submit"
                variant="secondary" />
            </CatchStack>
            {publicFailed ? <Alert>{copy.organizer.failed}</Alert> : null}
          </CatchStack>
        </CatchForm>
      </CatchGroundCard>
    </CatchSection>
  );
}

function NeedsSection({missing}: {missing: readonly string[]}) {
  const needs = stillNeeded(missing);
  if (needs.length === 0) return null;
  return (
    <CatchSection dividers="none" title={copy.needs.title}>
      <CatchStack gap={12}>
        <CatchText as="p" tone="secondary" variant="body-small">{copy.needs.lead}</CatchText>
        <CatchSection container="tile" dividers="between">
          {needs.map((need) => <CatchIndexRow density="compact" key={need} title={need} wrap />)}
        </CatchSection>
      </CatchStack>
    </CatchSection>
  );
}

/** The one approval, and in words everything it does. */
function PublishSection(props: Ready) {
  const {event, plan, canPublish, publishing, publishFailed, settling} = props;
  const {booking, plan: run} = plan.approval;
  const reach = [event.linkOnly ? copy.publish.link : copy.publish.listed, ...(booking ? [copy.publish[booking]] : []),
    ...(run?.messages.length ? [run.messagesOn ? copy.publish.messagesOn : copy.publish.messages] : [])].join(" ");
  return (
    <CatchStack gap={8}>
      <CatchText as="p" tone="secondary" variant="body-small">
        {canPublish || publishing || settling ? reach : copy.publish.blocked}
      </CatchText>
      <CatchStack align="start">
        <CatchButton label={copy.publish.action} onPressed={canPublish ? props.publish : null} size="md"
          status={publishing ? "loading" : "idle"} variant="primary" />
      </CatchStack>
      {settling && !publishing ? <CatchText as="p" role="status" tone="secondary" variant="body-small">{copy.saving}</CatchText> : null}
      {publishFailed ? <Alert>{copy.publish[publishFailed]}</Alert> : null}
    </CatchStack>
  );
}

/** After publishing: the public page, and website booking, which opens separately. */
function PublishedSection(props: Ready) {
  const {event, booking, bookingFailed} = props;
  const words = copy.published;
  return (
    <>
      <CatchStack align="start">
        <CatchButton href={`/events/${encodeURIComponent(event.eventId)}/`} label={words.view} size="md"
          variant={booking && !booking.open && !booking.byForm ? "secondary" : "primary"} />
      </CatchStack>
      {booking ? <CatchSection dividers="none" title={words.title}>
        <CatchStack gap={8}>
          <CatchText as="p" tone="secondary" variant="body">{booking.open ? words.open : booking.byForm ? words.form : words.closed}</CatchText>
          {!booking.open && !booking.byForm ? <CatchStack align="start">
            <CatchButton label={words.action} onPressed={props.openBooking} size="md"
              status={props.openingBooking ? "loading" : "idle"} variant="primary" />
          </CatchStack> : null}
          {bookingFailed ? <Alert>{words[bookingFailed]}</Alert> : null}
        </CatchStack>
      </CatchSection> : null}
    </>
  );
}
