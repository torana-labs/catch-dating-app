import {
  CatchButton,
  CatchIcon,
  CatchIndexRow,
  CatchSection,
  CatchStack,
  CatchSurface,
  CatchText,
  CatchVideoEmbed,
} from "@catch/web-ui";
import {organizerPageCopy as copy} from "../../../../../content/organizerPage";
import {organizerPageHeadings as headings} from "../../../../../shared/pages/generated/publicPageLayout";
import type {OrganizerPageController} from "../../../controllers/useOrganizerPageController";

/**
 * The next event wherever it is sold: the page's ink spotlight, with the
 * countdown, what and when, and the price beside the action. The whole block
 * opens the event. The action ends a line, so it is small, and light: it is
 * what the page is for. With nothing coming up it says so.
 */
export function OrganizerNextUpSection({controller}: {controller: OrganizerPageController}) {
  const next = controller.view.nextUp;
  if (!next) {
    return (
      <CatchSurface>
        <CatchText as="p" variant="title-row">{headings.nextUp.none}</CatchText>
      </CatchSurface>
    );
  }
  return (
    <CatchSurface block="spotlight" color="ink" href={next.href} onClick={() => controller.openEvent(next)}>
      <CatchStack gap={12}>
        <CatchText variant="label-kicker">{next.label}</CatchText>
        <CatchText variant="display-title">{next.title}</CatchText>
        <CatchText tone="secondary" variant="body">{next.when}</CatchText>
        <CatchStack align="center" direction="row" gap={12} justify="between" wrap>
          <CatchText variant="label-action">{next.meta}</CatchText>
          <CatchButton isInteractive={false} label={next.action} onPressed={null} size="sm" variant="light" />
        </CatchStack>
      </CatchStack>
    </CatchSurface>
  );
}

/** Where else to find them: a video if they linked one, the link they pinned as a tile in the page's color, then a row for each of the rest. */
export function OrganizerLinksSection({controller}: {controller: OrganizerPageController}) {
  const {name, video} = controller.view;
  const pinned = controller.view.links.find((link) => link.pinned);
  const links = controller.view.links.filter((link) => link !== pinned);
  return (
    <CatchStack aria-label={copy.linksLabel} as="nav" gap={14}>
      {video ? (
        <CatchVideoEmbed caption={video.link.subtitle} embedSrc={video.embedSrc} onPlay={() => controller.openLink(video.link)}
          source={video.host} still={video.stillUrl ? {src: video.stillUrl, alt: name} : undefined} title={video.link.title} />
      ) : null}
      {pinned ? (
        <CatchSurface block="spotlight" color={pinned.pinned} href={pinned.href} onClick={() => controller.openLink(pinned)} padding="md">
          <CatchStack align="center" direction="row" gap={12} justify="between">
            <CatchStack align="center" direction="row" gap={12}>
              <CatchIcon name={pinned.icon} size={20} />
              <CatchStack gap={2}>
                <CatchText variant="title-row">{pinned.title}</CatchText>
                {pinned.subtitle ? <CatchText tone="secondary" variant="body-small">{pinned.subtitle}</CatchText> : null}
              </CatchStack>
            </CatchStack>
            <LeavesSiteIcon href={pinned.href} />
          </CatchStack>
        </CatchSurface>
      ) : null}
      {links.length ? <CatchSection>
        {links.map((link) => (
          <CatchIndexRow density="regular" href={link.href} icon={link.icon} key={link.key} onTap={() => controller.openLink(link)}
            subtitle={link.subtitle} title={link.title} trailing={<LeavesSiteIcon href={link.href} />} wrap />
        ))}
      </CatchSection> : null}
    </CatchStack>
  );
}

/** The arrow on a link that opens another site; an email or phone link opens an app and has none. */
function LeavesSiteIcon({href}: {href: string}) {
  return href.startsWith("http") ? <CatchIcon name="openExternal" size={16} /> : null;
}
