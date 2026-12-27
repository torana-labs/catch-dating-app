import {
  CatchButton,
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
 * opens the event. With nothing coming up it says so.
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
          <CatchButton isInteractive={false} label={next.action} onPressed={null} size="md" variant="primary" />
        </CatchStack>
      </CatchStack>
    </CatchSurface>
  );
}

/** Where else to find them: the links they chose, pinned first, a row each, under the first one that is a video. */
export function OrganizerLinksSection({controller}: {controller: OrganizerPageController}) {
  const {links, name, video} = controller.view;
  return (
    <CatchStack aria-label={copy.linksLabel} as="nav" gap={14}>
      {video ? (
        <CatchVideoEmbed caption={video.link.subtitle} embedSrc={video.embedSrc} onPlay={() => controller.openLink(video.link)}
          source={video.host} still={video.stillUrl ? {src: video.stillUrl, alt: name} : undefined} title={video.link.title} />
      ) : null}
      {links.length ? <CatchSection>
        {links.map((link) => (
          <CatchIndexRow density="regular" href={link.href} icon={link.icon} key={link.key} onTap={() => controller.openLink(link)}
            subtitle={link.subtitle} title={link.title} wrap />
        ))}
      </CatchSection> : null}
    </CatchStack>
  );
}
