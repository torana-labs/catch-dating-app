import {
  CatchButton,
  CatchEmptyState,
  CatchErrorState,
  CatchFlowLayout,
  CatchGroundCard,
  CatchIndexRow,
  CatchRoot,
  CatchSection,
  CatchSkeleton,
  CatchStack,
  CatchText,
} from "@catch/web-ui";
import {loadFailedBody} from "@content/loadFailed";
import {interpolateContent as fill} from "@content/interpolate";
import {publicSiteCopy} from "@content/site";
import {tryItCopy} from "@content/tryIt";
import {tryItDraftsPageCopy as copy} from "@content/tryItDrafts";
import {PublicSiteFooter, PublicSiteHeader, WebsitePageMain} from "../../../shared/site";
import type {TryItDrafts} from "../../../shared/firebase/firebase";
import {SignInButton} from "../../account/ui/SignInSheet";
import {useDraftsPageController, type DraftsPageController} from "../controllers/useTryItDrafts";
import {isUpcoming, keepDate} from "../model/tryItDrafts";
import {tryItLocalDate, tryItLocalTime} from "../model/tryItModel";
import {TryItClaimInHost} from "./TryItFrame";

export function DraftsPage() {
  return <DraftsView {...useDraftsPageController()} />;
}

/**
 * /host/drafts/: what the try-it tools made for a phone number, opened with
 * that number on any device: until when it is kept, the page, its draft events
 * and forms, and claiming them in the Host app. Private and out of search.
 */
export function DraftsView(props: DraftsPageController) {
  const {phase, drafts, phone} = props;
  const signIn = phase === "signedOut" ? copy.signedOut : phase === "phoneNeeded" ? copy.phoneNeeded : null;
  return (
    <CatchRoot theme="day">
      <PublicSiteHeader breadcrumbs={{links: [publicSiteCopy.forHosts], current: copy.title}} variant="host" />
      <WebsitePageMain id="your-drafts">
        <CatchFlowLayout kicker={drafts?.organizer?.name} lead={signIn?.lead ?? copy.lead} title={copy.title}>
          {phase === "loading" ? <CatchSkeleton count={4} label={copy.loading} shape="rows" /> : null}
          {signIn ? (
            <CatchGroundCard ground="white" outlined>
              <CatchStack align="start"><SignInButton label={signIn.action} variant="primary" /></CatchStack>
            </CatchGroundCard>
          ) : null}
          {phase === "failed" ? (
            <CatchErrorState message={loadFailedBody} onRetry={props.refresh} retryLabel={copy.retry}
            title={copy.failed} />
          ) : null}
          {phase === "empty" ? (
            <CatchEmptyState actions={<CatchButton href="/tools/event-page-from-link/" label={copy.empty.action} variant="secondary" />}
              message={copy.empty.message} title={copy.empty.title} />
          ) : null}
          {phase === "ready" && drafts?.organizer ? (
            <>
              <Kept {...props} deletesAt={drafts.deletesAt} />
              <CatchSection container="tile" title={copy.page.title}>
                <CatchIndexRow density="compact" status={drafts.organizer.publishStatus === "published" ? copy.page.published : copy.page.draft}
                  title={drafts.organizer.name} wrap />
              </CatchSection>
              {drafts.events.length ? <Events events={drafts.events} remember={props.remember} /> : null}
              {drafts.forms.length ? (
                <CatchSection container="tile" title={copy.forms.title}>
                  {drafts.forms.map((form) => <CatchIndexRow density="compact" key={form.formId} status={copy.forms.status}
                    title={form.title || copy.forms.untitled} wrap />)}
                </CatchSection>
              ) : null}
              <CatchGroundCard ground="white" outlined>
                <TryItClaimInHost lead={tryItCopy.nothingLive} phone={phone} placement="try_it_drafts" recordStep={() => undefined} />
              </CatchGroundCard>
            </>
          ) : null}
        </CatchFlowLayout>
      </WebsitePageMain>
      <PublicSiteFooter variant="host" />
    </CatchRoot>
  );
}

/** Until when the drafts are kept, and one press to keep them longer. */
function Kept({deletesAt, keep, keeping}: DraftsPageController & {deletesAt: string | null}) {
  const words = copy.keep;
  if (!deletesAt) return <CatchText as="p" tone="secondary" variant="body">{copy.kept}</CatchText>;
  const date = keepDate(deletesAt);
  return (
    <CatchGroundCard ground="white" outlined>
      <CatchStack align="start" gap={12}>
        <CatchStack gap={4}>
          <CatchText as="h2" variant="title-row">{fill(words.until, {date})}</CatchText>
          <CatchText as="p" tone="secondary" variant="body-small">{words.lead}</CatchText>
        </CatchStack>
        {keep ? <CatchButton label={words.action} onPressed={keep} status={keeping === "busy" ? "loading" : "idle"} variant="secondary" /> : null}
        <CatchStack role="status">
          {keeping === "done" ? <CatchText as="p" tone="secondary" variant="body-small">{fill(words.done, {date})}</CatchText> : null}
          {keeping === "failed" ? <CatchText as="p" tone="danger" variant="body-small">{words.failed}</CatchText> : null}
        </CatchStack>
      </CatchStack>
    </CatchGroundCard>
  );
}

function Events({events, remember}: {events: TryItDrafts["events"]; remember: DraftsPageController["remember"]}) {
  const words = copy.events;
  return (
    <CatchSection dividers="between" title={words.title}>
      {events.map((event) => {
        const name = event.name || words.untitled;
        const guests = event.guestCount === 1 ? words.guest : event.guestCount ? fill(words.guests, {count: String(event.guestCount)}) : null;
        return (
          <CatchIndexRow density="roomy" key={event.eventId} status={words.status} title={name} wrap
            subtitle={[fill(words.when, {date: tryItLocalDate(event.localDate), time: tryItLocalTime(event.localStartTime)}), guests].filter(Boolean).join(" · ")}
            footer={isUpcoming(event.localDate) ? (
              <>
                <CatchButton href="/product/messages-and-growth/#try" label={words.links} onPressed={() => remember(event)}
                  semanticsLabel={fill(words.linksFor, {name})} size="sm" variant="secondary" />
                <CatchButton href="/product/the-room/#try" label={words.plan} onPressed={() => remember(event)}
                  semanticsLabel={fill(words.planFor, {name})} size="sm" variant="secondary" />
              </>
            ) : undefined} />
        );
      })}
    </CatchSection>
  );
}
