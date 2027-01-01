import {
  CatchButton,
  CatchEmptyState,
  CatchFlowLayout,
  CatchGroundCard,
  CatchIndexRow,
  CatchPageTabBar,
  CatchRoot,
  CatchSection,
  CatchSkeleton,
  CatchStack,
  CatchStoreButton,
  CatchText,
} from "@catch/web-ui";
import {hostHomeCopy as copy} from "@content/hostHome";
import {draftReviewHref, hostStartCopy} from "@content/hostStart";
import {hostWebAppHref, hostWebAppOrigin} from "@content/hostWebApp";
import {interpolateContent as fill} from "@content/interpolate";
import {publicSiteCopy} from "@content/site";
import {PublicSiteFooter, PublicSiteHeader, WebsitePageMain} from "../../../shared/site";
import {SignInButton} from "../../account/ui/SignInSheet";
import {rupees, trialText} from "../../hostBilling/model/hostBillingModel";
import {NewEventForm} from "../../hostStart/ui/NewEventForm";
import {useStoreBadges} from "../../marketing/controllers/useAppDownloadCtas";
import {tryItLocalDate, tryItLocalTime} from "../../tryIt/model/tryItModel";
import {useHostHomeController, type HomeList, type HostHomeController} from "../controllers/useHostHomeController";
import type {HomeEvent} from "../model/hostHomeModel";

export function HostHomePage() {
  return <HostHomeView {...useHostHomeController()} />;
}

type Ready = HostHomeController & {organizer: NonNullable<HostHomeController["organizer"]>; webAppOrigin: string | null};

/**
 * /host/home/, Your organizer: where a signed-in host starts. It creates an
 * event and points at the pages that do everything else: the organizer's page,
 * a draft's review, billing, connected agents and the Host app. It shows no
 * numbers of its own; running events stays in the Host app
 * (docs/host_product.md). Private and out of search. A story turns the Host
 * app's browser links on with `webAppOrigin`.
 */
export function HostHomeView({webAppOrigin = hostWebAppOrigin, ...props}: HostHomeController & {webAppOrigin?: string | null}) {
  const {phase, organizer, organizers} = props;
  const head = phase === "signedOut" ? copy.signedOut : phase === "none" ? copy.none : copy;
  return (
    <CatchRoot theme="day">
      <PublicSiteHeader breadcrumbs={{links: [publicSiteCopy.forHosts], current: copy.title}} variant="host" />
      <WebsitePageMain id="host-home">
        <CatchFlowLayout
          kicker={phase === "ready" ? copy.title : undefined}
          lead={head.lead}
          navigation={organizers.length > 1 && organizer ? <CatchPageTabBar label={copy.organizer} onChanged={props.selectOrganizer}
            options={organizers.map((item) => ({value: item.organizerId, label: item.name}))} selected={organizer.organizerId} size="sm" /> : undefined}
          title={phase === "ready" && organizer ? organizer.name : head.title}
          wide={phase === "ready"}
        >
          {phase === "loading" ? <CatchSkeleton count={4} label={copy.loading} shape="rows" /> : null}
          {phase === "signedOut" ? <CatchGroundCard ground="white" outlined>
            <CatchStack align="start"><SignInButton label={copy.signedOut.action} size="md" variant="primary" /></CatchStack>
          </CatchGroundCard> : null}
          {phase === "none" ? <CatchStack align="start"><CatchButton href={copy.none.href} label={copy.none.action} /></CatchStack> : null}
          {phase === "failed" ? <CatchEmptyState actions={<CatchButton label={copy.retry} onPressed={props.retry} size="md" variant="secondary" />}
            message={copy.failed} /> : null}
          {phase === "ready" && organizer ? <>
            <Events {...props} organizer={organizer} webAppOrigin={webAppOrigin} />
            <Manage {...props} organizer={organizer} webAppOrigin={webAppOrigin} />
          </> : null}
        </CatchFlowLayout>
      </WebsitePageMain>
      <PublicSiteFooter variant="host" />
    </CatchRoot>
  );
}

function EventList({title, empty, list, href, status}: {title: string; empty: string; list: HomeList; href: (event: HomeEvent) => string; status?: string}) {
  return (
    <CatchSection container="tile" dividers="between" title={title}>
      {list.failed ? <CatchIndexRow density="regular" subtitle={copy.partFailed} title={copy.unread} wrap /> :
        !list.events ? <CatchSkeleton count={2} label={copy.loading} shape="rows" /> :
          !list.events.length ? <CatchIndexRow density="regular" title={empty} wrap /> :
            list.events.map((event) => (
              <CatchIndexRow density="regular" href={href(event)} key={event.eventId} status={status} title={event.name ?? copy.drafts.unnamed} wrap
                subtitle={event.localDate && event.localStartTime ? fill(copy.when, {date: tryItLocalDate(event.localDate), time: tryItLocalTime(event.localStartTime)}) : undefined} />
            ))}
    </CatchSection>
  );
}

/** Create an event, then the drafts to finish and the events coming up. */
function Events({organizer, webAppOrigin, ...props}: Ready) {
  const {created} = props;
  return (
    <CatchStack gap={20}>
      {props.creating ? (
        <CatchGroundCard ground="white" outlined>
          <NewEventForm canImport={props.canImport} format={null} onCancel={props.stopCreating} onSaved={props.saved} organizerId={organizer.organizerId}
            title={hostStartCopy.event.another} />
        </CatchGroundCard>
      ) : <CatchStack align="start"><CatchButton label={copy.create} leadingIcon="add" onPressed={props.startCreating} /></CatchStack>}
      {created ? (
        <CatchGroundCard ground="mint">
          <CatchStack align="start" gap={12} role="status">
            <CatchText as="p" variant="body">{fill(copy.created.title, {name: created.name})}</CatchText>
            {created.imported ? <CatchText as="p" variant="body-small">{hostStartCopy.done.keep}</CatchText> : null}
            <CatchButton href={draftReviewHref(created.eventId)} label={copy.created.finish} size="md" />
          </CatchStack>
        </CatchGroundCard>
      ) : null}
      <EventList empty={copy.drafts.empty} href={(event) => draftReviewHref(event.eventId)} list={props.drafts} status={copy.drafts.status} title={copy.drafts.title} />
      <EventList empty={copy.upcoming.empty} list={props.upcoming} title={copy.upcoming.title}
        href={(event) => hostWebAppHref(`/host/organizers/${encodeURIComponent(organizer.organizerId)}/events/${encodeURIComponent(event.eventId)}/manage`, webAppOrigin) ??
          `/events/${encodeURIComponent(event.eventId)}/`} />
    </CatchStack>
  );
}

/** The free trial while there is one; after it, the bills say the rest. */
function billLine(trial: HostHomeController["trial"]): string {
  if (trial?.state === "active") return fill(copy.manage.trialLeft, {status: trialText(trial)});
  return trial?.state === "notStarted" || trial?.state === "scheduled" ? trialText(trial) : copy.manage.billNone;
}

/** The pages behind the organizer, each with the one thing to know before opening it, and the Host app. */
function Manage({organizer, webAppOrigin, pageHref, payments, billDue, trial}: Ready) {
  const words = copy.manage;
  const stores = useStoreBadges("host_home", "host");
  const query = `?organizerId=${encodeURIComponent(organizer.organizerId)}`;
  const page = pageHref ?? hostWebAppHref(`/host/organizers/${encodeURIComponent(organizer.organizerId)}`, webAppOrigin);
  const browser = hostWebAppHref("/", webAppOrigin);
  return (
    <CatchStack gap={20}>
      <CatchSection container="tile" dividers="between" title={words.title}>
        <CatchIndexRow density="regular" href={page ?? undefined} subtitle={pageHref ? words.pagePublic : words.pagePrivate} title={words.page} wrap />
        {/* A host without the money part of the organizer can't read this, and doesn't see it. */}
        {payments.state ? <CatchIndexRow density="regular" title={words.paid} wrap
          action={payments.state === "none" || payments.state === "waiting" ? {label: payments.connecting ? hostStartCopy.payments.connecting : words.connect,
            onPressed: payments.connect} : undefined}
          subtitle={payments.failed ? words.connectFailed : payments.opened && payments.state !== "ready" ? words.opened : words.paidStates[payments.state]} /> : null}
        {payments.link ? <CatchIndexRow density="regular" href={payments.link} title={words.openRazorpay} /> : null}
        {organizer.isOwner ? <CatchIndexRow density="regular" href={`/host/billing/${query}`} title={words.bill} wrap
          status={billDue ? fill(words.billDue, {amount: rupees(billDue.totalMinor)}) : undefined} statusTone="warning"
          subtitle={billLine(trial)} /> : null}
        <CatchIndexRow density="regular" href={`/host/agents/${query}`} subtitle={words.agentsLead} title={words.agents} wrap />
      </CatchSection>
      <CatchGroundCard ground="paper">
        <CatchStack gap={12}>
          <CatchText as="h2" variant="title-row">{copy.app.title}</CatchText>
          <CatchText as="p" tone="secondary" variant="body-small">{copy.app.lead}</CatchText>
          <CatchStack align="center" direction="row" gap={12} wrap>
            {stores.map((store) => <CatchStoreButton {...store} key={store.store} size="m" />)}
            {browser ? <CatchButton href={browser} label={copy.app.open} size="md" variant="quiet" /> : null}
          </CatchStack>
        </CatchStack>
      </CatchGroundCard>
    </CatchStack>
  );
}
