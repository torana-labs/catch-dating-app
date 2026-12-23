import {
  CatchButton,
  CatchIndexRow,
  CatchSection,
  CatchStack,
  CatchSurface,
  CatchText,
} from "@catch/web-ui";
import {organizerPageCopy as copy} from "../../../../content/organizerPage";
import type {OrganizerPageController} from "../../useOrganizerPageController";

/**
 * The next event wherever it is sold, at the top of the rail: the board's
 * ink spotlight with the countdown, where it is sold, what and when, and the
 * price beside the action. The whole spotlight opens the event.
 */
export function OrganizerNextUpSection({controller}: {controller: OrganizerPageController}) {
  const next = controller.view.nextUp;
  if (!next) {
    return (
      <CatchSurface>
        <CatchText as="p" variant="title-row">Nothing on the calendar yet</CatchText>
      </CatchSurface>
    );
  }
  return (
    <CatchSurface block="spotlight" color="ink" href={next.href} onClick={() => controller.openEvent(next)}>
      <CatchStack gap={12}>
        <CatchText variant="label-kicker">{next.label}</CatchText>
        <CatchText variant="display-title">{next.title}</CatchText>
        <CatchText tone="secondary" variant="body">{next.when}</CatchText>
        <CatchStack align="center" direction="row" gap={12} justify="between">
          <CatchText variant="label-action">{next.meta}</CatchText>
          <CatchButton isInteractive={false} label={next.nextAction} onPressed={null} size="md" variant="primary" />
        </CatchStack>
      </CatchStack>
    </CatchSurface>
  );
}

/**
 * Where else to find them: the links they chose, pinned first, then their
 * profiles, a row each. Until owners add links, the public pages the listing
 * came from.
 */
export function OrganizerLinksSection({controller}: {controller: OrganizerPageController}) {
  const {links, socials} = controller.view;
  if (!links.length && !socials.length) return null;
  return (
    <CatchStack aria-label={copy.linksLabel} as="nav" gap={0}>
      <CatchSection>
        {[...links, ...socials].map((link) => (
          <CatchIndexRow density="regular" href={link.href} icon={link.icon} key={link.key} onTap={() => controller.openLink(link)}
            subtitle={link.subtitle} title={link.title} wrap />
        ))}
      </CatchSection>
    </CatchStack>
  );
}
