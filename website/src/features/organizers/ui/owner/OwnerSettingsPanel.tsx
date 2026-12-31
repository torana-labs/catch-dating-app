import {CatchButton, CatchField, CatchIndexRow, CatchSection, CatchStack, CatchText} from "@catch/web-ui";
import {ownerViewCopy} from "../../../../content/ownerView";
import {hostHomeCopy} from "../../../../content/hostHome";
import {hostHomeHref} from "../../../../content/hostStart";
import {hostWebAppHref} from "../../../../content/hostWebApp";
import type {OrganizerEventView} from "../../model/organizerPageView";
import {renderOwnerNotice} from "./OwnerInsightsPanel";
import type {OwnerViewController} from "../../controllers/useOwnerViewController";

const copy = ownerViewCopy;
/** The Catch Host page, with the store links, until the Host app opens in a browser (content/hostWebApp.ts). */
export const ownerHostHref = "/host/";

/**
 * The page's address, Pixel and GA4 (the existing tracking
 * settings, owner only), and the page's upcoming events with "Open in Catch
 * Host": events and live tools stay in the Host app.
 */
export function OwnerSettingsPanel({controller, displayUrl, events}: {
  controller: OwnerViewController;
  displayUrl: string;
  events: readonly OrganizerEventView[];
}) {
  const {tracking, can} = controller;
  const organizerId = controller.data?.organizerId ?? "";
  // Imported events are sold elsewhere; only Catch events open in Host.
  const hostEvents = events.filter((event) => event.source !== "external").slice(0, 6);
  return (
    <CatchStack gap={24}>
      <CatchSection dividers="none">
        <CatchIndexRow density="regular" href={hostHomeHref(organizerId)} subtitle={hostHomeCopy.lead} title={hostHomeCopy.title} wrap />
      </CatchSection>
      {can("settings") ? (
        <>
          <CatchSection dividers="between" title={copy.settings.addressTitle}>
            <CatchIndexRow subtitle={copy.settings.addressNote} title={displayUrl} wrap />
          </CatchSection>
          <CatchSection dividers="none" note={copy.settings.trackingNote} title={copy.settings.trackingTitle}>
            {tracking.ready ? (
              <CatchStack gap={12}>
                <CatchIndexRow title={tracking.live ? copy.settings.statusLive : copy.settings.statusNotLive} wrap
                  subtitle={tracking.notLiveReason === "policyReview" ? copy.settings.whyPolicyReview :
                    tracking.notLiveReason === "nothingSaved" ? copy.settings.whyNothingSaved : undefined} />
                {!tracking.canEdit ? <CatchText as="p" tone="secondary" variant="body-small">{copy.settings.blocked}</CatchText> : null}
                <CatchField inputHint={copy.settings.pixelHint} keyboardType="number" maxLength={20}
                  onChanged={tracking.changePixel} recipe="input" title={copy.settings.pixelField} value={tracking.pixel} />
                <CatchField inputHint={copy.settings.gaHint} maxLength={22} onChanged={tracking.changeGa} recipe="input"
                  title={copy.settings.gaField} value={tracking.ga} />
                <CatchStack align="start">
                  <CatchButton label={copy.settings.save} onPressed={tracking.canEdit ? tracking.save : null}
                    status={tracking.busy ? "loading" : "idle"} />
                </CatchStack>
                {renderOwnerNotice({controller, failed: copy.settings.failed, panel: "settings", saved: copy.settings.saved})}
              </CatchStack>
            ) : <CatchText as="p" tone="secondary" variant="body-small">{copy.settings.loading}</CatchText>}
          </CatchSection>
        </>
      ) : null}
      {can("openInHost") ? (
        <CatchSection action={{label: copy.host.getApp, href: ownerHostHref}} dividers="between" note={copy.host.note}
          title={copy.host.title}>
          {hostEvents.length ? hostEvents.map((event) => (
            <CatchIndexRow action={{label: copy.host.open}} date={{day: event.date.weekday, date: event.date.day, format: event.format}}
              href={hostWebAppHref(`/host/organizers/${encodeURIComponent(organizerId)}/events/${encodeURIComponent(event.eventId)}/manage`) ?? ownerHostHref} key={event.key}
              subtitle={event.detail} title={event.title} wrap />
          )) : <CatchText as="p" tone="secondary" variant="body-small">{copy.host.empty}</CatchText>}
        </CatchSection>
      ) : null}
    </CatchStack>
  );
}
